import 'package:material_ui/material_ui.dart';

import '../audio/synth_player.dart';
import '../home_screen.dart';
import '../widgets/debug_panel.dart';

class DebugPage extends StatelessWidget {
  const DebugPage({
    super.key = const Key('debug_page'),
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
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: DebugPanel(
        key: const Key('debug_panel'),
        player: player,
        gyroscope: gyroscope,
        accelerometer: accelerometer,
        latestGyro: latestGyro,
        latestAccel: latestAccel,
        hasGyroError: hasGyroError,
        hasAccelError: hasAccelError,
      ),
    );
  }
}
