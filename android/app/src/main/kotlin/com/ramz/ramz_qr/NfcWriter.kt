package com.ramz.ramz_qr

import android.app.Activity
import android.nfc.FormatException
import android.nfc.NdefMessage
import android.nfc.NdefRecord
import android.nfc.NfcAdapter
import android.nfc.Tag
import android.nfc.tech.Ndef
import android.nfc.tech.NdefFormatable
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.nio.charset.Charset

/**
 * قناة "ramz/nfc": كتابة رابط أو نص على ستيكر NFC.
 *
 * أندرويد ما عنده شاشة نظام للكتابة، فالتطبيق بيعرض شيت "قرّب الستيكر" وإحنا
 * بنشغّل reader mode لحد ما يقرب ستيكر أو ينلغى.
 *
 * النتائج: ok, cancelled, unavailable, off, readonly, too_small, unsupported, error.
 */
class NfcWriter(private val activity: Activity) {

    private val main = Handler(Looper.getMainLooper())
    private var pending: MethodChannel.Result? = null
    private var message: NdefMessage? = null

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> {
                val a = NfcAdapter.getDefaultAdapter(activity)
                result.success(
                    when {
                        a == null -> "unavailable"
                        !a.isEnabled -> "off"
                        else -> "ready"
                    },
                )
            }
            "write" -> {
                val args = call.arguments as? Map<*, *>
                val uri = args?.get("uri") as? String
                val text = args?.get("text") as? String
                val lang = (args?.get("lang") as? String) ?: "en"
                val record = when {
                    uri != null -> NdefRecord.createUri(uri)
                    text != null -> textRecord(text, lang)
                    else -> null
                }
                if (record == null) {
                    result.error("bad_args", "uri or text needed", null)
                    return
                }
                start(NdefMessage(arrayOf(record)), result)
            }
            "cancel" -> {
                finish("cancelled")
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /** سجل نص NDEF (RTD_TEXT) بلغة [lang]. */
    private fun textRecord(text: String, lang: String): NdefRecord {
        val langBytes = lang.toByteArray(Charset.forName("US-ASCII"))
        val textBytes = text.toByteArray(Charsets.UTF_8)
        val payload = ByteArray(1 + langBytes.size + textBytes.size)
        payload[0] = langBytes.size.toByte() // UTF-8، طول رمز اللغة
        System.arraycopy(langBytes, 0, payload, 1, langBytes.size)
        System.arraycopy(textBytes, 0, payload, 1 + langBytes.size, textBytes.size)
        return NdefRecord(NdefRecord.TNF_WELL_KNOWN, NdefRecord.RTD_TEXT, ByteArray(0), payload)
    }

    private fun start(msg: NdefMessage, result: MethodChannel.Result) {
        val adapter = NfcAdapter.getDefaultAdapter(activity)
        if (adapter == null) {
            result.success("unavailable")
            return
        }
        if (!adapter.isEnabled) {
            result.success("off")
            return
        }
        finish("cancelled") // أي كتابة قديمة لسا مستنية.
        pending = result
        message = msg
        val flags = NfcAdapter.FLAG_READER_NFC_A or NfcAdapter.FLAG_READER_NFC_B or
            NfcAdapter.FLAG_READER_NFC_F or NfcAdapter.FLAG_READER_NFC_V or
            NfcAdapter.FLAG_READER_NO_PLATFORM_SOUNDS
        activity.runOnUiThread {
            adapter.enableReaderMode(activity, { tag -> onTag(tag) }, flags, null)
        }
    }

    /** بيشتغل على خيط النظام (مش الرئيسي)، فالكتابة هون آمنة. */
    private fun onTag(tag: Tag) {
        val msg = message ?: return
        val outcome = try {
            write(tag, msg)
        } catch (e: IOException) {
            "error"
        } catch (e: FormatException) {
            "error"
        } catch (e: Exception) {
            "error"
        }
        // الستيكر انبعد بنص الكتابة: بنضل مستنيين المحاولة الجاية.
        if (outcome == "error") return
        finish(outcome)
    }

    private fun write(tag: Tag, msg: NdefMessage): String {
        val size = msg.toByteArray().size
        Ndef.get(tag)?.let { ndef ->
            ndef.connect()
            try {
                if (!ndef.isWritable) return "readonly"
                if (ndef.maxSize < size) return "too_small"
                ndef.writeNdefMessage(msg)
                return "ok"
            } finally {
                try { ndef.close() } catch (_: Exception) {}
            }
        }
        NdefFormatable.get(tag)?.let { f ->
            f.connect()
            try {
                f.format(msg)
                return "ok"
            } finally {
                try { f.close() } catch (_: Exception) {}
            }
        }
        return "unsupported"
    }

    private fun finish(outcome: String) {
        val r = pending ?: return
        pending = null
        message = null
        main.post {
            try {
                NfcAdapter.getDefaultAdapter(activity)?.disableReaderMode(activity)
            } catch (_: Exception) {}
            r.success(outcome)
        }
    }

    fun dispose() = finish("cancelled")
}
