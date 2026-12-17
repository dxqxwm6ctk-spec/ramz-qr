package com.ramz.ramz_qr

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.WindowManager
import android.webkit.MimeTypeMap
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * FlutterFragmentActivity (مش FlutterActivity) لأن local_auth (قفل السجل بالبصمة)
 * بيحتاج FragmentActivity. home_widget ما بيفرق معه: بيشتغل عن طريق ActivityPluginBinding.
 */
class MainActivity : FlutterFragmentActivity() {

    private val mainHandler = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor()

    private var sharedImageChannel: MethodChannel? = null

    /** مسار آخر صورة مشاركة لسا Dart ما أخذها. */
    private var pendingImagePath: String? = null

    /** قناة "ramz/wifi". لازم تنعمل هون (قبل onStart) لأنها بتسجّل ActivityResult. */
    private val wifiJoiner = WifiJoiner(this)

    /** قناة "ramz/video": فيديو الستوري المتحرك. */
    private val storyVideo = StoryVideoEncoder()

    /** قناة "ramz/nfc": الكتابة على ستيكرات NFC. */
    private val nfcWriter by lazy { NfcWriter(this) }

    /** قناة "ramz/ocr": نسخ النص من الصور. */
    private val textReader by lazy { TextReader(applicationContext) }

    override fun onCreate(savedInstanceState: Bundle?) {
        routeRamzLink(intent)
        super.onCreate(savedInstanceState)
        // بعد إعادة إنشاء الـ Activity (أو فتحها من التطبيقات الأخيرة) نفس الـ intent
        // بيرجع يوصل؛ ما بدنا نفتح نفس الصورة مرتين.
        val flags = intent?.flags ?: 0
        val fromHistory = (flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0
        if (savedInstanceState == null && !fromHistory) {
            handleSharedImage(intent)
        }
    }

    override fun onNewIntent(intent: Intent) {
        routeRamzLink(intent)
        super.onNewIntent(intent)
        handleSharedImage(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        val imageChannel = MethodChannel(messenger, SHARED_IMAGE_CHANNEL)
        imageChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "takePendingImage" -> {
                    // مرة وحدة بس: بعدها بنمسحه.
                    result.success(pendingImagePath)
                    pendingImagePath = null
                }
                else -> result.notImplemented()
            }
        }
        sharedImageChannel = imageChannel

        // معاينات برو: منع لقطات الشاشة بس وإحنا على شاشتها (lib/native/capture_guard.dart).
        MethodChannel(messenger, CAPTURE_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "setSecure" -> {
                    val on = call.arguments == true
                    runOnUiThread {
                        if (on) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                    }
                    result.success(true)
                }
                "isCaptured" -> result.success(false)
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, VIDEO_CHANNEL).setMethodCallHandler(storyVideo::handle)
        MethodChannel(messenger, NFC_CHANNEL).setMethodCallHandler(nfcWriter::handle)
        MethodChannel(messenger, OCR_CHANNEL).setMethodCallHandler(textReader::handle)

        MethodChannel(messenger, WIFI_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "join" -> wifiJoiner.join(
                    ssid = call.argument<String>("ssid") ?: "",
                    password = call.argument<String>("password") ?: "",
                    security = call.argument<String>("security") ?: "WPA",
                    hidden = call.argument<Boolean>("hidden") ?: false,
                    result = result,
                )
                "openSettings" -> result.success(wifiJoiner.openSettings())
                else -> result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        sharedImageChannel?.setMethodCallHandler(null)
        sharedImageChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onPause() {
        // reader mode بيوقف لحاله لما نطلع من التطبيق، فبنلغي الكتابة المستنية.
        nfcWriter.dispose()
        super.onPause()
    }

    override fun onDestroy() {
        io.shutdown()
        super.onDestroy()
    }

    /**
     * رابط ramz:// عادي (مثل ramz://scan من متصفح أو من تطبيق ثاني أو من مربّع
     * الإعدادات السريعة) بنحوّله لنفس نوع ضغطة الويدجت، عشان home_widget يوصّله لـ Dart
     * بنفس الطريق.
     * ديب لينك فلاتر نفسه مطفي في AndroidManifest.xml لأن التطبيق ما فيه routes.
     */
    private fun routeRamzLink(intent: Intent?) {
        if (intent == null || intent.action != Intent.ACTION_VIEW) return
        if (intent.data?.scheme.equals("ramz", ignoreCase = true)) {
            intent.action = HomeWidgetLaunchIntent.HOME_WIDGET_LAUNCH_ACTION
        }
    }

    // ---------- صورة مشاركة من تطبيق ثاني ("افتح في رَمز") ----------

    /**
     * صورة وصلت بـ ACTION_SEND: بننسخها لمجلد الكاش (بخيط ثاني) وبنحفظ مسارها.
     * Dart بياخذها بـ takePendingImage، وإذا التطبيق شغّال بنخبّره بـ onSharedImage.
     */
    private fun handleSharedImage(intent: Intent?) {
        if (intent == null || intent.action != Intent.ACTION_SEND) return
        val type = intent.type ?: return
        if (!type.startsWith("image/")) return
        val uri = sharedStreamUri(intent) ?: return
        // بس content:// من تطبيق ثاني؛ مش file:// ولا ملفات التطبيق نفسه.
        if (!uri.scheme.equals("content", ignoreCase = true)) return
        if (uri.authority?.startsWith(packageName) == true) return

        val ext = MimeTypeMap.getSingleton().getExtensionFromMimeType(type) ?: "img"
        val appContext = applicationContext
        try {
            io.execute {
                val path = copyToCache(appContext, uri, ext)
                if (path != null) {
                    mainHandler.post { onImageReady(path) }
                }
            }
        } catch (e: Exception) {
            // الـ executor مسكّر (الـ Activity انتهت).
            Log.w(TAG, "Couldn't start copying the shared image: ${e.message}")
        }
    }

    private fun onImageReady(path: String) {
        // صورة قديمة ما انقرأت؟ نحذفها، الجديدة أهم.
        val old = pendingImagePath
        if (old != null && old != path) File(old).delete()
        pendingImagePath = path
        // إذا Dart جاهز بيرجع يسأل takePendingImage. وإذا لسا مش جاهز، رح يسأل لحاله
        // أول ما يشتغل (SharedImage.init)، والمسار بيضل محفوظ.
        sharedImageChannel?.invokeMethod("onSharedImage", null)
    }

    private fun sharedStreamUri(intent: Intent): Uri? {
        val stream: Uri? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
        }
        if (stream != null) return stream
        // بعض التطبيقات بتحطها بالـ ClipData بس.
        val clip = intent.clipData
        return if (clip != null && clip.itemCount > 0) clip.getItemAt(0).uri else null
    }

    companion object {
        private const val TAG = "Ramz"
        private const val SHARED_IMAGE_CHANNEL = "ramz/shared_image"
        private const val VIDEO_CHANNEL = "ramz/video"
        private const val NFC_CHANNEL = "ramz/nfc"
        private const val OCR_CHANNEL = "ramz/ocr"
        private const val WIFI_CHANNEL = "ramz/wifi"
        private const val CAPTURE_CHANNEL = "ramz/capture"

        /** أكبر صورة بنقبلها (أكبر من هيك أكيد مش لقطة شاشة لرمز). */
        private const val MAX_IMAGE_BYTES = 40L * 1024 * 1024

        /** بينسخ الصورة لـ cache/shared/ ويرجّع المسار، أو null إذا ما زبط. */
        private fun copyToCache(context: Context, uri: Uri, ext: String): String? {
            val dir = File(context.cacheDir, "shared")
            if (!dir.exists() && !dir.mkdirs()) return null
            val safeExt = ext.filter { it.isLetterOrDigit() }.take(8).ifEmpty { "img" }
            val out = File(dir, "shared_${System.currentTimeMillis()}.$safeExt")
            return try {
                val input = context.contentResolver.openInputStream(uri) ?: return null
                var total = 0L
                input.use { src ->
                    out.outputStream().use { dst ->
                        val buf = ByteArray(64 * 1024)
                        while (true) {
                            val n = src.read(buf)
                            if (n < 0) break
                            total += n
                            if (total > MAX_IMAGE_BYTES) throw IllegalStateException("image too large")
                            dst.write(buf, 0, n)
                        }
                    }
                }
                if (total == 0L) {
                    out.delete()
                    null
                } else {
                    out.absolutePath
                }
            } catch (e: Exception) {
                Log.w(TAG, "Couldn't copy the shared image: ${e.message}")
                out.delete()
                null
            }
        }
    }
}
