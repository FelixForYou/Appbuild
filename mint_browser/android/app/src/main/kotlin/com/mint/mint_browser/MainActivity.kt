package com.mint.mint_browser

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Native Android bridge for MINT BROWSER.
 * Exposes a single, narrow channel: opening an incoming VIEW intent URL in
 * the Dart browser controller. No arbitrary JS/native bridge is exposed to
 * web content.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "com.mint.mint_browser/intents"
    private var channel: MethodChannel? = null
    private var pendingUrl: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        pendingUrl = extractUrl(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val url = extractUrl(intent)
        if (url != null) channel?.invokeMethod("openUrl", url)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "takePendingUrl" -> { result.success(pendingUrl); pendingUrl = null }
                else -> result.notImplemented()
            }
        }
    }

    private fun extractUrl(intent: Intent?): String? {
        if (intent?.action != Intent.ACTION_VIEW) return null
        val data: Uri = intent.data ?: return null
        val scheme = data.scheme?.lowercase()
        // Only http/https deep links are accepted — anything else is dropped.
        return if (scheme == "http" || scheme == "https") data.toString() else null
    }
}
