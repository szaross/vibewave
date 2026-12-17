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
  final List<double> frequencies = [];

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
    frequencies.add(frequency);
  }

  @override
  Future<void> stopTone() async {}

  @override
  void setWaveform(Waveform waveform) {}

  @override
  void setFrequency(double frequency) {
    frequencies.add(frequency);
  }

  @override
  void setVolume(double volume) {}

  @override
  void setPan(double pan) {}

  @override
  void applyEffects(AudioEffectsState effects) {}

  @override
  Future<void> dispose() async {
    _initialized = false;
  }
}

void main() {
  testWidgets(
    'HomeScreen shows 3-axis visualizer, hides raw sensor fields by default, and shows them in debug mode',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: HomeScreen(
            gyroscope: Stream.empty(),
            accelerometer: Stream.empty(),
          ),
        ),
      );

      expect(find.text('VibeWave'), findsOneWidget);
      expect(find.text('Start'), findsOneWidget);
      for (final label in ['Sine', 'Square', 'Triangle', 'Saw']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('440 Hz'), findsWidgets);
      expect(
        find.byKey(const Key('synth_frequency_slider')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('synth_vibrato_slider')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('axis_visualizer')), findsOneWidget);
      expect(find.byKey(const Key('bottom_navigation_bar')), findsOneWidget);
      expect(find.byKey(const Key('play_page')), findsOneWidget);

      // Debug mode is OFF by default: no gyroscope or accelerometer readout fields.
      expect(find.byKey(const Key('debug_panel')), findsNothing);
      expect(find.textContaining('Gyroscope'), findsNothing);
      expect(find.textContaining('Accelerometer'), findsNothing);

      // Enable debug mode via the AppBar action button -> switches to Debug page.
      await tester.tap(find.byKey(const Key('debug_mode_toggle')));
      await tester.pump();

      expect(find.byKey(const Key('debug_page')), findsOneWidget);
      expect(find.byKey(const Key('debug_panel')), findsOneWidget);
      expect(find.textContaining('Gyroscope'), findsOneWidget);
      expect(find.textContaining('Accelerometer'), findsOneWidget);
    },
  );

  testWidgets('waveform, frequency, and vibrato change without starting audio', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: HomeScreen(
          gyroscope: Stream.empty(),
          accelerometer: Stream.empty(),
        ),
      ),
    );

    await tester.tap(find.text('Square'));
    await tester.pump();
    final segmented = tester.widget<SegmentedButton<Waveform>>(
      find.byType(SegmentedButton<Waveform>),
    );
    expect(segmented.selected, {Waveform.square});

    final freqSlider = find.byKey(const Key('synth_frequency_slider'));
    await tester.drag(freqSlider, const Offset(-1000, 0));
    await tester.pump();
    expect(find.text('110 Hz'), findsWidgets);

    final vibratoSlider = find.byKey(const Key('synth_vibrato_slider'));
    await tester.drag(vibratoSlider, const Offset(1000, 0));
    await tester.pump();
    expect(find.text('100%'), findsWidgets);
  });

  testWidgets(
    'accelerometer drives frequency only when mapped and gyroscope never changes audio',
    (tester) async {
      final backend = _FakeAudioBackend();
      final player = SynthPlayer(frequency: 440, backend: backend);
      addTearDown(player.dispose);

      final accelController = StreamController<AccelerometerEvent>();
      final gyroController = StreamController<GyroscopeEvent>();
      addTearDown(accelController.close);
      addTearDown(gyroController.close);

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            player: player,
            gyroscope: gyroController.stream,
            accelerometer: accelController.stream,
          ),
        ),
      );

      await tester.tap(find.text('Start'));
      await tester.pump();
      expect(player.isPlaying, isTrue);

      // Default preset (Classic Theremin) maps Y -> Frequency.
      accelController.add(AccelerometerEvent(-9.81, 9.81, 0.0, DateTime(2026)));
      await tester.pump();
      expect(player.frequency, greaterThan(311.0));

      // Switch to Expressive (no Frequency mapped): accelerometer & gyroscope
      // must NOT alter frequency.
      player.setMotionPreset(MotionPresets.expressive);
      player.setFrequency(440);
      backend.frequencies.clear();

      accelController.add(AccelerometerEvent(-9.81, -9.81, 9.81, DateTime(2026)));
      gyroController.add(GyroscopeEvent(4.0, 4.0, 4.0, DateTime(2026)));
      await tester.pump();

      expect(player.frequency, 440);
      expect(backend.frequencies, isEmpty);
    },
  );
}
