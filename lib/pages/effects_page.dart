import 'package:material_ui/material_ui.dart';

import '../audio/synth_player.dart';
import '../widgets/effects_card.dart';

class EffectsPage extends StatelessWidget {
  const EffectsPage({
    super.key = const Key('effects_page'),
    required this.player,
  });

  final SynthPlayer player;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: EffectsCard(player: player),
    );
  }
}
