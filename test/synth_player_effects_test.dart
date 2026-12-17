import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vibewave/audio/audio_backend.dart';
import 'package:vibewave/audio/audio_effects.dart';
import 'package:vibewave/audio/motion_mapping.dart';
import 'package:vibewave/audio/synth_player.dart';
import 'package:vibewave/audio/waveform.dart';

class FakeAudioBackend implements AudioBackend {
  bool _initialized = false;
  bool isPlaying = false;
  int initCalls = 0;
  int startCalls = 0;
  int stopCalls = 0;
  int disposeCalls = 0;

  Completer<void>? pendingStartCompleter;

  final List<Waveform> waveforms = [];
  final List<double> frequencies = [];
  final List<double> volumes = [];
  final List<double> pans = [];
  final List<AudioEffectsState> appliedEffects = [];

  @override
  bool get isInitialized => _initialized;

  @override
  Future<void> init() async {
    initCalls++;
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
    await init();
    if (pendingStartCompleter != null) {
      await pendingStartCompleter!.future;
    }
    startCalls++;
    isPlaying = true;
    waveforms.add(waveform);
    frequencies.add(frequency);
    volumes.add(volume);
    pans.add(pan);
    appliedEffects.add(effects);
  }

  @override
  Future<void> stopTone() async {
    stopCalls++;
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
    disposeCalls++;
    isPlaying = false;
    _initialized = false;
  }
}

void main() {
  group('AudioEffectsState & config classes', () {
    test(
      'default values, clamping, equality, activeEffects, and summaryFor',
      () {
        const state = AudioEffectsState();
        expect(state.activeEffects, isEmpty);
        for (final type in AudioEffectType.values) {
          expect(state.isEnabled(type), isFalse);
          expect(state.summaryFor(type), isNotEmpty);
        }

        final reverb = ReverbEffectConfig(
          enabled: true,
          wet: 2.0,
          roomSize: -1.0,
          damp: 0.7,
          width: 1.5,
        );
        expect(reverb.wet, 1.0);
        expect(reverb.roomSize, 0.0);
        expect(reverb.damp, 0.7);
        expect(reverb.width, 1.0);
        expect(reverb, reverb.copyWith());

        final lowPass = LowPassEffectConfig(
          enabled: true,
          cutoffHz: 50000.0,
          resonance: 0.0,
          wet: -0.2,
        );
        expect(lowPass.cutoffHz, 12000.0);
        expect(lowPass.resonance, 0.5);
        expect(lowPass.wet, 0.0);

        final highPass = HighPassEffectConfig(
          enabled: true,
          cutoffHz: 5.0,
          resonance: 25.0,
        );
        expect(highPass.cutoffHz, 20.0);
        expect(highPass.resonance, 10.0);

        final echo = EchoEffectConfig(
          enabled: true,
          delaySeconds: 10.0,
          decay: 0.0,
        );
        expect(echo.delaySeconds, 1.5);
        expect(echo.decay, 0.05);

        final flanger = FlangerEffectConfig(
          enabled: true,
          delay: 10.0,
          freq: 50.0,
        );
        expect(flanger.delay, 3.0);
        expect(flanger.freq, 12.0);

        final allEnabled = state.copyWith(
          reverb: reverb,
          lowPass: lowPass,
          highPass: highPass,
          echo: echo,
          flanger: flanger,
        );
        expect(allEnabled.activeEffects, AudioEffectType.values);
        expect(allEnabled.hashCode, allEnabled.copyWith().hashCode);
      },
    );
  });

  group('SynthPlayer core & effects', () {
    test('preserves defaults and passes normalized controls to backend', () async {
      final backend = FakeAudioBackend();
      final player = SynthPlayer(
        waveform: Waveform.square,
        frequency: 220,
        backend: backend,
      );
      addTearDown(player.dispose);

      expect(player.isPlaying, isFalse);
      expect(player.waveform, Waveform.square);
      expect(player.frequency, 220);
      expect(player.volume, 1.0);
      expect(player.pan, 0.0);
      expect(player.vibrato, 0.0);
      expect(player.activeEffects, isEmpty);

      player.setVolume(0.45);
      player.setPan(-0.6);
      await player.start();

      expect(player.isPlaying, isTrue);
      expect(backend.startCalls, 1);
      expect(backend.waveforms.last, Waveform.square);
      expect(backend.frequencies.last, 220);
      expect(backend.volumes.last, closeTo(0.45, 1e-9));
      expect(backend.pans.last, closeTo(-0.6, 1e-9));

      player.setVolume(0.0); // clamped to 0.05
      player.setPan(3.0); // clamped to 1.0
      player.setWaveform(Waveform.saw);
      player.setFrequency(440);

      expect(player.volume, 0.05);
      expect(player.pan, 1.0);
      expect(backend.volumes.last, 0.05);
      expect(backend.pans.last, 1.0);
      expect(backend.waveforms.last, Waveform.saw);
      expect(backend.frequencies.last, 440);

      await player.stop();
      expect(player.isPlaying, isFalse);
      expect(backend.stopCalls, 1);
    });

    test('supports toggling and configuring all 5 effects simultaneously', () async {
      final backend = FakeAudioBackend();
      final player = SynthPlayer(backend: backend);
      addTearDown(player.dispose);

      player.setReverb(ReverbEffectConfig(enabled: true, wet: 0.4));
      player.setLowPass(LowPassEffectConfig(enabled: true, cutoffHz: 1800));
      expect(player.activeEffects, [
        AudioEffectType.reverb,
        AudioEffectType.lowPass,
      ]);

      await player.start();
      expect(backend.appliedEffects.last.reverb.enabled, isTrue);
      expect(backend.appliedEffects.last.lowPass.enabled, isTrue);

      player.setHighPass(HighPassEffectConfig(enabled: true, cutoffHz: 300));
      player.setEcho(EchoEffectConfig(enabled: true, delaySeconds: 0.4));
      player.setFlanger(FlangerEffectConfig(enabled: true, freq: 3.5));

      expect(player.activeEffects, AudioEffectType.values);
      final latest = backend.appliedEffects.last;
      expect(latest.reverb.wet, 0.4);
      expect(latest.lowPass.cutoffHz, 1800);
      expect(latest.highPass.cutoffHz, 300);
      expect(latest.echo.delaySeconds, 0.4);
      expect(latest.flanger.freq, 3.5);

      player.setLowPass(latest.lowPass.copyWith(enabled: false));
      expect(player.activeEffects, [
        AudioEffectType.reverb,
        AudioEffectType.highPass,
        AudioEffectType.echo,
        AudioEffectType.flanger,
      ]);
      expect(backend.appliedEffects.last.lowPass.enabled, isFalse);
    });
  });

  group('SynthPlayer accelerometer mapping isolation & vibrato LFO', () {
    test('updates axisLevels even while stopped without changing audio params', () {
      final backend = FakeAudioBackend();
      final player = SynthPlayer(frequency: 440, backend: backend);
      addTearDown(player.dispose);

      player.applyAccelerometerSample((x: 9.81, y: -9.81, z: 4.905));
      expect(player.axisLevels.value.x, greaterThan(0.0));
      expect(player.axisLevels.value.y, lessThan(0.0));
      expect(player.axisLevels.value.z, greaterThan(0.0));

      // Audio parameters remain untouched while stopped.
      expect(player.frequency, 440);
      expect(player.vibrato, 0.0);
      expect(player.volume, 1.0);
      expect(player.pan, 0.0);
    });

    test('ONLY modulates mapped targets — frequency never changes when unmapped', () async {
      final backend = FakeAudioBackend();
      final player = SynthPlayer(frequency: 440, backend: backend);
      addTearDown(player.dispose);

      // Expressive preset: X -> vibrato, Y -> volume, Z -> pan (NO frequency!).
      player.setMotionPreset(MotionPresets.expressive);
      await player.start();
      backend.frequencies.clear();

      for (var i = 0; i < 10; i++) {
        player.applyAccelerometerSample((x: -9.81, y: 9.81, z: -9.81));
      }

      // Frequency MUST stay strictly locked at 440 Hz!
      expect(player.frequency, 440);
      expect(player.vibrato, 0.0);
      expect(player.volume, greaterThan(0.9));
      expect(player.pan, lessThan(-0.8));
      expect(backend.frequencies.every((f) => f == 440.0), isTrue);

      // Setting all axes to None prevents any parameter from changing.
      player.setAxisMapping(MotionAxis.x, AudioTarget.none);
      player.setAxisMapping(MotionAxis.y, AudioTarget.none);
      player.setAxisMapping(MotionAxis.z, AudioTarget.none);
      player.setFrequency(330);
      player.setVolume(0.7);
      player.setPan(0.25);

      for (var i = 0; i < 10; i++) {
        player.applyAccelerometerSample((x: 9.81, y: -9.81, z: 9.81));
      }
      expect(player.frequency, 330);
      expect(player.volume, closeTo(0.7, 1e-9));
      expect(player.pan, closeTo(0.25, 1e-9));
      expect(player.vibrato, 0.0);
    });

    test('auto-enables mapped effects and cleans them up when unmapped while keeping manual effects', () async {
      final backend = FakeAudioBackend();
      final player = SynthPlayer(frequency: 440, backend: backend);
      addTearDown(player.dispose);

      // Manually enable Flanger before switching presets.
      player.setFlanger(FlangerEffectConfig(enabled: true, freq: 3.0));
      await player.start();

      // Switch to spaceFilter (X -> lowPassCutoff, Y -> reverbMix, Z -> frequency).
      player.setMotionPreset(MotionPresets.spaceFilter);
      expect(player.effects.lowPass.enabled, isTrue);
      expect(player.effects.reverb.enabled, isTrue);
      expect(player.effects.flanger.enabled, isTrue);

      final appliedCountBefore = backend.appliedEffects.length;
      player.applyAccelerometerSample((x: -9.81, y: 9.81, z: 9.81));
      expect(backend.appliedEffects.length, greaterThan(appliedCountBefore));
      expect(
        backend.appliedEffects.last.lowPass.cutoffHz,
        closeTo(player.effects.lowPass.cutoffHz, 1e-9),
      );
      expect(
        backend.appliedEffects.last.reverb.wet,
        closeTo(player.effects.reverb.wet, 1e-9),
      );

      // Switch back to classicTheremin: auto-enabled lowPass & reverb turn off,
      // manually enabled flanger stays ON.
      player.setMotionPreset(MotionPresets.classicTheremin);
      expect(player.effects.lowPass.enabled, isFalse);
      expect(player.effects.reverb.enabled, isFalse);
      expect(player.effects.flanger.enabled, isTrue);
    });

    test('respects manual effect disable even when an axis targets that effect', () async {
      final backend = FakeAudioBackend();
      final player = SynthPlayer(backend: backend);
      addTearDown(player.dispose);

      player.setMotionPreset(MotionPresets.dubEcho);
      expect(player.effects.highPass.enabled, isTrue);
      expect(player.effects.echo.enabled, isTrue);

      // User explicitly turns off echo.
      player.setEcho(player.effects.echo.copyWith(enabled: false));
      expect(player.effects.echo.enabled, isFalse);

      await player.start();
      player.applyAccelerometerSample((x: 9.81, y: 9.81, z: 0.0));
      expect(player.effects.echo.enabled, isFalse);
      expect(player.effects.echo.wet, greaterThan(0.5));
    });

    test('vibrato LFO oscillates both above and below center frequency and stops cleanly', () async {
      final backend = FakeAudioBackend();
      final player = SynthPlayer(frequency: 440, backend: backend);
      addTearDown(player.dispose);

      // Disable accelerometer overrides by unmapping all axes.
      player.setAxisMapping(MotionAxis.x, AudioTarget.none);
      player.setAxisMapping(MotionAxis.y, AudioTarget.none);
      player.setAxisMapping(MotionAxis.z, AudioTarget.none);

      player.setVibrato(1.0);
      await player.start();
      backend.frequencies.clear();

      // Wait ~220 ms (>1 full cycle at 8 Hz) to observe full positive & negative swing.
      await Future<void>.delayed(const Duration(milliseconds: 220));
      expect(backend.frequencies.length, greaterThanOrEqualTo(6));
      expect(backend.frequencies.any((f) => f > 460.0), isTrue);
      expect(backend.frequencies.any((f) => f < 420.0), isTrue);

      // Turn vibrato off -> immediately returns to exact 440 Hz and stops spamming backend.
      player.setVibrato(0.0);
      expect(backend.frequencies.last, closeTo(440.0, 1e-9));
      final countAfterOff = backend.frequencies.length;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(backend.frequencies.length, countAfterOff);
    });
  });

  group('SynthPlayer lifecycle & dispose safety', () {
    test('aborts cleanly if disposed mid-start and ignores post-dispose calls', () async {
      final backend = FakeAudioBackend();
      backend.pendingStartCompleter = Completer<void>();
      final player = SynthPlayer(backend: backend);

      var notifications = 0;
      player.addListener(() => notifications++);

      final startFuture = player.start();
      await Future<void>.delayed(Duration.zero);

      final disposeFuture = player.dispose();
      backend.pendingStartCompleter!.complete();
      await startFuture;
      await disposeFuture;

      expect(player.isPlaying, isFalse);
      expect(backend.isPlaying, isFalse);
      expect(notifications, 0);
      expect(backend.disposeCalls, greaterThanOrEqualTo(1));

      player.setFrequency(880);
      player.setVolume(0.5);
      player.setPan(0.5);
      player.setVibrato(0.5);
      player.setWaveform(Waveform.triangle);
      player.setMotionPreset(MotionPresets.dubEcho);
      player.setAxisMapping(MotionAxis.x, AudioTarget.pan);
      player.applyAccelerometerSample((x: 1.0, y: 1.0, z: 1.0));
      player.updateEffects(const AudioEffectsState());
      await player.start();
      await player.stop();
      expect(notifications, 0);
    });

    test('stop() mid-start cancels playback cleanly', () async {
      final backend = FakeAudioBackend();
      backend.pendingStartCompleter = Completer<void>();
      final player = SynthPlayer(backend: backend);
      addTearDown(player.dispose);

      final startFuture = player.start();
      await Future<void>.delayed(Duration.zero);

      final stopFuture = player.stop();
      backend.pendingStartCompleter!.complete();
      await Future.wait([startFuture, stopFuture]);

      expect(player.isPlaying, isFalse);
      expect(backend.isPlaying, isFalse);
      expect(backend.stopCalls, greaterThanOrEqualTo(1));
    });

    test('start() -> stop() -> start() while pending ends playing cleanly', () async {
      final backend = FakeAudioBackend();
      final pending = Completer<void>();
      backend.pendingStartCompleter = pending;
      final player = SynthPlayer(backend: backend);
      addTearDown(player.dispose);

      final f1 = player.start();
      await Future<void>.delayed(Duration.zero);

      final f2 = player.stop();
      final f3 = player.start();

      backend.pendingStartCompleter = null;
      pending.complete();

      await Future.wait([f1, f2, f3]);

      expect(player.isPlaying, isTrue);
      expect(backend.isPlaying, isTrue);
      expect(backend.startCalls, 2);
      expect(backend.stopCalls, 1);
    });

    test('ignores NaN and Infinity across effect configs and SynthPlayer mutators', () async {
      final reverb = ReverbEffectConfig(
        enabled: true,
        wet: double.nan,
        roomSize: double.infinity,
        damp: double.negativeInfinity,
        width: double.nan,
      );
      expect(reverb.wet, 0.35);
      expect(reverb.roomSize, 0.6);

      final lowPass = LowPassEffectConfig(
        enabled: true,
        cutoffHz: double.nan,
        resonance: double.infinity,
        wet: double.negativeInfinity,
      );
      expect(lowPass.cutoffHz, 2400.0);
      expect(lowPass.resonance, 1.8);

      final backend = FakeAudioBackend();
      final player = SynthPlayer(frequency: double.nan, backend: backend);
      addTearDown(player.dispose);
      expect(player.frequency, 440.0);

      await player.start();
      player.setFrequency(double.nan);
      player.setVolume(double.nan);
      player.setPan(double.negativeInfinity);
      player.setVibrato(double.nan);
      player.applyAccelerometerSample((
        x: double.nan,
        y: double.infinity,
        z: double.negativeInfinity,
      ));

      expect(player.frequency, 440.0);
      expect(player.volume, 1.0);
      expect(player.pan, 0.0);
      expect(player.vibrato, 0.0);
    });

    test('SoLoudAudioBackend uninitialized methods are safe no-ops', () async {
      final backend = SoLoudAudioBackend();
      expect(backend.isInitialized, isFalse);
      backend.setWaveform(Waveform.saw);
      backend.setFrequency(330);
      backend.setVolume(0.5);
      backend.setPan(-0.5);
      backend.applyEffects(
        AudioEffectsState(
          reverb: ReverbEffectConfig(enabled: true),
          lowPass: LowPassEffectConfig(enabled: true),
          highPass: HighPassEffectConfig(enabled: true),
          echo: EchoEffectConfig(enabled: true),
          flanger: FlangerEffectConfig(enabled: true),
        ),
      );
      await backend.stopTone();
      await backend.dispose();
    });

    test('SoLoudAudioBackend activates all 5 filters simultaneously when engine is available', () async {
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
      addTearDown(backend.dispose);

      final allEffects = AudioEffectsState(
        reverb: ReverbEffectConfig(enabled: true, wet: 0.4, roomSize: 0.7),
        lowPass: LowPassEffectConfig(
          enabled: true,
          cutoffHz: 1800,
          resonance: 1.8,
        ),
        highPass: HighPassEffectConfig(
          enabled: true,
          cutoffHz: 220,
          resonance: 1.8,
        ),
        echo: EchoEffectConfig(enabled: true, wet: 0.3, delaySeconds: 0.25),
        flanger: FlangerEffectConfig(enabled: true, wet: 0.45, freq: 2.5),
      );

      await backend.startTone(
        waveform: Waveform.sine,
        frequency: 440,
        volume: 0.6,
        pan: -0.25,
        effects: allEffects,
      );

      final soloud = SoLoud.instance;
      expect(soloud.filters.freeverbFilter.isActive, isTrue);
      expect(soloud.filters.biquadResonantFilter.isActive, isTrue);
      expect(soloud.filters.echoFilter.isActive, isTrue);
      expect(soloud.filters.flangerFilter.isActive, isTrue);

      backend.setWaveform(Waveform.triangle);
      backend.setFrequency(550);
      backend.setVolume(0.8);
      backend.setPan(0.5);
      backend.applyEffects(
        allEffects.copyWith(
          lowPass: allEffects.lowPass.copyWith(cutoffHz: 3200),
          highPass: allEffects.highPass.copyWith(enabled: false),
        ),
      );
      expect(soloud.filters.biquadResonantFilter.isActive, isFalse);

      await backend.stopTone();
      await backend.dispose();
      expect(backend.isInitialized, isFalse);
    });
  });
}
