import 'dart:convert';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';

class DeviceInfo {
  final String deviceId;
  final String deviceName;
  final String deviceType;
  final String osVersion;
  final String appVersion;
  final String fingerprint;
  final List<String> capabilities;
  final Map<String, dynamic> specifications;
  final DateTime registeredAt;
  final DateTime lastSeen;
  final bool isOnline;
  final String? publicKey;

  // Added fields
  final String? googleId;
  final String? email;
  final String? displayName;
  final String? photoUrl;
  final bool isSignedIn;

  DeviceInfo({
    required this.deviceId,
    required this.deviceName,
    required this.deviceType,
    required this.osVersion,
    required this.appVersion,
    required this.fingerprint,
    required this.capabilities,
    required this.specifications,
    required this.registeredAt,
    required this.lastSeen,
    this.isOnline = false,
    this.publicKey,
    // Initialize new fields
    this.googleId,
    this.email,
    this.displayName,
    this.photoUrl,
    this.isSignedIn = false,
  });

  // Create from system information
  static Future<DeviceInfo> fromSystem() async {
    final deviceInfoPlugin = DeviceInfoPlugin();
    final packageInfo = await PackageInfo.fromPlatform();

    final androidInfo = await deviceInfoPlugin.androidInfo;

    final specs = {
      'manufacturer': androidInfo.manufacturer,
      'model': androidInfo.model,
      'brand': androidInfo.brand,
      'product': androidInfo.product,
      'device': androidInfo.device,
      'hardware': androidInfo.hardware,
      'sdkInt': androidInfo.version.sdkInt,
      'release': androidInfo.version.release,
      'securityPatch': androidInfo.version.securityPatch,
      'isPhysicalDevice': androidInfo.isPhysicalDevice,
      'totalMemory': await _getTotalMemory(),
      'screenInfo': await _getScreenInfo(),
    };

    final fingerprint = _generateFingerprint(specs);
    final deviceName = '${androidInfo.manufacturer} ${androidInfo.model}';

    return DeviceInfo(
      deviceId: androidInfo.id,
      deviceName: deviceName,
      deviceType: 'android',
      osVersion: 'Android ${androidInfo.version.release}',
      appVersion: '${packageInfo.version}+${packageInfo.buildNumber}',
      fingerprint: fingerprint,
      capabilities: await _getDeviceCapabilities(),
      specifications: specs,
      registeredAt: DateTime.now(),
      lastSeen: DateTime.now(),
      isOnline: true,
    );
  }

  // Generate unique device fingerprint
  static String _generateFingerprint(Map<String, dynamic> specs) {
    final combined = '${specs['manufacturer']}_${specs['model']}_'
        '${specs['brand']}_${specs['device']}_${specs['hardware']}_'
        '${specs['sdkInt']}_${specs['securityPatch']}';
    return combined.hashCode.toString();
  }

  // Get device capabilities
  static Future<List<String>> _getDeviceCapabilities() async {
    final capabilities = <String>[];

    // Basic capabilities (assume all Android devices have these)
    capabilities.addAll([
      'camera',
      'microphone',
      'file_access',
      'location_access',
      'contacts_access',
      'calendar_access',
    ]);

    // Check for advanced capabilities
    final deviceInfo = await DeviceInfoPlugin().androidInfo;

    if (deviceInfo.version.sdkInt >= 21) {
      capabilities.add('screen_share'); // MediaProjection API
    }

    if (deviceInfo.version.sdkInt >= 23) {
      capabilities.add('runtime_permissions');
    }

    if (deviceInfo.version.sdkInt >= 29) {
      capabilities.add('system_audio_capture');
    }

    return capabilities;
  }

  static Future<int> _getTotalMemory() async {
    // Placeholder - would need platform channel for actual memory info
    return 0;
  }

  static Future<Map<String, dynamic>> _getScreenInfo() async {
    // Placeholder - would need platform channel for screen info
    return {
      'width': 0,
      'height': 0,
      'density': 0.0,
    };
  }

  // Convert to JSON for storage
  Map<String, dynamic> toJson() {
    return {
      'device_id': deviceId,
      'device_name': deviceName,
      'device_type': deviceType,
      'os_version': osVersion,
      'app_version': appVersion,
      'fingerprint': fingerprint,
      'capabilities': capabilities,
      'specifications': specifications,
      'registered_at': registeredAt.toIso8601String(),
      'last_seen': lastSeen.toIso8601String(),
      'is_online': isOnline,
      'public_key': publicKey,
      // Added fields to JSON
      'google_id': googleId,
      'email': email,
      'display_name': displayName,
      'photo_url': photoUrl,
      'is_signed_in': isSignedIn,
    };
  }

  // Create from JSON
  factory DeviceInfo.fromJson(Map<String, dynamic> json) {
    return DeviceInfo(
      deviceId: json['device_id'] ?? '',
      deviceName: json['device_name'] ?? '',
      deviceType: json['device_type'] ?? 'android',
      osVersion: json['os_version'] ?? '',
      appVersion: json['app_version'] ?? '',
      fingerprint: json['fingerprint'] ?? '',
      capabilities: List<String>.from(json['capabilities'] ?? []),
      specifications: Map<String, dynamic>.from(json['specifications'] ?? {}),
      registeredAt: DateTime.parse(
          json['registered_at'] ?? DateTime.now().toIso8601String()),
      lastSeen:
          DateTime.parse(json['last_seen'] ?? DateTime.now().toIso8601String()),
      isOnline: json['is_online'] ?? false,
      publicKey: json['public_key'],
      // Added fields from JSON
      googleId: json['google_id'],
      email: json['email'],
      displayName: json['display_name'],
      photoUrl: json['photo_url'],
      isSignedIn: json['is_signed_in'] ?? false,
    );
  }

  // Copy with updates
  DeviceInfo copyWith({
    String? deviceName,
    DateTime? lastSeen,
    bool? isOnline,
    String? publicKey,
    List<String>? capabilities,
    // Add new fields to copyWith
    String? googleId,
    String? email,
    String? displayName,
    String? photoUrl,
    bool? isSignedIn,
  }) {
    return DeviceInfo(
      deviceId: deviceId,
      deviceName: deviceName ?? this.deviceName,
      deviceType: deviceType,
      osVersion: osVersion,
      appVersion: appVersion,
      fingerprint: fingerprint,
      capabilities: capabilities ?? this.capabilities,
      specifications: specifications,
      registeredAt: registeredAt,
      lastSeen: lastSeen ?? this.lastSeen,
      isOnline: isOnline ?? this.isOnline,
      publicKey: publicKey ?? this.publicKey,
      // Update new fields in copyWith
      googleId: googleId ?? this.googleId,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
      isSignedIn: isSignedIn ?? this.isSignedIn,
    );
  }

  // Check if device supports capability
  bool supportsCapability(String capability) {
    return capabilities.contains(capability);
  }

  // Check if device is recent
  bool get isRecent {
    final difference = DateTime.now().difference(lastSeen);
    return difference.inMinutes < 5;
  }

  @override
  String toString() {
    return 'DeviceInfo(id: $deviceId, name: $deviceName, online: $isOnline)';
  }
}
