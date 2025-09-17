import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';

class DeviceDiscoveryService extends ChangeNotifier {
  static final DeviceDiscoveryService _instance =
      DeviceDiscoveryService._internal();
  factory DeviceDiscoveryService() => _instance;
  DeviceDiscoveryService._internal();

  final List<DiscoveredDevice> _discoveredDevices = [];
  bool _isScanning = false;
  Timer? _scanTimer;
  RawDatagramSocket? _socket;

  // Getters
  List<DiscoveredDevice> get discoveredDevices =>
      List.unmodifiable(_discoveredDevices);
  bool get isScanning => _isScanning;

  // Start device discovery
  Future<void> startDiscovery() async {
    if (_isScanning) return;

    _isScanning = true;
    _discoveredDevices.clear();
    notifyListeners();

    try {
      await _startUDPBroadcast();
      await _startNetworkScan();

      // Auto-stop after 30 seconds
      _scanTimer = Timer(const Duration(seconds: 30), stopDiscovery);
    } catch (e) {
      debugPrint('Device discovery error: $e');
      _isScanning = false;
      notifyListeners();
    }
  }

  // Stop device discovery
  Future<void> stopDiscovery() async {
    if (!_isScanning) return;

    _isScanning = false;
    _scanTimer?.cancel();
    _socket?.close();
    notifyListeners();
  }

  // Start UDP broadcast for local network discovery
  Future<void> _startUDPBroadcast() async {
    try {
      _socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      _socket!.broadcastEnabled = true;

      // Send discovery broadcast
      final discoveryMessage = jsonEncode({
        'type': 'tarang_discovery',
        'version': '1.0',
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });

      final data = utf8.encode(discoveryMessage);
      _socket!.send(data, InternetAddress('255.255.255.255'), 8888);

      // Listen for responses
      _socket!.listen((RawSocketEvent event) {
        if (event == RawSocketEvent.read) {
          final datagram = _socket!.receive();
          if (datagram != null) {
            _handleDiscoveryResponse(datagram);
          }
        }
      });
    } catch (e) {
      debugPrint('UDP broadcast error: $e');
    }
  }

  // Handle discovery response from other devices
  void _handleDiscoveryResponse(Datagram datagram) {
    try {
      final message = utf8.decode(datagram.data);
      final data = jsonDecode(message);

      if (data['type'] == 'tarang_response') {
        final device = DiscoveredDevice.fromJson(data);
        _addDiscoveredDevice(device);
      }
    } catch (e) {
      debugPrint('Discovery response parsing error: $e');
    }
  }

  // Scan local network for Tarang devices
  Future<void> _startNetworkScan() async {
    try {
      // Get local network info
      final interfaces = await NetworkInterface.list(includeLoopback: false);

      for (final interface in interfaces) {
        for (final address in interface.addresses) {
          if (address.type == InternetAddressType.IPv4) {
            await _scanSubnet(address.address);
          }
        }
      }
    } catch (e) {
      debugPrint('Network scan error: $e');
    }
  }

  // Scan specific subnet for devices
  Future<void> _scanSubnet(String baseAddress) async {
    final parts = baseAddress.split('.');
    if (parts.length != 4) return;

    final subnet = '${parts[0]}.${parts[1]}.${parts[2]}';

    // Scan common port for Tarang service
    for (int i = 1; i <= 254; i++) {
      final targetIP = '$subnet.$i';
      _pingDevice(targetIP);
    }
  }

  // Ping device to check if Tarang is running
  Future<void> _pingDevice(String address) async {
    try {
      final socket = await Socket.connect(address, 8889,
          timeout: const Duration(seconds: 2));

      // Send Tarang identification request
      final request = jsonEncode({
        'type': 'tarang_ping',
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });

      socket.write(request);

      // Listen for response
      socket.listen((data) {
        try {
          final response = utf8.decode(data);
          final deviceInfo = jsonDecode(response);

          if (deviceInfo['type'] == 'tarang_device') {
            final device =
                DiscoveredDevice.fromPingResponse(address, deviceInfo);
            _addDiscoveredDevice(device);
          }
        } catch (e) {
          debugPrint('Ping response error: $e');
        }
        socket.close();
      });
    } catch (e) {
      // Device not responding or not a Tarang device - ignore
    }
  }

  // Add discovered device to list
  void _addDiscoveredDevice(DiscoveredDevice device) {
    // Check if device already exists
    final existingIndex =
        _discoveredDevices.indexWhere((d) => d.deviceId == device.deviceId);

    if (existingIndex >= 0) {
      // Update existing device
      _discoveredDevices[existingIndex] = device;
    } else {
      // Add new device
      _discoveredDevices.add(device);
    }

    notifyListeners();
  }

  @override
  void dispose() {
    stopDiscovery();
    super.dispose();
  }
}

// Discovered device model
class DiscoveredDevice {
  final String deviceId;
  final String deviceName;
  final String ipAddress;
  final int port;
  final String osVersion;
  final List<String> capabilities;
  final DateTime discoveredAt;
  final bool isOnline;

  DiscoveredDevice({
    required this.deviceId,
    required this.deviceName,
    required this.ipAddress,
    required this.port,
    required this.osVersion,
    required this.capabilities,
    required this.discoveredAt,
    this.isOnline = true,
  });

  factory DiscoveredDevice.fromJson(Map<String, dynamic> json) {
    return DiscoveredDevice(
      deviceId: json['device_id'] ?? '',
      deviceName: json['device_name'] ?? '',
      ipAddress: json['ip_address'] ?? '',
      port: json['port'] ?? 8889,
      osVersion: json['os_version'] ?? '',
      capabilities: List<String>.from(json['capabilities'] ?? []),
      discoveredAt: DateTime.now(),
      isOnline: json['is_online'] ?? true,
    );
  }

  factory DiscoveredDevice.fromPingResponse(
      String ipAddress, Map<String, dynamic> response) {
    return DiscoveredDevice(
      deviceId: response['device_id'] ?? '',
      deviceName: response['device_name'] ?? 'Unknown Device',
      ipAddress: ipAddress,
      port: response['port'] ?? 8889,
      osVersion: response['os_version'] ?? '',
      capabilities: List<String>.from(response['capabilities'] ?? []),
      discoveredAt: DateTime.now(),
      isOnline: true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'device_id': deviceId,
      'device_name': deviceName,
      'ip_address': ipAddress,
      'port': port,
      'os_version': osVersion,
      'capabilities': capabilities,
      'discovered_at': discoveredAt.toIso8601String(),
      'is_online': isOnline,
    };
  }
}
