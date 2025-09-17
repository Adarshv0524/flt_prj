import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_contacts/flutter_contacts.dart'; // CHANGED: Using flutter_contacts
import 'package:another_telephony/telephony.dart'; // CHANGED: Using another_telephony
import 'package:call_log/call_log.dart'; // CHANGED: Using call_log
import 'package:photo_manager/photo_manager.dart';

class DataAccessService {
  static final DataAccessService _instance = DataAccessService._internal();
  factory DataAccessService() => _instance;
  DataAccessService._internal();

  // REAL Files Access Implementation
  Future<List<FileInfo>> getDeviceFiles({String? directory}) async {
    try {
      // Check storage permission based on Android version
      bool hasPermission = false;
      if (Platform.isAndroid) {
        final deviceInfo = DeviceInfoPlugin();
        final androidInfo = await deviceInfo.androidInfo;
        if (androidInfo.version.sdkInt >= 33) {
          // Android 13+ - Check granular permissions
          final photosStatus = await Permission.photos.status;
          final videosStatus = await Permission.videos.status;
          final audioStatus = await Permission.audio.status;
          hasPermission = photosStatus.isGranted &&
              videosStatus.isGranted &&
              audioStatus.isGranted;
        } else {
          // Android 12 and below
          final storageStatus = await Permission.storage.status;
          hasPermission = storageStatus.isGranted;
        }
      }

      if (!hasPermission) {
        throw Exception('Storage permission not granted');
      }

      Directory rootDir;
      if (directory != null) {
        rootDir = Directory(directory);
      } else {
        // Get external storage directory
        rootDir = await getExternalStorageDirectory() ??
            Directory('/storage/emulated/0');
      }

      if (!rootDir.existsSync()) {
        return [];
      }

      final files = <FileInfo>[];
      final entities = rootDir.listSync(recursive: false, followLinks: false);

      for (final entity in entities) {
        try {
          final stat = entity.statSync();
          files.add(FileInfo(
            name: entity.path.split('/').last,
            path: entity.path,
            size: stat.size,
            type: entity is Directory ? 'directory' : _getFileType(entity.path),
            lastModified: stat.modified,
            isDirectory: entity is Directory,
          ));
        } catch (e) {
          debugPrint('Error reading file: ${entity.path}, $e');
        }
      }

      // Sort: directories first, then by name
      files.sort((a, b) {
        if (a.isDirectory && !b.isDirectory) return -1;
        if (!a.isDirectory && b.isDirectory) return 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

      return files;
    } catch (e) {
      debugPrint('Error accessing files: $e');
      return [];
    }
  }

  // REAL Photo Access Implementation
  Future<List<PhotoInfo>> getDevicePhotos({int limit = 50}) async {
    try {
      PermissionState permission = await PhotoManager.requestPermissionExtend();
      if (!permission.hasAccess) {
        throw Exception('Photos permission not granted');
      }

      // Get photo albums
      final List<AssetPathEntity> albums = await PhotoManager.getAssetPathList(
        type: RequestType.image,
        hasAll: true,
      );

      if (albums.isEmpty) return [];

      // Get photos from the main album (usually "All Photos")
      final AssetPathEntity mainAlbum = albums.first;
      final List<AssetEntity> assets = await mainAlbum.getAssetListRange(
        start: 0,
        end: limit,
      );

      final photos = <PhotoInfo>[];
      for (final asset in assets) {
        try {
          final file = await asset.file;
          if (file != null) {
            final thumbnail = await asset
                .thumbnailDataWithSize(const ThumbnailSize(200, 200));

            photos.add(PhotoInfo(
              id: asset.id,
              path: file.path,
              name: file.path.split('/').last,
              size: await file.length(),
              dateTaken: asset.createDateTime,
              thumbnail: thumbnail ?? Uint8List(0),
              width: asset.width,
              height: asset.height,
            ));
          }
        } catch (e) {
          debugPrint('Error processing photo: ${asset.id}, $e');
        }
      }

      return photos;
    } catch (e) {
      debugPrint('Error accessing photos: $e');
      return [];
    }
  }

  // REAL Contacts Access Implementation (with flutter_contacts)
  Future<List<ContactInfo>> getDeviceContacts() async {
    try {
      if (!await FlutterContacts.requestPermission()) {
        throw Exception('Contacts permission not granted');
      }

      final contacts = await FlutterContacts.getContacts(
          withProperties: true, withPhoto: false);
      final contactInfoList = <ContactInfo>[];

      for (final contact in contacts) {
        contactInfoList.add(ContactInfo(
          id: contact.id,
          displayName: contact.displayName,
          phoneNumbers: contact.phones.map((p) => p.number).toList(),
          emails: contact.emails.map((e) => e.address).toList(),
          company: contact.organizations.firstOrNull?.company ?? '',
          jobTitle: contact.organizations.firstOrNull?.title ?? '',
          avatar: contact.photo,
        ));
      }

      // Sort by display name
      contactInfoList.sort((a, b) => a.displayName.compareTo(b.displayName));
      return contactInfoList;
    } catch (e) {
      debugPrint('Error accessing contacts: $e');
      return [];
    }
  }

  // REAL SMS Access Implementation (with another_telephony)
  Future<List<SmsInfo>> getSmsMessages({int limit = 100}) async {
    try {
      final telephony = Telephony.instance;
      final hasPermission = await telephony.requestSmsPermissions;
      if (hasPermission == null || !hasPermission) {
        throw Exception('SMS permission not granted');
      }

      final messages = await telephony.getInboxSms(
        columns: [
          SmsColumn.ADDRESS,
          SmsColumn.BODY,
          SmsColumn.DATE,
          SmsColumn.TYPE
        ],
        sortOrder: [OrderBy(SmsColumn.DATE, sort: Sort.DESC)],
      );

      final smsInfoList = <SmsInfo>[];
      final limitedMessages = messages.take(limit);

      for (final message in limitedMessages) {
        smsInfoList.add(SmsInfo(
          id: message.id?.toString() ?? '',
          address: message.address ?? 'Unknown',
          body: message.body ?? '',
          date: DateTime.fromMillisecondsSinceEpoch(message.date ?? 0),
          type: _getSmsType(message.type),
          threadId: message.threadId?.toString() ?? '',
        ));
      }

      return smsInfoList;
    } catch (e) {
      debugPrint('Error accessing SMS: $e');
      return [];
    }
  }

  // Get call logs using call_log package
  Future<List<CallLogInfo>> getCallLogs({int limit = 100}) async {
    try {
      final phoneStatus = await Permission.phone.status;
      if (!phoneStatus.isGranted) {
        throw Exception('Phone permission not granted');
      }

      final Iterable<CallLogEntry> entries = await CallLog.get();
      final callLogList = <CallLogInfo>[];
      final limitedEntries = entries.take(limit);

      for (final entry in limitedEntries) {
        callLogList.add(CallLogInfo(
          id: entry.timestamp?.toString() ?? '',
          number: entry.number ?? 'Unknown',
          name: entry.name ?? '',
          duration: entry.duration ?? 0,
          timestamp: DateTime.fromMillisecondsSinceEpoch(entry.timestamp ?? 0),
          type: _getCallType(entry.callType),
          phoneAccountId: entry.phoneAccountId,
        ));
      }

      return callLogList;
    } catch (e) {
      debugPrint('Error accessing call logs: $e');
      return [];
    }
  }

  String _getFileType(String path) {
    final extension = path.split('.').last.toLowerCase();
    switch (extension) {
      case 'jpg':
      case 'jpeg':
      case 'png':
      case 'gif':
      case 'webp':
        return 'image';
      case 'mp4':
      case 'avi':
      case 'mov':
      case 'mkv':
        return 'video';
      case 'mp3':
      case 'wav':
      case 'flac':
      case 'aac':
        return 'audio';
      case 'pdf':
      case 'doc':
      case 'docx':
      case 'xls':
      case 'xlsx':
        return 'document';
      case 'txt':
      case 'md':
        return 'text';
      case 'zip':
      case 'rar':
      case '7z':
        return 'archive';
      case 'apk':
        return 'application';
      default:
        return 'file';
    }
  }

  String _getSmsType(SmsType? type) {
    switch (type) {
      case SmsType.MESSAGE_TYPE_INBOX:
        return 'received';
      case SmsType.MESSAGE_TYPE_SENT:
        return 'sent';
      case SmsType.MESSAGE_TYPE_DRAFT:
        return 'draft';
      default:
        return 'unknown';
    }
  }

  String _getCallType(CallType? type) {
    switch (type) {
      case CallType.incoming:
        return 'incoming';
      case CallType.outgoing:
        return 'outgoing';
      case CallType.missed:
        return 'missed';
      case CallType.rejected:
        return 'rejected';
      default:
        return 'unknown';
    }
  }
}

// Data Models
class FileInfo {
  final String name;
  final String path;
  final int size;
  final String type;
  final DateTime lastModified;
  final bool isDirectory;

  FileInfo({
    required this.name,
    required this.path,
    required this.size,
    required this.type,
    required this.lastModified,
    required this.isDirectory,
  });
}

class PhotoInfo {
  final String id;
  final String path;
  final String name;
  final int size;
  final DateTime dateTaken;
  final Uint8List thumbnail;
  final int width;
  final int height;

  PhotoInfo({
    required this.id,
    required this.path,
    required this.name,
    required this.size,
    required this.dateTaken,
    required this.thumbnail,
    required this.width,
    required this.height,
  });
}

class ContactInfo {
  final String id;
  final String displayName;
  final List<String> phoneNumbers;
  final List<String> emails;
  final String company;
  final String jobTitle;
  final Uint8List? avatar;

  ContactInfo({
    required this.id,
    required this.displayName,
    required this.phoneNumbers,
    required this.emails,
    required this.company,
    required this.jobTitle,
    this.avatar,
  });
}

class SmsInfo {
  final String id;
  final String address;
  final String body;
  final DateTime date;
  final String type;
  final String threadId;

  SmsInfo({
    required this.id,
    required this.address,
    required this.body,
    required this.date,
    required this.type,
    required this.threadId,
  });
}

class CallLogInfo {
  final String id;
  final String number;
  final String name;
  final int duration;
  final DateTime timestamp;
  final String type;
  final String? phoneAccountId;

  CallLogInfo({
    required this.id,
    required this.number,
    required this.name,
    required this.duration,
    required this.timestamp,
    required this.type,
    this.phoneAccountId,
  });
}
