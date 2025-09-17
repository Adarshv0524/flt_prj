import 'dart:convert';
import 'dart:typed_data';

class RecordingHeader {
  final String version;
  final String sessionId;
  final DateTime startTime;
  final Map<String, dynamic> deviceInfo;

  RecordingHeader({
    required this.version,
    required this.sessionId,
    required this.startTime,
    required this.deviceInfo,
  });

  String toJson() {
    return jsonEncode({
      'type': 'header',
      'version': version,
      'sessionId': sessionId,
      'startTime': startTime.toIso8601String(),
      'deviceInfo': deviceInfo,
    });
  }

  factory RecordingHeader.fromJson(String jsonStr) {
    final data = jsonDecode(jsonStr);
    return RecordingHeader(
      version: data['version'],
      sessionId: data['sessionId'],
      startTime: DateTime.parse(data['startTime']),
      deviceInfo: Map<String, dynamic>.from(data['deviceInfo']),
    );
  }
}

class RecordingFooter {
  final DateTime endTime;
  final int totalFrames;
  final Duration duration;

  RecordingFooter({
    required this.endTime,
    required this.totalFrames,
    required this.duration,
  });

  String toJson() {
    return jsonEncode({
      'type': 'footer',
      'endTime': endTime.toIso8601String(),
      'totalFrames': totalFrames,
      'duration': duration.inMilliseconds,
    });
  }
}

class RecordingFrame {
  final DateTime timestamp;
  final int frameNumber;
  final Uint8List? screenData;
  final Uint8List? audioData;
  final List<Map<String, dynamic>> touchEvents;

  RecordingFrame({
    required this.timestamp,
    required this.frameNumber,
    this.screenData,
    this.audioData,
    required this.touchEvents,
  });

  String toJson() {
    return jsonEncode({
      'type': 'frame',
      'timestamp': timestamp.toIso8601String(),
      'frameNumber': frameNumber,
      'hasScreenData': screenData != null,
      'hasAudioData': audioData != null,
      'touchEvents': touchEvents,
      // Note: Binary data would be stored separately in a real implementation
    });
  }
}

class RecordingInfo {
  final String filePath;
  final String sessionId;
  final DateTime createdAt;
  final int fileSize;
  final Duration duration;

  RecordingInfo({
    required this.filePath,
    required this.sessionId,
    required this.createdAt,
    required this.fileSize,
    required this.duration,
  });

  String get fileName => filePath.split('/').last;
  String get formattedSize => _formatFileSize(fileSize);
  String get formattedDuration => _formatDuration(duration);

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024)
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    final seconds = duration.inSeconds % 60;

    if (hours > 0) {
      return '${hours}h ${minutes}m ${seconds}s';
    } else if (minutes > 0) {
      return '${minutes}m ${seconds}s';
    } else {
      return '${seconds}s';
    }
  }
}
