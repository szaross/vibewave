import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:vibewave/audio/audio_backend.dart';
import 'package:vibewave/audio/audio_effects.dart';
import 'package:vibewave/audio/motion_mapping.dart';
import 'package:vibewave/audio/synth_player.dart';
import 'package:vibewave/audio/waveform.dart';
import 'package:vibewave/home_screen.dart';

class _FakeAudioBackend implements AudioBackend {
  bool _initialized = false;
  bool isPlaying = false;
  int disposeCalls = 0;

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
  void setWaveform(Waveform waveform) {}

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
    disposeCalls++;
    isPlaying = false;
    _initialized = false;
  }
}

void main() {
  Future<void> pumpHome(
    WidgetTester tester, {
    Key? homeKey,
    required SynthPlayer player,
    Stream<GyroscopeEvent>? gyroscope,
    Stream<AccelerometerEvent>? accelerometer,
    bool initialDebugMode = false,
    int? initialTabIndex,
    Size size = const Size(800, 600),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          key: homeKey,
          player: player,
          gyroscope: gyroscope ?? const Stream.empty(),
          accelerometer: accelerometer ?? const Stream.empty(),
          initialDebugMode: initialDebugMode,
          initialTabIndex: initialTabIndex,
        ),
      ),
    );
  }

  Future<void> selectTab(WidgetTester tester, String keyName) async {
    await tester.tap(find.byKey(Key(keyName)));
    await tester.pump();
  }

  group('Multi-page bottom navigation & responsive layout', () {
    testWidgets(
      'switches between Play, Motion, Effects, and Debug pages via bottom selector',
      (tester) async {
        final player = SynthPlayer(backend: _FakeAudioBackend());
        addTearDown(player.dispose);

        final accelController = StreamController<AccelerometerEvent>();
        addTearDown(accelController.close);

        await pumpHome(
          tester,
          player: player,
          accelerometer: accelController.stream,
          size: const Size(390, 844),
        );
        expect(tester.takeException(), isNull);

        // Starts on Play page with 3 tabs (no Debug tab yet).
        expect(find.byKey(const Key('bottom_navigation_bar')), findsOneWidget);
        expect(find.byKey(const Key('play_page')), findsOneWidget);
        expect(find.byKey(const Key('nav_play')), findsOneWidget);
        expect(find.byKey(const Key('nav_motion')), findsOneWidget);
        expect(find.byKey(const Key('nav_effects')), findsOneWidget);
        expect(find.byKey(const Key('nav_debug')), findsNothing);

        // 3-Axis visualizer is visible on Play page and updates live while stopped.
        expect(find.byKey(const Key('axis_visualizer')), findsOneWidget);
        expect(find.byKey(const Key('axis_3d_gizmo')), findsOneWidget);
        accelController.add(
          AccelerometerEvent(9.81, -4.905, 4.905, DateTime(2026)),
        );
        await tester.pump();
        expect(player.axisLevels.value.x, greaterThan(0.0));
        expect(player.axisLevels.value.y, lessThan(0.0));

        // Play page's Configure shortcut jumps to Motion page.
        await tester.tap(find.byKey(const Key('play_configure_motion_button')));
        await tester.pump();
        expect(find.byKey(const Key('motion_page')), findsOneWidget);
        expect(find.byKey(const Key('axis_visualizer')), findsOneWidget);
        expect(find.byKey(const Key('motion_preset_classicTheremin')), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Switch to Effects page via bottom bar and toggle playback from AppBar.
        await selectTab(tester, 'nav_effects');
        expect(find.byKey(const Key('effects_page')), findsOneWidget);
        expect(find.byKey(const Key('effect_reverb_switch')), findsOneWidget);
        await tester.tap(find.byKey(const Key('appbar_playback_toggle')));
        await tester.pump();
        expect(player.isPlaying, isTrue);

        // Toggle Debug Mode ON -> adds Debug tab and switches to Debug page.
        await tester.tap(find.byKey(const Key('debug_mode_toggle')));
        await tester.pump();
        expect(find.byKey(const Key('nav_debug')), findsOneWidget);
        expect(find.byKey(const Key('debug_page')), findsOneWidget);
        expect(find.byKey(const Key('debug_panel')), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Toggle Debug Mode OFF -> hides Debug tab and returns to Effects page.
        await tester.tap(find.byKey(const Key('debug_mode_toggle')));
        await tester.pump();
        expect(find.byKey(const Key('nav_debug')), findsNothing);
        expect(find.byKey(const Key('effects_page')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders all pages and negative 2-digit sensor readouts without overflow on 320x568 and 390x844',
      (tester) async {
        for (final size in [const Size(320, 568), const Size(390, 844)]) {
          final player = SynthPlayer(backend: _FakeAudioBackend());
          addTearDown(player.dispose);

          await pumpHome(
            tester,
            homeKey: ValueKey(size),
            player: player,
            size: size,
            initialDebugMode: true,
            gyroscope: Stream.value(
              GyroscopeEvent(-4.00, -4.00, -4.00, DateTime(2026)),
            ),
            accelerometer: Stream.value(
              AccelerometerEvent(-9.80, -9.80, -9.80, DateTime(2026)),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);

          // Debug page is active initially when initialDebugMode is true.
          expect(find.byKey(const Key('debug_panel')), findsOneWidget);
          expect(find.text('-4.00'), findsNWidgets(3));
          expect(find.text('-9.80'), findsNWidgets(3));

          // Visit Play, Motion, Effects pages and confirm zero overflow.
          for (final navKey in ['nav_play', 'nav_motion', 'nav_effects']) {
            await selectTab(tester, navKey);
            expect(tester.takeException(), isNull);
          }
        }
      },
    );

    testWidgets(
      'renders all 4 pages cleanly on ultra-narrow 280x640 viewport with textScale 1.4',
      (tester) async {
        final player = SynthPlayer(backend: _FakeAudioBackend());
        addTearDown(player.dispose);

        tester.view.physicalSize = const Size(280, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.4)),
              child: child!,
            ),
            home: HomeScreen(
              player: player,
              gyroscope: Stream.value(
                GyroscopeEvent(-4.00, -4.00, -4.00, DateTime(2026)),
              ),
              accelerometer: Stream.value(
                AccelerometerEvent(-9.80, -9.80, -9.80, DateTime(2026)),
              ),
              initialDebugMode: true,
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        for (final navKey in [
          'nav_play',
          'nav_motion',
          'nav_effects',
          'nav_debug',
        ]) {
          await selectTab(tester, navKey);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });

  group('MotionPage preset & per-axis customization', () {
    testWidgets(
      'selects built-in presets and customizes individual axes including None',
      (tester) async {
        final player = SynthPlayer(backend: _FakeAudioBackend());
        addTearDown(player.dispose);

        await pumpHome(tester, player: player);
        await selectTab(tester, 'nav_motion');

        expect(player.motionMapping, MotionPresets.classicTheremin.config);
        expect(find.byKey(const Key('motion_custom_indicator')), findsNothing);

        final spaceChip = find.byKey(const Key('motion_preset_spaceFilter'));
        await tester.ensureVisible(spaceChip);
        await tester.tap(spaceChip);
        await tester.pump();

        expect(player.motionMapping, MotionPresets.spaceFilter.config);
        expect(player.motionMapping.presetId, 'spaceFilter');
        expect(find.byKey(const Key('motion_custom_indicator')), findsNothing);

        final dubChip = find.byKey(const Key('motion_preset_dubEcho'));
        await tester.ensureVisible(dubChip);
        await tester.tap(dubChip);
        await tester.pump();
        expect(player.motionMapping, MotionPresets.dubEcho.config);

        final xDropdown = find.byKey(const Key('motion_axis_x_dropdown'));
        await tester.ensureVisible(xDropdown);
        await tester.tap(xDropdown);
        await tester.pumpAndSettle();
        await tester.tap(find.text(AudioTarget.frequency.label).last);
        await tester.pumpAndSettle();

        expect(player.motionMapping.presetId, isNull);
        expect(player.motionMapping[MotionAxis.x].target, AudioTarget.frequency);
        expect(find.byKey(const Key('motion_custom_indicator')), findsOneWidget);

        final yDropdown = find.byKey(const Key('motion_axis_y_dropdown'));
        await tester.ensureVisible(yDropdown);
        await tester.tap(yDropdown);
        await tester.pumpAndSettle();
        await tester.tap(find.text(AudioTarget.none.label).last);
        await tester.pumpAndSettle();

        final zDropdown = find.byKey(const Key('motion_axis_z_dropdown'));
        await tester.ensureVisible(zDropdown);
        await tester.tap(zDropdown);
        await tester.pumpAndSettle();
        await tester.tap(find.text(AudioTarget.pan.label).last);
        await tester.pumpAndSettle();

        expect(player.motionMapping[MotionAxis.y].target, AudioTarget.none);
        expect(player.motionMapping[MotionAxis.z].target, AudioTarget.pan);

        for (final axis in [MotionAxis.x, MotionAxis.z]) {
          final invert = find.byKey(Key('motion_axis_${axis.name}_invert'));
          await tester.ensureVisible(invert);
          await tester.tap(invert);
          await tester.pump();
          expect(player.motionMapping[axis].inverted, isTrue);
        }

        final expressiveChip = find.byKey(const Key('motion_preset_expressive'));
        await tester.ensureVisible(expressiveChip);
        await tester.tap(expressiveChip);
        await tester.pump();
        expect(player.motionMapping, MotionPresets.expressive.config);
        expect(find.byKey(const Key('motion_custom_indicator')), findsNothing);
      },
    );
  });

  group('EffectsPage switches & parameter sliders', () {
    testWidgets('toggles all 5 effects and adjusts their parameters', (
      tester,
    ) async {
      final backend = _FakeAudioBackend();
      final player = SynthPlayer(backend: backend);
      addTearDown(player.dispose);

      await pumpHome(tester, player: player);
      await selectTab(tester, 'nav_effects');
      await player.start();
      await tester.pump();

      Future<void> toggleSwitch(String keyName) async {
        final finder = find.byKey(Key(keyName));
        await tester.ensureVisible(finder);
        await tester.pump();
        await tester.tap(finder);
        await tester.pump();
      }

      Future<void> dragSliderRight(String keyName) async {
        final finder = find.byKey(Key(keyName));
        await tester.ensureVisible(finder);
        await tester.pump();
        await tester.drag(finder, const Offset(150, 0));
        await tester.pump();
      }

      await toggleSwitch('effect_reverb_switch');
      await toggleSwitch('effect_lowPass_switch');
      await toggleSwitch('effect_highPass_switch');
      await toggleSwitch('effect_echo_switch');
      await toggleSwitch('effect_flanger_switch');

      expect(player.activeEffects, AudioEffectType.values);
      expect(backend.appliedEffects.last.reverb.enabled, isTrue);
      expect(backend.appliedEffects.last.lowPass.enabled, isTrue);
      expect(backend.appliedEffects.last.highPass.enabled, isTrue);
      expect(backend.appliedEffects.last.echo.enabled, isTrue);
      expect(backend.appliedEffects.last.flanger.enabled, isTrue);

      final initialReverbWet = player.effects.reverb.wet;
      await dragSliderRight('effect_reverb_wet_slider');
      expect(player.effects.reverb.wet, greaterThan(initialReverbWet));

      final initialLowPassCutoff = player.effects.lowPass.cutoffHz;
      await dragSliderRight('effect_lowPass_cutoff_slider');
      expect(
        player.effects.lowPass.cutoffHz,
        greaterThan(initialLowPassCutoff),
      );

      final initialHighPassCutoff = player.effects.highPass.cutoffHz;
      await dragSliderRight('effect_highPass_cutoff_slider');
      expect(
        player.effects.highPass.cutoffHz,
        greaterThan(initialHighPassCutoff),
      );

      final initialEchoDelay = player.effects.echo.delaySeconds;
      await dragSliderRight('effect_echo_delay_slider');
      expect(player.effects.echo.delaySeconds, greaterThan(initialEchoDelay));

      final initialFlangerFreq = player.effects.flanger.freq;
      await dragSliderRight('effect_flanger_freq_slider');
      expect(player.effects.flanger.freq, greaterThan(initialFlangerFreq));

      await toggleSwitch('effect_reverb_switch');
      await toggleSwitch('effect_echo_switch');
      expect(player.activeEffects, [
        AudioEffectType.lowPass,
        AudioEffectType.highPass,
        AudioEffectType.flanger,
      ]);
    });
  });

  group('Debug Mode visibility, caching & sensor isolation', () {
    testWidgets(
      'toggles sensor readouts, active effects, and debug info cleanly',
      (tester) async {
        final backend = _FakeAudioBackend();
        final player = SynthPlayer(backend: backend);
        addTearDown(player.dispose);

        await pumpHome(tester, player: player);

        expect(find.byKey(const Key('debug_panel')), findsNothing);
        expect(find.textContaining('Gyroscope'), findsNothing);
        expect(find.textContaining('Accelerometer'), findsNothing);
        expect(find.text('Active Sound Effects'), findsNothing);
        expect(find.text('Debug Info'), findsNothing);

        player.setReverb(ReverbEffectConfig(enabled: true, wet: 0.45));
        player.setAxisMapping(MotionAxis.x, AudioTarget.frequency);

        await tester.tap(find.byKey(const Key('debug_mode_toggle')));
        await tester.pump();

        expect(find.byKey(const Key('debug_panel')), findsOneWidget);
        expect(find.text('Gyroscope (rad/s)'), findsOneWidget);
        expect(find.text('Accelerometer (m/s²)'), findsOneWidget);
        expect(find.text('Active Sound Effects'), findsOneWidget);
        expect(find.text('Debug Info'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('debug_panel')),
            matching: find.text('Reverb'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('debug_panel')),
            matching: find.textContaining('Wet 45%'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('debug_panel')),
            matching: find.text('X -> Frequency'),
          ),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('debug_mode_toggle')));
        await tester.pump();
        expect(find.byKey(const Key('debug_panel')), findsNothing);
        expect(find.textContaining('Gyroscope'), findsNothing);
        expect(find.textContaining('Accelerometer'), findsNothing);
      },
    );

    testWidgets(
      'displays pre-toggle cached sensor samples immediately when Debug Mode opens',
      (tester) async {
        final player = SynthPlayer(backend: _FakeAudioBackend());
        addTearDown(player.dispose);

        await pumpHome(
          tester,
          player: player,
          gyroscope: Stream.value(
            GyroscopeEvent(0.12, -0.05, 0.31, DateTime(2026)),
          ),
          accelerometer: Stream.value(
            AccelerometerEvent(0.42, 9.71, 1.18, DateTime(2026)),
          ),
        );
        await tester.pump();

        expect(find.text('0.12'), findsNothing);
        expect(find.text('9.71'), findsNothing);

        await tester.tap(find.byKey(const Key('debug_mode_toggle')));
        await tester.pump();

        expect(find.text('0.12'), findsOneWidget);
        expect(find.text('-0.05'), findsOneWidget);
        expect(find.text('0.31'), findsOneWidget);
        expect(find.text('0.42'), findsOneWidget);
        expect(find.text('9.71'), findsOneWidget);
        expect(find.text('1.18'), findsOneWidget);
      },
    );

    testWidgets(
      'accelerometer modulates only mapped targets and gyroscope never alters audio',
      (tester) async {
        final backend = _FakeAudioBackend();
        final player = SynthPlayer(frequency: 440, backend: backend);
        addTearDown(player.dispose);

        final gyroController = StreamController<GyroscopeEvent>();
        final accelController = StreamController<AccelerometerEvent>();
        addTearDown(gyroController.close);
        addTearDown(accelController.close);

        await pumpHome(
          tester,
          player: player,
          gyroscope: gyroController.stream,
          accelerometer: accelController.stream,
        );

        await player.start();
        await tester.pump();

        player.setMotionPreset(MotionPresets.expressive);
        backend.frequencies.clear();

        gyroController.add(GyroscopeEvent(4.0, -4.0, 4.0, DateTime(2026)));
        await tester.pump();
        expect(player.frequency, 440);
        expect(player.vibrato, 0.0);
        expect(player.volume, 1.0);
        expect(player.pan, 0.0);

        accelController.add(
          AccelerometerEvent(9.81, -9.81, 9.81, DateTime(2026)),
        );
        await tester.pump();
        expect(find.byKey(const Key('debug_panel')), findsNothing);
        expect(player.frequency, 440);
        expect(player.vibrato, greaterThan(0.5));
        expect(player.volume, lessThan(0.55));
        expect(player.pan, greaterThan(0.0));
      },
    );

    testWidgets(
      'does not dispose externally injected SynthPlayer on widget unmount',
      (tester) async {
        final backend = _FakeAudioBackend();
        final player = SynthPlayer(backend: backend);
        addTearDown(player.dispose);

        await pumpHome(tester, player: player);
        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
        await tester.pumpAndSettle();

        expect(backend.disposeCalls, 0);
        player.setFrequency(330);
        expect(player.frequency, 330);
      },
    );

    testWidgets(
      'ignores non-finite sensor samples without poisoning state or crashing',
      (tester) async {
        final backend = _FakeAudioBackend();
        final player = SynthPlayer(backend: backend);
        addTearDown(player.dispose);

        final gyroController = StreamController<GyroscopeEvent>();
        final accelController = StreamController<AccelerometerEvent>();
        addTearDown(gyroController.close);
        addTearDown(accelController.close);

        await pumpHome(
          tester,
          player: player,
          gyroscope: gyroController.stream,
          accelerometer: accelController.stream,
          initialDebugMode: true,
        );

        await player.start();
        await tester.pump();

        accelController.add(AccelerometerEvent(0, 9.81, 0, DateTime(2026)));
        await tester.pump();
        final raisedFreq = player.frequency;
        expect(raisedFreq, greaterThan(311.0));

        accelController.add(
          AccelerometerEvent(0, double.nan, 0, DateTime(2026)),
        );
        accelController.add(
          AccelerometerEvent(double.infinity, 0, 0, DateTime(2026)),
        );
        gyroController.add(
          GyroscopeEvent(
            double.nan,
            double.negativeInfinity,
            0,
            DateTime(2026),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(player.frequency, closeTo(raisedFreq, 1e-9));

        accelController.add(AccelerometerEvent(0, 0, 0, DateTime(2026)));
        await tester.pump();
        expect(player.frequency, lessThan(raisedFreq));
        expect(player.frequency.isFinite, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
