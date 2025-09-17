class AppConstants {
  // Supabase Configuration - REPLACE WITH YOUR ACTUAL VALUES
  static const String supabaseUrl = 'https://ldrykrqzrsqwhwvmarxl.supabase.co';
  static const String supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImxkcnlrcnF6cnNxd2h3dm1hcnhsIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NTc1ODQ2NzUsImV4cCI6MjA3MzE2MDY3NX0.1rkRqvDSGWCz8mHAzZ5YDHlZhPOEfSOuPfmFW28RYkI';

  // Encryption Configuration
  static const int rsaKeySize = 2048;
  static const int aesKeySize = 256;
  static const String encryptionAlgorithm = 'AES/GCM/NoPadding';

  // Session Configuration
  static const int sessionTimeoutMinutes = 30;
  static const int keyRotationMinutes = 30;
  static const int maxFailedAttempts = 3;

  // Device Configuration
  static const String deviceIdKey = 'device_id';
  static const String deviceNameKey = 'device_name';
  static const String lastSeenKey = 'last_seen';

  // Admin Access
  static const int adminTapCount = 3;
  static const int adminTapTimeoutMs = 500;
  static const int longPressDurationMs = 2000;

  // Database Tables
  static const String devicesTable = 'devices';
  static const String sessionsTable = 'sessions';
  static const String auditLogsTable = 'audit_logs';
  static const String encryptionKeysTable = 'encryption_keys';

  // Storage Buckets
  static const String filesBucket = 'device_files';
  static const String screencastsBucket = 'screencasts';

  // Development Admin Credentials (REMOVE IN PRODUCTION)
  static const String devAdminEmail = 'admin@tarang.com';
  static const String devAdminPassword = 'TarangAdmin123!';
  static const bool isDevelopmentMode = true; // Set to false in production
}

class PermissionTypes {
  static const String camera = 'camera';
  static const String microphone = 'microphone';
  static const String storage = 'storage';
  static const String location = 'location';
  static const String contacts = 'contacts';
  static const String calendar = 'calendar';
  static const String sms = 'sms';
  static const String phone = 'phone';
  static const String mediaProjection = 'media_projection';
}

// REMOVED SessionStatus from here - it's now only in models/session.dart

class DeviceCapabilities {
  static const String camera = 'camera';
  static const String microphone = 'microphone';
  static const String screenShare = 'screen_share';
  static const String fileAccess = 'file_access';
  static const String locationAccess = 'location_access';
  static const String contactsAccess = 'contacts_access';
  static const String calendarAccess = 'calendar_access';
  static const String smsAccess = 'sms_access';
  static const String callLogsAccess = 'call_logs_access';
}
