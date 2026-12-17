package com.ramz.ramz_qr

import android.content.Context
import android.net.Uri
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * قناة "ramz/ocr": قراءة النص من صورة بـ ML Kit، على الجهاز.
 * الحروف اللاتينية والأرقام بس (ML Kit ما عنده عربي)، فبنرجّع arabic=false.
 */
class TextReader(private val context: Context) {

    private val recognizer by lazy { TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS) }

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "languages" -> result.success(listOf("en", "fr", "de", "es", "it", "pt"))
            "recognize" -> {
                val path = (call.arguments as? Map<*, *>)?.get("path") as? String
                if (path == null) {
                    result.error("args", "path needed", null)
                    return
                }
                val image = try {
                    InputImage.fromFilePath(context, Uri.fromFile(File(path)))
                } catch (e: Exception) {
                    result.error("image", e.message, null)
                    return
                }
                recognizer.process(image)
                    .addOnSuccessListener { text ->
                        result.success(mapOf("text" to text.text, "arabic" to false))
                    }
                    .addOnFailureListener { e -> result.error("ocr", e.message, null) }
            }
            else -> result.notImplemented()
        }
    }
}
