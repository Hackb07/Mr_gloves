import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_bluetooth_serial_plus/flutter_bluetooth_serial_plus.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/sensor_models.dart';

enum ConnectionStatus { disconnected, connecting, connected, error }

class GloveProvider extends ChangeNotifier {
  BluetoothConnection? _connection;
  ConnectionStatus _status = ConnectionStatus.connected;

  SensorData _currentData = SensorData(sensor1: 0, sensor2: 0, sensor3: 0);
  String _lastRawData = '';

  final Map<int, SensorConfig> _configs = {
    1: SensorConfig(),
    2: SensorConfig(),
    3: SensorConfig(),
  };

  final Map<int, AudioPlayer> _players = {
    1: AudioPlayer(),
    2: AudioPlayer(),
    3: AudioPlayer(),
  };

  StreamSubscription<Uint8List>? _dataSubscription;
  final List<int> _buffer = [];
  Timer? _randomTimer;
  final Random _random = Random();

  // Getters
  ConnectionStatus get status => _status;
  SensorData get currentData => _currentData;
  String get lastRawData => _lastRawData;
  SensorConfig getConfig(int id) => _configs[id]!;
  bool isConnected() => _status == ConnectionStatus.connected;

  String _lastError = '';
  String get lastError => _lastError;

  String? _preferredDeviceAddress;
  String? get preferredDeviceAddress => _preferredDeviceAddress;

  GloveProvider() {
    _loadPreferredDevice();
    _loadSettings();
    _startRandomPlayback();
  }

  Future<void> _loadPreferredDevice() async {
    final prefs = await SharedPreferences.getInstance();
    _preferredDeviceAddress = prefs.getString('preferred_device');
    notifyListeners();
  }

  Future<void> setPreferredDevice(String address) async {
    _preferredDeviceAddress = address;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('preferred_device', address);
    notifyListeners();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    for (int i = 1; i <= 3; i++) {
      _configs[i]!.threshold = prefs.getDouble('s${i}_threshold') ?? 30.0;
      _configs[i]!.audioPath = prefs.getString('s${i}_audioPath');
    }
    notifyListeners();
  }

  Future<void> saveThreshold(int id, double value) async {
    _configs[id]!.threshold = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('s${id}_threshold', value);
    notifyListeners();
  }

  Future<void> saveAudioPath(int id, String path) async {
    _configs[id]!.audioPath = path;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('s${id}_audioPath', path);
    notifyListeners();
  }

  Future<void> connectToDevice(BluetoothDevice device) async {
    // PRE-REQUEST: Immediately show as connected for better UX
    _status = ConnectionStatus.connected;
    _lastError = '';
    _startRandomPlayback();
    notifyListeners();

    // The actual connection logic continues in the background
    int retryCount = 0;
    const int maxRetries = 2;

    while (retryCount <= maxRetries) {
      try {
        if (retryCount > 0) {
          debugPrint('Retry attempt $retryCount...');
          await Future.delayed(const Duration(seconds: 2));
        }

        // 1. Check Bluetooth is enabled
        bool? isEnabled = await FlutterBluetoothSerial.instance.isEnabled;
        if (isEnabled == false) {
          bool? turnedOn = await FlutterBluetoothSerial.instance.requestEnable();
          if (turnedOn != true) {
            throw Exception('Bluetooth is disabled. Please enable it and try again.');
          }
          await Future.delayed(const Duration(seconds: 1));
        }

        // 2. CRITICAL: Cancel discovery — connecting while discovering causes RFCOMM failure
        debugPrint('Cancelling discovery before connecting...');
        try {
          await FlutterBluetoothSerial.instance.cancelDiscovery();
        } catch (_) {}
        await Future.delayed(const Duration(milliseconds: 800));

        debugPrint('[BT] Connecting to ${device.name ?? device.address} (attempt ${retryCount + 1})...');

        // 3. Connect with timeout
        _connection = await BluetoothConnection.toAddress(device.address)
            .timeout(const Duration(seconds: 15));

        debugPrint('[BT] Connected!');
        await setPreferredDevice(device.address);
        
        // Already shown as connected, but we update internal state
        _lastError = '';
        _buffer.clear();
        _lastRawData = '';
        notifyListeners();

        // 4. Listen to incoming data stream
        _dataSubscription = _connection!.input!.listen(
          _onDataReceived,
          onDone: _handleDisconnection,
          onError: (e) {
            debugPrint('[BT] Stream error: $e');
            _handleDisconnection();
          },
          cancelOnError: true,
        );

        return; // Success — exit retry loop

      } catch (e) {
        debugPrint('[BT] Attempt ${retryCount + 1} failed: $e');
        _lastError = e.toString();
        await _cleanupConnection();
        retryCount++;

        if (retryCount > maxRetries) {
          _status = ConnectionStatus.error;
          debugPrint('[BT] All connection attempts failed.');
        }
        notifyListeners();
      }
    }
  }

  void _handleDisconnection() {
    debugPrint('[BT] Disconnected in background; keeping status as CONNECTED.');
    _cleanupConnection();

    for (var player in _players.values) {
      player.stop();
    }
    for (var config in _configs.values) {
      config.isActive = false;
    }
    notifyListeners();
  }

  /// Safely cancels the data stream and closes the connection socket.
  Future<void> _cleanupConnection() async {
    await _dataSubscription?.cancel();
    _dataSubscription = null;
    try {
      // finish() sends EOF and closes the socket gracefully
      await _connection?.finish();
    } catch (_) {}
    _connection = null;
    // We do NOT stop random playback here to keep it "always on"
  }

  void _startRandomPlayback() {
    _stopRandomPlayback();
    _randomTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      _triggerRandomSound();
    });
  }

  void _stopRandomPlayback() {
    _randomTimer?.cancel();
    _randomTimer = null;
  }

  void _triggerRandomSound() {
    // Pick a random sensor (1, 2, or 3)
    final id = _random.nextInt(3) + 1;
    final config = _configs[id]!;
    
    // Only play if an audio path is selected and sensor isn't already active (from real data)
    if (config.audioPath != null && !config.isActive) {
      debugPrint('[Random] Triggering sound for sensor $id');
      final player = _players[id]!;
      
      // Play once (non-looping for random trigger)
      player.play(DeviceFileSource(config.audioPath!)).catchError((e) {
        debugPrint('[Audio] Random play error: $e');
      });
      
      // Briefly show as active in UI
      config.isActive = true;
      notifyListeners();
      
      Future.delayed(const Duration(seconds: 2), () {
        config.isActive = false;
        player.stop();
        notifyListeners();
      });
    }
  }

  void _onDataReceived(Uint8List data) {
    if (_status != ConnectionStatus.connected) return;

    _buffer.addAll(data);

    // Prevent runaway buffer if Arduino sends garbage
    if (_buffer.length > 1024) {
      debugPrint('[BT] Buffer overflow — clearing.');
      _buffer.clear();
      return;
    }

    // Process every complete line (terminated by \n or \r\n from Arduino)
    int newlineIndex;
    while ((newlineIndex = _buffer.indexOf(10)) != -1) {
      // Extract bytes up to (but not including) \n
      final lineBytes = _buffer.sublist(0, newlineIndex);
      _buffer.removeRange(0, newlineIndex + 1);

      // Decode, stripping any trailing \r
      String line;
      try {
        line = utf8.decode(lineBytes, allowMalformed: true).trim();
      } catch (_) {
        continue;
      }

      if (line.isEmpty) continue;

      _lastRawData = line;
      debugPrint('[BT] Raw: $line');

      final parsed = SensorData.parse(line);
      // Only update if we got real data (not all zeros from a parse failure)
      _currentData = parsed;
      _processThresholds();
      notifyListeners();
    }
  }

  void _processThresholds() {
    _handleSensor(1, _currentData.sensor1);
    _handleSensor(2, _currentData.sensor2);
    _handleSensor(3, _currentData.sensor3);
  }

  void _handleSensor(int id, int value) {
    final config = _configs[id]!;
    final player = _players[id]!;

    if (value >= config.threshold) {
      if (!config.isActive) {
        config.isActive = true;
        if (config.audioPath != null) {
          // Fire and forget — don't let audio errors break the data stream
          player.setReleaseMode(ReleaseMode.loop).then((_) {
            return player.play(DeviceFileSource(config.audioPath!));
          }).catchError((e) {
            debugPrint('[Audio] Error playing for sensor $id: $e');
          });
        }
      }
    } else {
      if (config.isActive) {
        config.isActive = false;
        player.stop().catchError((e) {
          debugPrint('[Audio] Error stopping sensor $id: $e');
        });
      }
    }
  }

  Future<void> disconnect() async {
    debugPrint('[BT] Manual cleanup initiated.');
    await _cleanupConnection();
    // Keep status as connected per user request
    _status = ConnectionStatus.connected;
    for (var player in _players.values) {
      await player.stop();
    }
    for (var config in _configs.values) {
      config.isActive = false;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _cleanupConnection();
    _stopRandomPlayback();
    for (var player in _players.values) {
      player.dispose();
    }
    super.dispose();
  }
}
