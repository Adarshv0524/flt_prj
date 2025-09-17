import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';

class PermissionManager {
  static final PermissionManager _instance = PermissionManager._internal();
  factory PermissionManager() => _instance;
  PermissionManager._internal();

  final Map<String, PermissionStatus> _permissionCache = {};
  AndroidDeviceInfo? _androidInfo;

  Future<void> initialize() async {
    if (Platform.isAndroid) {
      final deviceInfo = DeviceInfoPlugin();
      _androidInfo = await deviceInfo.androidInfo;
    }
  }

  // Check if device supports runtime permissions
  bool get supportsRuntimePermissions {
    final sdkInt = _androidInfo?.version.sdkInt ?? 0;
    return sdkInt >= 23; // Android 6.0+
  }

  // Get all required permissions for Tarang - UPDATED to remove calendar
  List<Permission> get requiredPermissions {
    final sdkInt = _androidInfo?.version.sdkInt ?? 0;

    final permissions = [
      Permission.camera,
      Permission.microphone,
      Permission.location,
      Permission.contacts,
      Permission.notification,
    ];

    // Granular media permissions for Android 13+
    if (sdkInt >= 33) {
      permissions.addAll([
        Permission.photos,
        Permission.videos,
        Permission.audio,
      ]);
    } else {
      permissions.add(Permission.storage);
    }

    // SMS and Phone (optional but as per your code)
    permissions.addAll([
      Permission.sms,
      Permission.phone,
    ]);

    return permissions;
  }

  // Get optional permissions (require special handling)
  List<Permission> get optionalPermissions => [
        Permission.sms,
        Permission.phone,
        Permission.manageExternalStorage, // Moved here as it's highly sensitive
      ];

  // Check single permission status
  Future<PermissionStatus> checkPermission(Permission permission) async {
    final status = await permission.status;
    _permissionCache[permission.toString()] = status;
    return status;
  }

  // Check multiple permissions
  Future<Map<Permission, PermissionStatus>> checkPermissions(
    List<Permission> permissions,
  ) async {
    final Map<Permission, PermissionStatus> statuses = {};
    for (final permission in permissions) {
      statuses[permission] = await checkPermission(permission);
    }
    return statuses;
  }

  // Request single permission with rationale
  Future<PermissionStatus> requestPermission(
    Permission permission, {
    String? rationale,
  }) async {
    final currentStatus = await permission.status;
    if (currentStatus.isGranted) {
      return currentStatus;
    }
    if (currentStatus.isDenied && rationale != null) {
      // Here you would show a dialog explaining why the permission is needed
    }
    final status = await permission.request();
    _permissionCache[permission.toString()] = status;
    return status;
  }

  // NEW - Specialized function for storage permissions
  Future<void> requestStoragePermission() async {
    if (Platform.isAndroid) {
      final sdkInt = _androidInfo?.version.sdkInt ?? 0;

      if (sdkInt >= 33) {
        // Android 13+: Request granular media permissions
        final results = await [
          Permission.photos,
          Permission.videos,
          Permission.audio,
        ].request();

        // Check if any permission was denied
        final denied =
            results.entries.where((entry) => !entry.value.isGranted).toList();
        if (denied.isNotEmpty) {
          // Show rationale for media permissions
          debugPrint(
              'Some media permissions denied: ${denied.map((e) => e.key)}');
        }
      } else if (sdkInt >= 30) {
        // Android 11-12: Request storage permission first
        final storageStatus = await Permission.storage.request();
        if (storageStatus.isDenied) {
          // For devices that need full file access, request manage external storage
          final manageStatus = await Permission.manageExternalStorage.request();
          if (manageStatus.isDenied) {
            debugPrint('Both storage permissions denied');
          }
        }
      } else {
        // Android 10 and below: Simple storage permission
        await Permission.storage.request();
      }
    }
  }

  // NEW - Check if device needs special storage handling
  Future<bool> needsManageExternalStorage() async {
    if (Platform.isAndroid) {
      final sdkInt = _androidInfo?.version.sdkInt ?? 0;
      return sdkInt >= 30 && sdkInt < 33;
    }
    return false;
  }

  // Request multiple permissions
  Future<Map<Permission, PermissionStatus>> requestPermissions(
    List<Permission> permissions,
  ) async {
    final statuses = await permissions.request();
    for (final entry in statuses.entries) {
      _permissionCache[entry.key.toString()] = entry.value;
    }
    return statuses;
  }

  // Check if permission is permanently denied
  bool isPermanentlyDenied(Permission permission) {
    final status = _permissionCache[permission.toString()];
    return status?.isPermanentlyDenied ?? false;
  }

  // Get permissions status summary
  Future<PermissionSummary> getPermissionSummary() async {
    final required = await checkPermissions(requiredPermissions);
    final optional = await checkPermissions(optionalPermissions);
    final granted = <Permission>[];
    final denied = <Permission>[];
    final permanentlyDenied = <Permission>[];
    for (final entry in {...required, ...optional}.entries) {
      if (entry.value.isGranted) {
        granted.add(entry.key);
      } else if (entry.value.isPermanentlyDenied) {
        permanentlyDenied.add(entry.key);
      } else {
        denied.add(entry.key);
      }
    }
    return PermissionSummary(
      granted: granted,
      denied: denied,
      permanentlyDenied: permanentlyDenied,
      allRequired: required.values.every((status) => status.isGranted),
    );
  }

  // Open app settings for manual permission grant
  Future<bool> openAppSettings() {
    return openAppSettings(); // Corrected to call the library function
  }

  // Reset all permissions and force re-request
  Future<void> resetAllPermissions() async {
    final prefs = await SharedPreferences.getInstance();

    // Clear all permission-related preferences
    await prefs.remove('permissions_granted');
    await prefs.remove('permission_setup_completed');
    await prefs.remove('last_permission_check');
    await prefs.remove('last_permission_status');

    // Clear permission cache
    _permissionCache.clear();

    debugPrint('All permissions have been reset');
  }

  // Check if permission setup was completed
  Future<bool> isPermissionSetupCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('permission_setup_completed') ?? false;
  }

  // Mark permission setup as completed
  Future<void> markPermissionSetupCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('permission_setup_completed', true);
  }

  // Check if device needs special permission handling
  Future<bool> shouldForcePermissionCheck() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('force_permission_reset') ?? false;
  }

  // Clear force permission check flag
  Future<void> clearForcePermissionCheck() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('force_permission_reset', false);
  }

  // Get detailed permission information for troubleshooting
  Future<Map<String, dynamic>> getDetailedPermissionInfo() async {
    final required = await checkPermissions(requiredPermissions);
    final optional = await checkPermissions(optionalPermissions);

    return {
      'required_permissions':
          required.map((key, value) => MapEntry(key.toString(), {
                'status': value.name,
                'description': getPermissionDescription(key),
                'icon': getPermissionIcon(key),
              })),
      'optional_permissions':
          optional.map((key, value) => MapEntry(key.toString(), {
                'status': value.name,
                'description': getPermissionDescription(key),
                'icon': getPermissionIcon(key),
              })),
      'device_info': {
        'supports_runtime_permissions': supportsRuntimePermissions,
        'sdk_version': _androidInfo?.version.sdkInt ?? 0,
        'needs_manage_storage': await needsManageExternalStorage(),
      }
    };
  }

  // Get permission description for UI - UPDATED to remove calendar case
  String getPermissionDescription(Permission permission) {
    switch (permission) {
      case Permission.camera:
        return 'Access camera for live video streaming';
      case Permission.microphone:
        return 'Access microphone for audio streaming';
      case Permission.storage:
        return 'Access files for browsing and transfer (for older Android)';
      case Permission.photos:
        return 'Access photos and images for browsing and transfer';
      case Permission.videos:
        return 'Access videos for browsing and transfer';
      case Permission.audio:
        return 'Access audio files for browsing and transfer';
      case Permission.manageExternalStorage:
        return 'Access all files for advanced management (optional)';
      case Permission.location:
        return 'Access location for device tracking';
      case Permission.contacts:
        return 'Access contacts for data retrieval';
      // REMOVED calendar case
      case Permission.sms:
        return 'Read SMS messages (optional)';
      case Permission.phone:
        return 'Access call logs (optional)';
      case Permission.notification:
        return 'Show notifications for remote sessions';
      default:
        return 'Required for app functionality';
    }
  }

  // Get permission icon - UPDATED to remove calendar case
  String getPermissionIcon(Permission permission) {
    switch (permission) {
      case Permission.camera:
        return '📷';
      case Permission.microphone:
        return '🎤';
      case Permission.storage:
        return '📁';
      case Permission.photos:
        return '🖼️';
      case Permission.videos:
        return '📹';
      case Permission.audio:
        return '🎵';
      case Permission.manageExternalStorage:
        return '🗂️';
      case Permission.location:
        return '📍';
      case Permission.contacts:
        return '👥';
      // REMOVED calendar case
      case Permission.sms:
        return '💬';
      case Permission.phone:
        return '📞';
      case Permission.notification:
        return '🔔';
      default:
        return '⚙️';
    }
  }
}

class PermissionSummary {
  final List<Permission> granted;
  final List<Permission> denied;
  final List<Permission> permanentlyDenied;
  final bool allRequired;

  PermissionSummary({
    required this.granted,
    required this.denied,
    required this.permanentlyDenied,
    required this.allRequired,
  });

  bool get hasIssues => denied.isNotEmpty || permanentlyDenied.isNotEmpty;
  int get grantedCount => granted.length;
  int get totalCount =>
      granted.length + denied.length + permanentlyDenied.length;
  double get completionRatio =>
      totalCount > 0 ? grantedCount / totalCount : 0.0;
}
