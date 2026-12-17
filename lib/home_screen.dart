import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:vibewave/audio/synth_player.dart';

import 'widgets/debug_panel.dart';
import 'widgets/effects_card.dart';
import 'widgets/motion_config_card.dart';
import 'widgets/synth_card.dart';

typedef Vector3 = ({double x, double y, double z});

bool get _sensorsSupported =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.gyroscope,
    this.accelerometer,
    this.player,
    this.initialDebugMode = false,
  });

  final Stream<GyroscopeEvent>? gyroscope;
  final Stream<AccelerometerEvent>? accelerometer;
  final SynthPlayer? player;
  final bool initialDebugMode;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final SynthPlayer _player;
  late bool _debugMode;

  Stream<Vector3>? _gyroscope;
  Stream<Vector3>? _accelerometer;

  StreamSubscription<Vector3>? _accelSub;
  StreamSubscription<Vector3>? _gyroSub;

  Vector3? _latestGyro;
  Vector3? _latestAccel;
  bool _gyroError = false;
  bool _accelError = false;

  @override
  void initState() {
    super.initState();
    _player = widget.player ?? SynthPlayer();
    _debugMode = widget.initialDebugMode;

    final gyroscope =
        widget.gyroscope ??
        (_sensorsSupported
            ? gyroscopeEventStream(samplingPeriod: SensorInterval.gameInterval)
            : null);
    final accelerometer =
        widget.accelerometer ??
        (_sensorsSupported
            ? accelerometerEventStream(
                samplingPeriod: SensorInterval.gameInterval,
              )
            : null);

    _gyroscope = gyroscope
        ?.map((e) => (x: e.x, y: e.y, z: e.z))
        .asBroadcastStream();
    _accelerometer = accelerometer
        ?.map((e) => (x: e.x, y: e.y, z: e.z))
        .asBroadcastStream();

    _startSensorListeners();
  }

  void _startSensorListeners() {
    _accelSub = _accelerometer?.listen(
      (accel) {
        if (!accel.x.isFinite || !accel.y.isFinite || !accel.z.isFinite) {
          return;
        }
        _latestAccel = accel;
        _accelError = false;

        _player.applyAccelerometerSample(accel);

        if (_debugMode && mounted) {
          setState(() {});
        }
      },
      onError: (_) {
        _accelError = true;
        if (_debugMode && mounted) {
          setState(() {});
        }
      },
    );

    // Gyroscope is tracked only for Debug Mode telemetry; audio parameters are
    // controlled exclusively by mapped accelerometer axes.
    _gyroSub = _gyroscope?.listen(
      (gyro) {
        if (!gyro.x.isFinite || !gyro.y.isFinite || !gyro.z.isFinite) {
          return;
        }
        _latestGyro = gyro;
        _gyroError = false;

        if (_debugMode && mounted) {
          setState(() {});
        }
      },
      onError: (_) {
        _gyroError = true;
        if (_debugMode && mounted) {
          setState(() {});
        }
      },
    );
  }

  @override
  void dispose() {
    _accelSub?.cancel();
    _gyroSub?.cancel();
    if (widget.player == null) {
      _player.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('VibeWave'),
        actions: [
          IconButton(
            key: const Key('debug_mode_toggle'),
            tooltip: _debugMode ? 'Disable Debug Mode' : 'Enable Debug Mode',
            icon: Icon(
              _debugMode ? Icons.bug_report : Icons.bug_report_outlined,
            ),
            onPressed: () => setState(() => _debugMode = !_debugMode),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SynthCard(player: _player),
            const SizedBox(height: 16),
            MotionConfigCard(player: _player),
            const SizedBox(height: 16),
            EffectsCard(player: _player),
            if (_debugMode) ...[
              const SizedBox(height: 16),
              DebugPanel(
                key: const Key('debug_panel'),
                player: _player,
                gyroscope: _gyroscope,
                accelerometer: _accelerometer,
                latestGyro: _latestGyro,
                latestAccel: _latestAccel,
                hasGyroError: _gyroError,
                hasAccelError: _accelError,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
