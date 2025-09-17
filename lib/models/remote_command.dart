import 'dart:convert';

class RemoteCommand {
  final String id;
  final CommandType type;
  final double x;
  final double y;
  final Map<String, dynamic> data;
  final DateTime timestamp;

  RemoteCommand({
    required this.id,
    required this.type,
    required this.x,
    required this.y,
    required this.data,
    required this.timestamp,
  });

  // Factory constructors for different command types
  factory RemoteCommand.touch({
    required double x,
    required double y,
    required TouchAction action,
    required DateTime timestamp,
    double? endX,
    double? endY,
  }) {
    return RemoteCommand(
      id: _generateId(),
      type: CommandType.touch,
      x: x,
      y: y,
      data: {
        'action': action,
        if (endX != null) 'endX': endX,
        if (endY != null) 'endY': endY,
      },
      timestamp: timestamp,
    );
  }

  factory RemoteCommand.key({
    required String keyCode,
    required DateTime timestamp,
  }) {
    return RemoteCommand(
      id: _generateId(),
      type: CommandType.key,
      x: 0,
      y: 0,
      data: {'keyCode': keyCode},
      timestamp: timestamp,
    );
  }

  factory RemoteCommand.scroll({
    required double x,
    required double y,
    required String direction,
    required double amount,
    required DateTime timestamp,
  }) {
    return RemoteCommand(
      id: _generateId(),
      type: CommandType.scroll,
      x: x,
      y: y,
      data: {
        'direction': direction,
        'amount': amount,
      },
      timestamp: timestamp,
    );
  }

  factory RemoteCommand.gesture({
    required double x,
    required double y,
    required String gesture,
    required Map<String, dynamic> params,
    required DateTime timestamp,
  }) {
    return RemoteCommand(
      id: _generateId(),
      type: CommandType.gesture,
      x: x,
      y: y,
      data: {
        'gesture': gesture,
        ...params,
      },
      timestamp: timestamp,
    );
  }

  factory RemoteCommand.system({
    required String action,
    required DateTime timestamp,
  }) {
    return RemoteCommand(
      id: _generateId(),
      type: CommandType.system,
      x: 0,
      y: 0,
      data: {'action': action},
      timestamp: timestamp,
    );
  }

  static String _generateId() {
    return 'cmd_${DateTime.now().millisecondsSinceEpoch}_${(DateTime.now().microsecond % 1000)}';
  }

  // Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'x': x,
      'y': y,
      'data': data,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  // Create from JSON
  factory RemoteCommand.fromJson(Map<String, dynamic> json) {
    return RemoteCommand(
      id: json['id'],
      type: CommandType.values.firstWhere((e) => e.name == json['type']),
      x: json['x'].toDouble(),
      y: json['y'].toDouble(),
      data: Map<String, dynamic>.from(json['data']),
      timestamp: DateTime.parse(json['timestamp']),
    );
  }

  @override
  String toString() {
    return 'RemoteCommand(id: $id, type: $type, x: $x, y: $y, data: $data)';
  }
}

// Command types
enum CommandType {
  touch,
  key,
  scroll,
  gesture,
  system,
}

// Touch actions
enum TouchAction {
  tap,
  longPress,
  swipe,
}

// Gesture types
class GestureTypes {
  static const String pinch = 'pinch';
  static const String rotate = 'rotate';
  static const String pan = 'pan';
  static const String fling = 'fling';
}

// System actions
class SystemActions {
  static const String back = 'back';
  static const String home = 'home';
  static const String menu = 'menu';
  static const String power = 'power';
  static const String volumeUp = 'volume_up';
  static const String volumeDown = 'volume_down';
}
