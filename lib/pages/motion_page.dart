import 'package:material_ui/material_ui.dart';

import '../audio/synth_player.dart';
import '../widgets/motion_config_card.dart';

class MotionPage extends StatelessWidget {
  const MotionPage({
    super.key = const Key('motion_page'),
    required this.player,
  });

  final SynthPlayer player;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: MotionConfigCard(player: player),
    );
  }
}
