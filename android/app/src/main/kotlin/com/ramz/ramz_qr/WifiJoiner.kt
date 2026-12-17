package com.ramz.ramz_qr

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.wifi.WifiConfiguration
import android.net.wifi.WifiManager
import android.net.wifi.WifiNetworkSuggestion
import android.os.Build
import android.os.Parcelable
import android.provider.Settings
import android.util.Log
import androidx.activity.ComponentActivity
import androidx.annotation.RequiresApi
import androidx.activity.result.ActivityResult
import androidx.activity.result.ActivityResultLauncher
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.plugin.common.MethodChannel

/**
 * انضمام لشبكة واي فاي من رمز QR (القناة "ramz/wifi"، الجانب الثاني في lib/native/wifi_join.dart).
 *
 * النتيجة لـ Dart دايمًا Map: {"status": joined|saved|cancelled|invalid|fallback, "detail": نص}.
 * - أندرويد ١١+ (API 30): نافذة النظام "إضافة شبكة" (Settings.ACTION_WIFI_ADD_NETWORKS).
 * - أندرويد ١٠ (API 29): WifiManager.addNetworkSuggestions (النظام بيتصل لحاله، وبيسأل المستخدم بإشعار).
 * - أندرويد ٩ وأقدم: WifiConfiguration + addNetwork (الطريقة القديمة).
 * WEP ما بيندعم بأندرويد ١٠ وأحدث، فبنرجّع fallback (Dart بينسخ كلمة السر وبيفتح الإعدادات).
 *
 * لازم ينعمل وقت إنشاء الـ Activity (قبل onStart) لأنه بيسجّل ActivityResult.
 */
class WifiJoiner(private val activity: ComponentActivity) {

    private var pending: MethodChannel.Result? = null

    private val addNetworks: ActivityResultLauncher<Intent> =
        activity.registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { r ->
            onAddNetworksResult(r)
        }

    fun openSettings(): Boolean = try {
        activity.startActivity(Intent(Settings.ACTION_WIFI_SETTINGS))
        true
    } catch (e: Exception) {
        Log.w(TAG, "Couldn't open Wi-Fi settings: ${e.message}")
        false
    }

    fun join(
        ssid: String,
        password: String,
        security: String,
        hidden: Boolean,
        result: MethodChannel.Result,
    ) {
        val sec = when (security.uppercase()) {
            "WEP" -> "WEP"
            "NOPASS" -> "nopass"
            else -> "WPA"
        }
        val ssidBytes = ssid.toByteArray(Charsets.UTF_8).size
        if (ssid.isEmpty() || ssidBytes > 32) {
            result.success(status("invalid", "ssid length $ssidBytes"))
            return
        }
        if (sec == "WPA" && !isValidWpaPassphrase(password)) {
            result.success(status("invalid", "wpa passphrase"))
            return
        }
        try {
            when {
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.R -> joinApi30(ssid, password, sec, hidden, result)
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q -> joinApi29(ssid, password, sec, hidden, result)
                else -> joinLegacy(ssid, password, sec, hidden, result)
            }
        } catch (e: IllegalArgumentException) {
            // الـ Builder بيرمي هاد إذا الاسم أو كلمة السر مش مقبولة.
            result.success(status("invalid", e.message))
        } catch (e: Exception) {
            Log.w(TAG, "Wi-Fi join failed", e)
            result.success(status("fallback", e.javaClass.simpleName + ": " + e.message))
        }
    }

    // ---------- أندرويد ١١+ ----------

    @RequiresApi(Build.VERSION_CODES.R)
    private fun joinApi30(
        ssid: String,
        password: String,
        sec: String,
        hidden: Boolean,
        result: MethodChannel.Result,
    ) {
        if (sec == "WEP" || (sec == "WPA" && isHex64(password))) {
            // WEP، أو مفتاح hex خام: WifiNetworkSuggestion ما بيقبلهم.
            result.success(status("fallback", "unsupported key type"))
            return
        }
        val suggestion = buildSuggestion(ssid, password, sec, hidden)
        val intent = Intent(Settings.ACTION_WIFI_ADD_NETWORKS).apply {
            putParcelableArrayListExtra(
                Settings.EXTRA_WIFI_NETWORK_LIST,
                arrayListOf<Parcelable>(suggestion),
            )
        }
        // طلب قديم لسا مستني؟ نسكّره قبل ما نبدأ واحد جديد.
        pending?.success(status("cancelled", "replaced"))
        pending = result
        try {
            addNetworks.launch(intent)
        } catch (e: ActivityNotFoundException) {
            pending = null
            result.success(status("fallback", "no add-networks screen"))
        }
    }

    private fun onAddNetworksResult(r: ActivityResult) {
        val result = pending ?: return
        pending = null
        if (r.resultCode != Activity.RESULT_OK) {
            result.success(status("cancelled", "resultCode ${r.resultCode}"))
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            result.success(status("saved", null))
            return
        }
        val codes = r.data?.getIntegerArrayListExtra(Settings.EXTRA_WIFI_NETWORK_RESULT_LIST)
        val code = codes?.firstOrNull()
        when (code) {
            null,
            Settings.ADD_WIFI_RESULT_SUCCESS,
            Settings.ADD_WIFI_RESULT_ALREADY_EXISTS -> result.success(status("saved", "code $code"))
            else -> result.success(status("fallback", "add failed, code $code"))
        }
    }

    // ---------- أندرويد ١٠ ----------

    @RequiresApi(Build.VERSION_CODES.Q)
    private fun joinApi29(
        ssid: String,
        password: String,
        sec: String,
        hidden: Boolean,
        result: MethodChannel.Result,
    ) {
        if (sec == "WEP" || (sec == "WPA" && isHex64(password))) {
            result.success(status("fallback", "unsupported key type"))
            return
        }
        val wifi = wifiManager() ?: run {
            result.success(status("fallback", "no wifi manager"))
            return
        }
        val suggestion = buildSuggestion(ssid, password, sec, hidden)
        when (val code = wifi.addNetworkSuggestions(listOf(suggestion))) {
            WifiManager.STATUS_NETWORK_SUGGESTIONS_SUCCESS,
            WifiManager.STATUS_NETWORK_SUGGESTIONS_ERROR_ADD_DUPLICATE ->
                result.success(status("saved", "suggestion $code"))
            else -> result.success(status("fallback", "suggestion error $code"))
        }
    }

    @RequiresApi(Build.VERSION_CODES.Q)
    private fun buildSuggestion(
        ssid: String,
        password: String,
        sec: String,
        hidden: Boolean,
    ): WifiNetworkSuggestion {
        val builder = WifiNetworkSuggestion.Builder().setSsid(ssid)
        if (sec == "WPA") builder.setWpa2Passphrase(password)
        if (hidden) builder.setIsHiddenSsid(true)
        return builder.build()
    }

    // ---------- أندرويد ٩ وأقدم ----------

    @Suppress("DEPRECATION")
    private fun joinLegacy(
        ssid: String,
        password: String,
        sec: String,
        hidden: Boolean,
        result: MethodChannel.Result,
    ) {
        val wifi = wifiManager() ?: run {
            result.success(status("fallback", "no wifi manager"))
            return
        }
        if (sec == "WEP") {
            result.success(status("fallback", "wep not handled"))
            return
        }
        val config = WifiConfiguration().apply {
            SSID = quoted(ssid)
            hiddenSSID = hidden
            if (sec == "WPA") {
                preSharedKey = if (isHex64(password)) password else quoted(password)
            } else {
                allowedKeyManagement.set(WifiConfiguration.KeyMgmt.NONE)
            }
        }
        val netId = wifi.addNetwork(config)
        if (netId == -1) {
            // غالبًا الواي فاي مطفي أو الشبكة محفوظة من تطبيق ثاني.
            result.success(status("fallback", "addNetwork failed"))
            return
        }
        val enabled = wifi.enableNetwork(netId, true)
        result.success(status("saved", "netId $netId enabled $enabled"))
    }

    // ---------- أدوات ----------

    private fun wifiManager(): WifiManager? =
        activity.applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager

    private fun status(status: String, detail: String?): Map<String, Any?> =
        mapOf("status" to status, "detail" to detail)

    private fun quoted(s: String) = "\"" + s + "\""

    private fun isHex64(s: String) = s.length == 64 && s.all { it.isDigit() || it.lowercaseChar() in 'a'..'f' }

    /** WPA2: من ٨ لـ ٦٣ حرف ASCII مطبوع، أو ٦٤ رقم hex. */
    private fun isValidWpaPassphrase(p: String): Boolean {
        if (isHex64(p)) return true
        return p.length in 8..63 && p.all { it.code in 0x20..0x7E }
    }

    companion object {
        private const val TAG = "RamzWifi"
    }
}
