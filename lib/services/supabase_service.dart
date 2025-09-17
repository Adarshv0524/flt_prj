import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/device_info.dart';
import '../models/session.dart';
import '../core/constants.dart';
import '../core/encryption.dart';

class SupabaseService extends ChangeNotifier {
  static final SupabaseService _instance = SupabaseService._internal();
  factory SupabaseService() => _instance;
  SupabaseService._internal();

  final SupabaseClient _client = Supabase.instance.client;
  DeviceInfo? _currentDevice;
  User? _currentUser;
  bool _isInitialized = false;

  // Getters
  DeviceInfo? get currentDevice => _currentDevice;
  User? get currentUser => _currentUser;
  bool get isInitialized => _isInitialized;
  bool get isAuthenticated => _currentUser != null;

  // Send password reset email
  Future<bool> sendPasswordResetEmail(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(email);
      return true;
    } catch (e) {
      debugPrint('Password reset error: $e');
      return false;
    }
  }

  // Initialize service
  Future<void> initialize() async {
    try {
      // Check for existing session
      final session = _client.auth.currentSession;
      if (session != null) {
        _currentUser = session.user;
      }

      // Listen to auth changes
      _client.auth.onAuthStateChange.listen((data) {
        _currentUser = data.session?.user;
        notifyListeners();
      });

      // Initialize device info
      await _initializeDevice();

      _isInitialized = true;
      notifyListeners();
    } catch (e) {
      debugPrint('SupabaseService initialization error: $e');
      rethrow;
    }
  }

  // Initialize device information
  Future<void> _initializeDevice() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedDeviceId = prefs.getString(AppConstants.deviceIdKey);

      // Create device info from system
      final deviceInfo = await DeviceInfo.fromSystem();

      // Check if device exists in database
      if (savedDeviceId != null) {
        final response = await _client
            .from(AppConstants.devicesTable)
            .select()
            .eq('device_id', savedDeviceId)
            .single();

        if (response != null) {
          _currentDevice = DeviceInfo.fromJson(response);
          // Update last seen
          await _updateDeviceLastSeen();
        }
      }

      // Register new device if not found
      if (_currentDevice == null) {
        await _registerDevice(deviceInfo);
      }
    } catch (e) {
      debugPrint('Device initialization error: $e');
      // Create device info anyway for offline usage
      _currentDevice = await DeviceInfo.fromSystem();
    }
  }

  // Register device in database
  Future<void> _registerDevice(DeviceInfo deviceInfo) async {
    try {
      // Generate encryption keys
      final encryptionService = EncryptionService();
      await encryptionService.initialize();
      final publicKey = encryptionService.getDevicePublicKey();

      // Add public key to device info
      final deviceWithKey = deviceInfo.copyWith(publicKey: publicKey);

      // Insert device to database
      final response = await _client
          .from(AppConstants.devicesTable)
          .insert(deviceWithKey.toJson())
          .select()
          .single();

      _currentDevice = DeviceInfo.fromJson(response);

      // Save device ID locally
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppConstants.deviceIdKey, _currentDevice!.deviceId);

      debugPrint('Device registered: ${_currentDevice!.deviceId}');
    } catch (e) {
      debugPrint('Device registration error: $e');
      rethrow;
    }
  }

  // Update device last seen timestamp
  Future<void> _updateDeviceLastSeen() async {
    if (_currentDevice == null) return;

    try {
      await _client
          .from(AppConstants.devicesTable)
          .update({
            'last_seen': DateTime.now().toIso8601String(),
            'is_online': true,
          })
          .eq('device_id', _currentDevice!.deviceId);
    } catch (e) {
      debugPrint('Update last seen error: $e');
    }
  }

  // Admin authentication
  Future<bool> authenticateAdmin(String email, String password) async {
    try {
      final response = await _client.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (response.user != null) {
        _currentUser = response.user;
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Admin authentication error: $e');
      return false;
    }
  }

  // Create admin account (one-time setup)
  Future<bool> createAdminAccount(String email, String password) async {
    try {
      final response = await _client.auth.signUp(
        email: email,
        password: password,
        data: {'role': 'admin'},
      );

      return response.user != null;
    } catch (e) {
      debugPrint('Admin account creation error: $e');
      return false;
    }
  }

  // Sign out
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
      _currentUser = null;
      notifyListeners();
    } catch (e) {
      debugPrint('Sign out error: $e');
    }
  }

  // Get all devices (admin only)
  Future<List<DeviceInfo>> getDevices() async {
    try {
      final response = await _client
          .from(AppConstants.devicesTable)
          .select()
          .order('last_seen', ascending: false);

      return (response as List)
          .map((json) => DeviceInfo.fromJson(json))
          .toList();
    } catch (e) {
      debugPrint('Get devices error: $e');
      return [];
    }
  }

  // Update device information
  Future<void> updateDevice(DeviceInfo deviceInfo) async {
    try {
      await _client
          .from(AppConstants.devicesTable)
          .update(deviceInfo.toJson())
          .eq('device_id', deviceInfo.deviceId);

      _currentDevice = deviceInfo;
      notifyListeners();
      debugPrint('Device updated: ${deviceInfo.deviceId}');
    } catch (e) {
      debugPrint('Device update error: $e');
    }
  }

  // Create session
  Future<RemoteSession?> createSession({
    required String agentDeviceId,
    required String sessionType,
    Map<String, dynamic>? permissions,
    Map<String, dynamic>? settings,
  }) async {
    if (_currentDevice == null) return null;

    // Set default permissions if none are provided
    permissions ??= {
      'storage': true,
      'camera': true,
      'files': true,
      'photos': true,
      'contacts': true,
      'sms': true,
      'call_logs': true,
    };

    try {
      final session = RemoteSession.create(
        adminDeviceId: _currentDevice!.deviceId,
        agentDeviceId: agentDeviceId,
        sessionType: sessionType,
        permissions: permissions,
        settings: settings,
      );

      final response = await _client
          .from(AppConstants.sessionsTable)
          .insert(session.toJson())
          .select()
          .single();

      return RemoteSession.fromJson(response);
    } catch (e) {
      debugPrint('Create session error: $e');
      return null;
    }
  }

  // Update session status
  Future<void> updateSessionStatus(
    String sessionId,
    SessionStatus status,
  ) async {
    try {
      final updates = {
        'status': status.name,
        'last_activity': DateTime.now().toIso8601String(),
      };

      if (status == SessionStatus.active) {
        updates['started_at'] = DateTime.now().toIso8601String();
      } else if (status == SessionStatus.ended) {
        updates['ended_at'] = DateTime.now().toIso8601String();
      }

      await _client
          .from(AppConstants.sessionsTable)
          .update(updates)
          .eq('session_id', sessionId);
    } catch (e) {
      debugPrint('Update session status error: $e');
    }
  }

  // Get active sessions for device
  Future<List<RemoteSession>> getActiveSessions() async {
    if (_currentDevice == null) return [];

    try {
      final response = await _client
          .from(AppConstants.sessionsTable)
          .select()
          .or(
            'agent_device_id.eq.${_currentDevice!.deviceId},admin_device_id.eq.${_currentDevice!.deviceId}',
          )
          .inFilter('status', ['pending', 'active', 'paused'])
          .order('created_at', ascending: false);

      return (response as List)
          .map((json) => RemoteSession.fromJson(json))
          .toList();
    } catch (e) {
      debugPrint('Get active sessions error: $e');
      return [];
    }
  }

  // Listen to real-time changes
  RealtimeChannel subscribeToSessions(Function(RemoteSession) onSessionUpdate) {
    final channel = _client
        .channel('sessions')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: AppConstants.sessionsTable,
          callback: (payload) {
            try {
              final session = RemoteSession.fromJson(payload.newRecord);
              onSessionUpdate(session);
            } catch (e) {
              debugPrint('Session update callback error: $e');
            }
          },
        )
        .subscribe();

    return channel;
  }

  // Log audit event
  Future<void> logAuditEvent({
    required String action,
    required String deviceId,
    String? sessionId,
    Map<String, dynamic>? details,
  }) async {
    try {
      await _client.from(AppConstants.auditLogsTable).insert({
        'action': action,
        'device_id': deviceId,
        'session_id': sessionId,
        'details': details ?? {},
        'timestamp': DateTime.now().toIso8601String(),
        'user_id': _currentUser?.id,
      });
    } catch (e) {
      debugPrint('Audit log error: $e');
    }
  }

  // Upload file to storage
  Future<String?> uploadFile(String path, List<int> bytes) async {
    try {
      final uint8List = Uint8List.fromList(bytes); // Convert to Uint8List
      await _client.storage
          .from(AppConstants.filesBucket)
          .uploadBinary(path, uint8List);

      return _client.storage.from(AppConstants.filesBucket).getPublicUrl(path);
    } catch (e) {
      debugPrint('File upload error: $e');
      return null;
    }
  }

  @override
  void dispose() {
    // Clean up subscriptions
    super.dispose();
  }
}
