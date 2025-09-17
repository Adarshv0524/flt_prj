import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

class PlatformChannel {
  static const MethodChannel _channel =
      MethodChannel('com.adarshv0524.tarang/native');
  static const EventChannel _screenChannel =
      EventChannel('com.adarshv0524.tarang/screen_stream');
  static const EventChannel _touchChannel =
      EventChannel('com.adarshv0524.tarang/touch_events');

  // Screen Capture Methods
  static Future<bool> requestScreenCapturePermission() async {
    try {
      final bool result = await _channel.invokeMethod('requestScreenCapture');
      return result;
    } catch (e) {
      debugPrint('Screen capture permission error: $e');
      return false;
    }
  }

  static Future<bool> startScreenCapture() async {
    try {
      final bool result = await _channel.invokeMethod('startScreenCapture');
      return result;
    } catch (e) {
      debugPrint('Start screen capture error: $e');
      return false;
    }
  }

  static Future<bool> stopScreenCapture() async {
    try {
      final bool result = await _channel.invokeMethod('stopScreenCapture');
      return result;
    } catch (e) {
      debugPrint('Stop screen capture error: $e');
      return false;
    }
  }

  // Touch Simulation Methods
  static Future<bool> requestAccessibilityPermission() async {
    try {
      final bool result =
          await _channel.invokeMethod('requestAccessibilityPermission');
      return result;
    } catch (e) {
      debugPrint('Accessibility permission error: $e');
      return false;
    }
  }

  static Future<bool> simulateTouch(double x, double y, String action) async {
    try {
      final bool result = await _channel.invokeMethod('simulateTouch', {
        'x': x,
        'y': y,
        'action': action,
      });
      return result;
    } catch (e) {
      debugPrint('Touch simulation error: $e');
      return false;
    }
  }

  static Future<bool> simulateSwipe(
      double startX, double startY, double endX, double endY) async {
    try {
      final bool result = await _channel.invokeMethod('simulateSwipe', {
        'startX': startX,
        'startY': startY,
        'endX': endX,
        'endY': endY,
      });
      return result;
    } catch (e) {
      debugPrint('Swipe simulation error: $e');
      return false;
    }
  }

  static Future<bool> simulateKeyPress(String keyCode) async {
    try {
      final bool result = await _channel.invokeMethod('simulateKeyPress', {
        'keyCode': keyCode,
      });
      return result;
    } catch (e) {
      debugPrint('Key press simulation error: $e');
      return false;
    }
  }

  // Device Info Methods
  static Future<Map<String, dynamic>?> getDeviceInfo() async {
    try {
      final Map<Object?, Object?> result =
          await _channel.invokeMethod('getDeviceInfo');
      return Map<String, dynamic>.from(result);
    } catch (e) {
      debugPrint('Get device info error: $e');
      return null;
    }
  }

  static Future<Map<String, dynamic>?> getScreenInfo() async {
    try {
      final Map<Object?, Object?> result =
          await _channel.invokeMethod('getScreenInfo');
      return Map<String, dynamic>.from(result);
    } catch (e) {
      debugPrint('Get screen info error: $e');
      return null;
    }
  }

  // Stream Methods
  static Stream<Uint8List> getScreenStream() {
    return _screenChannel
        .receiveBroadcastStream()
        .map((data) => data as Uint8List);
  }

  static Stream<Map<String, dynamic>> getTouchEventStream() {
    return _touchChannel
        .receiveBroadcastStream()
        .map((data) => Map<String, dynamic>.from(data));
  }

  // Utility Methods
  static Future<bool> isAccessibilityServiceEnabled() async {
    try {
      final bool result =
          await _channel.invokeMethod('isAccessibilityServiceEnabled');
      return result;
    } catch (e) {
      debugPrint('Check accessibility service error: $e');
      return false;
    }
  }

  static Future<bool> openAccessibilitySettings() async {
    try {
      final bool result =
          await _channel.invokeMethod('openAccessibilitySettings');
      return result;
    } catch (e) {
      debugPrint('Open accessibility settings error: $e');
      return false;
    }
  }
}
