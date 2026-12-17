enum AudioEffectType {
  reverb('Reverb', 'Reverb'),
  lowPass('Low-Pass Filter', 'Low-Pass'),
  highPass('High-Pass Filter', 'High-Pass'),
  echo('Echo', 'Echo'),
  flanger('Flanger', 'Flanger');

  const AudioEffectType(this.label, this.shortLabel);

  final String label;
  final String shortLabel;
}

double _clampFinite(double value, double min, double max, double fallback) =>
    value.isFinite ? value.clamp(min, max) : fallback;

class ReverbEffectConfig {
  ReverbEffectConfig({
    this.enabled = false,
    double wet = 0.35,
    double roomSize = 0.6,
    double damp = 0.5,
    double width = 1.0,
  }) : wet = _clampFinite(wet, 0.0, 1.0, 0.35),
       roomSize = _clampFinite(roomSize, 0.0, 1.0, 0.6),
       damp = _clampFinite(damp, 0.0, 1.0, 0.5),
       width = _clampFinite(width, 0.0, 1.0, 1.0);

  const ReverbEffectConfig._defaults()
    : enabled = false,
      wet = 0.35,
      roomSize = 0.6,
      damp = 0.5,
      width = 1.0;

  final bool enabled;
  final double wet;
  final double roomSize;
  final double damp;
  final double width;

  ReverbEffectConfig copyWith({
    bool? enabled,
    double? wet,
    double? roomSize,
    double? damp,
    double? width,
  }) {
    return ReverbEffectConfig(
      enabled: enabled ?? this.enabled,
      wet: wet ?? this.wet,
      roomSize: roomSize ?? this.roomSize,
      damp: damp ?? this.damp,
      width: width ?? this.width,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReverbEffectConfig &&
          runtimeType == other.runtimeType &&
          enabled == other.enabled &&
          wet == other.wet &&
          roomSize == other.roomSize &&
          damp == other.damp &&
          width == other.width;

  @override
  int get hashCode => Object.hash(enabled, wet, roomSize, damp, width);
}

class LowPassEffectConfig {
  LowPassEffectConfig({
    this.enabled = false,
    double cutoffHz = 2400.0,
    double resonance = 1.8,
    double wet = 1.0,
  }) : cutoffHz = _clampFinite(cutoffHz, 80.0, 12000.0, 2400.0),
       resonance = _clampFinite(resonance, 0.5, 10.0, 1.8),
       wet = _clampFinite(wet, 0.0, 1.0, 1.0);

  const LowPassEffectConfig._defaults()
    : enabled = false,
      cutoffHz = 2400.0,
      resonance = 1.8,
      wet = 1.0;

  final bool enabled;
  final double cutoffHz;
  final double resonance;
  final double wet;

  LowPassEffectConfig copyWith({
    bool? enabled,
    double? cutoffHz,
    double? resonance,
    double? wet,
  }) {
    return LowPassEffectConfig(
      enabled: enabled ?? this.enabled,
      cutoffHz: cutoffHz ?? this.cutoffHz,
      resonance: resonance ?? this.resonance,
      wet: wet ?? this.wet,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LowPassEffectConfig &&
          runtimeType == other.runtimeType &&
          enabled == other.enabled &&
          cutoffHz == other.cutoffHz &&
          resonance == other.resonance &&
          wet == other.wet;

  @override
  int get hashCode => Object.hash(enabled, cutoffHz, resonance, wet);
}

class HighPassEffectConfig {
  HighPassEffectConfig({
    this.enabled = false,
    double cutoffHz = 250.0,
    double resonance = 1.8,
    double wet = 1.0,
  }) : cutoffHz = _clampFinite(cutoffHz, 20.0, 6000.0, 250.0),
       resonance = _clampFinite(resonance, 0.5, 10.0, 1.8),
       wet = _clampFinite(wet, 0.0, 1.0, 1.0);

  const HighPassEffectConfig._defaults()
    : enabled = false,
      cutoffHz = 250.0,
      resonance = 1.8,
      wet = 1.0;

  final bool enabled;
  final double cutoffHz;
  final double resonance;
  final double wet;

  HighPassEffectConfig copyWith({
    bool? enabled,
    double? cutoffHz,
    double? resonance,
    double? wet,
  }) {
    return HighPassEffectConfig(
      enabled: enabled ?? this.enabled,
      cutoffHz: cutoffHz ?? this.cutoffHz,
      resonance: resonance ?? this.resonance,
      wet: wet ?? this.wet,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HighPassEffectConfig &&
          runtimeType == other.runtimeType &&
          enabled == other.enabled &&
          cutoffHz == other.cutoffHz &&
          resonance == other.resonance &&
          wet == other.wet;

  @override
  int get hashCode => Object.hash(enabled, cutoffHz, resonance, wet);
}

class EchoEffectConfig {
  EchoEffectConfig({
    this.enabled = false,
    double wet = 0.35,
    double delaySeconds = 0.3,
    double decay = 0.55,
    double filter = 0.2,
  }) : wet = _clampFinite(wet, 0.0, 1.0, 0.35),
       delaySeconds = _clampFinite(delaySeconds, 0.05, 1.5, 0.3),
       decay = _clampFinite(decay, 0.05, 0.9, 0.55),
       filter = _clampFinite(filter, 0.0, 1.0, 0.2);

  const EchoEffectConfig._defaults()
    : enabled = false,
      wet = 0.35,
      delaySeconds = 0.3,
      decay = 0.55,
      filter = 0.2;

  final bool enabled;
  final double wet;
  final double delaySeconds;
  final double decay;
  final double filter;

  EchoEffectConfig copyWith({
    bool? enabled,
    double? wet,
    double? delaySeconds,
    double? decay,
    double? filter,
  }) {
    return EchoEffectConfig(
      enabled: enabled ?? this.enabled,
      wet: wet ?? this.wet,
      delaySeconds: delaySeconds ?? this.delaySeconds,
      decay: decay ?? this.decay,
      filter: filter ?? this.filter,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EchoEffectConfig &&
          runtimeType == other.runtimeType &&
          enabled == other.enabled &&
          wet == other.wet &&
          delaySeconds == other.delaySeconds &&
          decay == other.decay &&
          filter == other.filter;

  @override
  int get hashCode => Object.hash(enabled, wet, delaySeconds, decay, filter);
}

class FlangerEffectConfig {
  FlangerEffectConfig({
    this.enabled = false,
    double wet = 0.5,
    double delay = 0.8,
    double freq = 2.0,
  }) : wet = _clampFinite(wet, 0.0, 1.0, 0.5),
       delay = _clampFinite(delay, 0.1, 3.0, 0.8),
       freq = _clampFinite(freq, 0.1, 12.0, 2.0);

  const FlangerEffectConfig._defaults()
    : enabled = false,
      wet = 0.5,
      delay = 0.8,
      freq = 2.0;

  final bool enabled;
  final double wet;
  final double delay;
  final double freq;

  FlangerEffectConfig copyWith({
    bool? enabled,
    double? wet,
    double? delay,
    double? freq,
  }) {
    return FlangerEffectConfig(
      enabled: enabled ?? this.enabled,
      wet: wet ?? this.wet,
      delay: delay ?? this.delay,
      freq: freq ?? this.freq,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FlangerEffectConfig &&
          runtimeType == other.runtimeType &&
          enabled == other.enabled &&
          wet == other.wet &&
          delay == other.delay &&
          freq == other.freq;

  @override
  int get hashCode => Object.hash(enabled, wet, delay, freq);
}

class AudioEffectsState {
  const AudioEffectsState({
    this.reverb = const ReverbEffectConfig._defaults(),
    this.lowPass = const LowPassEffectConfig._defaults(),
    this.highPass = const HighPassEffectConfig._defaults(),
    this.echo = const EchoEffectConfig._defaults(),
    this.flanger = const FlangerEffectConfig._defaults(),
  });

  final ReverbEffectConfig reverb;
  final LowPassEffectConfig lowPass;
  final HighPassEffectConfig highPass;
  final EchoEffectConfig echo;
  final FlangerEffectConfig flanger;

  List<AudioEffectType> get activeEffects => [
    for (final type in AudioEffectType.values)
      if (isEnabled(type)) type,
  ];

  bool isEnabled(AudioEffectType type) => switch (type) {
    AudioEffectType.reverb => reverb.enabled,
    AudioEffectType.lowPass => lowPass.enabled,
    AudioEffectType.highPass => highPass.enabled,
    AudioEffectType.echo => echo.enabled,
    AudioEffectType.flanger => flanger.enabled,
  };

  String summaryFor(AudioEffectType type) => switch (type) {
    AudioEffectType.reverb =>
      'Wet ${(reverb.wet * 100).round()}%, Room ${(reverb.roomSize * 100).round()}%',
    AudioEffectType.lowPass =>
      '${lowPass.cutoffHz.round()} Hz, Q ${lowPass.resonance.toStringAsFixed(1)}',
    AudioEffectType.highPass =>
      '${highPass.cutoffHz.round()} Hz, Q ${highPass.resonance.toStringAsFixed(1)}',
    AudioEffectType.echo =>
      'Wet ${(echo.wet * 100).round()}%, ${(echo.delaySeconds * 1000).round()} ms',
    AudioEffectType.flanger =>
      'Wet ${(flanger.wet * 100).round()}%, ${flanger.freq.toStringAsFixed(1)} Hz',
  };

  AudioEffectsState copyWith({
    ReverbEffectConfig? reverb,
    LowPassEffectConfig? lowPass,
    HighPassEffectConfig? highPass,
    EchoEffectConfig? echo,
    FlangerEffectConfig? flanger,
  }) {
    return AudioEffectsState(
      reverb: reverb ?? this.reverb,
      lowPass: lowPass ?? this.lowPass,
      highPass: highPass ?? this.highPass,
      echo: echo ?? this.echo,
      flanger: flanger ?? this.flanger,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AudioEffectsState &&
          runtimeType == other.runtimeType &&
          reverb == other.reverb &&
          lowPass == other.lowPass &&
          highPass == other.highPass &&
          echo == other.echo &&
          flanger == other.flanger;

  @override
  int get hashCode => Object.hash(reverb, lowPass, highPass, echo, flanger);
}
