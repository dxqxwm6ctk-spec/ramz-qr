package com.ramz.ramz_qr

import android.media.Image
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * فيديو MP4 (H.264) من إطارات RGBA على القناة "ramz/video"
 * (الجانب الثاني في lib/data/animated_export.dart).
 *
 * start {path, width, height, fps} ← frame (بايتات RGBA) × عدد الإطارات ← finish.
 * MediaCodec بإدخال YUV420 (getInputImage) ووقت كل إطار محسوب، و MediaMuxer للملف.
 * كله على الجهاز، بدون إنترنت. الشغل على خيط لحاله عشان الواجهة ما تعلق.
 */
class StoryVideoEncoder {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    private var codec: MediaCodec? = null
    private var muxer: MediaMuxer? = null
    private var track = -1
    private var muxerStarted = false
    private var width = 0
    private var height = 0
    private var fps = 24
    private var frameIndex = 0L
    private var path: String? = null
    private val info = MediaCodec.BufferInfo()

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "start" -> {
                val p = call.argument<String>("path")
                val w = call.argument<Int>("width") ?: 0
                val h = call.argument<Int>("height") ?: 0
                val f = call.argument<Int>("fps") ?: 24
                if (p == null || w <= 0 || h <= 0) {
                    result.error("args", "path/width/height", null)
                    return
                }
                runOnWorker(result) { start(p, w, h, f) }
            }
            "frame" -> {
                val bytes = call.arguments as? ByteArray
                if (bytes == null) {
                    result.error("args", "frame bytes", null)
                    return
                }
                runOnWorker(result) { frame(bytes) }
            }
            "finish" -> runOnWorker(result) { finish() }
            "cancel" -> runOnWorker(result) { release(deleteFile = true) }
            else -> result.notImplemented()
        }
    }

    private fun runOnWorker(result: MethodChannel.Result, block: () -> Unit) {
        worker.execute {
            try {
                block()
                main.post { result.success(null) }
            } catch (e: Throwable) {
                release(deleteFile = true)
                main.post { result.error("video", e.message ?: e.javaClass.simpleName, null) }
            }
        }
    }

    private fun start(p: String, w: Int, h: Int, f: Int) {
        release(deleteFile = false)
        val format = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, w, h).apply {
            setInteger(
                MediaFormat.KEY_COLOR_FORMAT,
                MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible
            )
            setInteger(MediaFormat.KEY_BIT_RATE, 4_000_000)
            setInteger(MediaFormat.KEY_FRAME_RATE, f)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
        }
        val c = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        try {
            c.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            c.start()
        } catch (e: Throwable) {
            runCatching { c.release() }
            throw e
        }
        codec = c
        File(p).delete()
        muxer = MediaMuxer(p, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        path = p
        width = w
        height = h
        fps = f
        frameIndex = 0
        track = -1
        muxerStarted = false
    }

    private fun dequeueInput(c: MediaCodec): Int {
        var tries = 0
        while (true) {
            val index = c.dequeueInputBuffer(10_000)
            if (index >= 0) return index
            drain(end = false)
            if (++tries > 500) error("encoder input timeout")
        }
    }

    private fun frame(rgba: ByteArray) {
        val c = codec ?: error("not started")
        require(rgba.size >= width * height * 4) { "short frame" }
        val index = dequeueInput(c)
        val capacity = c.getInputBuffer(index)?.capacity() ?: (width * height * 3 / 2)
        val image = c.getInputImage(index) ?: error("no input image")
        writeYuv(image, rgba)
        c.queueInputBuffer(index, 0, capacity, ptsUs(frameIndex), 0)
        frameIndex++
        drain(end = false)
    }

    private fun ptsUs(i: Long) = i * 1_000_000L / fps

    /** RGBA → YUV420 (BT.601، نطاق محدود) حسب ترتيب الـ planes اللي بيعطيها المشفّر. */
    private fun writeYuv(image: Image, rgba: ByteArray) {
        val planes = image.planes
        val yPlane = planes[0]
        val uPlane = planes[1]
        val vPlane = planes[2]
        val yBuf = yPlane.buffer
        val uBuf = uPlane.buffer
        val vBuf = vPlane.buffer
        val yRow = yPlane.rowStride
        val yPix = yPlane.pixelStride
        val uRow = uPlane.rowStride
        val uPix = uPlane.pixelStride
        val vRow = vPlane.rowStride
        val vPix = vPlane.pixelStride
        val w = width
        val h = height

        for (y in 0 until h) {
            var o = y * w * 4
            val rowBase = y * yRow
            for (x in 0 until w) {
                val r = rgba[o].toInt() and 0xff
                val g = rgba[o + 1].toInt() and 0xff
                val b = rgba[o + 2].toInt() and 0xff
                val luma = ((66 * r + 129 * g + 25 * b + 128) shr 8) + 16
                yBuf.put(rowBase + x * yPix, luma.toByte())
                o += 4
            }
        }
        for (y in 0 until h / 2) {
            for (x in 0 until w / 2) {
                // متوسط ٢×٢ بكسل.
                var r = 0
                var g = 0
                var b = 0
                for (dy in 0..1) {
                    for (dx in 0..1) {
                        val o = ((y * 2 + dy) * w + (x * 2 + dx)) * 4
                        r += rgba[o].toInt() and 0xff
                        g += rgba[o + 1].toInt() and 0xff
                        b += rgba[o + 2].toInt() and 0xff
                    }
                }
                r = r shr 2
                g = g shr 2
                b = b shr 2
                val u = ((-38 * r - 74 * g + 112 * b + 128) shr 8) + 128
                val v = ((112 * r - 94 * g - 18 * b + 128) shr 8) + 128
                uBuf.put(y * uRow + x * uPix, u.coerceIn(0, 255).toByte())
                vBuf.put(y * vRow + x * vPix, v.coerceIn(0, 255).toByte())
            }
        }
    }

    private fun drain(end: Boolean) {
        val c = codec ?: return
        val m = muxer ?: return
        var idle = 0
        while (true) {
            val index = c.dequeueOutputBuffer(info, if (end) 10_000 else 0)
            when {
                index == MediaCodec.INFO_TRY_AGAIN_LATER -> {
                    if (!end) return
                    if (++idle > 300) error("encoder output timeout")
                }
                index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                    check(!muxerStarted) { "format changed twice" }
                    track = m.addTrack(c.outputFormat)
                    m.start()
                    muxerStarted = true
                }
                index >= 0 -> {
                    val buf = c.getOutputBuffer(index)
                    if (info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0) info.size = 0
                    if (buf != null && info.size > 0 && muxerStarted) {
                        buf.position(info.offset)
                        buf.limit(info.offset + info.size)
                        m.writeSampleData(track, buf, info)
                    }
                    c.releaseOutputBuffer(index, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return
                }
                else -> Unit
            }
        }
    }

    private fun finish() {
        val c = codec ?: error("not started")
        val index = dequeueInput(c)
        c.queueInputBuffer(index, 0, 0, ptsUs(frameIndex), MediaCodec.BUFFER_FLAG_END_OF_STREAM)
        drain(end = true)
        check(muxerStarted) { "no video data" }
        release(deleteFile = false)
    }

    private fun release(deleteFile: Boolean) {
        codec?.let {
            runCatching { it.stop() }
            runCatching { it.release() }
        }
        codec = null
        muxer?.let {
            if (muxerStarted) runCatching { it.stop() }
            runCatching { it.release() }
        }
        muxer = null
        muxerStarted = false
        track = -1
        if (deleteFile) path?.let { runCatching { File(it).delete() } }
        path = null
    }
}
