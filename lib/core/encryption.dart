import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart';
import 'package:pointycastle/export.dart';

class EncryptionService {
  static final EncryptionService _instance = EncryptionService._internal();
  factory EncryptionService() => _instance;
  EncryptionService._internal();

  late RSAKeyPair _deviceKeyPair;
  final Map<String, Key> _sessionKeys = {};
  final Map<String, IV> _sessionIVs = {};

  // Initialize device-specific RSA key pair
  Future<void> initialize() async {
    _deviceKeyPair = await generateRSAKeyPair();
  }

  // Generate RSA key pair for device identity
  Future<RSAKeyPair> generateRSAKeyPair() async {
    final keyGen = RSAKeyGenerator();
    final secureRandom = FortunaRandom();

    // Seed the random number generator
    final seedSource = Random.secure();
    final seeds = <int>[];
    for (int i = 0; i < 32; i++) {
      seeds.add(seedSource.nextInt(255));
    }
    secureRandom.seed(KeyParameter(Uint8List.fromList(seeds)));

    keyGen.init(ParametersWithRandom(
      RSAKeyGeneratorParameters(BigInt.parse('65537'), 2048, 64),
      secureRandom,
    ));

    final pair = keyGen.generateKeyPair();
    return RSAKeyPair(
      pair.publicKey as RSAPublicKey,
      pair.privateKey as RSAPrivateKey,
    );
  }

  // Get device public key for sharing
  String getDevicePublicKey() {
    final publicKey = _deviceKeyPair.publicKey;
    final modulus = publicKey.modulus!.toRadixString(16);
    final exponent = publicKey.exponent!.toRadixString(16);

    return jsonEncode({
      'modulus': modulus,
      'exponent': exponent,
      'keySize': 2048,
    });
  }

  // Generate session-specific AES key
  Key generateSessionKey(String sessionId) {
    final key = Key.fromSecureRandom(32); // 256-bit key
    final iv = IV.fromSecureRandom(16); // 128-bit IV

    _sessionKeys[sessionId] = key;
    _sessionIVs[sessionId] = iv;

    return key;
  }

  // Encrypt data with session key
  String encryptWithSession(String sessionId, String data) {
    final key = _sessionKeys[sessionId];
    final iv = _sessionIVs[sessionId];

    if (key == null || iv == null) {
      throw Exception('Session key not found for session: $sessionId');
    }

    final encrypter = Encrypter(AES(key, mode: AESMode.gcm));
    final encrypted = encrypter.encrypt(data, iv: iv);

    return jsonEncode({
      'data': encrypted.base64,
      'iv': iv.base64,
      'tag': encrypted.base64, // GCM tag
    });
  }

  // Decrypt data with session key
  String decryptWithSession(String sessionId, String encryptedData) {
    final key = _sessionKeys[sessionId];

    if (key == null) {
      throw Exception('Session key not found for session: $sessionId');
    }

    final data = jsonDecode(encryptedData);
    final encrypter = Encrypter(AES(key, mode: AESMode.gcm));
    final iv = IV.fromBase64(data['iv']);
    final encrypted = Encrypted.fromBase64(data['data']);

    return encrypter.decrypt(encrypted, iv: iv);
  }

  // FIXED: Encrypt with RSA (for key exchange)
  String encryptWithRSA(String data, String publicKeyJson) {
    final keyData = jsonDecode(publicKeyJson);
    final publicKey = RSAPublicKey(
      BigInt.parse(keyData['modulus'], radix: 16),
      BigInt.parse(keyData['exponent'], radix: 16),
    );

    final encrypter = OAEPEncoding(RSAEngine());
    encrypter.init(true, PublicKeyParameter<RSAPublicKey>(publicKey));

    final dataBytes = utf8.encode(data);
    final encrypted = encrypter.process(Uint8List.fromList(dataBytes));

    return base64Encode(encrypted);
  }

  // Decrypt with RSA (for key exchange)
  String decryptWithRSA(String encryptedData) {
    final encrypter = OAEPEncoding(RSAEngine());
    encrypter.init(
        false, PrivateKeyParameter<RSAPrivateKey>(_deviceKeyPair.privateKey));

    final encrypted = base64Decode(encryptedData);
    final decrypted = encrypter.process(encrypted);

    return utf8.decode(decrypted);
  }

  // Generate device fingerprint
  String generateDeviceFingerprint(Map<String, dynamic> deviceInfo) {
    final combined = jsonEncode(deviceInfo);
    final bytes = utf8.encode(combined);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  // Clean up session keys
  void clearSession(String sessionId) {
    _sessionKeys.remove(sessionId);
    _sessionIVs.remove(sessionId);
  }

  // Get session key info (for debugging)
  Map<String, dynamic> getSessionInfo(String sessionId) {
    return {
      'hasKey': _sessionKeys.containsKey(sessionId),
      'hasIV': _sessionIVs.containsKey(sessionId),
      'keySize': _sessionKeys[sessionId]?.length ?? 0,
    };
  }
}

class RSAKeyPair {
  final RSAPublicKey publicKey;
  final RSAPrivateKey privateKey;

  RSAKeyPair(this.publicKey, this.privateKey);
}
