import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/google_auth_service.dart';
import '../../services/supabase_service.dart';
import '../../services/connection_manager_service.dart';
import '../../models/session.dart';
import '../agent/active_session.dart';
import 'package:flutter/foundation.dart';
import '../admin/admin_login.dart';
import '../settings/app_settings.dart'; // ADDED

class UserDashboard extends StatefulWidget {
  const UserDashboard({super.key});

  @override
  State<UserDashboard> createState() => _UserDashboardState();
}

class _UserDashboardState extends State<UserDashboard> {
  bool _isLoading = false;
  List<RemoteSession> _activeSessions = [];

  @override
  void initState() {
    super.initState();
    _initializeServices();
  }

  Future<void> _initializeServices() async {
    final googleAuth = context.read<GoogleAuthService>();
    final supabaseService = context.read<SupabaseService>();
    final connectionManager = context.read<ConnectionManagerService>();

    await googleAuth.initialize();
    await supabaseService.initialize();
    await connectionManager
        .initializeSessionListening(); // Initialize session listening

    // If user is signed in, update device info and load sessions
    if (googleAuth.isSignedIn) {
      await _updateDeviceWithGoogleInfo();
      await _loadActiveSessions();
    }
  }

  Future<void> _handleSignIn() async {
    setState(() => _isLoading = true);

    final googleAuth = context.read<GoogleAuthService>();
    final success = await googleAuth.signIn();

    if (success && mounted) {
      await _updateDeviceWithGoogleInfo();
      await _loadActiveSessions();
      _showSnackBar('Signed in successfully! You are now visible to admins.');
    } else {
      _showSnackBar('Sign-in failed. Please try again.');
    }

    setState(() => _isLoading = false);
  }

  Future<void> _updateDeviceWithGoogleInfo() async {
    final googleAuth = context.read<GoogleAuthService>();
    final supabaseService = context.read<SupabaseService>();

    if (googleAuth.currentUser != null &&
        supabaseService.currentDevice != null) {
      final updatedDevice = supabaseService.currentDevice!.copyWith(
        googleId: googleAuth.userId,
        email: googleAuth.userEmail,
        displayName: googleAuth.userName,
        photoUrl: googleAuth.userPhotoUrl,
        isSignedIn: true,
      );

      await supabaseService.updateDevice(updatedDevice);
    }
  }

  Future<void> _loadActiveSessions() async {
    final supabaseService = context.read<SupabaseService>();
    final sessions = await supabaseService.getActiveSessions();
    setState(() => _activeSessions = sessions);
  }

  Future<void> _handleSignOut() async {
    final googleAuth = context.read<GoogleAuthService>();
    final supabaseService = context.read<SupabaseService>();

    // Update device as signed out
    if (supabaseService.currentDevice != null) {
      final updatedDevice = supabaseService.currentDevice!.copyWith(
        isSignedIn: false,
      );
      await supabaseService.updateDevice(updatedDevice);
    }

    await googleAuth.signOut();
    setState(() => _activeSessions = []);
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<GoogleAuthService>(
      builder: (context, googleAuth, child) {
        if (!googleAuth.isSignedIn) {
          return _buildSignInScreen();
        }
        return _buildSignedInScreen(googleAuth);
      },
    );
  }

  Widget _buildSignInScreen() {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Theme.of(context).colorScheme.primary,
              Theme.of(context).colorScheme.primaryContainer,
            ],
          ),
        ),
        child: Center(
          child: Card(
            margin: const EdgeInsets.all(32),
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.devices,
                      size: 64, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(height: 24),
                  const Text('Welcome to Tarang',
                      style:
                          TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  const Text(
                      'Sign in with Google to allow remote access to your device',
                      textAlign: TextAlign.center),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: _isLoading ? null : _handleSignIn,
                      icon: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.login),
                      label: const Text('Sign in with Google'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSignedInScreen(GoogleAuthService googleAuth) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tarang - Ready for Remote Access'),
        // UPDATED aCTIONS
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const AppSettings())),
            tooltip: 'Settings',
          ),
          if (kDebugMode)
            IconButton(
              icon: const Icon(Icons.admin_panel_settings),
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const AdminLogin())),
            ),
          PopupMenuButton(
            itemBuilder: (context) => [
              PopupMenuItem(
                onTap: _handleSignOut,
                child: const Row(children: [
                  Icon(Icons.logout),
                  SizedBox(width: 8),
                  Text('Sign Out')
                ]),
              ),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadActiveSessions,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // User Profile Card
              Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundImage: googleAuth.userPhotoUrl != null
                        ? NetworkImage(googleAuth.userPhotoUrl!)
                        : null,
                    child: googleAuth.userPhotoUrl == null
                        ? Text(googleAuth.userName?.substring(0, 1) ?? 'U')
                        : null,
                  ),
                  title: Text(googleAuth.userName ?? 'Unknown User'),
                  subtitle: Text(googleAuth.userEmail ?? 'No email'),
                  trailing: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.green,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Text('Online',
                        style: TextStyle(color: Colors.white, fontSize: 12)),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Status Card
              Card(
                color: Colors.green[50],
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Icon(Icons.security, size: 48, color: Colors.green[600]),
                      const SizedBox(height: 16),
                      Text('Device Ready for Remote Access',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.green[700])),
                      const SizedBox(height: 8),
                      const Text(
                          'Admins can now connect to your device remotely. All sessions are automatically logged and secured.'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Active Sessions
              _buildActiveSessionsSection(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActiveSessionsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Active Sessions',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        if (_activeSessions.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.devices_other,
                        size: 48, color: Colors.grey[400]),
                    const SizedBox(height: 16),
                    Text('No active sessions',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(color: Colors.grey[600])),
                    const SizedBox(height: 8),
                    Text('Waiting for admin connections...',
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: Colors.grey[500])),
                  ],
                ),
              ),
            ),
          )
        else
          Column(
            children: _activeSessions
                .map((session) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              session.isActive ? Colors.green : Colors.orange,
                          child: const Icon(Icons.screen_share,
                              color: Colors.white, size: 20),
                        ),
                        title: Text(session.displayType),
                        subtitle: Text(
                            'Status: ${session.status.name.toUpperCase()}'),
                        trailing: session.isActive
                            ? const Icon(Icons.arrow_forward_ios)
                            : null,
                        onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) =>
                                    ActiveSession(session: session))),
                      ),
                    ))
                .toList(),
          ),
      ],
    );
  }
}
