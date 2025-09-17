import 'package:flutter/material.dart';
import 'dart:async';

import '../../models/session.dart';
import '../../services/supabase_service.dart';

class ActiveSession extends StatefulWidget {
  final RemoteSession session;

  const ActiveSession({super.key, required this.session});

  @override
  State<ActiveSession> createState() => _ActiveSessionState();
}

class _ActiveSessionState extends State<ActiveSession> {
  late RemoteSession _session;
  final SupabaseService _supabaseService = SupabaseService();
  Timer? _sessionTimer;
  String _sessionDuration = '00:00:00';

  @override
  void initState() {
    super.initState();
    _session = widget.session;
    _startSessionTimer();
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    super.dispose();
  }

  void _startSessionTimer() {
    _sessionTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _sessionDuration = _formatDuration(_session.duration);
        });
      }
    });
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  Future<void> _updateSessionStatus(SessionStatus newStatus) async {
    try {
      await _supabaseService.updateSessionStatus(_session.sessionId, newStatus);
      setState(() {
        _session = _session.copyWith(status: newStatus);
      });

      await _supabaseService.logAuditEvent(
        action: 'session_status_changed',
        deviceId: _supabaseService.currentDevice?.deviceId ?? 'unknown',
        sessionId: _session.sessionId,
        details: {
          'old_status': _session.status.name,
          'new_status': newStatus.name,
        },
      );
    } catch (e) {
      _showSnackBar('Error updating session: $e');
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _showEndSessionDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('End Session'),
        content: const Text('Are you sure you want to end this session?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              _updateSessionStatus(SessionStatus.ended);
              Navigator.of(context).pop();
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('End Session'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Session: ${_session.displayType}'),
        backgroundColor: _getStatusColor(_session.status),
        actions: [
          if (_session.isActive)
            IconButton(
              icon: const Icon(Icons.pause),
              onPressed: () => _updateSessionStatus(SessionStatus.paused),
              tooltip: 'Pause Session',
            ),
          if (_session.status == SessionStatus.paused)
            IconButton(
              icon: const Icon(Icons.play_arrow),
              onPressed: () => _updateSessionStatus(SessionStatus.active),
              tooltip: 'Resume Session',
            ),
          IconButton(
            icon: const Icon(Icons.stop),
            onPressed: _showEndSessionDialog,
            tooltip: 'End Session',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSessionHeader(),
            const SizedBox(height: 24),
            _buildSessionControls(),
            const SizedBox(height: 24),
            _buildSessionDetails(),
            const SizedBox(height: 24),
            _buildActiveIndicators(),
          ],
        ),
      ),
    );
  }

  Widget _buildSessionHeader() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _getStatusColor(_session.status),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _getSessionIcon(_session.sessionType),
                    color: Colors.white,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _session.displayType,
                        style:
                            Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Status: ${_session.status.name.toUpperCase()}',
                        style: TextStyle(
                          color: _getStatusColor(_session.status),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Column(
                  children: [
                    Text(
                      _sessionDuration,
                      style:
                          Theme.of(context).textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                fontFamily: 'monospace',
                              ),
                    ),
                    const Text('Duration',
                        style: TextStyle(color: Colors.grey)),
                  ],
                ),
                Column(
                  children: [
                    Text(
                      _session.sessionId.substring(8, 16).toUpperCase(),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            fontFamily: 'monospace',
                          ),
                    ),
                    const Text('Session ID',
                        style: TextStyle(color: Colors.grey)),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSessionControls() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Session Controls',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _session.isActive
                        ? () => _updateSessionStatus(SessionStatus.paused)
                        : _session.status == SessionStatus.paused
                            ? () => _updateSessionStatus(SessionStatus.active)
                            : _session.canStart
                                ? () =>
                                    _updateSessionStatus(SessionStatus.active)
                                : null,
                    icon: Icon(
                        _session.isActive ? Icons.pause : Icons.play_arrow),
                    label: Text(_session.isActive ? 'Pause' : 'Resume'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _showEndSessionDialog,
                    icon: const Icon(Icons.stop),
                    label: const Text('End'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSessionDetails() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Session Details',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
            _buildDetailRow('Session Type', _session.displayType),
            _buildDetailRow('Admin Device',
                _session.adminDeviceId.substring(0, 12) + '...'),
            _buildDetailRow('Agent Device',
                _session.agentDeviceId.substring(0, 12) + '...'),
            _buildDetailRow('Created At', _formatDateTime(_session.createdAt)),
            if (_session.startedAt != null)
              _buildDetailRow(
                  'Started At', _formatDateTime(_session.startedAt!)),
            if (_session.endedAt != null)
              _buildDetailRow('Ended At', _formatDateTime(_session.endedAt!)),
            _buildDetailRow(
                'Last Activity', _formatDateTime(_session.lastActivity)),
            if (_session.errorMessage != null)
              _buildDetailRow('Error', _session.errorMessage!, isError: true),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {bool isError = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(
                  fontWeight: FontWeight.w500, color: Colors.grey),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: isError ? Colors.red : null,
                fontWeight: isError ? FontWeight.bold : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveIndicators() {
    if (!_session.isActive) return const SizedBox.shrink();

    return Card(
      color: Colors.green[50],
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.radio_button_checked, color: Colors.green[600]),
                const SizedBox(width: 8),
                Text(
                  'Session Active',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.green[700],
                      ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('🔒 All communications are end-to-end encrypted'),
            const SizedBox(height: 8),
            const Text('👁️ This session is visible in the notification bar'),
            const SizedBox(height: 8),
            const Text(
                '📱 The remote device has access to requested permissions'),
            const SizedBox(height: 8),
            Text(
                '⏰ Session will timeout after ${_session.settings['session_timeout'] ?? 30} minutes of inactivity'),
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(SessionStatus status) {
    switch (status) {
      case SessionStatus.pending:
        return Colors.orange;
      case SessionStatus.active:
        return Colors.green;
      case SessionStatus.paused:
        return Colors.blue;
      case SessionStatus.ended:
        return Colors.grey;
      case SessionStatus.error:
        return Colors.red;
    }
  }

  IconData _getSessionIcon(String sessionType) {
    switch (sessionType) {
      case SessionTypes.cameraStream:
        return Icons.videocam;
      case SessionTypes.screenShare:
        return Icons.screen_share;
      case SessionTypes.fileAccess:
        return Icons.folder;
      case SessionTypes.fullControl:
        return Icons.control_camera;
      default:
        return Icons.devices;
    }
  }

  String _formatDateTime(DateTime dateTime) {
    return '${dateTime.day}/${dateTime.month}/${dateTime.year} '
        '${dateTime.hour.toString().padLeft(2, '0')}:'
        '${dateTime.minute.toString().padLeft(2, '0')}';
  }
}
