import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../services/supabase_service.dart';
import '../../core/permissions.dart';
import '../../models/session.dart';
import '../../widgets/permission_card.dart';
import 'permission_setup.dart';
import 'active_session.dart';
import '../../services/connection_manager_service.dart';
import '../../widgets/session_request_dialog.dart';

import 'package:flutter/foundation.dart'; // Required for kDebugMode
import '../admin/admin_login.dart'; // To navigate to the login screen

class AgentDashboard extends StatefulWidget {
  const AgentDashboard({super.key});

  @override
  State<AgentDashboard> createState() => _AgentDashboardState();
}

class _AgentDashboardState extends State<AgentDashboard> {
  final PermissionManager _permissionManager = PermissionManager();
  final SupabaseService _supabaseService = SupabaseService();
  late final ConnectionManagerService _connectionManager;
  StreamSubscription? _sessionRequestSubscription;

  List<RemoteSession> _activeSessions = [];
  bool _isLoading = true;
  PermissionSummary? _permissionSummary;

  @override
  void initState() {
    super.initState();
    _connectionManager = context.read<ConnectionManagerService>();
    _initializeServices();
    _listenForSessionRequests();
  }

  @override
  void dispose() {
    _sessionRequestSubscription?.cancel();
    super.dispose();
  }

  void _listenForSessionRequests() {
    _sessionRequestSubscription =
        _connectionManager.onSessionRequest.listen((session) {
      if (mounted) {
        _showSessionRequestDialog(session);
      }
    });
  }

  Future<void> _initializeServices() async {
    try {
      await _permissionManager.initialize();
      await _supabaseService.initialize();
      await _connectionManager.initializeSessionListening();
      await _loadPermissions();

      // Get a summary of the current permission status.
      final summary = await _permissionManager.getPermissionSummary();

      // If not all required permissions are granted, navigate to the setup screen.
      if (!summary.allRequired) {
        if (mounted) {
          // Use pushReplacement to prevent the user from navigating back to a partially initialized screen.
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => PermissionSetup()),
          );
        }
        // Stop further execution since permissions are missing.
        return;
      }

      // Continue with initialization only if permissions are granted.
      await _loadActiveSessions();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Initialization error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loadPermissions() async {
    final summary = await _permissionManager.getPermissionSummary();
    if (mounted) {
      setState(() => _permissionSummary = summary);
    }
  }

  Future<void> _loadActiveSessions() async {
    final sessions = await _supabaseService.getActiveSessions();
    if (mounted) {
      setState(() => _activeSessions = sessions);
    }
  }

  void _navigateToPermissionSetup() {
    Navigator.of(context)
        .push(
          MaterialPageRoute(builder: (_) => const PermissionSetup()),
        )
        .then((_) => _loadPermissions());
  }

  void _navigateToActiveSession(RemoteSession session) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ActiveSession(session: session),
      ),
    );
  }

  Future<void> _showSessionRequestDialog(RemoteSession session) async {
    final bool? accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => SessionRequestDialog(session: session),
    );
    if (accepted == true) {
      // User accepted the session
      _connectionManager.respondToSessionRequest(session.sessionId, true);

      // Update status in DB
      await _supabaseService.updateSessionStatus(
          session.sessionId, SessionStatus.active);

      // Start streaming media via WebRTC
      await _connectionManager.webRTCService.createPeerConnection();

      // Navigate to the active session screen
      _navigateToActiveSession(session.copyWith(status: SessionStatus.active));
    } else {
      // User declined or closed the dialog
      _connectionManager.respondToSessionRequest(session.sessionId, false);
      await _supabaseService.updateSessionStatus(
          session.sessionId, SessionStatus.ended);
    }
    // Refresh the dashboard to show updated session list
    _loadActiveSessions();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tarang Agent'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _loadPermissions();
              _loadActiveSessions();
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => _navigateToPermissionSetup(),
          ),
        ],
      ),
      body: Stack(
        // Wrapped with a Stack
        children: [
          RefreshIndicator(
            onRefresh: () async {
              await _loadPermissions();
              await _loadActiveSessions();
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDeviceStatus(),
                  const SizedBox(height: 24),
                  _buildPermissionStatus(),
                  const SizedBox(height: 24),
                  _buildActiveSessionsSection(),
                ],
              ),
            ),
          ),
          // --- DEVELOPMENT ONLY BUTTON ---
          if (kDebugMode)
            Positioned(
              bottom: 16,
              right: 16,
              child: FloatingActionButton.extended(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AdminLogin()),
                  );
                },
                label: const Text('Admin Panel'),
                icon: const Icon(Icons.security),
                backgroundColor: Colors.orange,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDeviceStatus() {
    final device = _supabaseService.currentDevice;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.smartphone,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Device Status',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (device != null) ...[
              _buildStatusRow(
                  'Device Name',
                  device.displayName ??
                      'Unknown'), // FIXED: Added null coalescing
              _buildStatusRow(
                  'Device ID', '${device.deviceId.substring(0, 8)}...'),
              _buildStatusRow('OS Version', device.osVersion),
              _buildStatusRow('Status', device.isOnline ? 'Online' : 'Offline'),
            ] else
              const Text('Device information not available'),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          Text(value),
        ],
      ),
    );
  }

  Widget _buildPermissionStatus() {
    if (_permissionSummary == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('Loading permissions...'),
        ),
      );
    }

    final summary = _permissionSummary!;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      summary.allRequired ? Icons.check_circle : Icons.warning,
                      color: summary.allRequired ? Colors.green : Colors.orange,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Permissions',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: _navigateToPermissionSetup,
                  child: const Text('Manage'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: summary.completionRatio,
              backgroundColor: Colors.grey[300],
              valueColor: AlwaysStoppedAnimation<Color>(
                summary.allRequired ? Colors.green : Colors.orange,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${summary.grantedCount}/${summary.totalCount} permissions granted',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (summary.hasIssues) ...[
              const SizedBox(height: 8),
              Text(
                'Some permissions need attention',
                style: TextStyle(
                  color: Colors.orange[700],
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildActiveSessionsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Active Sessions',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            if (_activeSessions.isNotEmpty)
              Chip(
                label: Text('${_activeSessions.length}'),
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (_activeSessions.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.devices_other,
                      size: 48,
                      color: Colors.grey[400],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No active sessions',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: Colors.grey[600],
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Waiting for remote connection...',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Colors.grey[500],
                          ),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          Column(
            children: _activeSessions.map((session) {
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: _getStatusColor(session.status),
                    child: Icon(
                      _getSessionIcon(session.sessionType),
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  title: Text(session.displayType),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Status: ${session.status.name.toUpperCase()}'),
                      Text('Created: ${_formatTime(session.createdAt)}'),
                    ],
                  ),
                  trailing: session.isActive
                      ? const Icon(Icons.arrow_forward_ios)
                      : null,
                  onTap: () => _navigateToActiveSession(session),
                ),
              );
            }).toList(),
          ),
      ],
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

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inHours < 1) {
      return '${difference.inMinutes} min ago';
    } else if (difference.inDays < 1) {
      return '${difference.inHours} hr ago';
    } else {
      return '${difference.inDays} days ago';
    }
  }
}
