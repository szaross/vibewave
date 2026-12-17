import 'package:flutter_soloud/flutter_soloud.dart';

import 'audio_effects.dart';
import 'waveform.dart';

abstract interface class AudioBackend {
  bool get isInitialized;
  Future<void> init();
  Future<void> startTone({
    required Waveform waveform,
    required double frequency,
    required double volume,
    required double pan,
    required AudioEffectsState effects,
  });
  Future<void> stopTone();
  void setWaveform(Waveform waveform);
  void setFrequency(double frequency);
  void setVolume(double volume);
  void setPan(double pan);

  // Effects synchronization (applied when engine/voice is active)
  void applyEffects(AudioEffectsState effects);

  Future<void> dispose();
}

class SoLoudAudioBackend implements AudioBackend {
  SoLoudAudioBackend({SoLoud? soloud}) : _soloud = soloud ?? SoLoud.instance;

  final SoLoud _soloud;
  AudioSource? _source;
  SoundHandle? _handle;
  Waveform _waveform = Waveform.sine;
  double _volume = 1.0;
  bool _disposed = false;
  int _lifecycleGen = 0;

  @override
  bool get isInitialized => !_disposed && _soloud.isInitialized;

  @override
  Future<void> init() async {
    if (_disposed) return;
    if (!_soloud.isInitialized) {
      await _soloud.init();
      if (_disposed && _soloud.isInitialized) {
        await _soloud.deinitAsync();
      }
    }
  }

  @override
  Future<void> startTone({
    required Waveform waveform,
    required double frequency,
    required double volume,
    required double pan,
    required AudioEffectsState effects,
  }) async {
    if (_disposed) return;
    final gen = _lifecycleGen;

    await init();
    if (_disposed || gen != _lifecycleGen || !_soloud.isInitialized) return;

    if (_handle != null) {
      await stopTone();
      if (_disposed || gen != _lifecycleGen || !_soloud.isInitialized) return;
    }

    _waveform = waveform;
    _volume = volume.isFinite ? volume.clamp(0.05, 1.0) : 1.0;

    final source = _source ??= await _soloud.loadWaveform(
      waveform.soloudWave,
      false,
      1,
      0,
    );
    if (_disposed || gen != _lifecycleGen || !_soloud.isInitialized) {
      if (_disposed && _soloud.isInitialized) {
        await _teardownSoLoud(source);
      }
      _source = null;
      _handle = null;
      return;
    }

    final safeFreq = frequency.isFinite ? frequency.clamp(20.0, 4000.0) : 440.0;
    _soloud
      ..setWaveform(source, waveform.soloudWave)
      ..setWaveformFreq(source, safeFreq);

    final effectiveGain = (_waveform.gain * _volume).clamp(0.0, 1.0);
    final clampedPan = pan.isFinite ? pan.clamp(-1.0, 1.0) : 0.0;
    final handle = _soloud.play(source, volume: effectiveGain, pan: clampedPan);
    if (_disposed || gen != _lifecycleGen || !_soloud.isInitialized) {
      if (_soloud.isInitialized) {
        await _soloud.stop(handle);
        if (_disposed) {
          await _teardownSoLoud(source);
        }
      }
      _source = null;
      _handle = null;
      return;
    }

    _handle = handle;
    applyEffects(effects);
  }

  @override
  Future<void> stopTone() async {
    final handle = _handle;
    _handle = null;
    if (handle != null && _soloud.isInitialized) {
      await _soloud.stop(handle);
    }
    final source = _source;
    if (source != null && _soloud.isInitialized) {
      final lowPass = source.filters.biquadFilter;
      if (lowPass.isActive) {
        lowPass.deactivate();
      }
    }
  }

  @override
  void setWaveform(Waveform waveform) {
    if (_disposed) return;
    _waveform = waveform;
    if (!_soloud.isInitialized) return;
    final source = _source;
    if (source != null) {
      _soloud.setWaveform(source, waveform.soloudWave);
    }
    final handle = _handle;
    if (handle != null) {
      _soloud.setVolume(handle, (_waveform.gain * _volume).clamp(0.0, 1.0));
    }
  }

  @override
  void setFrequency(double frequency) {
    if (_disposed || !_soloud.isInitialized || !frequency.isFinite) return;
    final source = _source;
    if (source != null) {
      _soloud.setWaveformFreq(source, frequency);
    }
  }

  @override
  void setVolume(double volume) {
    if (_disposed || !volume.isFinite) return;
    _volume = volume.clamp(0.05, 1.0);
    if (!_soloud.isInitialized) return;
    final handle = _handle;
    if (handle != null) {
      _soloud.setVolume(handle, (_waveform.gain * _volume).clamp(0.0, 1.0));
    }
  }

  @override
  void setPan(double pan) {
    if (_disposed || !_soloud.isInitialized || !pan.isFinite) return;
    final handle = _handle;
    if (handle != null) {
      _soloud.setPan(handle, pan.clamp(-1.0, 1.0));
    }
  }

  @override
  void applyEffects(AudioEffectsState effects) {
    if (_disposed || !_soloud.isInitialized) return;

    final globalFilters = _soloud.filters;

    // 1. Reverb (Freeverb) on Global 2-channel mixer
    final reverb = globalFilters.freeverbFilter;
    if (effects.reverb.enabled) {
      if (!reverb.isActive) {
        reverb.activate();
      }
      _setClamped(reverb.wet, effects.reverb.wet);
      _setClamped(reverb.freeze, 0.0);
      _setClamped(reverb.roomSize, effects.reverb.roomSize);
      _setClamped(reverb.damp, effects.reverb.damp);
      _setClamped(reverb.width, effects.reverb.width);
    } else if (reverb.isActive) {
      reverb.deactivate();
    }

    // 2. High-Pass Filter (Biquad type = 1.0) on Global mixer
    final highPass = globalFilters.biquadResonantFilter;
    if (effects.highPass.enabled) {
      if (!highPass.isActive) {
        highPass.activate();
      }
      _setClamped(highPass.type, 1.0);
      _setClamped(highPass.wet, effects.highPass.wet);
      _setClamped(highPass.frequency, effects.highPass.cutoffHz);
      _setClamped(highPass.resonance, effects.highPass.resonance);
    } else if (highPass.isActive) {
      highPass.deactivate();
    }

    // 3. Echo Filter on Global mixer
    final echo = globalFilters.echoFilter;
    if (effects.echo.enabled) {
      if (!echo.isActive) {
        echo.activate();
      }
      _setClamped(echo.wet, effects.echo.wet);
      _setClamped(echo.delay, effects.echo.delaySeconds);
      _setClamped(echo.decay, effects.echo.decay);
      _setClamped(echo.filter, effects.echo.filter);
    } else if (echo.isActive) {
      echo.deactivate();
    }

    // 4. Flanger Filter on Global mixer
    final flanger = globalFilters.flangerFilter;
    if (effects.flanger.enabled) {
      if (!flanger.isActive) {
        flanger.activate();
      }
      _setClamped(flanger.wet, effects.flanger.wet);
      _setClamped(flanger.delay, effects.flanger.delay);
      _setClamped(flanger.freq, effects.flanger.freq);
    } else if (flanger.isActive) {
      flanger.deactivate();
    }

    // 5. Low-Pass Filter (Biquad type = 0.0) on AudioSource scope
    final source = _source;
    final handle = _handle;
    if (source != null && handle != null) {
      final lowPass = source.filters.biquadFilter;
      if (effects.lowPass.enabled) {
        if (!lowPass.isActive) {
          lowPass.activate();
        }
        _setClamped(lowPass.type(soundHandle: handle), 0.0);
        _setClamped(lowPass.wet(soundHandle: handle), effects.lowPass.wet);
        _setClamped(
          lowPass.frequency(soundHandle: handle),
          effects.lowPass.cutoffHz,
        );
        _setClamped(
          lowPass.resonance(soundHandle: handle),
          effects.lowPass.resonance,
        );
      } else if (lowPass.isActive) {
        lowPass.deactivate();
      }
    }
  }

  void _setClamped(dynamic param, double value) {
    final min = param.min as double;
    final max = param.max as double;
    param.value = value.isFinite ? value.clamp(min, max) : min;
  }

  Future<void> _teardownSoLoud(AudioSource? source) async {
    if (!_soloud.isInitialized) return;
    if (source != null) {
      final lowPass = source.filters.biquadFilter;
      if (lowPass.isActive) {
        lowPass.deactivate();
      }
    }
    final globalFilters = _soloud.filters;
    if (globalFilters.freeverbFilter.isActive) {
      globalFilters.freeverbFilter.deactivate();
    }
    if (globalFilters.biquadResonantFilter.isActive) {
      globalFilters.biquadResonantFilter.deactivate();
    }
    if (globalFilters.echoFilter.isActive) {
      globalFilters.echoFilter.deactivate();
    }
    if (globalFilters.flangerFilter.isActive) {
      globalFilters.flangerFilter.deactivate();
    }
    await _soloud.deinitAsync();
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _lifecycleGen++;
    final handle = _handle;
    _handle = null;
    final source = _source;
    _source = null;
    if (handle != null && _soloud.isInitialized) {
      await _soloud.stop(handle);
    }
    await _teardownSoLoud(source);
  }
}
