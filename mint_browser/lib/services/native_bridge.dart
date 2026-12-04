import 'package:flutter/services.dart';

/// Narrow bridge to MainActivity. Nothing here is exposed to web content.
class NativeBridge {
  static const _ch = MethodChannel('com.mint.mint_browser/intents');

  /// Receives http(s) URLs opened from other apps or from the floating window.
  static void listen(void Function(String url) onOpenUrl) {
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'openUrl' && call.arguments is String) {
        onOpenUrl(call.arguments as String);
      }
      return null;
    });
  }

  static Future<String?> takePendingUrl() async {
    try { return await _ch.invokeMethod<String>('takePendingUrl'); } catch (_) { return null; }
  }

  /// Starts the system-wide floating browser window and sends the app to the
  /// background. Returns 'ok', or 'needs_permission' when the user still has
  /// to allow "display over other apps" (the settings screen is opened).
  static Future<String> startFloating(String url) async {
    try {
      return await _ch.invokeMethod<String>('startFloating', {'url': url}) ?? 'error';
    } catch (_) {
      return 'error';
    }
  }

  static Future<void> stopFloating() async {
    try { await _ch.invokeMethod('stopFloating'); } catch (_) {}
  }
}
