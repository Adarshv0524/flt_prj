// lib/services/connection_manager_service.dart
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/session.dart';
import 'webrtc_service.dart';
import 'supabase_service.dart';
import 'notification_service.dart';

class ConnectionManagerService extends ChangeNotifier {
  late WebRTCService _webRTCService;
  late SupabaseService _supabaseService;
  late NotificationService _notificationService;

  bool _isConnected = false;
  RemoteSession? _currentSession;
  RealtimeChannel? _sessionSubscription;

  final StreamController<RemoteSession> _sessionRequestController =
      StreamController.broadcast();

  // Getters
  bool get isConnected => _isConnected;
  WebRTCService get webRTCService => _webRTCService;
  RemoteSession? get currentSession => _currentSession;
  Stream<RemoteSession> get onSessionRequest =>
      _sessionRequestController.stream;

  // Initialize the service
  Future<void> initialize() async {
    _webRTCService = WebRTCService(this);
    _supabaseService = SupabaseService();
    _notificationService = NotificationService();

    await _webRTCService.initialize();
  }

  // Initialize real-time session listening
  Future<void> initializeSessionListening() async {
    final currentDevice = _supabaseService.currentDevice;
    if (currentDevice == null) return;

    try {
      _sessionSubscription = Supabase.instance.client
          .channel('sessions')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'sessions',
            callback: (payload) {
              final session = RemoteSession.fromJson(payload.newRecord);
              if (session.agentDeviceId == currentDevice.deviceId) {
                _handleNewSession(session);
              }
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('Session listening initialization error: $e');
    }
  }

  // Handle new session request
  Future<void> _handleNewSession(RemoteSession session) async {
    _currentSession = session;

    if (session.status == SessionStatus.pending) {
      _sessionRequestController.add(session);
    }
  }

  // Respond to session request
  Future<void> respondToSessionRequest(String sessionId, bool accepted) async {
    if (_currentSession?.sessionId == sessionId) {
      try {
        if (accepted) {
          await _supabaseService.updateSessionStatus(
              sessionId, SessionStatus.active);
          await _startAgentSession();
          _isConnected = true;
        } else {
          await _supabaseService.updateSessionStatus(
              sessionId, SessionStatus.ended);
          _currentSession = null;
        }
        notifyListeners();
      } catch (e) {
        debugPrint('Session response error: $e');
      }
    }
  }

  // Start session for agent
  Future<void> _startAgentSession() async {
    try {
      // **FIXED**: Call the renamed method.
      await _webRTCService.initializePeerConnection();
      await _webRTCService.startAgentStreaming();

      await _notificationService.showSessionStartedNotification(
        adminName: 'Admin',
        sessionType: _currentSession!.displayType,
      );
    } catch (e) {
      debugPrint('Agent session start error: $e');
    }
  }

  // Admin starts remote session
  Future<bool> startRemoteSession(RemoteSession session) async {
    try {
      _currentSession = session;
      // **FIXED**: Call the renamed method.
      await _webRTCService.initializePeerConnection();
      await _webRTCService.startAdminSession();
      _isConnected = true;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Remote session start error: $e');
      _currentSession = null;
      _isConnected = false;
      notifyListeners();
      return false;
    }
  }

  // End session
  Future<void> endSession() async {
    if (_currentSession != null) {
      try {
        await _supabaseService.updateSessionStatus(
            _currentSession!.sessionId, SessionStatus.ended);
        await _notificationService.showSessionEndedNotification();
        await _webRTCService.close();

        _currentSession = null;
        _isConnected = false;
        notifyListeners();
      } catch (e) {
        debugPrint('End session error: $e');
      }
    }
  }

  // Send WebRTC message
  void sendWebRTCMessage(Map<String, dynamic> data) {
    if (_currentSession != null) {
      debugPrint('Sending WebRTC message: ${data['type']}');
      // In real implementation, send via Supabase realtime or direct WebRTC
    }
  }

  @override
  void dispose() {
    _sessionSubscription?.unsubscribe();
    _sessionRequestController.close();
    _webRTCService.dispose();
    endSession();
    super.dispose();
  }
}
