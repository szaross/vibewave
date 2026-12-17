import 'package:material_ui/material_ui.dart';

import '../audio/motion_mapping.dart';
import '../audio/synth_player.dart';
import '../widgets/axis_visualizer.dart';
import '../widgets/synth_card.dart';

class PlayPage extends StatelessWidget {
  const PlayPage({
    super.key = const Key('play_page'),
    required this.player,
    this.onConfigureMotion,
  });

  final SynthPlayer player;
  final VoidCallback? onConfigureMotion;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SynthCard(player: player),
          const SizedBox(height: 16),
          ListenableBuilder(
            listenable: player,
            builder: (context, _) {
              final mapping = player.motionMapping;
              final presetName =
                  MotionPresets.byId(mapping.presetId)?.name ?? 'Custom';

              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '3-Axis Motion',
                                  style: textTheme.titleMedium,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  presetName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (onConfigureMotion != null)
                            TextButton(
                              key: const Key('play_configure_motion_button'),
                              onPressed: onConfigureMotion,
                              child: const Text('Configure'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      AxisVisualizer(player: player),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
