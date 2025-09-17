import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/google_auth_service.dart';
import '../core/permissions.dart';
import '../services/permission_monitor_service.dart';
import 'agent/permission_setup.dart';
import 'user/user_dashboard.dart';

class PermissionAwareDashboard extends StatefulWidget {
  const PermissionAwareDashboard({super.key});

  @override
  State<PermissionAwareDashboard> createState() =>
      _PermissionAwareDashboardState();
}

class _PermissionAwareDashboardState extends State<PermissionAwareDashboard> {
  final PermissionManager _permissionManager = PermissionManager();
  bool _isLoading = true;
  bool _permissionsGranted = false;
  bool _setupCompleted = false;
  PermissionSummary? _permissionSummary;

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    setState(() => _isLoading = true);

    await _permissionManager.initialize();

    // Start permission monitoring
    await PermissionMonitorService.startMonitoring();

    // Check if setup was completed before
    final setupCompleted =
        await _permissionManager.isPermissionSetupCompleted();

    // Check current permissions
    final summary = await _permissionManager.getPermissionSummary();

    // Check if we need to force permission check
    final forceCheck = await _permissionManager.shouldForcePermissionCheck();

    setState(() {
      _setupCompleted = setupCompleted && !forceCheck;
      _permissionsGranted = summary.allRequired;
      _permissionSummary = summary;
      _isLoading = false;
    });

    // Clear force check flag if it was set
    if (forceCheck) {
      await _permissionManager.clearForcePermissionCheck();
    }
  }

  Future<void> _completeSetup() async {
    await _permissionManager.markPermissionSetupCompleted();
    await _initializeApp(); // Refresh state
  }

  Future<void> _skipSetup() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Skip Permission Setup'),
        content: const Text(
            'Some app features may not work properly without required permissions. '
            'You can grant permissions later in Settings.\n\n'
            'Continue anyway?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Skip'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _completeSetup();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    // If setup not completed or permissions not granted, show setup screen
    if (!_setupCompleted || !_permissionsGranted) {
      return _buildPermissionSetupScreen();
    }

    // Otherwise show normal user dashboard
    return const UserDashboard();
  }

  Widget _buildPermissionSetupScreen() {
    return Scaffold(
      appBar: AppBar(
        title: const Text('App Setup'),
        actions: [
          if (!_setupCompleted)
            TextButton(
              onPressed: _skipSetup,
              child: const Text('Skip'),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Welcome Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(Icons.security,
                        size: 64, color: Theme.of(context).colorScheme.primary),
                    const SizedBox(height: 16),
                    Text(
                      _setupCompleted
                          ? 'Permissions Updated'
                          : 'Welcome to Tarang',
                      style: const TextStyle(
                          fontSize: 24, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _setupCompleted
                          ? 'Some permissions have changed and need to be updated for the app to work properly.'
                          : 'To provide remote access features, Tarang needs certain permissions. '
                              'This is a one-time setup that ensures the app works correctly.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Permission Status Card
            if (_permissionSummary != null) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _permissionSummary!.allRequired
                                ? Icons.check_circle
                                : Icons.warning,
                            color: _permissionSummary!.allRequired
                                ? Colors.green
                                : Colors.orange,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Permission Status',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      LinearProgressIndicator(
                        value: _permissionSummary!.completionRatio,
                        backgroundColor: Colors.grey[300],
                        valueColor: AlwaysStoppedAnimation<Color>(
                          _permissionSummary!.allRequired
                              ? Colors.green
                              : Colors.orange,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${_permissionSummary!.grantedCount}/${_permissionSummary!.totalCount} permissions granted',
                      ),
                      if (_permissionSummary!.hasIssues) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.orange[50],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.orange[200]!),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.info,
                                  color: Colors.orange[700], size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${_permissionSummary!.denied.length} permissions need to be granted, '
                                  '${_permissionSummary!.permanentlyDenied.length} require manual setup',
                                  style: TextStyle(color: Colors.orange[700]),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],

            // Action Buttons
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context)
                      .push(
                    MaterialPageRoute(builder: (_) => const PermissionSetup()),
                  )
                      .then((_) async {
                    await _initializeApp();
                    if (_permissionsGranted && !_setupCompleted) {
                      await _completeSetup();
                    }
                  });
                },
                icon: const Icon(Icons.security),
                label: Text(_setupCompleted
                    ? 'Update Permissions'
                    : 'Setup Permissions'),
              ),
            ),

            if (_setupCompleted && _permissionsGranted) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => const UserDashboard()),
                    );
                  },
                  icon: const Icon(Icons.arrow_forward),
                  label: const Text('Continue to App'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            ],

            const SizedBox(height: 32),

            // Help Text
            Text(
              'Need help? Tap "Skip" to continue without full permissions, '
              'but some features may not work properly.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey[600],
                  ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
