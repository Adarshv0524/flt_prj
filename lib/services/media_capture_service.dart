import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import '../utils/platform_channel.dart'; // ADD this import

class MediaCaptureService extends ChangeNotifier {
  static final MediaCaptureService _instance = MediaCaptureService._internal();
  factory MediaCaptureService() => _instance;
  MediaCaptureService._internal();

  MediaStream? _localStream;
  StreamSubscription? _screenStreamSubscription;
  bool _isCapturing = false;
  bool _isScreenCapturePermissionGranted = false;
  String _currentStreamType = 'camera';

  // Getters
  MediaStream? get localStream => _localStream;
  bool get isCapturing => _isCapturing;
  bool get isScreenCapturePermissionGranted =>
      _isScreenCapturePermissionGranted;
  String get currentStreamType => _currentStreamType;

  // Request screen capture permission
  Future<bool> requestScreenCapturePermission() async {
    try {
      _isScreenCapturePermissionGranted =
          await PlatformChannel.requestScreenCapturePermission();
      notifyListeners();
      return _isScreenCapturePermissionGranted;
    } catch (e) {
      debugPrint('Screen capture permission request error: $e');
      return false;
    }
  }

  // Start camera capture
  Future<MediaStream?> startCameraCapture() async {
    try {
      // Check permissions first
      final cameraStatus = await Permission.camera.status;
      final micStatus = await Permission.microphone.status;

      if (!cameraStatus.isGranted) {
        debugPrint('Camera permission not granted');
        return null;
      }

      if (!micStatus.isGranted) {
        debugPrint('Microphone permission not granted');
        return null;
      }

      _localStream = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': {'facingMode': 'user', 'width': 1280, 'height': 720}
      });

      _isCapturing = true;
      _currentStreamType = 'camera';
      notifyListeners();

      debugPrint('Camera capture started');
      return _localStream;
    } catch (e) {
      debugPrint('Camera capture error: $e');
      return null;
    }
  }

  // Start screen capture using platform channel
  Future<MediaStream?> startScreenCapture() async {
    try {
      // Request permission if not already granted
      if (!_isScreenCapturePermissionGranted) {
        final granted = await requestScreenCapturePermission();
        if (!granted) {
          debugPrint('Screen capture permission denied');
          return null;
        }
      }

      // Start platform screen capture
      final success = await PlatformChannel.startScreenCapture();
      if (!success) {
        debugPrint('Failed to start platform screen capture');
        return null;
      }

      // Create a custom MediaStream for screen data
      _localStream = await _createScreenMediaStream();

      _isCapturing = true;
      _currentStreamType = 'screen';
      notifyListeners();

      debugPrint('Screen capture started');
      return _localStream;
    } catch (e) {
      debugPrint('Screen capture error: $e');
      return null;
    }
  }

  // Create MediaStream from platform screen data
  Future<MediaStream?> _createScreenMediaStream() async {
    try {
      // This is a simplified approach - in a real implementation,
      // you would need to bridge the platform screen data with WebRTC

      // For now, use display media as fallback
      final stream = await navigator.mediaDevices.getDisplayMedia({
        'audio': true,
        'video': {'width': 1920, 'height': 1080}
      });

      // Start listening to platform screen stream for actual data
      _screenStreamSubscription =
          PlatformChannel.getScreenStream().listen((screenData) {
        // Process screen data and feed to WebRTC stream
        _processScreenData(screenData);
      });

      return stream;
    } catch (e) {
      debugPrint('Create screen media stream error: $e');
      return null;
    }
  }

  // Process screen data from platform
  void _processScreenData(Uint8List screenData) {
    // This would convert the raw screen data to video frames
    // and feed them into the WebRTC MediaStream
    debugPrint('Received screen data: ${screenData.length} bytes');

    // TODO: Implement proper video frame processing
    // This requires complex video encoding/decoding
  }

  // Switch between camera and screen
  Future<MediaStream?> switchStreamType(String type) async {
    await stopCapture();

    if (type == 'camera') {
      return await startCameraCapture();
    } else if (type == 'screen') {
      return await startScreenCapture();
    }
    return null;
  }

  // Stop capture
  Future<void> stopCapture() async {
    if (_localStream != null) {
      _localStream!.getTracks().forEach((track) => track.stop());
      await _localStream!.dispose();
      _localStream = null;
    }

    // Stop platform screen capture
    if (_currentStreamType == 'screen') {
      await PlatformChannel.stopScreenCapture();
    }

    _screenStreamSubscription?.cancel();
    _isCapturing = false;
    notifyListeners();
    debugPrint('Media capture stopped');
  }

  // Get screen info from platform
  Future<Map<String, dynamic>?> getScreenInfo() async {
    return await PlatformChannel.getScreenInfo();
  }

  @override
  void dispose() {
    stopCapture();
    super.dispose();
  }
}
