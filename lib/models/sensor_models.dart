class SensorData {
  final int sensor1;
  final int sensor2;
  final int sensor3;

  const SensorData({
    required this.sensor1,
    required this.sensor2,
    required this.sensor3,
  });

  /// Parse a comma-separated string from the Arduino.
  /// Handles formats like:
  ///   "120,85,30"         (bare values)
  ///   "S1:120,S2:85,S3:30" (labeled)
  ///   "120, 85, 30\r\n"   (with whitespace / CRLF)
  factory SensorData.parse(String raw) {
    try {
      // Strip everything except digits, commas, and minus signs
      final cleaned = raw.replaceAll(RegExp(r'[^0-9,\-]'), '');
      final parts = cleaned.split(',');

      if (parts.length >= 3) {
        final s1 = int.tryParse(parts[0]) ?? 0;
        final s2 = int.tryParse(parts[1]) ?? 0;
        final s3 = int.tryParse(parts[2]) ?? 0;
        return SensorData(sensor1: s1, sensor2: s2, sensor3: s3);
      }
    } catch (_) {
      // Fall through to default
    }
    return const SensorData(sensor1: 0, sensor2: 0, sensor3: 0);
  }

  @override
  String toString() => 'S1: $sensor1, S2: $sensor2, S3: $sensor3';
}

class SensorConfig {
  double threshold;
  String? audioPath;
  bool isActive;

  SensorConfig({
    this.threshold = 30.0,
    this.audioPath,
    this.isActive = false,
  });
}
