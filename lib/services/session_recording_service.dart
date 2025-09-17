import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../models/session.dart';
import '../models/recording_data.dart';

class SessionRecordingService extends ChangeNotifier {
  static final SessionRecordingService _instance =
      SessionRecordingService._internal();
  factory SessionRecordingService() => _instance;
  SessionRecordingService._internal();

  bool _isRecording = false;
  String? _currentSessionId;
  DateTime? _recordingStartTime;
  List<RecordingFrame> _frames = [];
  Timer? _frameTimer;
  File? _currentRecordingFile;

  // Getters
  bool get isRecording => _isRecording;
  Duration get recordingDuration => _recordingStartTime != null
      ? DateTime.now().difference(_recordingStartTime!)
      : Duration.zero;
  int get frameCount => _frames.length;

  // Start recording session
  Future<bool> startRecording(RemoteSession session) async {
    if (_isRecording) {
      debugPrint('Recording already in progress');
      return false;
    }

    try {
      _currentSessionId = session.sessionId;
      _recordingStartTime = DateTime.now();
      _frames.clear();

      // Create recording file
      await _createRecordingFile();

      // Start frame capture timer (10 FPS)
      _frameTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
        _captureFrame();
      });

      _isRecording = true;
      notifyListeners();

      debugPrint('Session recording started for: ${session.sessionId}');
      return true;
    } catch (e) {
      debugPrint('Failed to start recording: $e');
      return false;
    }
  }

  // Create recording file
  Future<void> _createRecordingFile() async {
    final directory = await getApplicationDocumentsDirectory();
    final recordingsDir = Directory('${directory.path}/recordings');

    if (!recordingsDir.existsSync()) {
      recordingsDir.createSync(recursive: true);
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final filename =
        'session_${_currentSessionId}_$timestamp.tsr'; // Tarang Session Recording

    _currentRecordingFile = File('${recordingsDir.path}/$filename');

    // Write recording header
    final header = RecordingHeader(
      version: '1.0',
      sessionId: _currentSessionId!,
      startTime: _recordingStartTime!,
      deviceInfo: await _getDeviceInfo(),
    );

    await _currentRecordingFile!.writeAsString(header.toJson() + '\n');
  }

  // Capture frame data
  void _captureFrame() {
    if (!_isRecording) return;

    try {
      final frame = RecordingFrame(
        timestamp: DateTime.now(),
        frameNumber: _frames.length,
        screenData: _captureScreenData(),
        audioData: _captureAudioData(),
        touchEvents: _captureTouchEvents(),
      );

      _frames.add(frame);

      // Write frame to file periodically to avoid memory issues
      if (_frames.length % 50 == 0) {
        _flushFramesToFile();
      }

      notifyListeners();
    } catch (e) {
      debugPrint('Frame capture error: $e');
    }
  }

  // Capture screen data (placeholder)
  Uint8List? _captureScreenData() {
    // In a real implementation, this would capture the actual screen
    // For now, return null to indicate no screen data
    return null;
  }

  // Capture audio data (placeholder)
  Uint8List? _captureAudioData() {
    // In a real implementation, this would capture audio from the session
    return null;
  }

  // Capture touch events (placeholder)
  List<Map<String, dynamic>> _captureTouchEvents() {
    // Return any recent touch events
    return [];
  }

  // Flush frames to file
  Future<void> _flushFramesToFile() async {
    if (_currentRecordingFile == null) return;

    try {
      final buffer = StringBuffer();
      for (final frame in _frames) {
        buffer.writeln(frame.toJson());
      }

      await _currentRecordingFile!
          .writeAsString(buffer.toString(), mode: FileMode.append);
      _frames.clear(); // Clear from memory after writing
    } catch (e) {
      debugPrint('Error flushing frames: $e');
    }
  }

  // Stop recording
  Future<String?> stopRecording() async {
    if (!_isRecording) return null;

    try {
      _isRecording = false;
      _frameTimer?.cancel();

      // Flush remaining frames
      await _flushFramesToFile();

      // Write recording footer
      final footer = RecordingFooter(
        endTime: DateTime.now(),
        totalFrames: frameCount,
        duration: recordingDuration,
      );

      await _currentRecordingFile!
          .writeAsString(footer.toJson() + '\n', mode: FileMode.append);

      final filePath = _currentRecordingFile!.path;

      // Reset state
      _currentSessionId = null;
      _recordingStartTime = null;
      _frames.clear();
      _currentRecordingFile = null;

      notifyListeners();

      debugPrint('Recording saved to: $filePath');
      return filePath;
    } catch (e) {
      debugPrint('Error stopping recording: $e');
      return null;
    }
  }

  // Get device info for recording
  Future<Map<String, dynamic>> _getDeviceInfo() async {
    return {
      'platform': 'android',
      'version': '1.0.0',
      'timestamp': DateTime.now().toIso8601String(),
    };
  }

  // Get all recordings
  Future<List<RecordingInfo>> getRecordings() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final recordingsDir = Directory('${directory.path}/recordings');

      if (!recordingsDir.existsSync()) return [];

      final files = recordingsDir
          .listSync()
          .where((entity) => entity is File && entity.path.endsWith('.tsr'))
          .cast<File>();

      final recordings = <RecordingInfo>[];
      for (final file in files) {
        try {
          final info = await _getRecordingInfo(file);
          if (info != null) recordings.add(info);
        } catch (e) {
          debugPrint('Error reading recording info: $e');
        }
      }

      // Sort by date, newest first
      recordings.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return recordings;
    } catch (e) {
      debugPrint('Error getting recordings: $e');
      return [];
    }
  }

  // Get recording info from file
  Future<RecordingInfo?> _getRecordingInfo(File file) async {
    try {
      final lines = await file.readAsLines();
      if (lines.isEmpty) return null;

      // First line should be header
      final header = RecordingHeader.fromJson(lines.first);

      final stats = file.statSync();

      return RecordingInfo(
        filePath: file.path,
        sessionId: header.sessionId,
        createdAt: header.startTime,
        fileSize: stats.size,
        duration: Duration.zero, // Would need to calculate from file
      );
    } catch (e) {
      debugPrint('Error parsing recording info: $e');
      return null;
    }
  }

  // Delete recording
  Future<bool> deleteRecording(String filePath) async {
    try {
      final file = File(filePath);
      if (file.existsSync()) {
        await file.delete();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Error deleting recording: $e');
      return false;
    }
  }

  @override
  void dispose() {
    if (_isRecording) {
      stopRecording();
    }
    _frameTimer?.cancel();
    super.dispose();
  }
}
