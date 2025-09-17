// lib/services/webrtc_service.dart
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'connection_manager_service.dart';
import 'media_capture_service.dart';

class WebRTCService extends ChangeNotifier {
  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  MediaStream? _remoteStream;
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();
  final MediaCaptureService _mediaCaptureService = MediaCaptureService();

  final ConnectionManagerService _connectionManager;

  WebRTCService(this._connectionManager);

  // Getters
  MediaStream? get localStream => _localStream;
  MediaStream? get remoteStream => _remoteStream;
  RTCVideoRenderer get localRenderer => _localRenderer;
  RTCVideoRenderer get remoteRenderer => _remoteRenderer;
  MediaCaptureService get mediaCaptureService => _mediaCaptureService;
  bool get isConnected =>
      _peerConnection?.connectionState ==
      RTCPeerConnectionState.RTCPeerConnectionStateConnected;

  // Initialize WebRTC
  Future<void> initialize() async {
    try {
      await _localRenderer.initialize();
      await _remoteRenderer.initialize();
      debugPrint('WebRTC renderers initialized');
    } catch (e) {
      debugPrint('WebRTC initialization error: $e');
    }
  }

  // **FIXED**: Renamed method to avoid conflict with the package's top-level function.
  // Create peer connection
  Future<void> initializePeerConnection() async {
    try {
      final configuration = {
        'iceServers': [
          {
            'urls': [
              'stun:stun1.l.google.com:19302',
              'stun:stun2.l.google.com:19302',
            ]
          }
        ],
        'sdpSemantics': 'unified-plan',
      };

      // Now this correctly calls the function from the flutter_webrtc package.
      _peerConnection = await createPeerConnection(configuration);
      _setupPeerConnectionListeners();

      debugPrint('PeerConnection created successfully');
    } catch (e) {
      debugPrint('Error creating peer connection: $e');
      throw Exception('Failed to create peer connection: $e');
    }
  }

  // Setup peer connection listeners
  void _setupPeerConnectionListeners() {
    _peerConnection?.onIceCandidate = (RTCIceCandidate candidate) {
      _connectionManager.sendWebRTCMessage({
        'type': 'ice_candidate',
        'candidate': candidate.toMap(),
      });
    };

    _peerConnection?.onTrack = (RTCTrackEvent event) {
      if (event.track.kind == 'video' && event.streams.isNotEmpty) {
        _remoteStream = event.streams[0];
        _remoteRenderer.srcObject = _remoteStream;
        notifyListeners();
      }
    };

    _peerConnection?.onConnectionState = (RTCPeerConnectionState state) {
      debugPrint('WebRTC Connection State: $state');
      notifyListeners();
    };
  }

  // Start streaming as agent (screen share)
  Future<void> startAgentStreaming() async {
    try {
      // Check permissions
      final cameraStatus = await Permission.camera.status;
      final micStatus = await Permission.microphone.status;

      if (!cameraStatus.isGranted || !micStatus.isGranted) {
        debugPrint('Camera or microphone permission not granted');
        return;
      }

      // Start screen capture or camera
      _localStream = await _mediaCaptureService.startScreenCapture() ??
          await _mediaCaptureService.startCameraCapture();

      if (_localStream != null) {
        _localRenderer.srcObject = _localStream;

        // Add stream to peer connection
        _localStream!.getTracks().forEach((track) {
          _peerConnection?.addTrack(track, _localStream!);
        });

        notifyListeners();
        debugPrint('Agent streaming started');
      }
    } catch (e) {
      debugPrint('Agent streaming error: $e');
    }
  }

  // Start admin session (receiving)
  Future<void> startAdminSession() async {
    try {
      // Admin doesn't need to stream, just receive
      debugPrint('Admin session started - ready to receive streams');
    } catch (e) {
      debugPrint('Admin session error: $e');
    }
  }

  // Handle WebRTC messages
  void handleWebRTCMessage(Map<String, dynamic> message) {
    final type = message['type'];

    switch (type) {
      case 'ice_candidate':
        _handleIceCandidate(message['candidate']);
        break;
      case 'offer':
        _handleOffer(message['sdp']);
        break;
      case 'answer':
        _handleAnswer(message['sdp']);
        break;
    }
  }

  void _handleIceCandidate(Map<String, dynamic> candidateMap) async {
    try {
      final candidate = RTCIceCandidate(
        candidateMap['candidate'],
        candidateMap['sdpMid'],
        candidateMap['sdpMLineIndex'],
      );
      await _peerConnection?.addCandidate(candidate);
    } catch (e) {
      debugPrint('Handle ICE candidate error: $e');
    }
  }

  void _handleOffer(String sdp) async {
    try {
      await _peerConnection?.setRemoteDescription(
        RTCSessionDescription(sdp, 'offer'),
      );

      final answer = await _peerConnection?.createAnswer();
      await _peerConnection?.setLocalDescription(answer!);

      _connectionManager.sendWebRTCMessage({
        'type': 'answer',
        'sdp': answer!.sdp,
      });
    } catch (e) {
      debugPrint('Handle offer error: $e');
    }
  }

  void _handleAnswer(String sdp) async {
    try {
      await _peerConnection?.setRemoteDescription(
        RTCSessionDescription(sdp, 'answer'),
      );
    } catch (e) {
      debugPrint('Handle answer error: $e');
    }
  }

  // Close connection
  Future<void> close() async {
    try {
      await _localStream?.dispose();
      await _remoteStream?.dispose();
      await _peerConnection?.close();

      _localStream = null;
      _remoteStream = null;
      _peerConnection = null;

      debugPrint('WebRTC connection closed');
    } catch (e) {
      debugPrint('Close WebRTC error: $e');
    }
  }

  @override
  void dispose() {
    close();
    _localRenderer.dispose();
    _remoteRenderer.dispose();
    super.dispose();
  }
}
