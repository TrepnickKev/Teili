package com.teili.split

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/// Hands invite links that open Teili (teili:// or the https join page) to
/// Flutter, opens the system share sheet for an invite link, and reads
/// receipt photos with on-device OCR (see ReceiptOcr).
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var initialLink: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ocr = ReceiptOcr(applicationContext, FlutterInjector.instance().flutterLoader())
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "teili/ocr")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "recognize" -> ocr.recognize(call.argument<String>("path")!!, result)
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
}
