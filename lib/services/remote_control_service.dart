import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/session.dart';
import '../models/remote_command.dart';
import '../utils/platform_channel.dart'; // ADD this import

class RemoteControlService extends ChangeNotifier {
  static final RemoteControlService _instance =
      RemoteControlService._internal();
  factory RemoteControlService() => _instance;
  RemoteControlService._internal();

  StreamSubscription? _commandSubscription;
  StreamSubscription? _touchEventSubscription;
  final StreamController<RemoteCommand> _commandController =
      StreamController.broadcast();

  bool _isControlActive = false;
  bool _isAccessibilityEnabled = false;
  String? _currentSessionId;

  // Getters
  bool get isControlActive => _isControlActive;
  bool get isAccessibilityEnabled => _isAccessibilityEnabled;
  Stream<RemoteCommand> get onRemoteCommand => _commandController.stream;

  // Initialize remote control for session
  Future<void> initializeControl(String sessionId) async {
    _currentSessionId = sessionId;

    // Check if accessibility service is enabled
    _isAccessibilityEnabled =
        await PlatformChannel.isAccessibilityServiceEnabled();

    if (!_isAccessibilityEnabled) {
      debugPrint('Accessibility service not enabled - requesting permission');
      await PlatformChannel.requestAccessibilityPermission();
    }

    _isControlActive = true;
    notifyListeners();

    // Start listening for touch events
    _startTouchEventListener();

    debugPrint('Remote control initialized for session: $sessionId');
  }

  // Start listening for touch events from platform
  void _startTouchEventListener() {
    _touchEventSubscription =
        PlatformChannel.getTouchEventStream().listen((event) {
      _handleIncomingTouchEvent(event);
    });
  }

  // Handle incoming touch event from platform
  void _handleIncomingTouchEvent(Map<String, dynamic> event) {
    if (!_isControlActive) return;

    try {
      final command = RemoteCommand.fromJson(event);
      debugPrint('Received touch event: ${command.type}');
      _commandController.add(command);
    } catch (e) {
      debugPrint('Error parsing touch event: $e');
    }
  }

  // Execute remote command on device
  Future<void> _executeCommand(RemoteCommand command) async {
    try {
      switch (command.type) {
        case CommandType.touch:
          await _executeTouchCommand(command);
          break;
        case CommandType.key:
          await _executeKeyCommand(command);
          break;
        case CommandType.scroll:
          await _executeScrollCommand(command);
          break;
        case CommandType.gesture:
          await _executeGestureCommand(command);
          break;
        case CommandType.system:
          await _executeSystemCommand(command);
          break;
      }
    } catch (e) {
      debugPrint('Error executing command: $e');
    }
  }

  // Execute touch command using platform channel
  Future<void> _executeTouchCommand(RemoteCommand command) async {
    if (!_isAccessibilityEnabled) {
      debugPrint('Cannot execute touch - accessibility service not enabled');
      return;
    }

    final action = command.data['action'] as TouchAction;

    switch (action) {
      case TouchAction.tap:
        await PlatformChannel.simulateTouch(command.x, command.y, 'tap');
        debugPrint('Executed tap at (${command.x}, ${command.y})');
        break;
      case TouchAction.longPress:
        await PlatformChannel.simulateTouch(command.x, command.y, 'long_press');
        debugPrint('Executed long press at (${command.x}, ${command.y})');
        break;
      case TouchAction.swipe:
        final endX = command.data['endX'] as double? ?? command.x;
        final endY = command.data['endY'] as double? ?? command.y;
        await PlatformChannel.simulateSwipe(command.x, command.y, endX, endY);
        debugPrint(
            'Executed swipe from (${command.x}, ${command.y}) to ($endX, $endY)');
        break;
    }
  }

  // Execute key command using platform channel
  Future<void> _executeKeyCommand(RemoteCommand command) async {
    final keyCode = command.data['keyCode'] as String;
    await PlatformChannel.simulateKeyPress(keyCode);
    debugPrint('Executed key press: $keyCode');
  }

  // Execute scroll command (converted to swipe)
  Future<void> _executeScrollCommand(RemoteCommand command) async {
    final direction = command.data['direction'] as String;
    final amount = command.data['amount'] as double;

    double startX = command.x;
    double startY = command.y;
    double endX = startX;
    double endY = startY;

    switch (direction) {
      case 'up':
        endY = startY - amount;
        break;
      case 'down':
        endY = startY + amount;
        break;
      case 'left':
        endX = startX - amount;
        break;
      case 'right':
        endX = startX + amount;
        break;
    }

    await PlatformChannel.simulateSwipe(startX, startY, endX, endY);
    debugPrint('Executed scroll: $direction by $amount');
  }

  // Execute gesture command
  Future<void> _executeGestureCommand(RemoteCommand command) async {
    final gesture = command.data['gesture'] as String;
    debugPrint('Gesture commands not yet implemented: $gesture');
    // TODO: Implement multi-touch gestures
  }

  // Execute system command using platform channel
  Future<void> _executeSystemCommand(RemoteCommand command) async {
    final action = command.data['action'] as String;
    await PlatformChannel.simulateKeyPress(action);
    debugPrint('Executed system command: $action');
  }

  // Send command to remote device (for admin)
  Future<void> sendCommand(RemoteCommand command) async {
    if (_currentSessionId == null) return;

    try {
      // Execute the command locally (for agent devices)
      await _executeCommand(command);

      debugPrint('Sending command to remote device: ${command.type}');

      // In a real implementation, send via WebRTC data channel
      // _connectionManager.sendData(command.toJson());
    } catch (e) {
      debugPrint('Error sending command: $e');
    }
  }

  // Check and update accessibility service status
  Future<void> updateAccessibilityStatus() async {
    _isAccessibilityEnabled =
        await PlatformChannel.isAccessibilityServiceEnabled();
    notifyListeners();
  }

  // Open accessibility settings
  Future<void> openAccessibilitySettings() async {
    await PlatformChannel.openAccessibilitySettings();
  }

  // Stop remote control
  void stopControl() {
    _isControlActive = false;
    _currentSessionId = null;
    _commandSubscription?.cancel();
    _touchEventSubscription?.cancel();
    notifyListeners();

    debugPrint('Remote control stopped');
  }

  @override
  void dispose() {
    stopControl();
    _commandController.close();
    super.dispose();
  }
}
