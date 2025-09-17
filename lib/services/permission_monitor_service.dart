import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart';
import '../core/permissions.dart';
import 'notification_service.dart';

class PermissionMonitorService {
  static final PermissionMonitorService _instance =
      PermissionMonitorService._internal();
  factory PermissionMonitorService() => _instance;
  PermissionMonitorService._internal();

  static Timer? _permissionCheckTimer;
  static bool _isMonitoring = false;
  static final PermissionManager _permissionManager = PermissionManager();
  static final NotificationService _notificationService = NotificationService();

  // Start monitoring permissions
  static Future<void> startMonitoring() async {
    if (_isMonitoring) return;

    final prefs = await SharedPreferences.getInstance();
    final autoCheck = prefs.getBool('auto_permission_check') ?? true;

    if (!autoCheck) {
      debugPrint('Auto permission check disabled by user');
      return;
    }

    _isMonitoring = true;
    debugPrint('Permission monitoring started');

    // Initialize services
    await _permissionManager.initialize();
    await _notificationService.initialize();

    // Check permissions every 6 hours
    _permissionCheckTimer = Timer.periodic(const Duration(hours: 6), (_) {
      _checkAndNotifyPermissionChanges();
    });

    // Initial check
    _checkAndNotifyPermissionChanges();
  }

  // Stop monitoring
  static void stopMonitoring() {
    if (!_isMonitoring) return;

    _permissionCheckTimer?.cancel();
    _permissionCheckTimer = null;
    _isMonitoring = false;
    debugPrint('Permission monitoring stopped');
  }

  // Check permissions and notify if issues found
  static Future<void> _checkAndNotifyPermissionChanges() async {
    try {
      final summary = await _permissionManager.getPermissionSummary();

      // Store current status
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          'last_permission_check', DateTime.now().toIso8601String());
      await prefs.setBool('last_permission_status', summary.allRequired);

      if (!summary.allRequired) {
        await _showPermissionReminderNotification(summary);
        debugPrint(
            'Permission issues detected: ${summary.denied.length} denied, ${summary.permanentlyDenied.length} permanently denied');
      } else {
        debugPrint('All required permissions are granted');
      }
    } catch (e) {
      debugPrint('Error checking permissions: $e');
    }
  }

  // Show notification for permission issues
  static Future<void> _showPermissionReminderNotification(
      PermissionSummary summary) async {
    final deniedCount =
        summary.denied.length + summary.permanentlyDenied.length;

    await _notificationService.showPermissionReminderNotification(
      title: 'Permissions Required',
      body:
          '$deniedCount permissions need attention for Tarang to work properly',
    );
  }

  // Force check permissions now
  static Future<PermissionSummary> checkPermissionsNow() async {
    await _permissionManager.initialize();
    return await _permissionManager.getPermissionSummary();
  }

  // Get last check time
  static Future<DateTime?> getLastCheckTime() async {
    final prefs = await SharedPreferences.getInstance();
    final lastCheckString = prefs.getString('last_permission_check');
    if (lastCheckString != null) {
      return DateTime.parse(lastCheckString);
    }
    return null;
  }

  // Check if permissions were OK last time
  static Future<bool> wasLastCheckSuccessful() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('last_permission_status') ?? false;
  }

  // FIXED: Manual permission request with monitoring
  static Future<bool> requestPermissionsWithMonitoring() async {
    final summary = await checkPermissionsNow();

    if (summary.allRequired) {
      return true;
    }

    // Try to request missing permissions
    try {
      final Map<Permission, PermissionStatus> statuses =
          await _permissionManager.requestPermissions(
        _permissionManager.requiredPermissions,
      );

      // FIXED: Use correct enum comparison
      final allGranted =
          statuses.values.every((status) => status == PermissionStatus.granted);

      // Update monitoring status
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('last_permission_status', allGranted);

      return allGranted;
    } catch (e) {
      debugPrint('Error requesting permissions: $e');
      return false;
    }
  }

  // Get monitoring status
  static bool get isMonitoring => _isMonitoring;
}
