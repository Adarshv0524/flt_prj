import 'package:flutter/material.dart';
import '../../models/device_info.dart';
import '../../services/data_access_service.dart';

// --- Helper Classes (ideally in separate files) ---

/// Defines constants for permission types.
/// This ensures consistency when checking for permissions.
class PermissionType {
  static const String files = 'files';
  static const String photos = 'photos';
  static const String contacts = 'contacts';
  static const String sms = 'sms';
  static const String callLogs = 'call_logs';
}

/// A service to check for data access permissions.
class PermissionService {
  /// Mocking the permissions granted by the agent for a given device session.
  final Map<String, Set<String>> _grantedPermissions = {
    'device-123': {PermissionType.files, PermissionType.contacts},
    'device-456': {
      PermissionType.files,
      PermissionType.photos,
      PermissionType.contacts,
      PermissionType.sms,
      PermissionType.callLogs
    },
  };

  /// Checks if a specific permission has been granted for the device.
  Future<bool> hasPermission(String deviceId, String permission) async {
    // Simulate a network delay for the check.
    await Future.delayed(const Duration(milliseconds: 300));
    final permissions = _grantedPermissions[deviceId] ?? {};
    return permissions.contains(permission);
  }
}

// --- Main Widget ---

class DeviceDataViewer extends StatefulWidget {
  final DeviceInfo device;

  const DeviceDataViewer({super.key, required this.device});

  @override
  State<DeviceDataViewer> createState() => _DeviceDataViewerState();
}

class _DeviceDataViewerState extends State<DeviceDataViewer>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final DataAccessService _dataService = DataAccessService();
  final PermissionService _permissionService = PermissionService();

  // Data states
  List<FileInfo> _files = [];
  List<PhotoInfo> _photos = [];
  List<ContactInfo> _contacts = [];
  List<SmsInfo> _smsMessages = [];
  List<CallLogInfo> _callLogs = [];

  // Loading states
  bool _filesLoading = false;
  bool _photosLoading = false;
  bool _contactsLoading = false;
  bool _smsLoading = false;
  bool _callsLoading = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  /// A generic method to load data after checking for permissions.
  Future<void> _loadData<T>({
    required String permissionType,
    required bool isLoading,
    required Future<List<T>> Function() fetchData,
    required void Function(bool) setLoading,
    required void Function(List<T>) setData,
    required String errorContext,
  }) async {
    if (isLoading) return;

    // 1. Check for permission first
    // FIXED: Changed widget.device.id to widget.device.deviceId
    final hasPermission = await _permissionService.hasPermission(
        widget.device.deviceId, permissionType);
    if (!mounted) return;

    if (!hasPermission) {
      _showErrorSnackBar('Permission denied to access $errorContext.');
      return;
    }

    // 2. If permission is granted, proceed to load data
    setLoading(true);
    try {
      final data = await fetchData();
      if (mounted) setData(data);
    } catch (e) {
      if (mounted) _showErrorSnackBar('Failed to load $errorContext: $e');
    } finally {
      if (mounted) setLoading(false);
    }
  }

  // --- Refactored Load Methods ---

  Future<void> _loadFiles() async => _loadData<FileInfo>(
        permissionType: PermissionType.files,
        isLoading: _filesLoading,
        setLoading: (val) => setState(() => _filesLoading = val),
        fetchData: _dataService.getDeviceFiles,
        setData: (data) => setState(() => _files = data),
        errorContext: 'files',
      );

  Future<void> _loadPhotos() async => _loadData<PhotoInfo>(
        permissionType: PermissionType.photos,
        isLoading: _photosLoading,
        setLoading: (val) => setState(() => _photosLoading = val),
        fetchData: _dataService.getDevicePhotos,
        setData: (data) => setState(() => _photos = data),
        errorContext: 'photos',
      );

  Future<void> _loadContacts() async => _loadData<ContactInfo>(
        permissionType: PermissionType.contacts,
        isLoading: _contactsLoading,
        setLoading: (val) => setState(() => _contactsLoading = val),
        fetchData: _dataService.getDeviceContacts,
        setData: (data) => setState(() => _contacts = data),
        errorContext: 'contacts',
      );

  Future<void> _loadSmsMessages() async => _loadData<SmsInfo>(
        permissionType: PermissionType.sms,
        isLoading: _smsLoading,
        setLoading: (val) => setState(() => _smsLoading = val),
        fetchData: _dataService.getSmsMessages,
        setData: (data) => setState(() => _smsMessages = data),
        errorContext: 'SMS messages',
      );

  Future<void> _loadCallLogs() async => _loadData<CallLogInfo>(
        permissionType: PermissionType.callLogs,
        isLoading: _callsLoading,
        setLoading: (val) => setState(() => _callsLoading = val),
        fetchData: _dataService.getCallLogs,
        setData: (data) => setState(() => _callLogs = data),
        errorContext: 'call logs',
      );

  // ... (The rest of the file remains the same)
  // --- UI Builder Methods ---
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.device.displayName} - Data Access'),
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: const [
            Tab(icon: Icon(Icons.folder), text: 'Files'),
            Tab(icon: Icon(Icons.photo), text: 'Photos'),
            Tab(icon: Icon(Icons.contacts), text: 'Contacts'),
            Tab(icon: Icon(Icons.message), text: 'Messages'),
            Tab(icon: Icon(Icons.call), text: 'Calls'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildFilesTab(),
          _buildPhotosTab(),
          _buildContactsTab(),
          _buildMessagesTab(),
          _buildCallsTab(),
        ],
      ),
    );
  }

  Widget _buildFilesTab() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _filesLoading ? null : _loadFiles,
                  icon: _filesLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.refresh),
                  label: Text(_filesLoading ? 'Loading...' : 'Load Files'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _files.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.folder_open, size: 64, color: Colors.grey),
                      SizedBox(height: 16),
                      Text('No files loaded',
                          style: TextStyle(color: Colors.grey)),
                      SizedBox(height: 8),
                      Text('Tap "Load Files" to access device storage'),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: _files.length,
                  itemBuilder: (context, index) =>
                      _buildFileItem(_files[index]),
                ),
        ),
      ],
    );
  }

  Widget _buildPhotosTab() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _photosLoading ? null : _loadPhotos,
                  icon: _photosLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.refresh),
                  label: Text(_photosLoading ? 'Loading...' : 'Load Photos'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _photos.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.photo_library, size: 64, color: Colors.grey),
                      SizedBox(height: 16),
                      Text('No photos loaded',
                          style: TextStyle(color: Colors.grey)),
                      SizedBox(height: 8),
                      Text('Tap "Load Photos" to access device gallery'),
                    ],
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: _photos.length,
                  itemBuilder: (context, index) =>
                      _buildPhotoItem(_photos[index]),
                ),
        ),
      ],
    );
  }

  Widget _buildContactsTab() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _contactsLoading ? null : _loadContacts,
                  icon: _contactsLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.refresh),
                  label:
                      Text(_contactsLoading ? 'Loading...' : 'Load Contacts'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _contacts.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.contacts, size: 64, color: Colors.grey),
                      SizedBox(height: 16),
                      Text('No contacts loaded',
                          style: TextStyle(color: Colors.grey)),
                      SizedBox(height: 8),
                      Text('Tap "Load Contacts" to access device contacts'),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: _contacts.length,
                  itemBuilder: (context, index) =>
                      _buildContactItem(_contacts[index]),
                ),
        ),
      ],
    );
  }

  Widget _buildMessagesTab() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _smsLoading ? null : _loadSmsMessages,
                  icon: _smsLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.refresh),
                  label: Text(_smsLoading ? 'Loading...' : 'Load Messages'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _smsMessages.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.message, size: 64, color: Colors.grey),
                      SizedBox(height: 16),
                      Text('No messages loaded',
                          style: TextStyle(color: Colors.grey)),
                      SizedBox(height: 8),
                      Text('Tap "Load Messages" to access SMS messages'),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: _smsMessages.length,
                  itemBuilder: (context, index) =>
                      _buildSmsItem(_smsMessages[index]),
                ),
        ),
      ],
    );
  }

  Widget _buildCallsTab() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _callsLoading ? null : _loadCallLogs,
                  icon: _callsLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.refresh),
                  label: Text(_callsLoading ? 'Loading...' : 'Load Call Logs'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _callLogs.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.call, size: 64, color: Colors.grey),
                      SizedBox(height: 16),
                      Text('No call logs loaded',
                          style: TextStyle(color: Colors.grey)),
                      SizedBox(height: 8),
                      Text('Tap "Load Call Logs" to access call history'),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: _callLogs.length,
                  itemBuilder: (context, index) =>
                      _buildCallItem(_callLogs[index]),
                ),
        ),
      ],
    );
  }

  Widget _buildFileItem(FileInfo file) {
    return ListTile(
      leading: Icon(
        file.isDirectory ? Icons.folder : _getFileIcon(file.type),
        color: file.isDirectory ? Colors.blue : Colors.grey[600],
      ),
      title: Text(file.name),
      subtitle: Text(
        file.isDirectory
            ? 'Directory'
            : '${_formatFileSize(file.size)} • ${_formatDate(file.lastModified)}',
      ),
      onTap: file.isDirectory
          ? () => _showSnackBar('Directory navigation not implemented yet')
          : () => _showFileDetails(file),
    );
  }

  Widget _buildPhotoItem(PhotoInfo photo) {
    return Card(
      child: InkWell(
        onTap: () => _showPhotoDetails(photo),
        child: Column(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(8)),
                ),
                child: const Center(
                  child: Icon(Icons.photo, size: 32, color: Colors.grey),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(4),
              child: Text(
                photo.name,
                style: const TextStyle(fontSize: 10),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContactItem(ContactInfo contact) {
    return ListTile(
      leading: CircleAvatar(
        child: Text(contact.displayName.substring(0, 1).toUpperCase()),
      ),
      title: Text(contact.displayName),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (contact.phoneNumbers.isNotEmpty) Text(contact.phoneNumbers.first),
          if (contact.emails.isNotEmpty) Text(contact.emails.first),
          if (contact.company.isNotEmpty)
            Text(contact.company,
                style: const TextStyle(fontStyle: FontStyle.italic)),
        ],
      ),
      onTap: () => _showContactDetails(contact),
    );
  }

  Widget _buildSmsItem(SmsInfo sms) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: sms.type == 'received' ? Colors.blue : Colors.green,
        child: Icon(
          sms.type == 'received' ? Icons.call_received : Icons.call_made,
          color: Colors.white,
          size: 16,
        ),
      ),
      title: Text(sms.address),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            sms.body,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            _formatDate(sms.date),
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
      ),
      onTap: () => _showSmsDetails(sms),
    );
  }

  Widget _buildCallItem(CallLogInfo call) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: _getCallTypeColor(call.type),
        child: Icon(
          _getCallTypeIcon(call.type),
          color: Colors.white,
          size: 16,
        ),
      ),
      title: Text(call.name.isNotEmpty ? call.name : call.number),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (call.name.isNotEmpty) Text(call.number),
          Text('Duration: ${_formatDuration(call.duration)}'),
          Text(_formatDate(call.timestamp)),
        ],
      ),
      onTap: () => _showCallDetails(call),
    );
  }

  IconData _getFileIcon(String type) {
    switch (type) {
      case 'image':
        return Icons.image;
      case 'video':
        return Icons.videocam;
      case 'audio':
        return Icons.audiotrack;
      case 'document':
        return Icons.description;
      case 'text':
        return Icons.text_snippet;
      default:
        return Icons.insert_drive_file;
    }
  }

  Color _getCallTypeColor(String type) {
    switch (type) {
      case 'incoming':
        return Colors.green;
      case 'outgoing':
        return Colors.blue;
      case 'missed':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  IconData _getCallTypeIcon(String type) {
    switch (type) {
      case 'incoming':
        return Icons.call_received;
      case 'outgoing':
        return Icons.call_made;
      case 'missed':
        return Icons.call_received;
      default:
        return Icons.call;
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }

  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '${minutes}m ${remainingSeconds}s';
  }

  void _showFileDetails(FileInfo file) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(file.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Path: ${file.path}'),
            Text('Size: ${_formatFileSize(file.size)}'),
            Text('Type: ${file.type}'),
            Text('Modified: ${_formatDate(file.lastModified)}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showPhotoDetails(PhotoInfo photo) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(photo.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Path: ${photo.path}'),
            Text('Size: ${_formatFileSize(photo.size)}'),
            Text('Date Taken: ${_formatDate(photo.dateTaken)}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showContactDetails(ContactInfo contact) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(contact.displayName),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (contact.phoneNumbers.isNotEmpty) ...[
                const Text('Phone Numbers:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                ...contact.phoneNumbers.map((phone) => Text(phone)),
                const SizedBox(height: 8),
              ],
              if (contact.emails.isNotEmpty) ...[
                const Text('Emails:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                ...contact.emails.map((email) => Text(email)),
                const SizedBox(height: 8),
              ],
              if (contact.company.isNotEmpty) ...[
                const Text('Company:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Text(contact.company),
                const SizedBox(height: 8),
              ],
              if (contact.jobTitle.isNotEmpty) ...[
                const Text('Job Title:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Text(contact.jobTitle),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showSmsDetails(SmsInfo sms) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(sms.address),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Type: ${sms.type.toUpperCase()}'),
            Text('Date: ${_formatDate(sms.date)}'),
            const SizedBox(height: 8),
            const Text('Message:',
                style: TextStyle(fontWeight: FontWeight.bold)),
            Text(sms.body),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showCallDetails(CallLogInfo call) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(call.name.isNotEmpty ? call.name : call.number),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Number: ${call.number}'),
            Text('Type: ${call.type.toUpperCase()}'),
            Text('Duration: ${_formatDuration(call.duration)}'),
            Text('Time: ${_formatDate(call.timestamp)}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}
