package org.playmaker

import android.annotation.SuppressLint
import android.app.Activity
import android.graphics.ImageFormat
import android.graphics.Rect
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraDevice
import android.hardware.camera2.CameraManager
import android.hardware.camera2.CaptureRequest
import android.hardware.camera2.params.MeteringRectangle
import android.media.Image
import android.media.ImageReader
import android.os.Handler
import android.os.HandlerThread
import android.os.Looper
import android.util.Size
import android.view.Surface
import java.nio.ByteBuffer
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger

/**
 * Looks for QR codes through the camera. Its pictures never leave the memory of
 * the app: only what a code said and a small view for the screen are passed on.
 */
@Suppress("DEPRECATION")
class Scanner(private val activity: Activity, private val tell: (String, Any?) -> Unit) {
    companion object {
        init { System.loadLibrary("playmaker_scan") }
    }

    private external fun read(grey: ByteBuffer, width: Int, height: Int, stride: Int): ByteArray?
    private external fun view(
        y: ByteBuffer, u: ByteBuffer, v: ByteBuffer, width: Int, height: Int, stride: Int,
        step: Int, pixel: Int, turn: Int, mirror: Boolean,
    ): ByteArray?

    private val main = Handler(Looper.getMainLooper())
    private val thread = HandlerThread("camera").apply { start() }
    private val hands = Handler(thread.looper)
    private val readers = Executors.newFixedThreadPool(2)
    private val busy = AtomicInteger()
    private var device: CameraDevice? = null
    private var pictures: ImageReader? = null
    private var turn = 0
    private var mirror = false
    private var viewed = 0L
    @Volatile private var open = true

    @SuppressLint("MissingPermission")
    fun start() {
        val manager = activity.getSystemService(CameraManager::class.java)
        val all = manager.cameraIdList.map { it to manager.getCameraCharacteristics(it) }
            // Some only measure depth or heat.
            .filter { it.second[CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP]?.isOutputSupportedFor(ImageFormat.YUV_420_888) == true }
        val (id, traits) = all.firstOrNull { it.second[CameraCharacteristics.LENS_FACING] == CameraCharacteristics.LENS_FACING_BACK }
            ?: all.firstOrNull() ?: return tell("failed", "missing")
        mirror = traits[CameraCharacteristics.LENS_FACING] == CameraCharacteristics.LENS_FACING_FRONT
        val sensor = traits[CameraCharacteristics.SENSOR_ORIENTATION] ?: 0
        val screen = when (activity.windowManager.defaultDisplay.rotation) {
            Surface.ROTATION_90 -> 90
            Surface.ROTATION_180 -> 180
            Surface.ROTATION_270 -> 270
            else -> 0
        }
        turn = if (mirror) (sensor + screen) % 360 else (sensor - screen + 360) % 360
        val size = pick(traits)
        val reader = ImageReader.newInstance(size.width, size.height, ImageFormat.YUV_420_888, 4)
        reader.setOnImageAvailableListener({ take(it) }, hands)
        pictures = reader
        manager.openCamera(id, object : CameraDevice.StateCallback() {
            override fun onOpened(camera: CameraDevice) {
                device = camera
                if (open) begin(camera, traits, reader) else close()
            }

            override fun onDisconnected(camera: CameraDevice) = lost(camera, "busy")
            override fun onError(camera: CameraDevice, error: Int) = lost(camera, "busy")
        }, hands)
    }

    /** Full HD if it is quick enough, as sharp as needed and no larger. */
    private fun pick(traits: CameraCharacteristics): Size {
        val map = traits[CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP]!!
        val sizes = map.getOutputSizes(ImageFormat.YUV_420_888)
        val quick = sizes.filter { map.getOutputMinFrameDuration(ImageFormat.YUV_420_888, it) <= 42_000_000 }
        return quick.ifEmpty { sizes.toList() }.filter { it.height <= 1088 && it.width <= 1920 }
            .maxByOrNull { it.width.toLong() * it.height }
            ?: sizes.minByOrNull { it.width.toLong() * it.height }!!
    }

    private fun lost(camera: CameraDevice, why: String) {
        camera.close()
        device = null
        if (open) tell("failed", why)
    }

    private fun begin(camera: CameraDevice, traits: CameraCharacteristics, reader: ImageReader) {
        try {
            val request = camera.createCaptureRequest(CameraDevice.TEMPLATE_PREVIEW).apply {
                addTarget(reader.surface)
                val focus = traits[CameraCharacteristics.CONTROL_AF_AVAILABLE_MODES] ?: intArrayOf()
                if (CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_PICTURE in focus)
                    set(CaptureRequest.CONTROL_AF_MODE, CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_PICTURE)
                // Without this a dark room makes each picture so long that it shows two codes.
                traits[CameraCharacteristics.CONTROL_AE_AVAILABLE_TARGET_FPS_RANGES]
                    ?.filter { it.upper in 24..30 }?.maxByOrNull { it.lower * 100 + it.upper }
                    ?.let { set(CaptureRequest.CONTROL_AE_TARGET_FPS_RANGE, it) }
                // Light and focus follow the middle, where the other screen is.
                traits[CameraCharacteristics.SENSOR_INFO_ACTIVE_ARRAY_SIZE]?.let { all: Rect ->
                    val spot = arrayOf(MeteringRectangle(
                        all.width() / 3, all.height() / 3, all.width() / 3, all.height() / 3,
                        MeteringRectangle.METERING_WEIGHT_MAX,
                    ))
                    if ((traits[CameraCharacteristics.CONTROL_MAX_REGIONS_AE] ?: 0) > 0)
                        set(CaptureRequest.CONTROL_AE_REGIONS, spot)
                    if ((traits[CameraCharacteristics.CONTROL_MAX_REGIONS_AF] ?: 0) > 0)
                        set(CaptureRequest.CONTROL_AF_REGIONS, spot)
                }
            }.build()
            camera.createCaptureSession(listOf(reader.surface), object : CameraCaptureSession.StateCallback() {
                override fun onConfigured(session: CameraCaptureSession) {
                    try {
                        if (open) session.setRepeatingRequest(request, null, hands)
                    } catch (_: Exception) {
                        lost(camera, "busy")
                    }
                }

                override fun onConfigureFailed(session: CameraCaptureSession) = lost(camera, "busy")
            }, hands)
        } catch (_: Exception) {
            lost(camera, "busy")
        }
    }

    private fun take(reader: ImageReader) {
        val picture = try { reader.acquireLatestImage() } catch (_: Exception) { null } ?: return
        // The newest one matters, so what nobody has time for is let go.
        if (!open || busy.get() >= 2) return picture.close()
        busy.incrementAndGet()
        try {
            readers.execute {
                try { look(picture) } finally { picture.close(); busy.decrementAndGet() }
            }
        } catch (_: Exception) {
            picture.close()
        }
    }

    private fun look(picture: Image) {
        val (y, u, v) = picture.planes
        val (w, h) = picture.width to picture.height
        val now = System.nanoTime()
        if (now - viewed > 40_000_000) {
            viewed = now
            view(y.buffer, u.buffer, v.buffer, w, h, y.rowStride, u.rowStride, u.pixelStride, turn, mirror)?.let {
                val by = maxOf(1, (maxOf(w, h) + 639) / 640)
                val across = turn == 90 || turn == 270
                tell("view", listOf(if (across) h / by else w / by, if (across) w / by else h / by, it))
            }
        }
        read(y.buffer, w, h, y.rowStride)?.let { tell("code", it) }
    }

    fun close() {
        open = false
        hands.post {
            runCatching { device?.close() }
            device = null
            readers.shutdown()
            // A picture may still be read, and it must not lose its memory.
            runCatching { readers.awaitTermination(1, java.util.concurrent.TimeUnit.SECONDS) }
            runCatching { pictures?.close() }
            pictures = null
            thread.quitSafely()
        }
    }
}
