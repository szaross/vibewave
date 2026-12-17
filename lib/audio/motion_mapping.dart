import 'dart:math' as math;

import 'audio_effects.dart';
import 'frequency_scale.dart';

enum MotionAxis {
  x('X'),
  y('Y'),
  z('Z');

  const MotionAxis(this.label);

  final String label;
}

enum AudioTarget {
  none('None'),
  frequency('Frequency'),
  volume('Volume'),
  vibrato('Vibrato'),
  pan('Stereo Pan'),
  lowPassCutoff('Low-Pass Cutoff'),
  highPassCutoff('High-Pass Cutoff'),
  reverbMix('Reverb Mix'),
  echoMix('Echo Mix'),
  flangerRate('Flanger Rate');

  const AudioTarget(this.label);

  final String label;

  AudioEffectType? get associatedEffect => switch (this) {
    AudioTarget.lowPassCutoff => AudioEffectType.lowPass,
    AudioTarget.highPassCutoff => AudioEffectType.highPass,
    AudioTarget.reverbMix => AudioEffectType.reverb,
    AudioTarget.echoMix => AudioEffectType.echo,
    AudioTarget.flangerRate => AudioEffectType.flanger,
    _ => null,
  };
}

class AxisMapping {
  AxisMapping({
    required this.target,
    double sensitivity = 1.0,
    this.inverted = false,
  }) : sensitivity = sensitivity.isFinite ? sensitivity.clamp(0.25, 2.5) : 1.0;

  const AxisMapping._raw({required this.target})
    : sensitivity = 1.0,
      inverted = false;

  final AudioTarget target;
  final double sensitivity;
  final bool inverted;

  AxisMapping copyWith({
    AudioTarget? target,
    double? sensitivity,
    bool? inverted,
  }) {
    return AxisMapping(
      target: target ?? this.target,
      sensitivity: sensitivity ?? this.sensitivity,
      inverted: inverted ?? this.inverted,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AxisMapping &&
          runtimeType == other.runtimeType &&
          target == other.target &&
          sensitivity == other.sensitivity &&
          inverted == other.inverted;

  @override
  int get hashCode => Object.hash(target, sensitivity, inverted);
}

class MotionMappingConfig {
  MotionMappingConfig({
    this.presetId,
    required Map<MotionAxis, AxisMapping> axes,
  }) : axes = Map.unmodifiable({
         for (final axis in MotionAxis.values)
           axis:
               axes[axis] ??
               AxisMapping(
                 target: switch (axis) {
                   MotionAxis.x => AudioTarget.vibrato,
                   MotionAxis.y => AudioTarget.frequency,
                   MotionAxis.z => AudioTarget.volume,
                 },
               ),
       });

  const MotionMappingConfig._raw({this.presetId, required this.axes});

  final String? presetId;
  final Map<MotionAxis, AxisMapping> axes;

  AxisMapping operator [](MotionAxis axis) => axes[axis]!;

  MotionMappingConfig withAxisTarget(
    MotionAxis axis,
    AudioTarget target, {
    double? sensitivity,
    bool? inverted,
  }) {
    final current = axes[axis]!;
    return MotionMappingConfig(
      presetId: null,
      axes: {
        ...axes,
        axis: AxisMapping(
          target: target,
          sensitivity: sensitivity ?? current.sensitivity,
          inverted: inverted ?? current.inverted,
        ),
      },
    );
  }

  MotionMappingConfig withAxisMapping(MotionAxis axis, AxisMapping mapping) {
    return MotionMappingConfig(presetId: null, axes: {...axes, axis: mapping});
  }

  bool mapsTarget(AudioTarget target) =>
      axes.values.any((mapping) => mapping.target == target);

  /// Returns the winning [MotionAxis] mapped to [target] in X -> Y -> Z order,
  /// or null if no axis is mapped to [target].
  MotionAxis? axisForTarget(AudioTarget target) {
    MotionAxis? match;
    for (final axis in MotionAxis.values) {
      if (axes[axis]!.target == target) {
        match = axis;
      }
    }
    return match;
  }

  /// Returns the set of [AudioEffectType]s referenced by any mapped axis.
  Set<AudioEffectType> get mappedEffects => {
    for (final mapping in axes.values) ?mapping.target.associatedEffect,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MotionMappingConfig &&
          runtimeType == other.runtimeType &&
          presetId == other.presetId &&
          axes[MotionAxis.x] == other.axes[MotionAxis.x] &&
          axes[MotionAxis.y] == other.axes[MotionAxis.y] &&
          axes[MotionAxis.z] == other.axes[MotionAxis.z];

  @override
  int get hashCode => Object.hash(
    presetId,
    axes[MotionAxis.x],
    axes[MotionAxis.y],
    axes[MotionAxis.z],
  );
}

class MotionPreset {
  const MotionPreset({
    required this.id,
    required this.name,
    required this.config,
  });

  final String id;
  final String name;
  final MotionMappingConfig config;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MotionPreset &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          config == other.config;

  @override
  int get hashCode => Object.hash(id, name, config);
}

abstract final class MotionPresets {
  static const MotionPreset classicTheremin = MotionPreset(
    id: 'classicTheremin',
    name: 'Classic Theremin',
    config: MotionMappingConfig._raw(
      presetId: 'classicTheremin',
      axes: {
        MotionAxis.x: AxisMapping._raw(target: AudioTarget.vibrato),
        MotionAxis.y: AxisMapping._raw(target: AudioTarget.frequency),
        MotionAxis.z: AxisMapping._raw(target: AudioTarget.volume),
      },
    ),
  );

  static const MotionPreset expressive = MotionPreset(
    id: 'expressive',
    name: 'Expressive',
    config: MotionMappingConfig._raw(
      presetId: 'expressive',
      axes: {
        MotionAxis.x: AxisMapping._raw(target: AudioTarget.vibrato),
        MotionAxis.y: AxisMapping._raw(target: AudioTarget.volume),
        MotionAxis.z: AxisMapping._raw(target: AudioTarget.pan),
      },
    ),
  );

  static const MotionPreset spaceFilter = MotionPreset(
    id: 'spaceFilter',
    name: 'Space Filter Sweep',
    config: MotionMappingConfig._raw(
      presetId: 'spaceFilter',
      axes: {
        MotionAxis.x: AxisMapping._raw(target: AudioTarget.lowPassCutoff),
        MotionAxis.y: AxisMapping._raw(target: AudioTarget.reverbMix),
        MotionAxis.z: AxisMapping._raw(target: AudioTarget.frequency),
      },
    ),
  );

  static const MotionPreset dubEcho = MotionPreset(
    id: 'dubEcho',
    name: 'Dub & Echo',
    config: MotionMappingConfig._raw(
      presetId: 'dubEcho',
      axes: {
        MotionAxis.x: AxisMapping._raw(target: AudioTarget.highPassCutoff),
        MotionAxis.y: AxisMapping._raw(target: AudioTarget.echoMix),
        MotionAxis.z: AxisMapping._raw(target: AudioTarget.volume),
      },
    ),
  );

  static const List<MotionPreset> all = [
    classicTheremin,
    expressive,
    spaceFilter,
    dubEcho,
  ];

  static MotionPreset get defaultPreset => classicTheremin;

  static MotionPreset? byId(String? id) {
    if (id == null) return null;
    for (final preset in all) {
      if (preset.id == id) return preset;
    }
    return null;
  }
}

class MotionProcessor {
  static const double emaAlpha = 0.25;
  static const double gravity = 9.81;
  static const double vibratoFloor = 0.05;

  final Map<MotionAxis, double> _smooth = {
    MotionAxis.x: 0.0,
    MotionAxis.y: 0.0,
    MotionAxis.z: 0.0,
  };

  Map<MotionAxis, double> get smoothedValues => Map.unmodifiable(_smooth);

  ({double x, double y, double z}) get normalizedAxes => (
    x: bipolar(_smooth[MotionAxis.x]!),
    y: bipolar(_smooth[MotionAxis.y]!),
    z: bipolar(_smooth[MotionAxis.z]!),
  );

  void reset() {
    _smooth[MotionAxis.x] = 0.0;
    _smooth[MotionAxis.y] = 0.0;
    _smooth[MotionAxis.z] = 0.0;
  }

  static double bipolar(double effectiveAccel) => effectiveAccel.isFinite
      ? (effectiveAccel / gravity).clamp(-1.0, 1.0)
      : 0.0;

  static double unipolar(double effectiveAccel) =>
      ((bipolar(effectiveAccel) + 1.0) / 2.0).clamp(0.0, 1.0);

  static double? mapTargetValue(AudioTarget target, double effectiveAccel) {
    final b = bipolar(effectiveAccel);
    final u = unipolar(effectiveAccel);
    return switch (target) {
      AudioTarget.none => null,
      AudioTarget.frequency => frequencyFromSlider(u),
      AudioTarget.volume => (0.05 + 0.95 * u).clamp(0.05, 1.0),
      AudioTarget.vibrato =>
        u <= vibratoFloor
            ? 0.0
            : ((u - vibratoFloor) / (1.0 - vibratoFloor)).clamp(0.0, 1.0),
      AudioTarget.pan => b.clamp(-1.0, 1.0),
      AudioTarget.lowPassCutoff =>
        (120.0 * math.pow(8000.0 / 120.0, u)).toDouble(),
      AudioTarget.highPassCutoff =>
        (40.0 * math.pow(4000.0 / 40.0, u)).toDouble(),
      AudioTarget.reverbMix => u,
      AudioTarget.echoMix => u,
      AudioTarget.flangerRate => (0.2 + 7.8 * u).clamp(0.2, 8.0),
    };
  }

  /// Updates the per-axis EMA filter with a raw accelerometer sample (m/s²),
  /// ignoring any non-finite component.
  void updateSmoothing(({double x, double y, double z}) raw) {
    final rawByAxis = {
      MotionAxis.x: raw.x,
      MotionAxis.y: raw.y,
      MotionAxis.z: raw.z,
    };
    for (final axis in MotionAxis.values) {
      final rawValue = rawByAxis[axis]!;
      final prev = _smooth[axis]!;
      _smooth[axis] = rawValue.isFinite
          ? prev * (1.0 - emaAlpha) + rawValue * emaAlpha
          : prev;
    }
  }

  /// Resolves mapped [AudioTarget] values from the current smoothed
  /// accelerometer state in deterministic X -> Y -> Z order.
  ///
  /// Axes mapped to [AudioTarget.none] are omitted. When multiple axes map to
  /// the same target, later axes in `X -> Y -> Z` order overwrite earlier ones.
  Map<AudioTarget, double> resolve(MotionMappingConfig config) {
    final resolved = <AudioTarget, double>{};
    for (final axis in MotionAxis.values) {
      final mapping = config[axis];
      if (mapping.target == AudioTarget.none) continue;

      final smoothed = _smooth[axis]!;
      final effectiveAccel =
          smoothed * mapping.sensitivity * (mapping.inverted ? -1.0 : 1.0);
      final mapped = mapTargetValue(mapping.target, effectiveAccel);
      if (mapped != null && mapped.isFinite) {
        resolved[mapping.target] = mapped;
      }
    }
    return resolved;
  }

  /// Updates smoothing and resolves mapped targets in a single call.
  Map<AudioTarget, double> process(
    ({double x, double y, double z}) raw,
    MotionMappingConfig config,
  ) {
    updateSmoothing(raw);
    return resolve(config);
  }
}
