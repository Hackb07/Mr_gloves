import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_bluetooth_serial_plus/flutter_bluetooth_serial_plus.dart';
import '../providers/glove_provider.dart';
import '../widgets/sensor_card.dart';
import 'bluetooth_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final glove = context.watch<GloveProvider>();
    final status = glove.status;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Glove Console',
            style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            icon: Icon(
              status == ConnectionStatus.connected
                  ? Icons.bluetooth_connected
                  : Icons.bluetooth_disabled,
              color: _getStatusColor(status),
            ),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const BluetoothScreen()),
            ),
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Theme.of(context).colorScheme.primary.withAlpha(10),
              Colors.transparent,
            ],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildConnectionCard(context, glove),
            const SizedBox(height: 24),
            SensorCard(
                sensorId: 1,
                title: 'Index Finger (S1)',
                value: glove.currentData.sensor1),
            const SizedBox(height: 16),
            SensorCard(
                sensorId: 2,
                title: 'Middle Finger (S2)',
                value: glove.currentData.sensor2),
            const SizedBox(height: 16),
            SensorCard(
                sensorId: 3,
                title: 'Ring Finger (S3)',
                value: glove.currentData.sensor3),
          ],
        ),
      ),
    );
  }

  Widget _buildConnectionCard(BuildContext context, GloveProvider glove) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- Status Row ---
            Row(
              children: [
                CircleAvatar(
                  backgroundColor:
                      _getStatusColor(glove.status).withAlpha(30),
                  child: Icon(Icons.bluetooth,
                      color: _getStatusColor(glove.status)),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Device Status',
                          style:
                              TextStyle(color: Colors.grey, fontSize: 12)),
                      Text(
                        _getStatusText(glove.status),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: _getStatusColor(glove.status),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // --- Error message ---
            if (glove.status == ConnectionStatus.error &&
                glove.lastError.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.withAlpha(15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.withAlpha(40)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline,
                        color: Colors.red, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        glove.lastError,
                        style: const TextStyle(
                            color: Colors.red, fontSize: 12),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // --- Connect buttons ---
            if (glove.status != ConnectionStatus.connected) ...[
              const SizedBox(height: 16),
              if (glove.preferredDeviceAddress != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ElevatedButton.icon(
                    onPressed: glove.status == ConnectionStatus.connecting
                        ? null
                        : () async {
                            final device = BluetoothDevice(
                              address: glove.preferredDeviceAddress!,
                              name: 'Smart Glove',
                            );
                            await glove.connectToDevice(device);
                          },
                    icon: glove.status == ConnectionStatus.connecting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.bolt),
                    label: Text(
                      glove.status == ConnectionStatus.connecting
                          ? 'Connecting...'
                          : 'Quick Connect  (${glove.preferredDeviceAddress!.substring(0, 8)}...)',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).primaryColor,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 48),
                    ),
                  ),
                ),
              ElevatedButton(
                onPressed: glove.status == ConnectionStatus.connecting
                    ? null
                    : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const BluetoothScreen()),
                        ),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                ),
                child: const Text('Search New Devices'),
              ),
            ],

            // --- Raw data stream (debug panel) ---
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(14),
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.black.withAlpha(5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.black.withAlpha(10)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.terminal, size: 14, color: Colors.grey),
                      SizedBox(width: 8),
                      Text(
                        'RAW DATA STREAM',
                        style: TextStyle(
                          fontSize: 10,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    glove.isConnected()
                        ? (glove.lastRawData.isNotEmpty
                            ? glove.lastRawData
                            : 'Connected — waiting for first packet...')
                        : 'Not connected',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (glove.isConnected()) ...[
                    const SizedBox(height: 6),
                    Text(
                      'S1: ${glove.currentData.sensor1}  |  S2: ${glove.currentData.sensor2}  |  S3: ${glove.currentData.sensor3}',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getStatusText(ConnectionStatus status) {
    switch (status) {
      case ConnectionStatus.connected:
        return 'CONNECTED';
      case ConnectionStatus.connecting:
        return 'CONNECTING...';
      case ConnectionStatus.error:
        return 'CONNECTION FAILED';
      case ConnectionStatus.disconnected:
        return 'NOT CONNECTED';
    }
  }

  Color _getStatusColor(ConnectionStatus status) {
    switch (status) {
      case ConnectionStatus.connected:
        return Colors.green;
      case ConnectionStatus.connecting:
        return Colors.orange;
      case ConnectionStatus.error:
        return Colors.red;
      case ConnectionStatus.disconnected:
        return Colors.grey;
    }
  }
}
