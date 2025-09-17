import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/permissions.dart';
import '../../utils/platform_channel.dart'; // CORRECTED PATH
import '../../widgets/permission_card.dart';

class PermissionSetup extends StatefulWidget {
  const PermissionSetup({super.key});

  @override
  State<PermissionSetup> createState() => _PermissionSetupState();
}

class _PermissionSetupState extends State<PermissionSetup> {
  final PermissionManager _permissionManager = PermissionManager();

  Map<Permission, PermissionStatus> _permissionStatuses = {};
  bool _isLoading = true;
  bool _isRequesting = false;

  @override
  void initState() {
    super.initState();
    _loadPermissions();
  }

  Future<void> _loadPermissions() async {
    setState(() => _isLoading = true);

    try {
      await _permissionManager.initialize();
      final allPermissions = [
        ..._permissionManager.requiredPermissions,
        ..._permissionManager.optionalPermissions,
      ];

      final statuses =
          await _permissionManager.checkPermissions(allPermissions);
      setState(() => _permissionStatuses = statuses);
      await _checkPlatformPermissions();
    } catch (e) {
      _showSnackBar('Error loading permissions: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _requestPermission(Permission permission) async {
    setState(() => _isRequesting = true);

    try {
      final status = await _permissionManager.requestPermission(
        permission,
        rationale: _permissionManager.getPermissionDescription(permission),
      );

      setState(() {
        _permissionStatuses[permission] = status;
      });

      if (status.isGranted) {
        _showSnackBar(
            '${permission.toString().split('.').last} permission granted');
      } else if (status.isPermanentlyDenied) {
        _showPermanentlyDeniedDialog(permission);
      } else {
        _showSnackBar(
            '${permission.toString().split('.').last} permission denied');
      }
    } catch (e) {
      _showSnackBar('Error requesting permission: $e');
    } finally {
      setState(() => _isRequesting = false);
    }
  }

  Future<void> _requestAllRequired() async {
    setState(() => _isRequesting = true);

    try {
      final statuses = await _permissionManager.requestPermissions(
        _permissionManager.requiredPermissions,
      );

      setState(() => _permissionStatuses.addAll(statuses));

      final granted = statuses.values.where((s) => s.isGranted).length;
      final total = statuses.length;

      _showSnackBar('$granted of $total required permissions granted');
    } catch (e) {
      _showSnackBar('Error requesting permissions: $e');
    } finally {
      setState(() => _isRequesting = false);
    }
  }

  // NEW: Check platform-specific permissions
  Future<void> _checkPlatformPermissions() async {
    // Check screen capture permission
    final screenInfo = await PlatformChannel.getScreenInfo();
    debugPrint('Screen info: $screenInfo');

    // Check accessibility service status
    final accessibilityEnabled =
        await PlatformChannel.isAccessibilityServiceEnabled();
    setState(() {
      // Update UI to show platform permission status
    });
  }

  // NEW: Request screen capture permission
  Future<void> _requestScreenCapture() async {
    final granted = await PlatformChannel.requestScreenCapturePermission();
    if (granted) {
      _showSnackBar('Screen capture permission granted');
    } else {
      _showSnackBar('Screen capture permission denied');
    }
  }

  // NEW: Setup accessibility service
  Future<void> _setupAccessibilityService() async {
    final isEnabled = await PlatformChannel.isAccessibilityServiceEnabled();
    if (!isEnabled) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Accessibility Service Required'),
          content: const Text(
              'To enable remote control features, please enable the Tarang Accessibility Service in Settings.\n\n'
              'This allows secure remote access to your device through admin connections.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                PlatformChannel.openAccessibilitySettings();
              },
              child: const Text('Open Settings'),
            ),
          ],
        ),
      );
    }
  }

  void _showPermanentlyDeniedDialog(Permission permission) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Permission Required'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'The ${permission.toString().split('.').last} permission has been permanently denied.',
            ),
            const SizedBox(height: 16),
            Text(_permissionManager.getPermissionDescription(permission)),
            const SizedBox(height: 16),
            const Text(
              'Please enable it in the app settings to use this feature.',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              openAppSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Permission Setup'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _isLoading ? null : _loadPermissions,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildOverallStatus(),
                  const SizedBox(height: 24),
                  _buildRequiredPermissions(),
                  const SizedBox(height: 24),
                  _buildOptionalPermissions(),
                  const SizedBox(height: 24),
                  _buildTroubleshootingTips(),
                ],
              ),
            ),
    );
  }

  Widget _buildOverallStatus() {
    final required = _permissionManager.requiredPermissions;
    final grantedRequired = required
        .where((p) => _permissionStatuses[p]?.isGranted ?? false)
        .length;
    final progress =
        required.isNotEmpty ? grantedRequired / required.length : 0.0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  progress == 1.0 ? Icons.check_circle : Icons.info,
                  color: progress == 1.0 ? Colors.green : Colors.orange,
                ),
                const SizedBox(width: 8),
                Text(
                  'Permission Status',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: progress,
              backgroundColor: Colors.grey[300],
              valueColor: AlwaysStoppedAnimation<Color>(
                progress == 1.0 ? Colors.green : Colors.orange,
              ),
            ),
            const SizedBox(height: 8),
            Text(
                '$grantedRequired of ${required.length} required permissions granted'),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isRequesting ? null : _requestAllRequired,
                child: _isRequesting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Grant All Required'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRequiredPermissions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Required Permissions',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 8),
        const Text(
          'These permissions are essential for Tarang to function properly.',
          style: TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 16),
        Column(
          children: _permissionManager.requiredPermissions.map((permission) {
            return PermissionCard(
              permission: permission,
              status:
                  _permissionStatuses[permission] ?? PermissionStatus.denied,
              onRequest: () => _requestPermission(permission),
              isRequired: true,
              isRequesting: _isRequesting,
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildOptionalPermissions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Optional Permissions',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 8),
        const Text(
          'These permissions enable additional features but are not required.',
          style: TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 16),
        Column(
          children: _permissionManager.optionalPermissions.map((permission) {
            return PermissionCard(
              permission: permission,
              status:
                  _permissionStatuses[permission] ?? PermissionStatus.denied,
              onRequest: () => _requestPermission(permission),
              isRequired: false,
              isRequesting: _isRequesting,
            );
          }).toList(),
        ),
      ],
    );
  }

  // UPDATED METHOD
  Widget _buildTroubleshootingTips() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.help_outline, color: Colors.blue),
                const SizedBox(width: 8),
                Text(
                  'Advanced Setup',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Screen Capture Setup
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _requestScreenCapture,
                icon: const Icon(Icons.screen_share),
                label: const Text('Setup Screen Capture'),
              ),
            ),
            const SizedBox(height: 8),

            // Accessibility Service Setup
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _setupAccessibilityService,
                icon: const Icon(Icons.accessibility),
                label: const Text('Setup Remote Control'),
              ),
            ),
            const SizedBox(height: 16),

            const Text(
                '• If permissions are permanently denied, use "Open Settings" to grant them manually'),
            const SizedBox(height: 8),
            const Text(
                '• Screen sharing requires MediaProjection permission on first use'),
            const SizedBox(height: 8),
            const Text(
                '• Remote control requires Accessibility Service to be enabled'),
            const SizedBox(height: 8),
            const Text(
                '• Some features may require restarting the app after granting permissions'),
            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => openAppSettings(),
                child: const Text('Open App Settings'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
