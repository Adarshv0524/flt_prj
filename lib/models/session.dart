import 'dart:convert';

class RemoteSession {
  final String sessionId;
  final String adminDeviceId;
  final String agentDeviceId;
  final String sessionType;
  final SessionStatus status;
  final Map<String, dynamic> permissions;
  final Map<String, dynamic> settings;
  final DateTime createdAt;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final DateTime lastActivity;
  final String? errorMessage;
  final Map<String, dynamic> metadata;

  RemoteSession({
    required this.sessionId,
    required this.adminDeviceId,
    required this.agentDeviceId,
    required this.sessionType,
    required this.status,
    required this.permissions,
    required this.settings,
    required this.createdAt,
    this.startedAt,
    this.endedAt,
    required this.lastActivity,
    this.errorMessage,
    this.metadata = const {},
  });

  // Create new session
  factory RemoteSession.create({
    required String adminDeviceId,
    required String agentDeviceId,
    required String sessionType,
    Map<String, dynamic>? permissions,
    Map<String, dynamic>? settings,
  }) {
    final sessionId = _generateSessionId();
    final now = DateTime.now();

    return RemoteSession(
      sessionId: sessionId,
      adminDeviceId: adminDeviceId,
      agentDeviceId: agentDeviceId,
      sessionType: sessionType,
      status: SessionStatus.pending,
      permissions: permissions ?? {},
      settings: settings ?? _defaultSettings(),
      createdAt: now,
      lastActivity: now,
    );
  }

  // Generate unique session ID
  static String _generateSessionId() {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final random = (timestamp * 1000 + (timestamp % 1000)).toString();
    return 'session_$random';
  }

  // Default session settings
  static Map<String, dynamic> _defaultSettings() {
    return {
      'video_quality': 'medium',
      'audio_quality': 'high',
      'frame_rate': 30,
      'auto_rotation': true,
      'wake_on_command': true,
      'session_timeout': 30, // minutes
      'encryption_enabled': true,
    };
  }

  // Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'session_id': sessionId,
      'admin_device_id': adminDeviceId,
      'agent_device_id': agentDeviceId,
      'session_type': sessionType,
      'status': status.name,
      'permissions': permissions,
      'settings': settings,
      'created_at': createdAt.toIso8601String(),
      'started_at': startedAt?.toIso8601String(),
      'ended_at': endedAt?.toIso8601String(),
      'last_activity': lastActivity.toIso8601String(),
      'error_message': errorMessage,
      'metadata': metadata,
    };
  }

  // Create from JSON
  factory RemoteSession.fromJson(Map<String, dynamic> json) {
    return RemoteSession(
      sessionId: json['session_id'] ?? '',
      adminDeviceId: json['admin_device_id'] ?? '',
      agentDeviceId: json['agent_device_id'] ?? '',
      sessionType: json['session_type'] ?? 'remote_control',
      status: SessionStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => SessionStatus.pending,
      ),
      permissions: Map<String, dynamic>.from(json['permissions'] ?? {}),
      settings: Map<String, dynamic>.from(json['settings'] ?? {}),
      createdAt: DateTime.parse(
          json['created_at'] ?? DateTime.now().toIso8601String()),
      startedAt: json['started_at'] != null
          ? DateTime.parse(json['started_at'])
          : null,
      endedAt:
          json['ended_at'] != null ? DateTime.parse(json['ended_at']) : null,
      lastActivity: DateTime.parse(
          json['last_activity'] ?? DateTime.now().toIso8601String()),
      errorMessage: json['error_message'],
      metadata: Map<String, dynamic>.from(json['metadata'] ?? {}),
    );
  }

  // Copy with updates
  RemoteSession copyWith({
    SessionStatus? status,
    DateTime? startedAt,
    DateTime? endedAt,
    DateTime? lastActivity,
    String? errorMessage,
    Map<String, dynamic>? permissions,
    Map<String, dynamic>? settings,
    Map<String, dynamic>? metadata,
  }) {
    return RemoteSession(
      sessionId: sessionId,
      adminDeviceId: adminDeviceId,
      agentDeviceId: agentDeviceId,
      sessionType: sessionType,
      status: status ?? this.status,
      permissions: permissions ?? this.permissions,
      settings: settings ?? this.settings,
      createdAt: createdAt,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      lastActivity: lastActivity ?? this.lastActivity,
      errorMessage: errorMessage ?? this.errorMessage,
      metadata: metadata ?? this.metadata,
    );
  }

  // Session duration
  Duration get duration {
    if (startedAt == null) return Duration.zero;
    final end = endedAt ?? DateTime.now();
    return end.difference(startedAt!);
  }

  // Check if session is active
  bool get isActive => status == SessionStatus.active;

  // Check if session can be started
  bool get canStart => status == SessionStatus.pending;

  // Check if session has timed out
  bool get hasTimedOut {
    final timeoutMinutes = settings['session_timeout'] ?? 30;
    final timeSinceActivity = DateTime.now().difference(lastActivity);
    return timeSinceActivity.inMinutes > timeoutMinutes;
  }

  // Get session type display name
  String get displayType {
    switch (sessionType) {
      case 'camera_stream':
        return 'Camera Stream';
      case 'screen_share':
        return 'Screen Share';
      case 'file_access':
        return 'File Access';
      case 'full_control':
        return 'Full Control';
      default:
        return 'Remote Control';
    }
  }

  // Get status color for UI
  String get statusColor {
    switch (status) {
      case SessionStatus.pending:
        return '#FFA726'; // Orange
      case SessionStatus.active:
        return '#66BB6A'; // Green
      case SessionStatus.paused:
        return '#42A5F5'; // Blue
      case SessionStatus.ended:
        return '#78909C'; // Grey
      case SessionStatus.error:
        return '#EF5350'; // Red
    }
  }

  @override
  String toString() {
    return 'RemoteSession(id: $sessionId, type: $sessionType, status: ${status.name})';
  }
}

// Session status enum
enum SessionStatus {
  pending,
  active,
  paused,
  ended,
  error,
}

// Session types
class SessionTypes {
  static const String cameraStream = 'camera_stream';
  static const String screenShare = 'screen_share';
  static const String fileAccess = 'file_access';
  static const String fullControl = 'full_control';
  static const String audioStream = 'audio_stream';
}
