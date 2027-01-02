import 'package:flutter/services.dart';

/// Browser hand-off for Google sign-in. Implemented in MainActivity (channel
/// "xamyday/auth", no plugin): it opens a URL in the browser and keeps the last
/// xamyday://auth-callback link until Dart reads it.
class NativeAuth {
  static const MethodChannel _channel = MethodChannel('xamyday/auth');

  static Future<void> openUrl(String url) => _channel.invokeMethod<void>('openUrl', url);

  /// Returns the pending callback link once, or null.
  static Future<String?> takeLink() => _channel.invokeMethod<String>('takeAuthLink');
}
