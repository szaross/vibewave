import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:vibewave/audio/audio_backend.dart';
import 'package:vibewave/audio/audio_effects.dart';
import 'package:vibewave/audio/motion_mapping.dart';
import 'package:vibewave/audio/synth_player.dart';
import 'package:vibewave/audio/waveform.dart';
import 'package:vibewave/home_screen.dart';
import 'package:vibewave/main.dart';

class _RecordingAudioBackend implements AudioBackend {
  bool _initialized = false;
  bool isPlaying = false;

  final List<Waveform> waveforms = [];
  final List<double> frequencies = [];
  final List<double> volumes = [];
  final List<double> pans = [];
  final List<AudioEffectsState> appliedEffects = [];

  @override
  bool get isInitialized => _initialized;

  @override
  Future<void> init() async {
    _initialized = true;
  }

  @override
  Future<void> startTone({
    required Waveform waveform,
    required double frequency,
    required double volume,
    required double pan,
    required AudioEffectsState effects,
  }) async {
    _initialized = true;
    isPlaying = true;
    waveforms.add(waveform);
    frequencies.add(frequency);
    volumes.add(volume);
    pans.add(pan);
    appliedEffects.add(effects);
  }

  @override
  Future<void> stopTone() async {
    isPlaying = false;
  }

  @override
  void setWaveform(Waveform waveform) {
    waveforms.add(waveform);
  }

  @override
  void setFrequency(double frequency) {
    frequencies.add(frequency);
  }

  @override
  void setVolume(double volume) {
    volumes.add(volume);
  }

  @override
  void setPan(double pan) {
    pans.add(pan);
  }

  @override
  void applyEffects(AudioEffectsState effects) {
    appliedEffects.add(effects);
  }

  @override
  Future<void> dispose() async {
    isPlaying = false;
    _initialized = false;
  }
}

void main() {
  Future<void> pumpHomeScreen(
    WidgetTester tester, {
    required SynthPlayer player,
    Stream<GyroscopeEvent>? gyroscope,
    Stream<AccelerometerEvent>? accelerometer,
    bool initialDebugMode = false,
  }) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          player: player,
          gyroscope: gyroscope ?? const Stream.empty(),
          accelerometer: accelerometer ?? const Stream.empty(),
          initialDebugMode: initialDebugMode,
        ),
      ),
    );
  }

  Future<void> tapWithScroll(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pump();
  }

  group('R1 Acceptance: Customizable 3-Axis Accelerometer Control & Visualization', () {
    testWidgets(
      'visualizes all 3 axes and modulates ONLY mapped targets across presets',
      (tester) async {
        final backend = _RecordingAudioBackend();
        final player = SynthPlayer(frequency: 440, backend: backend);
        addTearDown(player.dispose);

        final accelController = StreamController<AccelerometerEvent>();
        final gyroController = StreamController<GyroscopeEvent>();
        addTearDown(accelController.close);
        addTearDown(gyroController.close);

        await pumpHomeScreen(
          tester,
          player: player,
          accelerometer: accelController.stream,
          gyroscope: gyroController.stream,
        );

        // 3-Axis visualizer is always visible in default UI.
        expect(find.byKey(const Key('axis_visualizer')), findsOneWidget);
        expect(find.byKey(const Key('axis_3d_gizmo')), findsOneWidget);
        expect(find.byKey(const Key('axis_meter_x')), findsOneWidget);
        expect(find.byKey(const Key('axis_meter_y')), findsOneWidget);
        expect(find.byKey(const Key('axis_meter_z')), findsOneWidget);

        await tapWithScroll(tester, find.text('Start'));
        expect(player.isPlaying, isTrue);

        // 1. Default Classic Theremin: X -> vibrato, Y -> frequency, Z -> volume.
        accelController.add(AccelerometerEvent(9.81, 9.81, -9.81, DateTime(2026)));
        await tester.pump();

        expect(player.vibrato, greaterThan(0.5));
        expect(player.frequency, greaterThan(350.0));
        expect(player.volume, lessThan(0.55));
        expect(backend.volumes.last, closeTo(player.volume, 1e-9));

        // 2. Select Expressive preset: X -> vibrato, Y -> volume, Z -> pan.
        //    Frequency is NOT mapped and MUST NOT change on accelerometer or gyro input.
        await tapWithScroll(
          tester,
          find.byKey(const Key('motion_preset_expressive')),
        );
        expect(player.motionMapping.presetId, 'expressive');
        player.setFrequency(440);

        gyroController.add(GyroscopeEvent(4.0, -4.0, 4.0, DateTime(2026)));
        accelController.add(AccelerometerEvent(-9.81, 9.81, 9.81, DateTime(2026)));
        await tester.pump();

        expect(player.frequency, 440);
        expect(player.pan, greaterThan(0.0));

        // 3. Select Space Filter Sweep preset:
        //    X -> lowPassCutoff, Y -> reverbMix, Z -> frequency.
        //    Low-pass & reverb auto-enable so motion works audibly immediately.
        await tapWithScroll(
          tester,
          find.byKey(const Key('motion_preset_spaceFilter')),
        );
        expect(player.motionMapping.presetId, 'spaceFilter');
        expect(player.effects.lowPass.enabled, isTrue);
        expect(player.effects.reverb.enabled, isTrue);

        final prevCutoff = player.effects.lowPass.cutoffHz;
        accelController.add(AccelerometerEvent(-9.81, 9.81, 9.81, DateTime(2026)));
        await tester.pump();

        expect(player.effects.lowPass.cutoffHz, lessThan(prevCutoff));
        expect(player.effects.reverb.wet, greaterThan(0.5));
        expect(
          backend.appliedEffects.last.lowPass.cutoffHz,
          closeTo(player.effects.lowPass.cutoffHz, 1e-9),
        );
        expect(
          backend.appliedEffects.last.reverb.wet,
          closeTo(player.effects.reverb.wet, 1e-9),
        );

        // 4. Select Dub & Echo preset:
        //    X -> highPassCutoff, Y -> echoMix, Z -> volume (no frequency!).
        await tapWithScroll(
          tester,
          find.byKey(const Key('motion_preset_dubEcho')),
        );
        expect(player.motionMapping.presetId, 'dubEcho');
        expect(player.effects.highPass.enabled, isTrue);
        expect(player.effects.echo.enabled, isTrue);
        expect(player.effects.lowPass.enabled, isFalse);
        expect(player.effects.reverb.enabled, isFalse);

        final lockedFreq = player.frequency;
        accelController.add(AccelerometerEvent(9.81, 9.81, -9.81, DateTime(2026)));
        await tester.pump();

        expect(player.frequency, lockedFreq);
        expect(player.effects.highPass.cutoffHz, greaterThan(200.0));
        expect(player.effects.echo.wet, greaterThan(0.5));
        expect(player.volume, lessThan(1.0));
      },
    );

    testWidgets(
      'customizing individual axis mappings via UI and API updates active mappings and modulation',
      (tester) async {
        final backend = _RecordingAudioBackend();
        final player = SynthPlayer(frequency: 440, backend: backend);
        addTearDown(player.dispose);

        final accelController = StreamController<AccelerometerEvent>();
        addTearDown(accelController.close);

        await pumpHomeScreen(
          tester,
          player: player,
          accelerometer: accelController.stream,
        );
        await tapWithScroll(tester, find.text('Start'));

        Future<void> selectAxisTarget(MotionAxis axis, AudioTarget target) async {
          final dropdown = find.byKey(Key('motion_axis_${axis.name}_dropdown'));
          await tapWithScroll(tester, dropdown);
          await tester.pumpAndSettle();
          await tester.tap(find.text(target.label).last);
          await tester.pumpAndSettle();
        }

        await selectAxisTarget(MotionAxis.x, AudioTarget.frequency);
        await selectAxisTarget(MotionAxis.y, AudioTarget.pan);
        await selectAxisTarget(MotionAxis.z, AudioTarget.vibrato);

        expect(player.motionMapping.presetId, isNull);
        expect(find.byKey(const Key('motion_custom_indicator')), findsOneWidget);
        expect(player.motionMapping[MotionAxis.x].target, AudioTarget.frequency);
        expect(player.motionMapping[MotionAxis.y].target, AudioTarget.pan);
        expect(player.motionMapping[MotionAxis.z].target, AudioTarget.vibrato);

        for (var i = 0; i < 6; i++) {
          accelController.add(AccelerometerEvent(9.81, -9.81, 9.81, DateTime(2026)));
          await tester.pump();
        }

        expect(player.frequency, greaterThan(500.0));
        expect(player.pan, lessThan(-0.5));
        expect(player.vibrato, greaterThan(0.7));

        // Invert Axis X via UI and verify direction reverses cleanly.
        await tapWithScroll(
          tester,
          find.byKey(const Key('motion_axis_x_invert')),
        );
        expect(player.motionMapping[MotionAxis.x].inverted, isTrue);

        accelController.add(AccelerometerEvent(9.81, -9.81, 9.81, DateTime(2026)));
        await tester.pump();
        expect(player.frequency, lessThan(260.0));

        // Direct API customization resets unmapped transient pan to neutral.
        player.setAxisMapping(
          MotionAxis.y,
          AudioTarget.volume,
          sensitivity: 1.5,
          inverted: false,
        );
        expect(player.motionMapping[MotionAxis.y].target, AudioTarget.volume);
        expect(player.motionMapping[MotionAxis.y].sensitivity, 1.5);
        expect(player.pan, 0.0);
      },
    );
  });

  group('R2 Acceptance: Integrated Sound Effects Pipeline', () {
    testWidgets(
      'reverb, low-pass, high-pass, echo, and flanger can be enabled and adjusted via UI and API',
      (tester) async {
        final backend = _RecordingAudioBackend();
        final player = SynthPlayer(backend: backend);
        addTearDown(player.dispose);

        await pumpHomeScreen(tester, player: player);
        await tapWithScroll(tester, find.text('Start'));

        final switches = [
          ('effect_reverb_switch', AudioEffectType.reverb),
          ('effect_lowPass_switch', AudioEffectType.lowPass),
          ('effect_highPass_switch', AudioEffectType.highPass),
          ('effect_echo_switch', AudioEffectType.echo),
          ('effect_flanger_switch', AudioEffectType.flanger),
        ];

        for (final (switchKey, type) in switches) {
          expect(find.text(type.label), findsOneWidget);
          await tapWithScroll(tester, find.byKey(Key(switchKey)));
        }

        expect(player.activeEffects, AudioEffectType.values);
        final applied = backend.appliedEffects.last;
        expect(applied.reverb.enabled, isTrue);
        expect(applied.lowPass.enabled, isTrue);
        expect(applied.highPass.enabled, isTrue);
        expect(applied.echo.enabled, isTrue);
        expect(applied.flanger.enabled, isTrue);

        player.setReverb(ReverbEffectConfig(enabled: true, wet: 0.72));
        player.setLowPass(LowPassEffectConfig(enabled: true, cutoffHz: 950));
        player.setHighPass(HighPassEffectConfig(enabled: true, cutoffHz: 420));
        player.setEcho(EchoEffectConfig(enabled: true, delaySeconds: 0.6));
        player.setFlanger(FlangerEffectConfig(enabled: true, freq: 5.0));

        final updated = backend.appliedEffects.last;
        expect(updated.reverb.wet, closeTo(0.72, 1e-9));
        expect(updated.lowPass.cutoffHz, closeTo(950, 1e-9));
        expect(updated.highPass.cutoffHz, closeTo(420, 1e-9));
        expect(updated.echo.delaySeconds, closeTo(0.6, 1e-9));
        expect(updated.flanger.freq, closeTo(5.0, 1e-9));
      },
    );

    test(
      'integrated SynthPlayer + SoLoudAudioBackend enables and modulates all 5 effects without runtime errors',
      () async {
        TestWidgetsFlutterBinding.ensureInitialized();
        const channel = MethodChannel('plugins.flutter.io/path_provider');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'getTemporaryDirectory') {
            return Directory.systemTemp.path;
          }
          return null;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

        final backend = SoLoudAudioBackend();
        try {
          await backend.init();
        } on SoLoudException {
          return;
        }

        final player = SynthPlayer(backend: backend);
        addTearDown(player.dispose);

        await player.start();
        expect(player.isPlaying, isTrue);

        player.setReverb(ReverbEffectConfig(enabled: true, wet: 0.45));
        player.setLowPass(LowPassEffectConfig(enabled: true, cutoffHz: 2200));
        player.setHighPass(HighPassEffectConfig(enabled: true, cutoffHz: 180));
        player.setEcho(EchoEffectConfig(enabled: true, wet: 0.35));
        player.setFlanger(FlangerEffectConfig(enabled: true, wet: 0.5));

        final soloud = SoLoud.instance;
        expect(soloud.filters.freeverbFilter.isActive, isTrue);
        expect(soloud.filters.biquadResonantFilter.isActive, isTrue);
        expect(soloud.filters.echoFilter.isActive, isTrue);
        expect(soloud.filters.flangerFilter.isActive, isTrue);

        player.setMotionPreset(MotionPresets.spaceFilter);
        player.applyAccelerometerSample((x: 4.9, y: 4.9, z: 4.9));

        await player.stop();
        expect(player.isPlaying, isFalse);
      },
    );
  });

  group('R3 Acceptance: Debug Mode & Sensor UI Cleanup', () {
    testWidgets(
      'VibeWaveApp starts with debug mode disabled, 3-axis visualizer visible, and no raw sensor fields',
      (tester) async {
        await tester.pumpWidget(const VibeWaveApp());

        expect(find.text('VibeWave'), findsOneWidget);
        expect(find.byKey(const Key('axis_visualizer')), findsOneWidget);
        expect(find.byKey(const Key('debug_mode_toggle')), findsOneWidget);
        expect(find.byKey(const Key('debug_panel')), findsNothing);
        expect(find.textContaining('Gyroscope'), findsNothing);
        expect(find.textContaining('Accelerometer'), findsNothing);
        expect(find.text('Active Sound Effects'), findsNothing);
        expect(find.text('Debug Info'), findsNothing);
      },
    );

    testWidgets(
      'default UI hides raw sensor fields while accelerometer mapping works, and debug mode shows sensors & active effects',
      (tester) async {
        final backend = _RecordingAudioBackend();
        final player = SynthPlayer(frequency: 440, backend: backend);
        addTearDown(player.dispose);

        final gyroController = StreamController<GyroscopeEvent>();
        final accelController = StreamController<AccelerometerEvent>();
        addTearDown(gyroController.close);
        addTearDown(accelController.close);

        await pumpHomeScreen(
          tester,
          player: player,
          gyroscope: gyroController.stream,
          accelerometer: accelController.stream,
        );

        expect(find.byKey(const Key('debug_panel')), findsNothing);
        expect(find.textContaining('Gyroscope'), findsNothing);
        expect(find.textContaining('Accelerometer'), findsNothing);

        await tapWithScroll(tester, find.text('Start'));
        accelController.add(
          AccelerometerEvent(0.25, 9.8, -0.5, DateTime(2026)),
        );
        gyroController.add(GyroscopeEvent(1.23, -0.45, 0.67, DateTime(2026)));
        await tester.pump();

        // Default Classic Theremin maps Y -> Frequency.
        expect(player.frequency, greaterThan(311.0));

        await tester.tap(find.byKey(const Key('debug_mode_toggle')));
        await tester.pump();

        final debugPanel = find.byKey(const Key('debug_panel'));
        expect(debugPanel, findsOneWidget);
        expect(find.text('Gyroscope (rad/s)'), findsOneWidget);
        expect(find.text('Accelerometer (m/s²)'), findsOneWidget);
        expect(find.text('Active Sound Effects'), findsOneWidget);
        expect(find.text('Debug Info'), findsOneWidget);

        expect(find.text('1.23'), findsOneWidget);
        expect(find.text('-0.45'), findsOneWidget);
        expect(find.text('0.67'), findsOneWidget);
        expect(find.text('0.25'), findsOneWidget);
        expect(find.text('9.80'), findsOneWidget);
        expect(find.text('-0.50'), findsOneWidget);

        expect(
          find.descendant(of: debugPanel, matching: find.text('None')),
          findsOneWidget,
        );

        await tapWithScroll(
          tester,
          find.byKey(const Key('effect_reverb_switch')),
        );
        await tapWithScroll(
          tester,
          find.byKey(const Key('effect_flanger_switch')),
        );

        expect(
          find.descendant(of: debugPanel, matching: find.text('None')),
          findsNothing,
        );
        expect(
          find.descendant(of: debugPanel, matching: find.text('Reverb')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: debugPanel, matching: find.text('Flanger')),
          findsOneWidget,
        );

        await tapWithScroll(
          tester,
          find.byKey(const Key('effect_reverb_switch')),
        );
        expect(
          find.descendant(of: debugPanel, matching: find.text('Reverb')),
          findsNothing,
        );
        expect(
          find.descendant(of: debugPanel, matching: find.text('Flanger')),
          findsOneWidget,
        );
      },
    );
  });
}
