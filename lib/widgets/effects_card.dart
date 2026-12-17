import 'package:material_ui/material_ui.dart';

import '../audio/audio_effects.dart';
import '../audio/motion_mapping.dart';
import '../audio/synth_player.dart';
import 'axis_visualizer.dart';

class EffectsCard extends StatelessWidget {
  const EffectsCard({super.key, required this.player});

  final SynthPlayer player;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final effects = player.effects;
        final mapping = player.motionMapping;
        final activeCount = effects.activeEffects.length;

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Sound Effects',
                        style: textTheme.titleMedium,
                      ),
                    ),
                    Text('$activeCount active', style: textTheme.labelMedium),
                  ],
                ),
                const SizedBox(height: 12),
                _EffectSection(
                  title: AudioEffectType.reverb.label,
                  mappedAxis: mapping.axisForTarget(AudioTarget.reverbMix),
                  switchKey: const Key('effect_reverb_switch'),
                  enabled: effects.reverb.enabled,
                  onToggle: (enabled) => player.setReverb(
                    effects.reverb.copyWith(enabled: enabled),
                  ),
                  children: [
                    _ParameterSlider(
                      sliderKey: const Key('effect_reverb_wet_slider'),
                      label: 'Wet',
                      valueLabel: '${(effects.reverb.wet * 100).round()}%',
                      value: effects.reverb.wet,
                      min: 0.0,
                      max: 1.0,
                      onChanged: (wet) =>
                          player.setReverb(effects.reverb.copyWith(wet: wet)),
                    ),
                    _ParameterSlider(
                      sliderKey: const Key('effect_reverb_room_slider'),
                      label: 'Room Size',
                      valueLabel: '${(effects.reverb.roomSize * 100).round()}%',
                      value: effects.reverb.roomSize,
                      min: 0.0,
                      max: 1.0,
                      onChanged: (roomSize) => player.setReverb(
                        effects.reverb.copyWith(roomSize: roomSize),
                      ),
                    ),
                  ],
                ),
                const Divider(),
                _EffectSection(
                  title: AudioEffectType.lowPass.label,
                  mappedAxis: mapping.axisForTarget(AudioTarget.lowPassCutoff),
                  switchKey: const Key('effect_lowPass_switch'),
                  enabled: effects.lowPass.enabled,
                  onToggle: (enabled) => player.setLowPass(
                    effects.lowPass.copyWith(enabled: enabled),
                  ),
                  children: [
                    _ParameterSlider(
                      sliderKey: const Key('effect_lowPass_cutoff_slider'),
                      label: 'Cutoff',
                      valueLabel: '${effects.lowPass.cutoffHz.round()} Hz',
                      value: effects.lowPass.cutoffHz,
                      min: 80.0,
                      max: 12000.0,
                      onChanged: (cutoffHz) => player.setLowPass(
                        effects.lowPass.copyWith(cutoffHz: cutoffHz),
                      ),
                    ),
                    _ParameterSlider(
                      sliderKey: const Key('effect_lowPass_resonance_slider'),
                      label: 'Resonance',
                      valueLabel: effects.lowPass.resonance.toStringAsFixed(1),
                      value: effects.lowPass.resonance,
                      min: 0.5,
                      max: 10.0,
                      onChanged: (resonance) => player.setLowPass(
                        effects.lowPass.copyWith(resonance: resonance),
                      ),
                    ),
                  ],
                ),
                const Divider(),
                _EffectSection(
                  title: AudioEffectType.highPass.label,
                  mappedAxis: mapping.axisForTarget(AudioTarget.highPassCutoff),
                  switchKey: const Key('effect_highPass_switch'),
                  enabled: effects.highPass.enabled,
                  onToggle: (enabled) => player.setHighPass(
                    effects.highPass.copyWith(enabled: enabled),
                  ),
                  children: [
                    _ParameterSlider(
                      sliderKey: const Key('effect_highPass_cutoff_slider'),
                      label: 'Cutoff',
                      valueLabel: '${effects.highPass.cutoffHz.round()} Hz',
                      value: effects.highPass.cutoffHz,
                      min: 20.0,
                      max: 6000.0,
                      onChanged: (cutoffHz) => player.setHighPass(
                        effects.highPass.copyWith(cutoffHz: cutoffHz),
                      ),
                    ),
                    _ParameterSlider(
                      sliderKey: const Key('effect_highPass_resonance_slider'),
                      label: 'Resonance',
                      valueLabel: effects.highPass.resonance.toStringAsFixed(1),
                      value: effects.highPass.resonance,
                      min: 0.5,
                      max: 10.0,
                      onChanged: (resonance) => player.setHighPass(
                        effects.highPass.copyWith(resonance: resonance),
                      ),
                    ),
                  ],
                ),
                const Divider(),
                _EffectSection(
                  title: AudioEffectType.echo.label,
                  mappedAxis: mapping.axisForTarget(AudioTarget.echoMix),
                  switchKey: const Key('effect_echo_switch'),
                  enabled: effects.echo.enabled,
                  onToggle: (enabled) =>
                      player.setEcho(effects.echo.copyWith(enabled: enabled)),
                  children: [
                    _ParameterSlider(
                      sliderKey: const Key('effect_echo_wet_slider'),
                      label: 'Wet',
                      valueLabel: '${(effects.echo.wet * 100).round()}%',
                      value: effects.echo.wet,
                      min: 0.0,
                      max: 1.0,
                      onChanged: (wet) =>
                          player.setEcho(effects.echo.copyWith(wet: wet)),
                    ),
                    _ParameterSlider(
                      sliderKey: const Key('effect_echo_delay_slider'),
                      label: 'Delay',
                      valueLabel:
                          '${(effects.echo.delaySeconds * 1000).round()} ms',
                      value: effects.echo.delaySeconds,
                      min: 0.05,
                      max: 1.5,
                      onChanged: (delaySeconds) => player.setEcho(
                        effects.echo.copyWith(delaySeconds: delaySeconds),
                      ),
                    ),
                    _ParameterSlider(
                      sliderKey: const Key('effect_echo_decay_slider'),
                      label: 'Decay',
                      valueLabel: '${(effects.echo.decay * 100).round()}%',
                      value: effects.echo.decay,
                      min: 0.05,
                      max: 0.9,
                      onChanged: (decay) =>
                          player.setEcho(effects.echo.copyWith(decay: decay)),
                    ),
                  ],
                ),
                const Divider(),
                _EffectSection(
                  title: AudioEffectType.flanger.label,
                  mappedAxis: mapping.axisForTarget(AudioTarget.flangerRate),
                  switchKey: const Key('effect_flanger_switch'),
                  enabled: effects.flanger.enabled,
                  onToggle: (enabled) => player.setFlanger(
                    effects.flanger.copyWith(enabled: enabled),
                  ),
                  children: [
                    _ParameterSlider(
                      sliderKey: const Key('effect_flanger_wet_slider'),
                      label: 'Wet',
                      valueLabel: '${(effects.flanger.wet * 100).round()}%',
                      value: effects.flanger.wet,
                      min: 0.0,
                      max: 1.0,
                      onChanged: (wet) =>
                          player.setFlanger(effects.flanger.copyWith(wet: wet)),
                    ),
                    _ParameterSlider(
                      sliderKey: const Key('effect_flanger_freq_slider'),
                      label: 'Rate',
                      valueLabel:
                          '${effects.flanger.freq.toStringAsFixed(1)} Hz',
                      value: effects.flanger.freq,
                      min: 0.1,
                      max: 12.0,
                      onChanged: (freq) => player.setFlanger(
                        effects.flanger.copyWith(freq: freq),
                      ),
                    ),
                    _ParameterSlider(
                      sliderKey: const Key('effect_flanger_delay_slider'),
                      label: 'Delay',
                      valueLabel: effects.flanger.delay.toStringAsFixed(2),
                      value: effects.flanger.delay,
                      min: 0.1,
                      max: 3.0,
                      onChanged: (delay) => player.setFlanger(
                        effects.flanger.copyWith(delay: delay),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _EffectSection extends StatelessWidget {
  const _EffectSection({
    required this.title,
    required this.mappedAxis,
    required this.switchKey,
    required this.enabled,
    required this.onToggle,
    required this.children,
  });

  final String title;
  final MotionAxis? mappedAxis;
  final Key switchKey;
  final bool enabled;
  final ValueChanged<bool> onToggle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      title,
                      style: textTheme.titleSmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (mappedAxis case final axis?) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: axisColor(axis).withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: axisColor(axis).withValues(alpha: 0.7),
                            ),
                          ),
                          child: Text(
                            'Axis ${axis.label}',
                            style: textTheme.labelSmall?.copyWith(
                              color: axisColor(axis),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch(key: switchKey, value: enabled, onChanged: onToggle),
          ],
        ),
        ...children,
      ],
    );
  }
}

class _ParameterSlider extends StatelessWidget {
  const _ParameterSlider({
    required this.sliderKey,
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final Key sliderKey;
  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: textTheme.bodyMedium)),
            Text(
              valueLabel,
              style: textTheme.bodyMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        Slider(
          key: sliderKey,
          value: value.isFinite ? value.clamp(min, max) : min,
          min: min,
          max: max,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
