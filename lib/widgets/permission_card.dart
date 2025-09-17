import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/permissions.dart';

class PermissionCard extends StatelessWidget {
  final Permission permission;
  final PermissionStatus status;
  final VoidCallback onRequest;
  final bool isRequired;
  final bool isRequesting;

  const PermissionCard({
    super.key,
    required this.permission,
    required this.status,
    required this.onRequest,
    required this.isRequired,
    this.isRequesting = false,
  });

  @override
  Widget build(BuildContext context) {
    final permissionManager = PermissionManager();

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: _getStatusColor(status),
          child: Text(
            permissionManager.getPermissionIcon(permission),
            style: const TextStyle(fontSize: 20),
          ),
        ),
        title: Text(
          _getPermissionName(permission),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isRequired && !status.isGranted ? Colors.red[700] : null,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(permissionManager.getPermissionDescription(permission)),
            const SizedBox(height: 4),
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: _getStatusColor(status).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border:
                        Border.all(color: _getStatusColor(status), width: 1),
                  ),
                  child: Text(
                    _getStatusText(status),
                    style: TextStyle(
                      color: _getStatusColor(status),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (isRequired)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.orange, width: 1),
                    ),
                    child: const Text(
                      'REQUIRED',
                      style: TextStyle(
                        color: Colors.orange,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        trailing: _buildTrailingWidget(),
        onTap:
            !status.isGranted && !status.isPermanentlyDenied ? onRequest : null,
      ),
    );
  }

  Widget _buildTrailingWidget() {
    if (isRequesting) {
      return const SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }

    if (status.isGranted) {
      return Icon(Icons.check_circle, color: Colors.green[600]);
    } else if (status.isPermanentlyDenied) {
      return Icon(Icons.settings, color: Colors.grey[600]);
    } else {
      return ElevatedButton(
        onPressed: onRequest,
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          minimumSize: Size.zero,
        ),
        child: const Text('Grant'),
      );
    }
  }

  Color _getStatusColor(PermissionStatus status) {
    switch (status) {
      case PermissionStatus.granted:
        return Colors.green;
      case PermissionStatus.denied:
        return Colors.orange;
      case PermissionStatus.permanentlyDenied:
        return Colors.red;
      case PermissionStatus.restricted:
        return Colors.grey;
      case PermissionStatus.limited:
        return Colors.blue;
      case PermissionStatus.provisional:
        return Colors.purple;
    }
  }

  String _getStatusText(PermissionStatus status) {
    switch (status) {
      case PermissionStatus.granted:
        return 'GRANTED';
      case PermissionStatus.denied:
        return 'DENIED';
      case PermissionStatus.permanentlyDenied:
        return 'BLOCKED';
      case PermissionStatus.restricted:
        return 'RESTRICTED';
      case PermissionStatus.limited:
        return 'LIMITED';
      case PermissionStatus.provisional:
        return 'PROVISIONAL';
    }
  }

  String _getPermissionName(Permission permission) {
    switch (permission) {
      case Permission.camera:
        return 'Camera';
      case Permission.microphone:
        return 'Microphone';
      case Permission.storage:
        return 'Storage';
      case Permission.location:
        return 'Location';
      case Permission.contacts:
        return 'Contacts';
      case Permission.calendar:
        return 'Calendar';
      case Permission.sms:
        return 'SMS';
      case Permission.phone:
        return 'Phone';
      case Permission.notification:
        return 'Notifications';
      default:
        return permission.toString().split('.').last.toUpperCase();
    }
  }
}
