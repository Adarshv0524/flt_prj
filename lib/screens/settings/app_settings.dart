import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/permissions.dart';
import '../agent/permission_setup.dart';

class AppSettings extends StatefulWidget {
  const AppSettings({super.key});

  @override
  State<AppSettings> createState() => _AppSettingsState();
}

class _AppSettingsState extends State<AppSettings> {
  final PermissionManager _permissionManager = PermissionManager();
  bool _notificationsEnabled = true;
  bool _backgroundSyncEnabled = true;
  bool _autoPermissionCheck = true;
  PermissionSummary? _permissionSummary;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _loadPermissionStatus();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _notificationsEnabled = prefs.getBool('notifications_enabled') ?? true;
      _backgroundSyncEnabled = prefs.getBool('background_sync_enabled') ?? true;
      _autoPermissionCheck = prefs.getBool('auto_permission_check') ?? true;
      _isLoading = false;
    });
  }

  Future<void> _loadPermissionStatus() async {
    await _permissionManager.initialize();
    final summary = await _permissionManager.getPermissionSummary();
    setState(() => _permissionSummary = summary);
  }

  Future<void> _saveSetting(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  Future<void> _resetAllPermissions() async {
    final confirmed = await _showConfirmationDialog(
      'Reset All Permissions',
      'This will clear all permission settings and require you to grant them again when needed. Continue?',
    );

    if (confirmed) {
      try {
        await _permissionManager.resetAllPermissions();
        await _loadPermissionStatus();
        _showSnackBar(
            'All permissions have been reset. You will be asked to grant them again when needed.');
      } catch (e) {
        _showSnackBar('Error resetting permissions: $e');
      }
    }
  }

  Future<void> _clearAppData() async {
    final confirmed = await _showConfirmationDialog(
      'Clear All App Data',
      'This will reset the app to its initial state, clearing all settings and data. This cannot be undone. Continue?',
    );

    if (confirmed) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.clear();
        await _permissionManager.resetAllPermissions();
        _showSnackBar('App data cleared. Please restart the app.');
      } catch (e) {
        _showSnackBar('Error clearing app data: $e');
      }
    }
  }

  Future<bool> _showConfirmationDialog(String title, String content) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: Text(content),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text('Confirm'),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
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
        title: const Text('App Settings'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildPermissionSection(),
            const SizedBox(height: 24),
            _buildAppBehaviorSection(),
            const SizedBox(height: 24),
            _buildPrivacySection(),
            const SizedBox(height: 24),
            _buildTroubleshootingSection(),
            const SizedBox(height: 24),
            _buildAboutSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildPermissionSection() {
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: Icon(Icons.security,
                color: Theme.of(context).colorScheme.primary),
            title: const Text('Permissions'),
            subtitle: Text(_permissionSummary?.allRequired == true
                ? 'All required permissions granted'
                : 'Some permissions need attention'),
            trailing: Icon(Icons.arrow_forward_ios),
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const PermissionSetup())),
          ),
          const Divider(height: 1),
          ListTile(
            leading: Icon(Icons.refresh, color: Colors.orange),
            title: const Text('Reset Permissions'),
            subtitle: const Text('Clear all permission settings'),
            onTap: _resetAllPermissions,
          ),
          if (_permissionSummary != null) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  LinearProgressIndicator(
                    value: _permissionSummary!.completionRatio,
                    backgroundColor: Colors.grey[300],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_permissionSummary!.grantedCount}/${_permissionSummary!.totalCount} permissions granted',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAppBehaviorSection() {
    return Card(
      child: Column(
        children: [
          ListTile(
            leading:
                Icon(Icons.tune, color: Theme.of(context).colorScheme.primary),
            title: const Text('App Behavior'),
          ),
          SwitchListTile(
            title: const Text('Notifications'),
            subtitle: const Text('Allow app to show notifications'),
            value: _notificationsEnabled,
            onChanged: (value) {
              setState(() => _notificationsEnabled = value);
              _saveSetting('notifications_enabled', value);
            },
          ),
          SwitchListTile(
            title: const Text('Background Sync'),
            subtitle: const Text('Keep app data synchronized in background'),
            value: _backgroundSyncEnabled,
            onChanged: (value) {
              setState(() => _backgroundSyncEnabled = value);
              _saveSetting('background_sync_enabled', value);
            },
          ),
          SwitchListTile(
            title: const Text('Auto Permission Check'),
            subtitle:
                const Text('Automatically check permissions on app start'),
            value: _autoPermissionCheck,
            onChanged: (value) {
              setState(() => _autoPermissionCheck = value);
              _saveSetting('auto_permission_check', value);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPrivacySection() {
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: Icon(Icons.privacy_tip,
                color: Theme.of(context).colorScheme.primary),
            title: const Text('Privacy & Security'),
          ),
          ListTile(
            title: const Text('Data Collection'),
            subtitle:
                const Text('View what data is collected and how it\'s used'),
            trailing: const Icon(Icons.arrow_forward_ios),
            onTap: () => _showDataCollectionInfo(),
          ),
          ListTile(
            title: const Text('Security Settings'),
            subtitle: const Text('Manage encryption and security options'),
            trailing: const Icon(Icons.arrow_forward_ios),
            onTap: () => _showSecuritySettings(),
          ),
        ],
      ),
    );
  }

  Widget _buildTroubleshootingSection() {
    return Card(
      child: Column(
        children: [
          ListTile(
            leading:
                Icon(Icons.build, color: Theme.of(context).colorScheme.primary),
            title: const Text('Troubleshooting'),
          ),
          ListTile(
            title: const Text('Open System Settings'),
            subtitle: const Text('Manually configure app permissions'),
            trailing: const Icon(Icons.open_in_new),
            onTap: () => openAppSettings(),
          ),
          ListTile(
            title: const Text('Clear App Data'),
            subtitle: const Text('Reset app to initial state'),
            trailing: Icon(Icons.warning, color: Colors.red),
            onTap: _clearAppData,
          ),
        ],
      ),
    );
  }

  Widget _buildAboutSection() {
    return Card(
      child: Column(
        children: [
          ListTile(
            leading:
                Icon(Icons.info, color: Theme.of(context).colorScheme.primary),
            title: const Text('About'),
          ),
          ListTile(
            title: const Text('Version'),
            subtitle: const Text('1.0.0+1'),
          ),
          ListTile(
            title: const Text('Developer Mode'),
            subtitle: const Text('Tap 7 times to access admin panel'),
          ),
        ],
      ),
    );
  }

  void _showDataCollectionInfo() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Data Collection'),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Tarang collects the following data:',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              SizedBox(height: 16),
              Text('• Device information (model, OS version, capabilities)'),
              Text('• Permission status (for functionality)'),
              Text('• Session logs (for audit purposes)'),
              Text('• User authentication data (Google account)'),
              SizedBox(height: 16),
              Text('All data is encrypted and stored securely.'),
              Text('No personal data is shared with third parties.'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showSecuritySettings() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Security Settings'),
        content: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('🔒 End-to-end encryption enabled'),
            SizedBox(height: 8),
            Text('🛡️ RSA 2048-bit key encryption'),
            SizedBox(height: 8),
            Text('🔐 AES 256-bit session encryption'),
            SizedBox(height: 8),
            Text('📝 All sessions are logged and auditable'),
            SizedBox(height: 16),
            Text(
                'Security features are automatically managed and cannot be disabled.',
                style: TextStyle(fontStyle: FontStyle.italic)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
