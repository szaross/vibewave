import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'audio_backend.dart';
import 'audio_effects.dart';
import 'frequency_scale.dart';
import 'motion_mapping.dart';
import 'waveform.dart';

class SynthPlayer extends ChangeNotifier {
  SynthPlayer({
    this._waveform = Waveform.sine,
    double frequency = 440,
    AudioBackend? backend,
  }) : _frequency = frequency.isFinite
           ? frequency.clamp(minFrequency, maxFrequency)
           : 440,
       _backend = backend ?? SoLoudAudioBackend();

  final AudioBackend _backend;
  final MotionProcessor _motionProcessor = MotionProcessor();

  /// Live normalized accelerometer axis levels in `[-1.0, +1.0]` for the
  /// 3-axis visualizer. Updated on every valid accelerometer sample even while
  /// playback is stopped.
  final ValueNotifier<({double x, double y, double z})> axisLevels =
      ValueNotifier((x: 0.0, y: 0.0, z: 0.0));

  Waveform _waveform;
  double _frequency;
  double _volume = 1.0;
  double _pan = 0.0;
  double _vibrato = 0.0;
  double _currentOutputFrequency = 440.0;
  AudioEffectsState _effects = const AudioEffectsState();
  MotionMappingConfig _motionMapping = MotionPresets.defaultPreset.config;
  final Set<AudioEffectType> _autoEnabledEffects = {};

  double _lfoPhase = 0.0;
  final Stopwatch _lfoStopwatch = Stopwatch();
  Timer? _lfoTimer;

  bool _isPlaying = false;
  bool _isDisposed = false;
  int _cancelGeneration = 0;
  Future<void>? _pendingStart;

  bool get isPlaying => _isPlaying;
  Waveform get waveform => _waveform;
  double get frequency => _frequency;
  double get currentOutputFrequency =>
      _isPlaying && _vibrato > 0.01 ? _currentOutputFrequency : _frequency;
  double get vibrato => _vibrato;
  double get volume => _volume;
  double get pan => _pan;
  AudioEffectsState get effects => _effects;
  List<AudioEffectType> get activeEffects => _effects.activeEffects;
  MotionMappingConfig get motionMapping => _motionMapping;

  Future<void> start() async {
    if (_isDisposed || _isPlaying) return;
    final myCancelGen = _cancelGeneration;
    while (_pendingStart != null) {
      try {
        await _pendingStart;
      } catch (_) {
        // Allow subsequent start attempts after a failed prior start.
      }
      if (_isDisposed || _isPlaying || myCancelGen != _cancelGeneration) {
        return;
      }
    }
    if (_isDisposed || _isPlaying || myCancelGen != _cancelGeneration) return;

    final completer = Completer<void>();
    _pendingStart = completer.future;
    try {
      _currentOutputFrequency = _frequency;
      await _backend.startTone(
        waveform: _waveform,
        frequency: _frequency,
        volume: _volume,
        pan: _pan,
        effects: _effects,
      );
      if (_isDisposed) {
        await _backend.stopTone();
        await _backend.dispose();
        return;
      }
      if (myCancelGen != _cancelGeneration) {
        await _backend.stopTone();
        return;
      }
      _isPlaying = true;
      _startLfoLoop();
      notifyListeners();
    } finally {
      if (identical(_pendingStart, completer.future)) {
        _pendingStart = null;
      }
      if (!completer.isCompleted) {
        completer.complete();
      }
    }
  }

  void _startLfoLoop() {
    _lfoTimer?.cancel();
    _lfoStopwatch
      ..reset()
      ..start();
    _lfoTimer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (_isDisposed || !_isPlaying) return;

      final dt = (_lfoStopwatch.elapsedMicroseconds / 1e6).clamp(0.001, 0.05);
      _lfoStopwatch
        ..reset()
        ..start();

      if (_vibrato <= 0.01) {
        return;
      }

      // 4.5 Hz to 8.0 Hz musical vibrato rate (avoids audio-block aliasing).
      final lfoRateHz = 4.5 + (_vibrato * 3.5);
      _lfoPhase = (_lfoPhase + 2 * math.pi * lfoRateHz * dt) % (2 * math.pi);

      // Symmetrical pitch swing in semitones: up to +/- 2 semitones at 100%.
      final semitones = 2.0 * _vibrato * math.sin(_lfoPhase);
      final modulatedFreq = (_frequency * math.pow(2.0, semitones / 12.0))
          .clamp(20.0, 4000.0);
      _currentOutputFrequency = modulatedFreq;
      _backend.setFrequency(modulatedFreq);
    });
  }

  Future<void> stop() async {
    if (_isDisposed) return;
    _cancelGeneration++;
    _lfoTimer?.cancel();
    _lfoTimer = null;
    _lfoStopwatch.stop();
    _lfoPhase = 0.0;
    _currentOutputFrequency = _frequency;

    final hadSensorTransientState =
        (_motionMapping.mapsTarget(AudioTarget.pan) && _pan != 0.0) ||
        (_motionMapping.mapsTarget(AudioTarget.vibrato) && _vibrato != 0.0) ||
        (_motionMapping.mapsTarget(AudioTarget.volume) && _volume != 1.0);

    if (_motionMapping.mapsTarget(AudioTarget.pan)) _pan = 0.0;
    if (_motionMapping.mapsTarget(AudioTarget.vibrato)) _vibrato = 0.0;
    if (_motionMapping.mapsTarget(AudioTarget.volume)) _volume = 1.0;

    final wasPlaying = _isPlaying;
    _isPlaying = false;

    final pending = _pendingStart;
    if (pending != null) {
      try {
        await pending;
      } catch (_) {}
    }

    if (!_isDisposed && wasPlaying) {
      await _backend.stopTone();
    }
    if (!_isDisposed && (wasPlaying || hadSensorTransientState)) {
      notifyListeners();
    }
  }

  void setWaveform(Waveform waveform) {
    if (_isDisposed) return;
    _waveform = waveform;
    _backend.setWaveform(waveform);
    notifyListeners();
  }

  void setFrequency(double frequency) {
    if (_isDisposed || !frequency.isFinite) return;
    _frequency = frequency.clamp(minFrequency, maxFrequency);
    if (_vibrato <= 0.01) {
      _currentOutputFrequency = _frequency;
      if (_isPlaying) {
        _backend.setFrequency(_frequency);
      }
    }
    notifyListeners();
  }

  void setVolume(double volume) {
    if (_isDisposed || !volume.isFinite) return;
    _volume = volume.clamp(0.05, 1.0);
    if (_isPlaying) {
      _backend.setVolume(_volume);
    }
    notifyListeners();
  }

  void setPan(double pan) {
    if (_isDisposed || !pan.isFinite) return;
    _pan = pan.clamp(-1.0, 1.0);
    if (_isPlaying) {
      _backend.setPan(_pan);
    }
    notifyListeners();
  }

  void setVibrato(double depth) {
    if (_isDisposed || !depth.isFinite) return;
    final clamped = depth.clamp(0.0, 1.0);
    if (clamped == 0.0 && _vibrato == 0.0) return;
    if (clamped != 0.0 && (_vibrato - clamped).abs() < 0.005) return;
    _vibrato = clamped;
    if (_vibrato <= 0.01) {
      _currentOutputFrequency = _frequency;
      if (_isPlaying) {
        _backend.setFrequency(_frequency);
      }
    }
    notifyListeners();
  }

  void setMotionPreset(MotionPreset preset) {
    if (_isDisposed) return;
    final previous = _motionMapping;
    _motionMapping = preset.config;
    _reconcileMappingChange(previous, _motionMapping);
    notifyListeners();
  }

  void setAxisMapping(
    MotionAxis axis,
    AudioTarget target, {
    double? sensitivity,
    bool? inverted,
  }) {
    if (_isDisposed) return;
    final previous = _motionMapping;
    _motionMapping = _motionMapping.withAxisTarget(
      axis,
      target,
      sensitivity: sensitivity,
      inverted: inverted,
    );
    _reconcileMappingChange(previous, _motionMapping);
    notifyListeners();
  }

  void _reconcileMappingChange(
    MotionMappingConfig previous,
    MotionMappingConfig next,
  ) {
    // Reset transient sensor-driven targets that were previously mapped
    // and are no longer mapped by any axis.
    if (previous.mapsTarget(AudioTarget.vibrato) &&
        !next.mapsTarget(AudioTarget.vibrato) &&
        _vibrato != 0.0) {
      _vibrato = 0.0;
      _currentOutputFrequency = _frequency;
      if (_isPlaying) {
        _backend.setFrequency(_frequency);
      }
    }
    if (previous.mapsTarget(AudioTarget.volume) &&
        !next.mapsTarget(AudioTarget.volume) &&
        _volume != 1.0) {
      _volume = 1.0;
      if (_isPlaying) {
        _backend.setVolume(_volume);
      }
    }
    if (previous.mapsTarget(AudioTarget.pan) &&
        !next.mapsTarget(AudioTarget.pan) &&
        _pan != 0.0) {
      _pan = 0.0;
      if (_isPlaying) {
        _backend.setPan(_pan);
      }
    }

    // Auto-enable effects that are newly targeted by a mapping so presets and
    // custom effect mappings work audibly right away, and turn off effects
    // that were only auto-enabled once no axis maps them anymore.
    final nextEffects = next.mappedEffects;
    var updatedEffects = _effects;
    var effectsChanged = false;

    for (final effect in _autoEnabledEffects.toList()) {
      if (!nextEffects.contains(effect)) {
        _autoEnabledEffects.remove(effect);
        if (updatedEffects.isEnabled(effect)) {
          updatedEffects = _setEffectEnabled(updatedEffects, effect, false);
          effectsChanged = true;
        }
      }
    }

    for (final effect in nextEffects) {
      if (!updatedEffects.isEnabled(effect)) {
        updatedEffects = _setEffectEnabled(updatedEffects, effect, true);
        _autoEnabledEffects.add(effect);
        effectsChanged = true;
      }
    }

    if (effectsChanged) {
      _effects = updatedEffects;
      if (_backend.isInitialized || _isPlaying) {
        _backend.applyEffects(_effects);
      }
    }
  }

  AudioEffectsState _setEffectEnabled(
    AudioEffectsState state,
    AudioEffectType type,
    bool enabled,
  ) => switch (type) {
    AudioEffectType.reverb => state.copyWith(
      reverb: state.reverb.copyWith(enabled: enabled),
    ),
    AudioEffectType.lowPass => state.copyWith(
      lowPass: state.lowPass.copyWith(enabled: enabled),
    ),
    AudioEffectType.highPass => state.copyWith(
      highPass: state.highPass.copyWith(enabled: enabled),
    ),
    AudioEffectType.echo => state.copyWith(
      echo: state.echo.copyWith(enabled: enabled),
    ),
    AudioEffectType.flanger => state.copyWith(
      flanger: state.flanger.copyWith(enabled: enabled),
    ),
  };

  /// Feeds a raw accelerometer sample (m/s²).
  ///
  /// Always updates [axisLevels] so the 3-axis visualization responds smoothly
  /// even before playback starts. While playing, modulates **only** the audio
  /// targets currently mapped in [motionMapping].
  void applyAccelerometerSample(({double x, double y, double z}) accel) {
    if (_isDisposed) return;
    if (!accel.x.isFinite && !accel.y.isFinite && !accel.z.isFinite) return;

    _motionProcessor.updateSmoothing(accel);
    axisLevels.value = _motionProcessor.normalizedAxes;

    if (!_isPlaying) return;

    final resolved = _motionProcessor.resolve(_motionMapping);
    if (resolved.isEmpty) return;

    var freqUpdated = false;
    var enabledEffectsUpdated = false;

    for (final entry in resolved.entries) {
      final value = entry.value;
      if (!value.isFinite) continue;
      switch (entry.key) {
        case AudioTarget.none:
          break;
        case AudioTarget.frequency:
          _frequency = value.clamp(minFrequency, maxFrequency);
          freqUpdated = true;
        case AudioTarget.volume:
          _volume = value.clamp(0.05, 1.0);
          _backend.setVolume(_volume);
        case AudioTarget.vibrato:
          final prevVibrato = _vibrato;
          _vibrato = value.clamp(0.0, 1.0);
          if (_vibrato <= 0.01 && prevVibrato > 0.01) {
            freqUpdated = true;
          }
        case AudioTarget.pan:
          _pan = value.clamp(-1.0, 1.0);
          _backend.setPan(_pan);
        case AudioTarget.lowPassCutoff:
          _effects = _effects.copyWith(
            lowPass: _effects.lowPass.copyWith(cutoffHz: value),
          );
          if (_effects.lowPass.enabled) {
            enabledEffectsUpdated = true;
          }
        case AudioTarget.highPassCutoff:
          _effects = _effects.copyWith(
            highPass: _effects.highPass.copyWith(cutoffHz: value),
          );
          if (_effects.highPass.enabled) {
            enabledEffectsUpdated = true;
          }
        case AudioTarget.reverbMix:
          _effects = _effects.copyWith(
            reverb: _effects.reverb.copyWith(wet: value),
          );
          if (_effects.reverb.enabled) {
            enabledEffectsUpdated = true;
          }
        case AudioTarget.echoMix:
          _effects = _effects.copyWith(
            echo: _effects.echo.copyWith(wet: value),
          );
          if (_effects.echo.enabled) {
            enabledEffectsUpdated = true;
          }
        case AudioTarget.flangerRate:
          _effects = _effects.copyWith(
            flanger: _effects.flanger.copyWith(freq: value),
          );
          if (_effects.flanger.enabled) {
            enabledEffectsUpdated = true;
          }
      }
    }

    if (freqUpdated && _vibrato <= 0.01) {
      _currentOutputFrequency = _frequency;
      _backend.setFrequency(_frequency);
    }
    if (enabledEffectsUpdated) {
      _backend.applyEffects(_effects);
    }

    notifyListeners();
  }

  /// Formats the current output value for [target] for display in the 3-axis
  /// visualizer and debug views.
  String formatTargetValue(AudioTarget target) => switch (target) {
    AudioTarget.none => 'Off',
    AudioTarget.frequency => '${_frequency.round()} Hz',
    AudioTarget.volume => '${(_volume * 100).round()}%',
    AudioTarget.vibrato => '${(_vibrato * 100).round()}%',
    AudioTarget.pan =>
      _pan.abs() < 0.03
          ? 'Center'
          : '${_pan < 0 ? 'L' : 'R'} ${(_pan.abs() * 100).round()}%',
    AudioTarget.lowPassCutoff => '${_effects.lowPass.cutoffHz.round()} Hz',
    AudioTarget.highPassCutoff => '${_effects.highPass.cutoffHz.round()} Hz',
    AudioTarget.reverbMix => '${(_effects.reverb.wet * 100).round()}%',
    AudioTarget.echoMix => '${(_effects.echo.wet * 100).round()}%',
    AudioTarget.flangerRate => '${_effects.flanger.freq.toStringAsFixed(1)} Hz',
  };

  void updateEffects(AudioEffectsState next) {
    if (_isDisposed) return;
    _effects = next;
    if (_backend.isInitialized || _isPlaying) {
      _backend.applyEffects(_effects);
    }
    notifyListeners();
  }

  void setReverb(ReverbEffectConfig config) {
    if (config.enabled != _effects.reverb.enabled) {
      _autoEnabledEffects.remove(AudioEffectType.reverb);
    }
    updateEffects(_effects.copyWith(reverb: config));
  }

  void setLowPass(LowPassEffectConfig config) {
    if (config.enabled != _effects.lowPass.enabled) {
      _autoEnabledEffects.remove(AudioEffectType.lowPass);
    }
    updateEffects(_effects.copyWith(lowPass: config));
  }

  void setHighPass(HighPassEffectConfig config) {
    if (config.enabled != _effects.highPass.enabled) {
      _autoEnabledEffects.remove(AudioEffectType.highPass);
    }
    updateEffects(_effects.copyWith(highPass: config));
  }

  void setEcho(EchoEffectConfig config) {
    if (config.enabled != _effects.echo.enabled) {
      _autoEnabledEffects.remove(AudioEffectType.echo);
    }
    updateEffects(_effects.copyWith(echo: config));
  }

  void setFlanger(FlangerEffectConfig config) {
    if (config.enabled != _effects.flanger.enabled) {
      _autoEnabledEffects.remove(AudioEffectType.flanger);
    }
    updateEffects(_effects.copyWith(flanger: config));
  }

  @override
  Future<void> dispose() async {
    if (_isDisposed) return;
    _isDisposed = true;
    _cancelGeneration++;
    _isPlaying = false;
    _lfoTimer?.cancel();
    _lfoTimer = null;
    _lfoStopwatch.stop();
    axisLevels.dispose();
    await _backend.dispose();
    super.dispose();
  }
}
