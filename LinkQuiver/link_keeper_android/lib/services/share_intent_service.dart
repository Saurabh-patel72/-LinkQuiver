import 'package:flutter/services.dart';

class ShareIntentService {
  static const MethodChannel _channel = MethodChannel('link_nest/share');

  static Future<String?> consumeInitialText() async {
    return _channel.invokeMethod<String>('consumeSharedText');
  }

  static void listen(void Function(String text) onSharedText) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'sharedText' && call.arguments is String) {
        onSharedText(call.arguments as String);
      }
    });
  }
}
