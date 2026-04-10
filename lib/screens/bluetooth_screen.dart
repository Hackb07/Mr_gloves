import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bluetooth_serial_plus/flutter_bluetooth_serial_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../providers/glove_provider.dart';

class BluetoothScreen extends StatefulWidget {
  const BluetoothScreen({super.key});

  @override
  State<BluetoothScreen> createState() => _BluetoothScreenState();
}

class _BluetoothScreenState extends State<BluetoothScreen> {
  List<BluetoothDevice> _devices = [];
  bool _isScanning = false;

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: 'SETTINGS',
          textColor: Colors.white,
          onPressed: () => openAppSettings(),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _checkPermissionsAndList();
  }

  Future<void> _checkPermissionsAndList() async {
    // Request all relevant permissions
    Map<Permission, PermissionStatus> statuses = await [
      if (Platform.isAndroid) ...[
        Permission.bluetooth,
        Permission.bluetoothConnect,
        Permission.bluetoothScan,
        Permission.location,
      ]
    ].request();

    debugPrint('Permission results: $statuses');

    // On Android 12+, BLUETOOTH_CONNECT is the most important one.
    bool connectGranted = statuses[Permission.bluetoothConnect]?.isGranted ?? true;
    
    if (connectGranted) {
      _listDevices();
    } else {
      _showError('Please allow "Nearby Devices" permission in settings to connect.');
    }
  }

  StreamSubscription<BluetoothDiscoveryResult>? _discoverySubscription;

  Future<void> _listDevices() async {
    setState(() => _isScanning = true);
    _devices.clear();
    
    try {
      // 1. Start with already bonded devices
      List<BluetoothDevice> bondedDevices = await FlutterBluetoothSerial.instance.getBondedDevices();
      setState(() {
        _devices = bondedDevices;
      });

      // 2. Start discovery for new/unbonded devices
      await _discoverySubscription?.cancel();
      _discoverySubscription =
          FlutterBluetoothSerial.instance.startDiscovery().listen(
        (r) {
          if (!mounted) return;
          setState(() {
            final idx = _devices
                .indexWhere((d) => d.address == r.device.address);
            if (idx >= 0) {
              _devices[idx] = r.device;
            } else {
              _devices.add(r.device);
            }
          });
        },
        onDone: () {
          // Android signalled end of discovery
          if (mounted && _isScanning) {
            setState(() => _isScanning = false);
          }
        },
        onError: (e) {
          debugPrint('Discovery error: $e');
          if (mounted) setState(() => _isScanning = false);
        },
        cancelOnError: true,
      );

      // Safety cap — stop after 30 s regardless
      Future.delayed(const Duration(seconds: 30)).then((_) {
        if (mounted && _isScanning) _stopDiscovery();
      });


    } catch (e) {
      debugPrint('Error listing devices: $e');
      if (mounted) {
        setState(() => _isScanning = false);
        _showError('Scanning failed: $e');
      }
    }
  }

  void _stopDiscovery() {
    _discoverySubscription?.cancel();
    _discoverySubscription = null;
    FlutterBluetoothSerial.instance.cancelDiscovery();
    setState(() => _isScanning = false);
  }

  @override
  void dispose() {
    _discoverySubscription?.cancel();
    FlutterBluetoothSerial.instance.cancelDiscovery();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final glove = context.watch<GloveProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Search Devices'),
        actions: [
          IconButton(
            icon: _isScanning ? const Icon(Icons.stop) : const Icon(Icons.refresh),
            onPressed: _isScanning ? _stopDiscovery : _listDevices,
          )
        ],
      ),
      body: Column(
        children: [
          if (_isScanning)
            const LinearProgressIndicator(minHeight: 2),
          Container(
            padding: const EdgeInsets.all(24.0),
            width: double.infinity,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withAlpha(10),
            ),
            child: Column(
              children: [
                Icon(
                  _isScanning ? Icons.bluetooth_searching : Icons.bluetooth, 
                  size: 48, 
                  color: Theme.of(context).colorScheme.primary
                ),
                const SizedBox(height: 16),
                Text(
                  _isScanning ? 'Scanning for devices...' : 'Discovery Paused',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Make sure your Smart Glove is powered on\nand in pairing mode.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey, fontSize: 13),
                ),
              ],
            ),
          ),
          Expanded(
            child: _devices.isEmpty && !_isScanning
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.bluetooth_disabled, size: 64, color: Colors.black12),
                        const SizedBox(height: 16),
                        const Text('No devices found', style: TextStyle(color: Colors.grey)),
                        TextButton(onPressed: _listDevices, child: const Text('Retry Scan')),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _devices.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final device = _devices[index];
                      final isBonded = device.isBonded;
                      
                      return Card(
                        margin: EdgeInsets.zero,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: isBonded 
                              ? Theme.of(context).colorScheme.primary.withAlpha(60) 
                              : Colors.black.withAlpha(10),
                            width: isBonded ? 2 : 1,
                          ),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          leading: CircleAvatar(
                            backgroundColor: (isBonded ? Theme.of(context).colorScheme.primary : Colors.grey).withAlpha(20),
                            child: Icon(
                              isBonded ? Icons.bluetooth_connected : Icons.bluetooth, 
                              color: isBonded ? Theme.of(context).colorScheme.primary : Colors.grey
                            ),
                          ),
                          title: Text(
                            device.name ?? 'Unknown Device', 
                            style: const TextStyle(fontWeight: FontWeight.bold)
                          ),
                          subtitle: Text(
                            '${device.address}${isBonded ? " (Bonded)" : ""}', 
                            style: const TextStyle(fontSize: 12)
                          ),
                          trailing: glove.status == ConnectionStatus.connecting 
                            ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.chevron_right),
                          onTap: () async {
                            if (glove.status != ConnectionStatus.connected) {
                               await glove.connectToDevice(device);
                               if (mounted && context.mounted) {
                                 if (glove.status == ConnectionStatus.connected) {
                                   Navigator.pop(context);
                                 } else if (glove.status == ConnectionStatus.error) {
                                   _showError(glove.lastError);
                                 }
                               }
                            }
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
