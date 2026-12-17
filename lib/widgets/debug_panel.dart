import 'package:material_ui/material_ui.dart';

import '../audio/motion_mapping.dart';
import '../audio/synth_player.dart';
import '../home_screen.dart';

class DebugPanel extends StatelessWidget {
  const DebugPanel({
    super.key = const Key('debug_panel'),
    required this.player,
    required this.gyroscope,
    required this.accelerometer,
    this.latestGyro,
    this.latestAccel,
    this.hasGyroError = false,
    this.hasAccelError = false,
  });

  final SynthPlayer player;
  final Stream<Vector3>? gyroscope;
  final Stream<Vector3>? accelerometer;
  final Vector3? latestGyro;
  final Vector3? latestAccel;
  final bool hasGyroError;
  final bool hasAccelError;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SensorReadoutCard(
          title: 'Accelerometer',
          unit: 'm/s²',
          stream: accelerometer,
          latestValue: latestAccel,
          hasError: hasAccelError,
        ),
        const SizedBox(height: 16),
        _SensorReadoutCard(
          title: 'Gyroscope',
          unit: 'rad/s',
          stream: gyroscope,
          latestValue: latestGyro,
          hasError: hasGyroError,
        ),
        const SizedBox(height: 16),
        ListenableBuilder(
          listenable: player,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ActiveEffectsCard(player: player),
              const SizedBox(height: 16),
              _DebugInfoCard(player: player),
            ],
          ),
        ),
      ],
    );
  }
}

class _SensorReadoutCard extends StatelessWidget {
  const _SensorReadoutCard({
    required this.title,
    required this.unit,
    required this.stream,
    required this.latestValue,
    required this.hasError,
  });

  final String title;
  final String unit;
  final Stream<Vector3>? stream;
  final Vector3? latestValue;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$title ($unit)', style: textTheme.titleMedium),
            const SizedBox(height: 12),
            if (stream == null && latestValue == null && !hasError)
              const Text('Sensors not available on this platform')
            else if (hasError)
              const Text('Sensor not available on this device')
            else
              StreamBuilder<Vector3>(
                stream: stream,
                initialData: latestValue,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Text('Sensor not available on this device');
                  }
                  final value = snapshot.data ?? latestValue;
                  if (value == null) {
                    return const Text('Waiting for data…');
                  }
                  return Row(
                    children: [
                      Expanded(
                        child: _AxisValue(label: 'x', value: value.x),
                      ),
                      Expanded(
                        child: _AxisValue(label: 'y', value: value.y),
                      ),
                      Expanded(
                        child: _AxisValue(label: 'z', value: value.z),
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _AxisValue extends StatelessWidget {
  const _AxisValue({required this.label, required this.value});

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: textTheme.labelLarge),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            _formatFixed(value, 2),
            maxLines: 1,
            style: textTheme.headlineSmall?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

String _formatFixed(double value, int fractionDigits) =>
    value.isFinite ? value.toStringAsFixed(fractionDigits) : '--';

String _formatRounded(double value, String suffix) =>
    value.isFinite ? '${value.round()}$suffix' : '--';

class _ActiveEffectsCard extends StatelessWidget {
  const _ActiveEffectsCard({required this.player});

  final SynthPlayer player;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final active = player.activeEffects;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Active Sound Effects', style: textTheme.titleMedium),
            const SizedBox(height: 12),
            if (active.isEmpty)
              const Text('None')
            else
              for (final type in active)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 2,
                        child: Text(type.label, style: textTheme.labelLarge),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 3,
                        child: Text(
                          player.effects.summaryFor(type),
                          textAlign: TextAlign.end,
                          style: textTheme.bodyMedium?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _DebugInfoCard extends StatelessWidget {
  const _DebugInfoCard({required this.player});

  final SynthPlayer player;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final mapping = player.motionMapping;
    final presetName = MotionPresets.byId(mapping.presetId)?.name ?? 'Custom';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Debug Info', style: textTheme.titleMedium),
            const SizedBox(height: 12),
            _DebugInfoRow(label: 'Preset', value: presetName),
            for (final axis in MotionAxis.values)
              _DebugInfoRow(
                label: 'Axis ${axis.label}',
                value:
                    '${axis.label} -> ${mapping[axis].target.label}'
                    '${mapping[axis].inverted && mapping[axis].target != AudioTarget.none ? ' (Inverted)' : ''}',
              ),
            _DebugInfoRow(
              label: 'Playback',
              value: player.isPlaying ? 'Playing' : 'Stopped',
            ),
            _DebugInfoRow(
              label: 'Frequency',
              value: _formatRounded(player.frequency, ' Hz'),
            ),
            _DebugInfoRow(
              label: 'Output Frequency',
              value: _formatRounded(player.currentOutputFrequency, ' Hz'),
            ),
            _DebugInfoRow(
              label: 'Volume',
              value: _formatRounded(player.volume * 100, '%'),
            ),
            _DebugInfoRow(label: 'Pan', value: _formatFixed(player.pan, 2)),
            _DebugInfoRow(
              label: 'Vibrato',
              value: _formatRounded(player.vibrato * 100, '%'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DebugInfoRow extends StatelessWidget {
  const _DebugInfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: textTheme.labelLarge)),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodyMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
