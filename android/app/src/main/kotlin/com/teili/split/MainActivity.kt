package com.teili.split

import android.content.Intent
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/// Hands invite links that open Teili (teili:// or the https join page) to
/// Flutter, opens the system share sheet for an invite link, and reads
/// receipt photos and PDFs with on-device OCR (see ReceiptOcr) and makes
/// group pictures small enough to share (see PictureShrink), and saves and
/// opens backup files through the system's dialogs.
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var initialLink: String? = null

    /// Waits for the document picker of pickPdf.
    private var pendingPdf: MethodChannel.Result? = null

    /// Waits for the system's save or open dialog of a backup file, with
    /// the bytes to write for a save.
    private var pendingBackup: MethodChannel.Result? = null
    private var backupBytes: ByteArray? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ocr = ReceiptOcr(applicationContext, FlutterInjector.instance().flutterLoader())
        val shrink = PictureShrink()
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "teili/picture")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "shrink" -> shrink.shrink(call.argument<String>("path")!!, result)
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "teili/ocr")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "recognize" -> ocr.recognize(call.argument<String>("path")!!, result)
                    "pickPdf" -> pickPdf(result)
                    "pdfPageCount" -> ocr.pdfPageCount(call.argument<String>("uri")!!, result)
                    "recognizePdf" -> ocr.recognizePdf(
                        call.argument<String>("uri")!!,
                        call.argument<List<Int>>("pages")!!,
                        result,
                    )
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "teili/backup")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "save" -> saveBackup(
                        call.argument<String>("name")!!,
                        call.argument<ByteArray>("bytes")!!,
                        result,
                    )
                    "open" -> openBackup(result)
                    // The same password typed on another keyboard can be
                    // other code points, NFC makes them the same.
                    "nfc" -> result.success(
                        java.text.Normalizer.normalize(
                            call.argument<String>("text")!!,
                            java.text.Normalizer.Form.NFC,
                        ),
                    )
                    // No screenshots or recent-apps picture while a
                    // backup password is on screen.
                    "secure" -> {
                        if (call.argument<Boolean>("on") == true) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        initialLink = linkOf(intent)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "teili/links").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    // Read once, so a later rebuild does not join again.
                    "initialLink" -> {
                        result.success(initialLink)
                        initialLink = null
                    }
                    "share" -> {
                        val send = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, call.argument<String>("text"))
                        }
                        startActivity(Intent.createChooser(send, null))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    /// Lets the person pick a PDF with the system's document picker, which
    /// needs no storage permission, and answers with its content uri, or
    /// null when they cancel.
    private fun pickPdf(result: MethodChannel.Result) {
        pendingPdf?.success(null)
        pendingPdf = result
        val pick = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/pdf"
        }
        try {
            startActivityForResult(pick, PICK_PDF)
        } catch (e: Exception) {
            pendingPdf = null
            result.error("no_picker", e.message, null)
        }
    }

    /// Lets the person choose where to save a backup file with the system's
    /// dialog, which needs no storage permission, and writes [bytes] there.
    /// Answers true once written, false when they cancel.
    private fun saveBackup(name: String, bytes: ByteArray, result: MethodChannel.Result) {
        pendingBackup?.success(null)
        pendingBackup = result
        backupBytes = bytes
        val create = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/octet-stream"
            putExtra(Intent.EXTRA_TITLE, name)
        }
        try {
            startActivityForResult(create, SAVE_BACKUP)
        } catch (e: Exception) {
            pendingBackup = null
            backupBytes = null
            result.error("no_picker", e.message, null)
        }
    }

    /// Lets the person pick a backup file and answers with its bytes, or
    /// null when they cancel.
    private fun openBackup(result: MethodChannel.Result) {
        pendingBackup?.success(null)
        pendingBackup = result
        val pick = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
        }
        try {
            startActivityForResult(pick, OPEN_BACKUP)
        } catch (e: Exception) {
            pendingBackup = null
            result.error("no_picker", e.message, null)
        }
    }

    private fun finishBackup(requestCode: Int, resultCode: Int, data: Intent?) {
        val result = pendingBackup ?: return
        pendingBackup = null
        val bytes = backupBytes
        backupBytes = null
        val uri = if (resultCode == RESULT_OK) data?.data else null
        if (uri == null) {
            result.success(if (requestCode == SAVE_BACKUP) false else null)
            return
        }
        Thread {
            try {
                if (requestCode == SAVE_BACKUP) {
                    contentResolver.openOutputStream(uri, "wt")!!.use { it.write(bytes!!) }
                    // Read back, so a file that did not arrive whole is
                    // never reported as saved.
                    val back = readAll(uri)
                    if (!back.contentEquals(bytes)) throw java.io.IOException("verify")
                    runOnUiThread { result.success(true) }
                } else {
                    val read = readAll(uri)
                    runOnUiThread { result.success(read) }
                }
            } catch (e: Exception) {
                runOnUiThread { result.error("io", e.message, null) }
            }
        }.start()
    }

    private fun readAll(uri: android.net.Uri): ByteArray =
        contentResolver.openInputStream(uri)!!.use { input ->
            val out = java.io.ByteArrayOutputStream()
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val n = input.read(buffer)
                if (n < 0) break
                out.write(buffer, 0, n)
                if (out.size() > MAX_BACKUP_BYTES) throw java.io.IOException("too big")
            }
            out.toByteArray()
        }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == SAVE_BACKUP || requestCode == OPEN_BACKUP) {
            finishBackup(requestCode, resultCode, data)
            return
        }
        if (requestCode != PICK_PDF) return
        val uri = if (resultCode == RESULT_OK) data?.data?.toString() else null
        pendingPdf?.success(uri)
        pendingPdf = null
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        linkOf(intent)?.let { channel?.invokeMethod("link", it) }
    }

    // Reopened from recent apps, Android hands over the intent that first
    // started Teili, so an old link would join or open its group again.
    private fun linkOf(intent: Intent?): String? =
        if (intent?.action == Intent.ACTION_VIEW &&
            (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) == 0
        ) intent.dataString else null

    private companion object {
        const val PICK_PDF = 4711
        const val SAVE_BACKUP = 4712
        const val OPEN_BACKUP = 4713

        /// Larger files are no backup of Teili.
        const val MAX_BACKUP_BYTES = 64 * 1024 * 1024
    }
}
