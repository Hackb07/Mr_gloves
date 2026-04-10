import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart' as fp;
import '../providers/glove_provider.dart';

class SensorCard extends StatelessWidget {
  final int sensorId;
  final String title;
  final int value;

  const SensorCard({
    super.key,
    required this.sensorId,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final glove = context.watch<GloveProvider>();
    final config = glove.getConfig(sensorId);
    final isActive = config.isActive;

    final primaryColor = Theme.of(context).colorScheme.primary;

    return Card(
      elevation: isActive ? 4 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isActive ? primaryColor : Colors.transparent,
          width: 2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(
                      'Threshold: ${config.threshold.toInt()}°',
                      style: const TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  ],
                ),
                _buildValueIndicator(context, isActive),
              ],
            ),
            const SizedBox(height: 20),
            _buildRealTimeGauge(context, value, config.threshold),
            const SizedBox(height: 24),
            Row(
              children: [
                const Icon(Icons.tune, size: 20, color: Colors.grey),
                const SizedBox(width: 8),
                Expanded(
                  child: Slider(
                    value: config.threshold,
                    min: 0,
                    max: 180,
                    divisions: 18,
                    label: '${config.threshold.toInt()}°',
                    onChanged: (val) => glove.saveThreshold(sensorId, val),
                  ),
                ),
              ],
            ),
            const Divider(height: 32),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Audio Trigger', style: TextStyle(color: Colors.grey, fontSize: 12)),
                      Text(
                        config.audioPath?.split('/').last ?? 'No file selected',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: config.audioPath != null ? Colors.black87 : Colors.red.withAlpha(180),
                          fontSize: 14,
                          fontWeight: config.audioPath != null ? FontWeight.w500 : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: () => _pickAudio(context, glove),
                  icon: const Icon(Icons.audio_file),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildValueIndicator(BuildContext context, bool isActive) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isActive ? primaryColor.withAlpha(25) : Colors.grey.withAlpha(15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: isActive ? primaryColor : Colors.grey,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            isActive ? 'ACTIVE' : 'IDLE',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: isActive ? primaryColor : Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRealTimeGauge(BuildContext context, int val, double threshold) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    final isOver = val >= threshold;

    return Column(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 100,
              height: 100,
              child: CircularProgressIndicator(
                value: val / 180,
                strokeWidth: 10,
                strokeCap: StrokeCap.round,
                backgroundColor: Colors.black.withAlpha(10),
                color: isOver ? primaryColor : Colors.blueGrey.shade200,
              ),
            ),
            Column(
              children: [
                Text(
                  '$val°',
                  style: TextStyle(
                    fontSize: 26, 
                    fontWeight: FontWeight.bold,
                    color: isOver ? primaryColor : Colors.black87,
                  ),
                ),
                const Text('ANGLE', style: TextStyle(fontSize: 10, color: Colors.grey, fontWeight: FontWeight.bold)),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _pickAudio(BuildContext context, GloveProvider glove) async {
    fp.FilePickerResult? result = await fp.FilePicker.pickFiles(
      type: fp.FileType.audio,
    );

    if (result != null && result.files.single.path != null) {
      await glove.saveAudioPath(sensorId, result.files.single.path!);
    }
  }
}
