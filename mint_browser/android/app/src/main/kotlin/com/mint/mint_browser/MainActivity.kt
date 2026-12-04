package com.mint.mint_browser

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Native Android bridge for MINT BROWSER.
 * One narrow channel for the Dart side: incoming http(s) VIEW intents, plus
 * starting/stopping the system-wide floating browser window. Nothing here is
 * exposed to web content.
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
                "startFloating" -> {
                    if (!Settings.canDrawOverlays(this)) {
                        // Send the user to "Display over other apps" for MINT.
                        startActivity(
                            Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName"))
                        )
                        result.success("needs_permission")
                    } else {
                        val url = FloatingWindowService.safeUrl(call.argument<String>("url"))
                        val i = Intent(this, FloatingWindowService::class.java)
                            .setAction(FloatingWindowService.ACTION_SHOW)
                            .putExtra(FloatingWindowService.EXTRA_URL, url)
                        if (Build.VERSION.SDK_INT >= 26) startForegroundService(i) else startService(i)
                        // Leave the app so the floating window sits over whatever is next.
                        moveTaskToBack(true)
                        result.success("ok")
                    }
                }
                "stopFloating" -> {
                    stopService(Intent(this, FloatingWindowService::class.java))
                    result.success(null)
                }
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
