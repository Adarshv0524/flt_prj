import 'package:flutter/material.dart';
import '../models/session.dart';

class SessionRequestDialog extends StatelessWidget {
  final RemoteSession session;

  const SessionRequestDialog({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          Icon(Icons.gpp_good_outlined, color: Colors.blue),
          SizedBox(width: 8),
          Text('Connection Request'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'An admin wants to start a remote session.',
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 24),
          _buildInfoRow(
            Icons.desktop_windows,
            'Session Type',
            session.displayType,
          ),
          const SizedBox(height: 12),
          _buildInfoRow(
            Icons.devices,
            'Admin Device ID',
            '${session.adminDeviceId.substring(0, 8)}...',
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false), // Decline
          child: const Text('Decline'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(true), // Accept
          style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
          child: const Text('Accept'),
        ),
      ],
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: Colors.grey[600], size: 20),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(color: Colors.grey, fontSize: 12)),
            Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      ],
    );
  }
}
