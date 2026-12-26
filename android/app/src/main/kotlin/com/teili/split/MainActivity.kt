package com.teili.split

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/// Hands invite links that open Teili (teili:// or the https join page) to
/// Flutter, opens the system share sheet for an invite link, and reads
/// receipt photos and PDFs with on-device OCR (see ReceiptOcr) and makes
/// group pictures small enough to share (see PictureShrink).
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var initialLink: String? = null

    /// Waits for the document picker of pickPdf.
    private var pendingPdf: MethodChannel.Result? = null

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

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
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
    }
}
