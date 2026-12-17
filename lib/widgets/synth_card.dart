import 'package:material_ui/material_ui.dart';

import '../audio/frequency_scale.dart';
import '../audio/motion_mapping.dart';
import '../audio/synth_player.dart';
import '../audio/waveform.dart';
import 'axis_visualizer.dart';

class SynthCard extends StatefulWidget {
  const SynthCard({super.key, required this.player});

  final SynthPlayer player;

  @override
  State<SynthCard> createState() => _SynthCardState();
}

class _SynthCardState extends State<SynthCard> {
  late final AppLifecycleListener _lifecycle;
  bool _isBusy = false;

  SynthPlayer get _player => widget.player;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onPause: _stop);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    setState(() => _isBusy = true);
    try {
      if (_player.isPlaying) {
        await _player.stop();
      } else {
        await _player.start();
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _stop() async {
    await _player.stop();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: _player,
      builder: (context, _) {
        final isPlaying = _player.isPlaying;
        final freqAxis = _player.motionMapping.axisForTarget(
          AudioTarget.frequency,
        );
        final vibratoAxis = _player.motionMapping.axisForTarget(
          AudioTarget.vibrato,
        );

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Synth', style: textTheme.titleMedium),
                    ),
                    FilledButton.icon(
                      onPressed: _isBusy ? null : _toggle,
                      icon: Icon(isPlaying ? Icons.stop : Icons.play_arrow),
                      label: Text(isPlaying ? 'Stop' : 'Start'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SegmentedButton<Waveform>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                  ),
                  segments: [
                    for (final waveform in Waveform.values)
                      ButtonSegment(
                        value: waveform,
                        label: Text(waveform.label),
                      ),
                  ],
                  selected: {_player.waveform},
                  onSelectionChanged: (selection) =>
                      _player.setWaveform(selection.single),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              'Frequency',
                              style: textTheme.labelLarge,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (freqAxis != null) ...[
                            const SizedBox(width: 6),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: _AxisBadge(axis: freqAxis),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${_player.frequency.round()} Hz',
                      style: textTheme.labelLarge?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                Slider(
                  key: const Key('synth_frequency_slider'),
                  value: sliderFromFrequency(_player.frequency).clamp(0.0, 1.0),
                  onChanged: (position) =>
                      _player.setFrequency(frequencyFromSlider(position)),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              'Vibrato',
                              style: textTheme.labelLarge,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (vibratoAxis != null) ...[
                            const SizedBox(width: 6),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: _AxisBadge(axis: vibratoAxis),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${(_player.vibrato * 100).round()}%',
                      style: textTheme.labelLarge?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                Slider(
                  key: const Key('synth_vibrato_slider'),
                  value: _player.vibrato.clamp(0.0, 1.0),
                  onChanged: _player.setVibrato,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AxisBadge extends StatelessWidget {
  const _AxisBadge({required this.axis});

  final MotionAxis axis;

  @override
  Widget build(BuildContext context) {
    final color = axisColor(axis);
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Text(
        'Axis ${axis.label}',
        style: textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
