import 'package:material_ui/material_ui.dart';

import '../audio/motion_mapping.dart';
import '../audio/synth_player.dart';
import 'axis_visualizer.dart';

class MotionConfigCard extends StatelessWidget {
  const MotionConfigCard({super.key, required this.player});

  final SynthPlayer player;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final mapping = player.motionMapping;
        final isCustom = mapping.presetId == null;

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
                        '3-Axis Motion Mapping',
                        style: textTheme.titleMedium,
                      ),
                    ),
                    if (isCustom)
                      Chip(
                        key: const Key('motion_custom_indicator'),
                        label: const Text('Custom'),
                        visualDensity: VisualDensity.compact,
                        backgroundColor: colorScheme.secondaryContainer,
                        labelStyle: textTheme.labelMedium?.copyWith(
                          color: colorScheme.onSecondaryContainer,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                AxisVisualizer(player: player),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 12),
                Text('Presets', style: textTheme.labelLarge),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final preset in MotionPresets.all)
                      ChoiceChip(
                        key: Key('motion_preset_${preset.id}'),
                        label: Text(preset.name),
                        selected: mapping.presetId == preset.id,
                        onSelected: (_) => player.setMotionPreset(preset),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                for (final axis in MotionAxis.values) ...[
                  _AxisMappingRow(
                    axis: axis,
                    mapping: mapping[axis],
                    onTargetChanged: (target) =>
                        player.setAxisMapping(axis, target),
                    onInvertChanged: (inverted) => player.setAxisMapping(
                      axis,
                      mapping[axis].target,
                      inverted: inverted,
                    ),
                  ),
                  if (axis != MotionAxis.z) const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AxisMappingRow extends StatelessWidget {
  const _AxisMappingRow({
    required this.axis,
    required this.mapping,
    required this.onTargetChanged,
    required this.onInvertChanged,
  });

  final MotionAxis axis;
  final AxisMapping mapping;
  final ValueChanged<AudioTarget> onTargetChanged;
  final ValueChanged<bool> onInvertChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final color = axisColor(axis);
    final isMapped = mapping.target != AudioTarget.none;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 280;
        final axisLabel = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color),
            ),
            const SizedBox(width: 6),
            Text('Axis ${axis.label}', style: textTheme.labelLarge),
          ],
        );
        final invertChip = FilterChip(
          key: Key('motion_axis_${axis.name}_invert'),
          label: const Text('Invert'),
          selected: mapping.inverted && isMapped,
          showCheckmark: false,
          visualDensity: VisualDensity.compact,
          onSelected: isMapped ? onInvertChanged : null,
        );

        return Row(
          children: [
            SizedBox(
              width: compact ? 62 : 76,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: axisLabel,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButton<AudioTarget>(
                key: Key('motion_axis_${axis.name}_dropdown'),
                isExpanded: true,
                value: mapping.target,
                items: [
                  for (final target in AudioTarget.values)
                    DropdownMenuItem<AudioTarget>(
                      value: target,
                      child: Text(
                        target.label,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (target) {
                  if (target != null) {
                    onTargetChanged(target);
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            if (compact)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 72),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: invertChip,
                ),
              )
            else
              invertChip,
          ],
        );
      },
    );
  }
}
