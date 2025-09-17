import 'package:flutter/material.dart';
import '../services/remote_control_service.dart';
import '../models/remote_command.dart';

class RemoteControlOverlay extends StatefulWidget {
  final Widget child;
  final bool isEnabled;
  final Function(RemoteCommand)? onCommand;

  const RemoteControlOverlay({
    super.key,
    required this.child,
    this.isEnabled = false,
    this.onCommand,
  });

  @override
  State<RemoteControlOverlay> createState() => _RemoteControlOverlayState();
}

class _RemoteControlOverlayState extends State<RemoteControlOverlay> {
  final RemoteControlService _controlService = RemoteControlService();

  @override
  Widget build(BuildContext context) {
    if (!widget.isEnabled) {
      return widget.child;
    }

    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: GestureDetector(
            onTapDown: (details) => _handleTap(details),
            onLongPressStart: (details) => _handleLongPress(details),
            onPanStart: (details) => _handlePanStart(details),
            onPanUpdate: (details) => _handlePanUpdate(details),
            onPanEnd: (details) => _handlePanEnd(details),
            child: Container(
              color: Colors.transparent,
              child: CustomPaint(
                painter: TouchVisualizePainter(),
                size: Size.infinite,
              ),
            ),
          ),
        ),
        _buildControlIndicator(),
      ],
    );
  }

  void _handleTap(TapDownDetails details) {
    final command = RemoteCommand.touch(
      x: details.localPosition.dx,
      y: details.localPosition.dy,
      action: TouchAction.tap,
      timestamp: DateTime.now(),
    );

    _sendCommand(command);
  }

  void _handleLongPress(LongPressStartDetails details) {
    final command = RemoteCommand.touch(
      x: details.localPosition.dx,
      y: details.localPosition.dy,
      action: TouchAction.longPress,
      timestamp: DateTime.now(),
    );

    _sendCommand(command);
  }

  Offset? _panStartPosition;

  void _handlePanStart(DragStartDetails details) {
    _panStartPosition = details.localPosition;
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    // Could show swipe preview here
  }

  void _handlePanEnd(DragEndDetails details) {
    if (_panStartPosition == null) return;

    // Calculate swipe
    final start = _panStartPosition!;
    final current = details.localPosition ?? start;

    final command = RemoteCommand.touch(
      x: start.dx,
      y: start.dy,
      action: TouchAction.swipe,
      timestamp: DateTime.now(),
      endX: current.dx,
      endY: current.dy,
    );

    _sendCommand(command);
    _panStartPosition = null;
  }

  void _sendCommand(RemoteCommand command) {
    widget.onCommand?.call(command);
    _controlService.sendCommand(command);
  }

  Widget _buildControlIndicator() {
    return Positioned(
      top: 50,
      right: 20,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.red.withOpacity(0.8),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'REMOTE CONTROL',
              style: TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TouchVisualizePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Draw touch visualization if needed
    // This could show touch points or gestures
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}
