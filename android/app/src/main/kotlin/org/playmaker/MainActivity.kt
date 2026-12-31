package org.playmaker

import android.content.ClipData
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document
import android.provider.OpenableColumns
import android.os.Bundle
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.print.PageRange
import android.print.PrintAttributes
import android.print.PrintDocumentAdapter
import android.print.PrintDocumentInfo
import android.print.PrintManager
import android.view.WindowManager
import androidx.core.content.FileProvider
import androidx.core.content.IntentCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/** Shares plays through Android and accepts the ones opened from chat, mail or files. */
class MainActivity : FlutterActivity() {
    private companion object { const val FOLDER = 41 }
    private var channel: MethodChannel? = null
    private var pending: Map<String, String>? = null
    private val studio = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var film: Film? = null
    private var clip: Clip? = null
    private val shelf = Executors.newSingleThreadExecutor()
    private var choosing: MethodChannel.Result? = null

    /** Plays 16 bit mono sound at 44.1 kHz through the media volume. */
    private fun sound(data: ByteArray) {
        try {
            val track = android.media.AudioTrack.Builder()
                .setAudioAttributes(
                    android.media.AudioAttributes.Builder()
                        .setUsage(android.media.AudioAttributes.USAGE_MEDIA)
                        .setContentType(android.media.AudioAttributes.CONTENT_TYPE_SONIFICATION).build()
                )
                .setAudioFormat(
                    android.media.AudioFormat.Builder()
                        .setEncoding(android.media.AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(44100)
                        .setChannelMask(android.media.AudioFormat.CHANNEL_OUT_MONO).build()
                )
                .setTransferMode(android.media.AudioTrack.MODE_STATIC)
                .setBufferSizeInBytes(data.size).build()
            track.write(data, 0, data.size)
            track.play()
            Thread.sleep(data.size / 2 * 1000L / 44100 + 150)
            track.release()
        } catch (_: Exception) {
            // The timer still shows it.
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "playmaker/files").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "take" -> { result.success(pending); pending = null }
                    "share" -> try {
                        share(call.argument("name")!!, call.argument("text"), call.argument("path"))
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("share", e.message, null)
                    }
                    "print" -> try {
                        print(call.argument("path")!!, call.argument("name")!!, call.argument<Boolean>("letter") == true)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("print", e.message, null)
                    }
                    "sound" -> {
                        val data = call.arguments as ByteArray
                        studio.execute { sound(data) }
                        result.success(null)
                    }
                    "awake" -> {
                        val flag = android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                        if (call.arguments == true) window.addFlags(flag) else window.clearFlags(flag)
                        result.success(null)
                    }
                    "browse" -> try {
                        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(call.arguments as String)))
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("browse", e.message, null)
                    }
                    "folder" -> choose(result)
                    "list", "get", "put", "drop" -> shelf.execute {
                        try {
                            val answer = folder(call.method, Uri.parse(call.argument("tree")!!), call.argument("name"), call)
                            main.post { result.success(answer) }
                        } catch (e: Exception) {
                            main.post { result.error(call.method, e.message, null) }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "playmaker/video").setMethodCallHandler { call, result ->
            // The screen stays on while a video is made.
            if (call.method == "open") window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            if (call.method == "close") window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            studio.execute {
                try {
                    var answer: Any? = null
                    when (call.method) {
                        "read" -> {
                            clip?.close()
                            clip = null
                            clip = Clip(
                                call.argument("path")!!, call.argument("side")!!,
                                call.argument("from")!!, call.argument("seconds")!!,
                            )
                            answer = clip!!.length
                        }
                        "next" -> answer = clip!!.next()?.let { (picture, time) -> listOf(picture, time) }
                        "done" -> {
                            clip?.close()
                            clip = null
                        }
                        "open" -> film = Film(
                            call.argument("path")!!, call.argument("width")!!,
                            call.argument("height")!!, call.argument("fps")!!,
                        )
                        "add" -> film!!.add(call.arguments as ByteArray)
                        "close" -> {
                            val done = film
                            film = null
                            done?.close(call.arguments as Boolean)
                        }
                    }
                    main.post { result.success(answer) }
                } catch (e: Exception) {
                    main.post { result.error("video", e.message, null) }
                }
            }
        }
    }

    /** Asks for a folder and keeps the right to it, also after a restart. */
    private fun choose(result: MethodChannel.Result) {
        choosing?.success(null)
        choosing = result
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(
                Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).addFlags(
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                        Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
                ),
                FOLDER,
            )
        } catch (e: Exception) {
            choosing = null
            result.error("folder", e.message, null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(request: Int, code: Int, data: Intent?) {
        if (request != FOLDER) {
            @Suppress("DEPRECATION")
            return super.onActivityResult(request, code, data)
        }
        val result = choosing ?: return
        choosing = null
        val tree = data?.data?.takeIf { code == RESULT_OK } ?: return result.success(null)
        try {
            contentResolver.takePersistableUriPermission(
                tree, Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION,
            )
            val top = DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))
            val name = contentResolver.query(top, arrayOf(Document.COLUMN_DISPLAY_NAME), null, null, null)?.use {
                if (it.moveToFirst()) it.getString(0) else null
            }
            result.success(mapOf("tree" to tree.toString(), "name" to (name ?: tree.lastPathSegment.orEmpty())))
        } catch (e: Exception) {
            result.error("folder", e.message, null)
        }
    }

    /** One step in the folder a club shares. */
    private fun folder(step: String, tree: Uri, name: String?, call: io.flutter.plugin.common.MethodCall): Any? {
        val top = DocumentsContract.getTreeDocumentId(tree)
        val files = HashMap<String, String>()
        contentResolver.query(
            DocumentsContract.buildChildDocumentsUriUsingTree(tree, top),
            arrayOf(Document.COLUMN_DISPLAY_NAME, Document.COLUMN_DOCUMENT_ID), null, null, null,
        )!!.use { while (it.moveToNext()) files[it.getString(0)] = it.getString(1) }
        if (step == "list") return files.keys.toList()
        val file = files[name]?.let { DocumentsContract.buildDocumentUriUsingTree(tree, it) }
        when (step) {
            "get" -> {
                val most = call.argument<Int>("most")!!
                val data = contentResolver.openInputStream(file!!)!!.use { it.readBytes() }
                check(data.size <= most) { "Too large" }
                return String(data, Charsets.UTF_8)
            }
            "put" -> {
                val to = file ?: DocumentsContract.createDocument(
                    contentResolver, DocumentsContract.buildDocumentUriUsingTree(tree, top),
                    "application/octet-stream", name!!,
                )!!
                contentResolver.openOutputStream(to, "wt")!!.use { it.write(call.argument<String>("text")!!.toByteArray()) }
            }
            "drop" -> if (file != null) DocumentsContract.deleteDocument(contentResolver, file)
        }
        return null
    }

    override fun onDestroy() {
        shelf.shutdown()
        studio.execute { film?.close(false); film = null; clip?.close(); clip = null }
        studio.shutdown()
        super.onDestroy()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // A restored or relaunched activity still carries the old file, which was already added.
        if (savedInstanceState == null && intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0) accept(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        accept(intent)
        if (pending != null) channel?.invokeMethod("received", null)
    }

    private fun accept(intent: Intent) {
        val uri = when (intent.action) {
            Intent.ACTION_VIEW -> intent.data
            Intent.ACTION_SEND -> IntentCompat.getParcelableExtra(intent, Intent.EXTRA_STREAM, Uri::class.java)
            else -> null
        } ?: return
        val name = if (intent.type == "application/x-playmaker-footwork") "move.footwork" else {
            runCatching {
                val column = OpenableColumns.DISPLAY_NAME
                contentResolver.query(uri, arrayOf(column), null, null, null)?.use {
                    if (it.moveToFirst()) it.getString(it.getColumnIndexOrThrow(column)) else null
                }
            }.getOrNull() ?: uri.lastPathSegment.orEmpty()
        }
        val text = try {
            contentResolver.openInputStream(uri)!!.use {
                Charsets.UTF_8.newDecoder().decode(java.nio.ByteBuffer.wrap(it.readBytes())).toString()
            }
        } catch (e: Exception) {
            ""
        }
        pending = mapOf("name" to name, "text" to text)
    }

    /** Hands a finished PDF to the print service of the device. */
    private fun print(path: String, name: String, letter: Boolean) {
        val adapter = object : PrintDocumentAdapter() {
            override fun onLayout(
                old: PrintAttributes?, new: PrintAttributes, cancel: CancellationSignal,
                done: LayoutResultCallback, extras: Bundle?,
            ) = done.onLayoutFinished(
                PrintDocumentInfo.Builder("$name.pdf")
                    .setContentType(PrintDocumentInfo.CONTENT_TYPE_DOCUMENT).build(),
                old != new,
            )

            override fun onWrite(
                pages: Array<PageRange>, to: ParcelFileDescriptor, cancel: CancellationSignal,
                done: WriteResultCallback,
            ) = try {
                File(path).inputStream().use { source ->
                    ParcelFileDescriptor.AutoCloseOutputStream(to).use { source.copyTo(it) }
                }
                done.onWriteFinished(arrayOf(PageRange.ALL_PAGES))
            } catch (e: Exception) {
                done.onWriteFailed(e.message)
            }
        }
        val size = if (letter) PrintAttributes.MediaSize.NA_LETTER else PrintAttributes.MediaSize.ISO_A4
        getSystemService(PrintManager::class.java)
            .print(name, adapter, PrintAttributes.Builder().setMediaSize(size).build())
    }

    /** Shares text as a file, or a finished file from the cache. */
    private fun share(name: String, text: String?, path: String?) {
        val folder = File(cacheDir, "shared").apply { deleteRecursively(); mkdirs() }
        val file = File(folder, name)
        if (path == null) file.writeText(text!!) else check(File(path).renameTo(file))
        val uri = FileProvider.getUriForFile(this, "$packageName.files", file)
        val send = Intent(Intent.ACTION_SEND).apply {
            type = when {
                name.endsWith(".pdf") -> "application/pdf"
                name.endsWith(".png") -> "image/png"
                path != null -> "video/mp4"
                name.endsWith(".footwork") -> "application/x-playmaker-footwork"
                else -> "application/octet-stream"
            }
            putExtra(Intent.EXTRA_STREAM, uri)
            clipData = ClipData.newRawUri(name, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        startActivity(
            Intent.createChooser(send, name)
                .putExtra(Intent.EXTRA_EXCLUDE_COMPONENTS, arrayOf(componentName)),
        )
    }
}
