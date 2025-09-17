import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:provider/provider.dart';
import '../../models/device_info.dart';
import '../../models/session.dart';
import '../../models/remote_command.dart';
import '../../services/connection_manager_service.dart';
import '../../services/remote_control_service.dart';
import '../../services/session_recording_service.dart';
import '../../widgets/remote_control_overlay.dart';

class EnhancedRemoteControlScreen extends StatefulWidget {
  final DeviceInfo agentDevice;
  final RemoteSession session;

  const EnhancedRemoteControlScreen({
    super.key,
    required this.agentDevice,
    required this.session,
  });

  @override
  State<EnhancedRemoteControlScreen> createState() =>
      _EnhancedRemoteControlScreenState();
}

class _EnhancedRemoteControlScreenState
    extends State<EnhancedRemoteControlScreen> {
  late final ConnectionManagerService _connectionManager;
  late final RemoteControlService _controlService;
  late final SessionRecordingService _recordingService;

  bool _isControlEnabled = false;
  bool _isRecording = false;
  bool _showControls = true;
  bool _isFullscreen = false;

  @override
  void initState() {
    super.initState();
    _connectionManager = context.read<ConnectionManagerService>();
    _controlService = RemoteControlService();
    _recordingService = SessionRecordingService();
    _initializeSession();
  }

  Future<void> _initializeSession() async {
    await _connectionManager.startRemoteSession(widget.session);
    await _controlService.initializeControl(widget.session.sessionId);
  }

  @override
  void dispose() {
    _connectionManager.endSession();
    _controlService.stopControl();
    if (_isRecording) {
      _recordingService.stopRecording();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _isFullscreen ? null : _buildAppBar(),
      body: _buildBody(),
      bottomNavigationBar: _isFullscreen ? null : _buildBottomControls(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      title: Text('${widget.agentDevice.displayName} - Enhanced Control'),
      backgroundColor: Colors.green,
      foregroundColor: Colors.white,
      actions: [
        IconButton(
          icon: Icon(_showControls ? Icons.visibility_off : Icons.visibility),
          onPressed: () {
            setState(() => _showControls = !_showControls);
          },
          tooltip: _showControls ? 'Hide Controls' : 'Show Controls',
        ),
        IconButton(
          icon: Icon(_isFullscreen ? Icons.fullscreen_exit : Icons.fullscreen),
          onPressed: () {
            setState(() => _isFullscreen = !_isFullscreen);
          },
          tooltip: _isFullscreen ? 'Exit Fullscreen' : 'Enter Fullscreen',
        ),
        IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
          tooltip: 'End Session',
        ),
      ],
    );
  }

  Widget _buildBody() {
    return Consumer<ConnectionManagerService>(
      builder: (context, manager, child) {
        final webrtcService = manager.webRTCService;

        return RemoteControlOverlay(
          isEnabled: _isControlEnabled,
          onCommand: _handleRemoteCommand,
          child: Stack(
            children: [
              // Video Stream
              Positioned.fill(
                child: Container(
                  color: Colors.black,
                  child: webrtcService.remoteStream != null
                      ? RTCVideoView(
                          webrtcService.remoteRenderer,
                          mirror: false,
                          objectFit: RTCVideoViewObjectFit
                              .RTCVideoViewObjectFitContain,
                        )
                      : const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(color: Colors.white),
                              SizedBox(height: 16),
                              Text(
                                'Connecting to device...',
                                style: TextStyle(
                                    color: Colors.white, fontSize: 16),
                              ),
                            ],
                          ),
                        ),
                ),
              ),

              // Status Overlays
              if (_showControls) ...[
                _buildStatusOverlay(),
                _buildRecordingIndicator(),
                _buildControlModeIndicator(),
              ],

              // Loading Overlay
              if (!webrtcService.isConnected) _buildLoadingOverlay(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatusOverlay() {
    return Positioned(
      top: _isFullscreen ? 50 : 16,
      left: 16,
      right: 16,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.green.withOpacity(0.9),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            const Icon(Icons.radio_button_checked,
                color: Colors.white, size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Enhanced Remote Control - ${widget.session.displayType}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecordingIndicator() {
    if (!_isRecording) return const SizedBox.shrink();

    return Positioned(
      top: _isFullscreen ? 100 : 70,
      right: 16,
      child: Consumer<SessionRecordingService>(
        builder: (context, service, child) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.red.withOpacity(0.9),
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
                  'REC',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _formatDuration(service.recordingDuration),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildControlModeIndicator() {
    if (!_isControlEnabled) return const SizedBox.shrink();

    return Positioned(
      bottom: _isFullscreen ? 20 : 80,
      right: 16,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.orange.withOpacity(0.9),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.touch_app, color: Colors.white, size: 16),
            SizedBox(width: 8),
            Text(
              'CONTROL MODE',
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

  Widget _buildLoadingOverlay() {
    return Container(
      color: Colors.black.withOpacity(0.7),
      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 16),
            Text(
              'Establishing enhanced connection...',
              style: TextStyle(color: Colors.white, fontSize: 18),
            ),
          ],
        ),
      ),
    );
  }

  Widget? _buildBottomControls() {
    if (!_showControls) return null;

    return BottomAppBar(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            // Control Toggle
            IconButton(
              icon: Icon(
                _isControlEnabled ? Icons.touch_app : Icons.touch_app_outlined,
                color: _isControlEnabled ? Colors.orange : Colors.grey,
              ),
              onPressed: _toggleControl,
              tooltip: _isControlEnabled ? 'Disable Control' : 'Enable Control',
            ),

            // Recording Toggle
            IconButton(
              icon: Icon(
                _isRecording ? Icons.stop_circle : Icons.fiber_manual_record,
                color: _isRecording ? Colors.red : Colors.grey,
              ),
              onPressed: _toggleRecording,
              tooltip: _isRecording ? 'Stop Recording' : 'Start Recording',
            ),

            // Screenshot
            IconButton(
              icon: const Icon(Icons.screenshot),
              onPressed: _takeScreenshot,
              tooltip: 'Take Screenshot',
            ),

            // System Controls
            PopupMenuButton<String>(
              icon: const Icon(Icons.keyboard),
              onSelected: _sendSystemCommand,
              itemBuilder: (context) => [
                const PopupMenuItem(
                    value: 'back',
                    child: Row(children: [
                      Icon(Icons.arrow_back),
                      SizedBox(width: 8),
                      Text('Back')
                    ])),
                const PopupMenuItem(
                    value: 'home',
                    child: Row(children: [
                      Icon(Icons.home),
                      SizedBox(width: 8),
                      Text('Home')
                    ])),
                const PopupMenuItem(
                    value: 'menu',
                    child: Row(children: [
                      Icon(Icons.menu),
                      SizedBox(width: 8),
                      Text('Menu')
                    ])),
                const PopupMenuItem(
                    value: 'power',
                    child: Row(children: [
                      Icon(Icons.power_settings_new),
                      SizedBox(width: 8),
                      Text('Power')
                    ])),
              ],
              tooltip: 'System Controls',
            ),

            // Session Info
            IconButton(
              icon: const Icon(Icons.info_outline),
              onPressed: _showSessionInfo,
              tooltip: 'Session Info',
            ),
          ],
        ),
      ),
    );
  }

  void _toggleControl() {
    setState(() {
      _isControlEnabled = !_isControlEnabled;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_isControlEnabled
            ? 'Remote control enabled - tap screen to control device'
            : 'Remote control disabled'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _toggleRecording() async {
    if (_isRecording) {
      final filePath = await _recordingService.stopRecording();
      setState(() => _isRecording = false);

      if (mounted && filePath != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Recording saved: ${filePath.split('/').last}'),
            action: SnackBarAction(
              label: 'View',
              onPressed: () => _showRecordings(),
            ),
          ),
        );
      }
    } else {
      final success = await _recordingService.startRecording(widget.session);
      if (success) {
        setState(() => _isRecording = true);

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Recording started')),
        );
      }
    }
  }

  void _takeScreenshot() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Screenshot feature will be implemented')),
    );
  }

  void _sendSystemCommand(String action) {
    final command = RemoteCommand.system(
      action: action,
      timestamp: DateTime.now(),
    );

    _controlService.sendCommand(command);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Sent $action command')),
    );
  }

  void _handleRemoteCommand(RemoteCommand command) {
    // Visual feedback for sent commands
    debugPrint(
        'Sending command: ${command.type} at (${command.x}, ${command.y})');
  }

  void _showSessionInfo() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Enhanced Session Information'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Device: ${widget.agentDevice.displayName}'),
              Text('User: ${widget.agentDevice.email}'),
              Text('Type: ${widget.session.displayType}'),
              Text(
                  'Started: ${widget.session.createdAt.toString().substring(0, 19)}'),
              Text('Status: ${widget.session.status.name.toUpperCase()}'),
              const Divider(),
              Text(
                  'Control Mode: ${_isControlEnabled ? "ENABLED" : "DISABLED"}'),
              Text('Recording: ${_isRecording ? "ACTIVE" : "INACTIVE"}'),
              if (_isRecording)
                Text(
                    'Recording Duration: ${_formatDuration(_recordingService.recordingDuration)}'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
          if (_isRecording)
            TextButton(
              onPressed: _showRecordings,
              child: const Text('View Recordings'),
            ),
        ],
      ),
    );
  }

  void _showRecordings() {
    Navigator.of(context).pop(); // Close session info dialog
    // Navigate to recordings screen
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Recordings viewer will be implemented')),
    );
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
