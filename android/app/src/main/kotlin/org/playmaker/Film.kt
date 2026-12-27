package org.playmaker

import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaCodecList
import android.media.MediaFormat
import android.media.MediaMuxer
import java.io.File
import java.nio.ByteBuffer

/** Writes RGBA frames to an H.264 MP4 with the phone's own encoder. Used from one thread. */
class Film(private val path: String, private val width: Int, private val height: Int, private val fps: Int) {
    private val codec: MediaCodec
    private val muxer: MediaMuxer
    private val info = MediaCodec.BufferInfo()
    private var track = -1
    private var frames = 0L

    init {
        val format = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, width, height).apply {
            setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible)
            setInteger(MediaFormat.KEY_BIT_RATE, 10_000_000)
            setInteger(MediaFormat.KEY_FRAME_RATE, fps)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 2)
            setInteger(MediaFormat.KEY_COLOR_STANDARD, MediaFormat.COLOR_STANDARD_BT709)
            setInteger(MediaFormat.KEY_COLOR_RANGE, MediaFormat.COLOR_RANGE_LIMITED)
            setInteger(MediaFormat.KEY_COLOR_TRANSFER, MediaFormat.COLOR_TRANSFER_SDR_VIDEO)
        }
        val name = MediaCodecList(MediaCodecList.REGULAR_CODECS).codecInfos.firstOrNull { c ->
            c.isEncoder && c.supportedTypes.any { it.equals(MediaFormat.MIMETYPE_VIDEO_AVC, true) } &&
                c.getCapabilitiesForType(MediaFormat.MIMETYPE_VIDEO_AVC).let {
                    it.videoCapabilities.isSizeSupported(width, height) &&
                        MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible in it.colorFormats
                }
        }?.name ?: throw IllegalStateException("No encoder for $width x $height")
        codec = MediaCodec.createByCodecName(name)
        try {
            codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            codec.start()
        } catch (e: Exception) {
            codec.release()
            throw e
        }
        muxer = MediaMuxer(path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
    }

    private fun time() = frames * 1_000_000 / fps

    private fun input(): Int {
        while (true) {
            val i = codec.dequeueInputBuffer(10_000)
            if (i >= 0) return i
            drain(false)
        }
    }

    fun add(rgba: ByteArray) {
        val i = input()
        fill(rgba, codec.getInputImage(i)!!)
        codec.queueInputBuffer(i, 0, width * height * 3 / 2, time(), 0)
        frames++
        drain(false)
    }

    // BT.709, limited range. Row by row, since every phone lays its planes out differently.
    private fun fill(p: ByteArray, image: android.media.Image) {
        val (luma, blue, red) = image.planes
        val row = ByteArray(width)
        for (y in 0 until height) {
            var k = y * width * 4
            for (x in 0 until width) {
                val r = p[k].toInt() and 255
                val g = p[k + 1].toInt() and 255
                val b = p[k + 2].toInt() and 255
                row[x] = ((47 * r + 157 * g + 16 * b + 4224) shr 8).toByte()
                k += 4
            }
            put(luma.buffer, y * luma.rowStride, luma.pixelStride, row, width)
        }
        val u = ByteArray(width / 2)
        val v = ByteArray(width / 2)
        val line = width * 4
        for (y in 0 until height / 2) {
            var k = y * 2 * line
            for (x in 0 until width / 2) {
                val r = (p[k].toInt() and 255) + (p[k + 4].toInt() and 255) +
                    (p[k + line].toInt() and 255) + (p[k + line + 4].toInt() and 255)
                val g = (p[k + 1].toInt() and 255) + (p[k + 5].toInt() and 255) +
                    (p[k + line + 1].toInt() and 255) + (p[k + line + 5].toInt() and 255)
                val b = (p[k + 2].toInt() and 255) + (p[k + 6].toInt() and 255) +
                    (p[k + line + 2].toInt() and 255) + (p[k + line + 6].toInt() and 255)
                u[x] = ((-26 * r - 86 * g + 112 * b + 131584) shr 10).toByte()
                v[x] = ((112 * r - 102 * g - 10 * b + 131584) shr 10).toByte()
                k += 8
            }
            put(blue.buffer, y * blue.rowStride, blue.pixelStride, u, width / 2)
            put(red.buffer, y * red.rowStride, red.pixelStride, v, width / 2)
        }
    }

    private fun put(to: ByteBuffer, at: Int, step: Int, row: ByteArray, count: Int) {
        if (step == 1) {
            to.position(at)
            to.put(row, 0, count)
        } else {
            for (x in 0 until count) to.put(at + x * step, row[x])
        }
    }

    private fun drain(end: Boolean) {
        while (true) {
            val i = codec.dequeueOutputBuffer(info, if (end) 100_000 else 0)
            if (i == MediaCodec.INFO_TRY_AGAIN_LATER) {
                if (!end) return
            } else if (i == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                track = muxer.addTrack(codec.outputFormat)
                muxer.start()
            } else if (i >= 0) {
                if (info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG == 0 && info.size > 0)
                    muxer.writeSampleData(track, codec.getOutputBuffer(i)!!, info)
                codec.releaseOutputBuffer(i, false)
                if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return
            }
        }
    }

    fun close(keep: Boolean) {
        try {
            if (keep) {
                codec.queueInputBuffer(input(), 0, 0, time(), MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                drain(true)
                muxer.stop()
            }
        } finally {
            codec.release()
            try {
                muxer.release()
            } catch (_: Exception) {
                // An unfinished file cannot be closed cleanly, and is removed anyway.
            }
            if (!keep) File(path).delete()
        }
    }
}
