import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:flutter/foundation.dart'; // Add this import

import '../../services/supabase_service.dart';
import '../../utils/validators.dart';
import 'device_list.dart';

class AdminLogin extends StatefulWidget {
  const AdminLogin({super.key});

  @override
  State<AdminLogin> createState() => _AdminLoginState();
}

class _AdminLoginState extends State<AdminLogin> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _isFirstTimeSetup = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final supabaseService = context.read<SupabaseService>();

    try {
      bool success = false;

      // --- DEVELOPMENT-ONLY LOGIN ---
      // This block only runs in debug mode (e.g., `flutter run`)
      // It will be completely removed in a release build.
      if (kDebugMode) {
        if (email == 'admin@tarang.com' && password == 'TarangAdmin123!') {
          _showSnackBar('Admin access granted (Development Mode)');
          if (mounted) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const DeviceList()),
            );
          }
          return; // Exit after successful dev login
        }
      }

      // --- PRODUCTION / STANDARD LOGIN ---
      if (_isFirstTimeSetup) {
        success = await supabaseService.createAdminAccount(email, password);
        if (success) {
          _showSnackBar('Admin account created! Please sign in.');
          setState(() => _isFirstTimeSetup = false);
        } else {
          _showSnackBar(
              'Failed to create admin account. It may already exist.');
        }
      } else {
        success = await supabaseService.authenticateAdmin(email, password);
        if (success) {
          await supabaseService.logAuditEvent(
            action: 'admin_login',
            deviceId: supabaseService.currentDevice?.deviceId ?? 'unknown',
            details: {'email': email},
          );

          if (mounted) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const DeviceList()),
            );
          }
        } else {
          _showSnackBar('Invalid email or password');
        }
      }
    } catch (e) {
      _showSnackBar('Authentication error: ${e.toString()}');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _toggleSetupMode() {
    setState(() {
      _isFirstTimeSetup = !_isFirstTimeSetup;
      _formKey.currentState?.reset();
    });
  }

  void _useDefaultCredentials() {
    _emailController.text = 'admin@tarang.com';
    _passwordController.text = 'TarangAdmin123!';
  }

  void _showForgotPasswordDialog() {
    final emailController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                'Enter your admin email address to receive a password reset link.'),
            const SizedBox(height: 16),
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.email),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (emailController.text.isEmpty) return;
              final success = await context
                  .read<SupabaseService>()
                  .sendPasswordResetEmail(emailController.text.trim());

              Navigator.of(context).pop();

              if (success) {
                _showSnackBar(
                    'Password reset link sent to ${emailController.text.trim()}.');
              } else {
                _showSnackBar('Failed to send reset link. Please try again.');
              }
            },
            child: const Text('Send Link'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isFirstTimeSetup ? 'Setup Admin' : 'Admin Login'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Theme.of(context).colorScheme.primary.withOpacity(0.1),
              Theme.of(context).colorScheme.background,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Card(
                elevation: 8,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.admin_panel_settings,
                            size: 64,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(height: 24),
                          Text(
                            _isFirstTimeSetup
                                ? 'Create Admin Account'
                                : 'Admin Access',
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _isFirstTimeSetup
                                ? 'Set up your admin credentials'
                                : 'Enter your admin credentials',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: Colors.grey[600],
                                ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 32),
                          TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            decoration: InputDecoration(
                              labelText: 'Email',
                              prefixIcon: const Icon(Icons.email),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            validator: Validators.email,
                            enabled: !_isLoading,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_off
                                      : Icons.visibility,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _obscurePassword = !_obscurePassword;
                                  });
                                },
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            validator: _isFirstTimeSetup
                                ? Validators.strongPassword
                                : Validators.required,
                            enabled: !_isLoading,
                          ),
                          if (!_isFirstTimeSetup) ...[
                            const SizedBox(height: 16),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.blue[50],
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.blue[200]!),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.info,
                                          color: Colors.blue[600], size: 20),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Development Mode',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.blue[700],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Default credentials:',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                  const Text(
                                    'Email: admin@tarang.com',
                                    style: TextStyle(
                                        fontSize: 12, fontFamily: 'monospace'),
                                  ),
                                  const Text(
                                    'Password: TarangAdmin123!',
                                    style: TextStyle(
                                        fontSize: 12, fontFamily: 'monospace'),
                                  ),
                                  const SizedBox(height: 8),
                                  TextButton(
                                    onPressed: _useDefaultCredentials,
                                    child:
                                        const Text('Use Default Credentials'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (_isFirstTimeSetup) ...[
                            const SizedBox(height: 12),
                            Text(
                              'Password must be at least 8 characters with uppercase, lowercase, number, and special character',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: Colors.grey[600],
                                  ),
                            ),
                          ],
                          const SizedBox(height: 32),
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              onPressed: _isLoading ? null : _handleSubmit,
                              style: ElevatedButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: _isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(
                                      _isFirstTimeSetup
                                          ? 'Create Account'
                                          : 'Sign In',
                                      style: const TextStyle(fontSize: 16),
                                    ),
                            ),
                          ),
                          // FORGOT PASSWORD BUTTON ADDED HERE
                          TextButton(
                            onPressed: _isLoading
                                ? null
                                : () {
                                    _showForgotPasswordDialog();
                                  },
                            child: const Text('Forgot Password?'),
                          ),
                          const SizedBox(height: 16),
                          TextButton(
                            onPressed: _isLoading ? null : _toggleSetupMode,
                            child: Text(
                              _isFirstTimeSetup
                                  ? 'Already have an account? Sign In'
                                  : 'First time setup? Create Account',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
