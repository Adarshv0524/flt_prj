import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/supabase_service.dart';
import '../../services/data_access_service.dart';
import '../../models/device_info.dart';
import 'device_data_viewer.dart';
import 'enhanced_remote_control.dart';

class EnhancedDeviceList extends StatefulWidget {
  const EnhancedDeviceList({super.key});

  @override
  State<EnhancedDeviceList> createState() => _EnhancedDeviceListState();
}

class _EnhancedDeviceListState extends State<EnhancedDeviceList> {
  List<DeviceInfo> _signedInDevices = [];
  bool _isLoading = true;
  String _selectedView = 'grid';

  @override
  void initState() {
    super.initState();
    _loadDevices();
  }

  Future<void> _loadDevices() async {
    setState(() => _isLoading = true);
    final supabaseService = context.read<SupabaseService>();
    final allDevices = await supabaseService.getDevices();
    final signedIn = allDevices.where((device) => device.isSignedIn).toList();

    setState(() {
      _signedInDevices = signedIn;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Connected Devices'),
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(_selectedView == 'grid' ? Icons.list : Icons.grid_view),
            onPressed: () {
              setState(() {
                _selectedView = _selectedView == 'grid' ? 'list' : 'grid';
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadDevices,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              context.read<SupabaseService>().signOut();
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
      body: _buildDeviceView(),
    );
  }

  Widget _buildDeviceView() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_signedInDevices.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.devices_other, size: 80, color: Colors.grey[400]),
            const SizedBox(height: 24),
            Text(
              'No Connected Devices',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.grey[600],
                  ),
            ),
            const SizedBox(height: 12),
            Text(
              'Users need to sign in with Google to appear here',
              style: TextStyle(color: Colors.grey[500]),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: _loadDevices,
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh'),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadDevices,
      child: SingleChildScrollView(
        // FIXED: Added scrolling
        padding: const EdgeInsets.all(16),
        child: _selectedView == 'grid' ? _buildGridView() : _buildListView(),
      ),
    );
  }

  Widget _buildGridView() {
    return GridView.builder(
      shrinkWrap: true, // FIXED: Allow grid to size itself
      physics:
          const NeverScrollableScrollPhysics(), // FIXED: Disable internal scrolling
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 0.75, // FIXED: Adjusted ratio for better fit
      ),
      itemCount: _signedInDevices.length,
      itemBuilder: (context, index) {
        return _buildCompactDeviceCard(_signedInDevices[index]);
      },
    );
  }

  Widget _buildListView() {
    return ListView.builder(
      shrinkWrap: true, // FIXED: Allow list to size itself
      physics:
          const NeverScrollableScrollPhysics(), // FIXED: Disable internal scrolling
      itemCount: _signedInDevices.length,
      itemBuilder: (context, index) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: _buildCompactDeviceCard(_signedInDevices[index],
              isListView: true),
        );
      },
    );
  }

  Widget _buildCompactDeviceCard(DeviceInfo device, {bool isListView = false}) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12), // Reduced padding
        child: Column(
          mainAxisSize: MainAxisSize.min, // FIXED: Use minimum space
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // User Header - Compact
            Row(
              children: [
                CircleAvatar(
                  radius: 16, // Smaller avatar
                  backgroundImage: device.photoUrl != null
                      ? NetworkImage(device.photoUrl!)
                      : null,
                  child: device.photoUrl == null
                      ? Text(
                          device.displayName?.substring(0, 1).toUpperCase() ??
                              'U',
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.bold),
                        )
                      : null,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        device.displayName ?? 'Unknown User',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        device.email ?? 'No email',
                        style: TextStyle(color: Colors.grey[600], fontSize: 11),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.green,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Online',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8), // Reduced spacing

            // Device Info - Compact
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(6),
              ),
              child: Column(
                children: [
                  _buildCompactInfoRow(Icons.smartphone, device.deviceName),
                  _buildCompactInfoRow(Icons.android, device.osVersion),
                  _buildCompactInfoRow(
                      Icons.access_time, _formatTime(device.lastSeen)),
                ],
              ),
            ),

            const SizedBox(height: 8), // Reduced spacing

            // Action Buttons - Compact
            if (isListView)
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => _initiateRemoteSession(device),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        padding: const EdgeInsets.symmetric(vertical: 6),
                      ),
                      child: const Text('View', style: TextStyle(fontSize: 11)),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _viewDeviceData(device),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                      ),
                      child: const Text('Data', style: TextStyle(fontSize: 11)),
                    ),
                  ),
                ],
              )
            else
              Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 28, // Fixed compact height
                    child: ElevatedButton(
                      onPressed: () => _initiateRemoteSession(device),
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green),
                      child: const Text('View Screen',
                          style: TextStyle(fontSize: 10)),
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    width: double.infinity,
                    height: 28, // Fixed compact height
                    child: OutlinedButton(
                      onPressed: () => _viewDeviceData(device),
                      child: const Text('Access Data',
                          style: TextStyle(fontSize: 10)),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactInfoRow(IconData icon, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        children: [
          Icon(icon, size: 12, color: Colors.grey[600]),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 10),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  // Keep existing methods: _initiateRemoteSession, _viewDeviceData, _formatTime
  Future<void> _initiateRemoteSession(DeviceInfo device) async {
    final supabaseService = context.read<SupabaseService>();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Starting remote session...'),
          ],
        ),
      ),
    );

    try {
      final session = await supabaseService.createSession(
        agentDeviceId: device.deviceId,
        sessionType: 'screen_share',
      );

      if (session == null) throw Exception('Failed to create session');

      if (mounted) {
        Navigator.of(context).pop();
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => EnhancedRemoteControlScreen(
              agentDevice: device,
              session: session,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to start session: $e')),
        );
      }
    }
  }

  void _viewDeviceData(DeviceInfo device) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DeviceDataViewer(device: device),
      ),
    );
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inHours < 1) {
      return '${difference.inMinutes} min ago';
    } else if (difference.inDays < 1) {
      return '${difference.inHours} hr ago';
    } else {
      return '${difference.inDays} days ago';
    }
  }
}
