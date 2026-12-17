import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:vibewave/audio/synth_player.dart';

import 'pages/debug_page.dart';
import 'pages/effects_page.dart';
import 'pages/motion_page.dart';
import 'pages/play_page.dart';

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
    this.initialTabIndex,
  });

  final Stream<GyroscopeEvent>? gyroscope;
  final Stream<AccelerometerEvent>? accelerometer;
  final SynthPlayer? player;
  final bool initialDebugMode;
  final int? initialTabIndex;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const int _playTab = 0;
  static const int _motionTab = 1;
  static const int _effectsTab = 2;
  static const int _debugTab = 3;

  late final SynthPlayer _player;
  late final AppLifecycleListener _lifecycle;
  late bool _debugMode;
  late int _selectedIndex;
  int _lastMainTabIndex = _playTab;
  bool _isPlaybackBusy = false;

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
    _lifecycle = AppLifecycleListener(onPause: _player.stop);
    _debugMode = widget.initialDebugMode;

    final maxIndex = _debugMode ? _debugTab : _effectsTab;
    final defaultIndex = _debugMode ? _debugTab : _playTab;
    _selectedIndex = (widget.initialTabIndex ?? defaultIndex).clamp(
      0,
      maxIndex,
    );
    if (_selectedIndex < _debugTab) {
      _lastMainTabIndex = _selectedIndex;
    }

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

  void _selectTab(int index) {
    setState(() {
      _selectedIndex = index;
      if (index < _debugTab) {
        _lastMainTabIndex = index;
      }
    });
  }

  void _toggleDebugMode() {
    setState(() {
      _debugMode = !_debugMode;
      if (_debugMode) {
        if (_selectedIndex < _debugTab) {
          _lastMainTabIndex = _selectedIndex;
        }
        _selectedIndex = _debugTab;
      } else if (_selectedIndex == _debugTab) {
        _selectedIndex = _lastMainTabIndex;
      }
    });
  }

  Future<void> _togglePlayback() async {
    if (_isPlaybackBusy) return;
    setState(() => _isPlaybackBusy = true);
    try {
      if (_player.isPlaying) {
        await _player.stop();
      } else {
        await _player.start();
      }
    } finally {
      if (mounted) setState(() => _isPlaybackBusy = false);
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _accelSub?.cancel();
    _gyroSub?.cancel();
    if (widget.player == null) {
      _player.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      PlayPage(
        player: _player,
        onConfigureMotion: () => _selectTab(_motionTab),
      ),
      MotionPage(player: _player),
      EffectsPage(player: _player),
      if (_debugMode)
        DebugPage(
          player: _player,
          gyroscope: _gyroscope,
          accelerometer: _accelerometer,
          latestGyro: _latestGyro,
          latestAccel: _latestAccel,
          hasGyroError: _gyroError,
          hasAccelError: _accelError,
        ),
    ];

    final safeIndex = _selectedIndex.clamp(0, pages.length - 1);

    return Scaffold(
      appBar: AppBar(
        title: const Text('VibeWave'),
        actions: [
          ListenableBuilder(
            listenable: _player,
            builder: (context, _) {
              final isPlaying = _player.isPlaying;
              return IconButton(
                key: const Key('appbar_playback_toggle'),
                tooltip: isPlaying ? 'Stop Synth' : 'Start Synth',
                icon: Icon(
                  isPlaying ? Icons.stop_circle : Icons.play_circle_outline,
                ),
                onPressed: _isPlaybackBusy ? null : _togglePlayback,
              );
            },
          ),
          IconButton(
            key: const Key('debug_mode_toggle'),
            tooltip: _debugMode ? 'Disable Debug Mode' : 'Enable Debug Mode',
            icon: Icon(
              _debugMode ? Icons.bug_report : Icons.bug_report_outlined,
            ),
            onPressed: _toggleDebugMode,
          ),
        ],
      ),
      body: IndexedStack(index: safeIndex, children: pages),
      bottomNavigationBar: ListenableBuilder(
        listenable: _player,
        builder: (context, _) {
          final activeEffectsCount = _player.activeEffects.length;
          return NavigationBar(
            key: const Key('bottom_navigation_bar'),
            selectedIndex: safeIndex,
            onDestinationSelected: _selectTab,
            destinations: [
              const NavigationDestination(
                key: Key('nav_play'),
                icon: Icon(Icons.graphic_eq_outlined),
                selectedIcon: Icon(Icons.graphic_eq),
                label: 'Play',
              ),
              const NavigationDestination(
                key: Key('nav_motion'),
                icon: Icon(Icons.screen_rotation_outlined),
                selectedIcon: Icon(Icons.screen_rotation),
                label: 'Motion',
              ),
              NavigationDestination(
                key: const Key('nav_effects'),
                icon: Badge(
                  isLabelVisible: activeEffectsCount > 0,
                  label: Text('$activeEffectsCount'),
                  child: const Icon(Icons.tune_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: activeEffectsCount > 0,
                  label: Text('$activeEffectsCount'),
                  child: const Icon(Icons.tune),
                ),
                label: 'Effects',
              ),
              if (_debugMode)
                const NavigationDestination(
                  key: Key('nav_debug'),
                  icon: Icon(Icons.bug_report_outlined),
                  selectedIcon: Icon(Icons.bug_report),
                  label: 'Debug',
                ),
            ],
          );
        },
      ),
    );
  }
}
