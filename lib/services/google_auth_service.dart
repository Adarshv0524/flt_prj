// lib/services/google_auth_service.dart
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/foundation.dart';

class GoogleAuthService extends ChangeNotifier {
  static final GoogleAuthService _instance = GoogleAuthService._internal();
  factory GoogleAuthService() => _instance;
  GoogleAuthService._internal();

  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;

  GoogleSignInAccount? _currentUser;
  bool _isSignedIn = false;
  bool _initialized = false;

  // Getters
  GoogleSignInAccount? get currentUser => _currentUser;
  bool get isSignedIn => _isSignedIn;
  String? get userEmail => _currentUser?.email;
  String? get userName => _currentUser?.displayName;
  String? get userPhotoUrl => _currentUser?.photoUrl;
  String? get userId => _currentUser?.id;

  // MUST be called once before other methods.
  Future<void> initialize({String? clientId, String? serverClientId}) async {
    if (_initialized) return;
    try {
      await _googleSignIn.initialize(
          clientId: clientId, // e.g. iOS client ID (optional)
          serverClientId:
              serverClientId // REQUIRED on Android 7.x in many cases
          );

      _googleSignIn.authenticationEvents.listen((event) {
        GoogleSignInAccount? user;
        if (event is GoogleSignInAuthenticationEventSignIn) {
          user = event.user;
        } else if (event is GoogleSignInAuthenticationEventSignOut) {
          user = null;
        }
        _currentUser = user;
        _isSignedIn = user != null;
        notifyListeners();
      }, onError: (e) {
        debugPrint('GoogleAuth events error: $e');
      });

      // Replaces signInSilently. May show UI on some platforms.
      await _googleSignIn.attemptLightweightAuthentication();

      _initialized = true;
    } catch (e) {
      debugPrint('Google Auth initialization error: $e');
    }
  }

  // Replaces signIn()
  Future<bool> signIn() async {
    try {
      final user = await _googleSignIn.authenticate();
      _currentUser = user;
      _isSignedIn = true;
      notifyListeners();
      return true;
    } on GoogleSignInException catch (e) {
      debugPrint('Google Sign-In error: $e');
      return false;
    } catch (e) {
      debugPrint('Google Sign-In unexpected error: $e');
      return false;
    }
  }

  Future<void> signOut() async {
    await _googleSignIn.signOut();
    _currentUser = null;
    _isSignedIn = false;
    notifyListeners();
  }

  // Optional: fully revoke and clear cached auth
  Future<void> disconnect() async {
    await _googleSignIn.disconnect();
    _currentUser = null;
    _isSignedIn = false;
    notifyListeners();
  }
}
