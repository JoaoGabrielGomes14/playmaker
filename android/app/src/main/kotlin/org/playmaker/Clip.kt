package org.playmaker

import android.graphics.ImageFormat
import android.graphics.Rect
import android.graphics.YuvImage
import android.media.Image
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import java.io.ByteArrayOutputStream

/** Reads a video as small upright JPEG pictures with the phone's own decoder. Used from one thread. */
class Clip(path: String, private val side: Int, private val from: Double, private val seconds: Double) {
    private val source = MediaExtractor()
    private val codec: MediaCodec
    private val info = MediaCodec.BufferInfo()
    private val turn: Int
    private var fed = false
    private var last = -1.0
    private var wide = true
    private var full = false
    val length: Double

    init {
        try {
            source.setDataSource(path)
            val track = (0 until source.trackCount).firstOrNull {
                source.getTrackFormat(it).getString(MediaFormat.KEY_MIME)!!.startsWith("video/")
            } ?: throw IllegalStateException("There is no picture in this file.")
            source.selectTrack(track)
            val format = source.getTrackFormat(track)
            length = if (format.containsKey(MediaFormat.KEY_DURATION)) format.getLong(MediaFormat.KEY_DURATION) / 1e6 else 0.0
            turn = if (format.containsKey(MediaFormat.KEY_ROTATION)) (format.getInteger(MediaFormat.KEY_ROTATION) + 360) % 360 else 0
            colours(format)
            format.setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible)
            if (from > 0) source.seekTo((from * 1e6).toLong(), MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
            codec = MediaCodec.createDecoderByType(format.getString(MediaFormat.KEY_MIME)!!)
            try {
                codec.configure(format, null, null, 0)
                codec.start()
            } catch (e: Exception) {
                codec.release()
                throw e
            }
        } catch (e: Exception) {
            source.release()
            throw e
        }
    }

    private fun colours(f: MediaFormat) {
        if (f.containsKey(MediaFormat.KEY_COLOR_STANDARD))
            wide = f.getInteger(MediaFormat.KEY_COLOR_STANDARD) == MediaFormat.COLOR_STANDARD_BT709
        if (f.containsKey(MediaFormat.KEY_COLOR_RANGE))
            full = f.getInteger(MediaFormat.KEY_COLOR_RANGE) == MediaFormat.COLOR_RANGE_FULL
    }

    /** The next picture and its time in seconds, or null at the end. */
    fun next(): Pair<ByteArray, Double>? {
        var idle = 0
        while (true) {
            if (!fed) {
                val i = codec.dequeueInputBuffer(0)
                if (i >= 0) {
                    val n = source.readSampleData(codec.getInputBuffer(i)!!, 0)
                    if (n < 0) {
                        codec.queueInputBuffer(i, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                        fed = true
                    } else {
                        codec.queueInputBuffer(i, 0, n, source.sampleTime, 0)
                        source.advance()
                    }
                }
            }
            val i = codec.dequeueOutputBuffer(info, 10_000)
            if (i == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                colours(codec.outputFormat)
            } else if (i >= 0) {
                idle = 0
                val t = info.presentationTimeUs / 1e6 - from
                val end = info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0
                // Seeking lands on the key picture before. More than 60 a second are not needed.
                val wanted = info.size > 0 && t > -.001 && t <= seconds && (last < 0 || t - last >= 1 / 61.0)
                val picture = try {
                    if (wanted) codec.getOutputImage(i)!!.use { jpeg(it) } else null
                } finally {
                    codec.releaseOutputBuffer(i, false)
                }
                if (picture != null) {
                    last = t
                    return picture to t
                }
                if (end || t > seconds) return null
            } else if (++idle > 1000) {
                throw IllegalStateException("The video stopped.")
            }
        }
    }

    /** Smaller, turned upright and in the colours of JPEG, whatever the phone's layout of the planes. */
    private fun jpeg(image: Image): ByteArray {
        if (image.format != ImageFormat.YUV_420_888)
            throw IllegalStateException("This kind of video cannot be read here.")
        val crop = image.cropRect
        val step = maxOf(1, (maxOf(crop.width(), crop.height()) + side - 1) / side)
        val a = crop.width() / step / 2 * 2
        val b = crop.height() / step / 2 * 2
        val across = turn == 90 || turn == 270
        val w = if (across) b else a
        val h = if (across) a else b
        val out = ByteArray(w * h * 3 / 2)
        val (luma, blue, red) = image.planes
        val y = luma.buffer
        val u = blue.buffer
        val v = red.buffer
        val row = if (full) 1f else 255f / 219
        val tint = if (full) 1f else 255f / 224
        val base = if (full) 0 else 16
        // JPEG uses the colours of old television. Newer videos are turned into them.
        val yb = if (wide) .101579f else 0f
        val yr = if (wide) .196076f else 0f
        val bb = if (wide) .989854f else 1f
        val br = if (wide) -.110653f else 0f
        val rb = if (wide) -.072453f else 0f
        val rr = if (wide) .983398f else 1f
        val half = step / 2
        for (j in 0 until b / 2) for (i in 0 until a / 2) {
            val cx = (crop.left + (2 * i + 1) * step) / 2
            val cy = (crop.top + (2 * j + 1) * step) / 2
            val at = cy * blue.rowStride + cx * blue.pixelStride
            val cb = ((u.get(at).toInt() and 255) - 128) * tint
            val cr = ((v.get(cy * red.rowStride + cx * red.pixelStride).toInt() and 255) - 128) * tint
            val more = cb * yb + cr * yr
            for (k in 0..3) {
                val x = 2 * i + (k and 1)
                val z = 2 * j + (k shr 1)
                val px = crop.left + x * step
                val py = crop.top + z * step
                // Two samples against flicker when lines are left out.
                val p = y.get(py * luma.rowStride + px * luma.pixelStride).toInt() and 255
                val q = y.get((py + half) * luma.rowStride + (px + half) * luma.pixelStride).toInt() and 255
                val value = ((p + q) * .5f - base) * row + more
                out[spot(x, z, a, b, w)] = value.coerceIn(0f, 255f).toInt().toByte()
            }
            val place = w * h + spot(i, j, a / 2, b / 2, w / 2) * 2
            out[place] = (cb * rb + cr * rr + 128).coerceIn(0f, 255f).toInt().toByte()
            out[place + 1] = (cb * bb + cr * br + 128).coerceIn(0f, 255f).toInt().toByte()
        }
        val stream = ByteArrayOutputStream(w * h / 6)
        YuvImage(out, ImageFormat.NV21, w, h, null).compressToJpeg(Rect(0, 0, w, h), 82, stream)
        return stream.toByteArray()
    }

    /** Where a point of a picture of [a] by [b] goes when it is turned clockwise into rows of [w]. */
    private fun spot(x: Int, z: Int, a: Int, b: Int, w: Int) = when (turn) {
        90 -> x * w + (b - 1 - z)
        180 -> (b - 1 - z) * w + (a - 1 - x)
        270 -> (a - 1 - x) * w + z
        else -> z * w + x
    }

    fun close() {
        codec.release()
        source.release()
    }
}
