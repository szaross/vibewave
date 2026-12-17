import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:vibewave/audio/audio_effects.dart';
import 'package:vibewave/audio/motion_mapping.dart';

void main() {
  group('MotionPresets & MotionMappingConfig', () {
    test('provides 4 built-in presets with 3 distinct active targets', () {
      expect(MotionPresets.all.length, greaterThanOrEqualTo(4));
      final ids = <String>{};
      for (final preset in MotionPresets.all) {
        expect(ids.add(preset.id), isTrue);
        expect(preset.name, isNotEmpty);
        expect(preset.config.presetId, preset.id);
        expect(preset.config.axes.keys, containsAll(MotionAxis.values));
        final targets = preset.config.axes.values.map((m) => m.target).toSet();
        expect(targets.length, 3);
        expect(targets, isNot(contains(AudioTarget.none)));
      }
      expect(MotionPresets.byId('classicTheremin'), MotionPresets.classicTheremin);
      expect(MotionPresets.byId('expressive'), MotionPresets.expressive);
      expect(MotionPresets.byId('spaceFilter'), MotionPresets.spaceFilter);
      expect(MotionPresets.byId('dubEcho'), MotionPresets.dubEcho);
      expect(MotionPresets.byId('nonexistent'), isNull);
      expect(MotionPresets.byId(null), isNull);
    });

    test('AxisMapping clamps sensitivity and supports equality', () {
      final low = AxisMapping(
        target: AudioTarget.volume,
        sensitivity: 0.01,
      );
      final high = AxisMapping(
        target: AudioTarget.volume,
        sensitivity: 10.0,
      );
      expect(low.sensitivity, 0.25);
      expect(high.sensitivity, 2.5);

      final a = AxisMapping(
        target: AudioTarget.pan,
        sensitivity: 1.5,
        inverted: true,
      );
      final b = a.copyWith();
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.copyWith(inverted: false), isNot(a));
    });

    test('withAxisTarget clears presetId, supports None, and tracks mappedEffects', () {
      final base = MotionPresets.classicTheremin.config;
      expect(base.presetId, 'classicTheremin');
      expect(base.mappedEffects, isEmpty);
      expect(base.axisForTarget(AudioTarget.frequency), MotionAxis.y);

      final customized = base
          .withAxisTarget(MotionAxis.y, AudioTarget.none)
          .withAxisTarget(
            MotionAxis.z,
            AudioTarget.echoMix,
            sensitivity: 1.8,
            inverted: true,
          );
      expect(customized.presetId, isNull);
      expect(customized[MotionAxis.x], base[MotionAxis.x]);
      expect(customized[MotionAxis.y].target, AudioTarget.none);
      expect(customized.axisForTarget(AudioTarget.frequency), isNull);
      expect(customized[MotionAxis.z].target, AudioTarget.echoMix);
      expect(customized[MotionAxis.z].sensitivity, 1.8);
      expect(customized[MotionAxis.z].inverted, isTrue);
      expect(customized.mappedEffects, {AudioEffectType.echo});
    });
  });

  group('MotionProcessor accelerometer math & smoothing', () {
    test('applies EMA smoothing (alpha = 0.25), updates normalizedAxes, and resets', () {
      final processor = MotionProcessor();
      final config = MotionPresets.classicTheremin.config;

      processor.process((x: 9.81, y: -4.905, z: 0.0), config);
      expect(processor.smoothedValues[MotionAxis.x], closeTo(2.4525, 1e-6));
      expect(processor.smoothedValues[MotionAxis.y], closeTo(-1.22625, 1e-6));
      expect(processor.smoothedValues[MotionAxis.z], closeTo(0.0, 1e-6));
      expect(processor.normalizedAxes.x, closeTo(0.25, 1e-6));
      expect(processor.normalizedAxes.y, closeTo(-0.125, 1e-6));

      processor.reset();
      expect(processor.smoothedValues[MotionAxis.x], 0.0);
      expect(processor.smoothedValues[MotionAxis.y], 0.0);
      expect(processor.smoothedValues[MotionAxis.z], 0.0);
      expect(processor.normalizedAxes, (x: 0.0, y: 0.0, z: 0.0));
    });

    test('bipolar and unipolar normalization map [-9.81, +9.81] monotonically', () {
      expect(MotionProcessor.bipolar(0.0), 0.0);
      expect(MotionProcessor.bipolar(9.81), closeTo(1.0, 1e-9));
      expect(MotionProcessor.bipolar(-9.81), closeTo(-1.0, 1e-9));
      expect(MotionProcessor.bipolar(25.0), 1.0);
      expect(MotionProcessor.bipolar(-25.0), -1.0);

      expect(MotionProcessor.unipolar(-9.81), closeTo(0.0, 1e-9));
      expect(MotionProcessor.unipolar(0.0), closeTo(0.5, 1e-9));
      expect(MotionProcessor.unipolar(9.81), closeTo(1.0, 1e-9));
    });

    test('maps all 10 AudioTargets accurately and inverts direction cleanly', () {
      expect(MotionProcessor.mapTargetValue(AudioTarget.none, 9.81), isNull);

      expect(
        MotionProcessor.mapTargetValue(AudioTarget.frequency, -9.81),
        closeTo(110.0, 1e-6),
      );
      expect(
        MotionProcessor.mapTargetValue(AudioTarget.frequency, 0.0),
        closeTo(math.sqrt(110.0 * 880.0), 1e-6),
      );
      expect(
        MotionProcessor.mapTargetValue(AudioTarget.frequency, 9.81),
        closeTo(880.0, 1e-6),
      );

      expect(
        MotionProcessor.mapTargetValue(AudioTarget.volume, -9.81),
        closeTo(0.05, 1e-9),
      );
      expect(
        MotionProcessor.mapTargetValue(AudioTarget.volume, 9.81),
        closeTo(1.0, 1e-9),
      );

      // Vibrato is monotonic so Invert reverses low/high cleanly.
      expect(MotionProcessor.mapTargetValue(AudioTarget.vibrato, -9.81), 0.0);
      expect(
        MotionProcessor.mapTargetValue(AudioTarget.vibrato, 0.0),
        greaterThan(0.4),
      );
      expect(
        MotionProcessor.mapTargetValue(AudioTarget.vibrato, 9.81),
        closeTo(1.0, 1e-9),
      );

      expect(MotionProcessor.mapTargetValue(AudioTarget.pan, -9.81), -1.0);
      expect(MotionProcessor.mapTargetValue(AudioTarget.pan, 0.0), 0.0);
      expect(MotionProcessor.mapTargetValue(AudioTarget.pan, 9.81), 1.0);

      expect(
        MotionProcessor.mapTargetValue(AudioTarget.lowPassCutoff, -9.81),
        closeTo(120.0, 1e-6),
      );
      expect(
        MotionProcessor.mapTargetValue(AudioTarget.lowPassCutoff, 9.81),
        closeTo(8000.0, 1e-6),
      );

      expect(
        MotionProcessor.mapTargetValue(AudioTarget.highPassCutoff, -9.81),
        closeTo(40.0, 1e-6),
      );
      expect(
        MotionProcessor.mapTargetValue(AudioTarget.highPassCutoff, 9.81),
        closeTo(4000.0, 1e-6),
      );

      expect(MotionProcessor.mapTargetValue(AudioTarget.reverbMix, -9.81), 0.0);
      expect(MotionProcessor.mapTargetValue(AudioTarget.reverbMix, 9.81), 1.0);
      expect(MotionProcessor.mapTargetValue(AudioTarget.echoMix, -9.81), 0.0);
      expect(MotionProcessor.mapTargetValue(AudioTarget.echoMix, 9.81), 1.0);
      expect(
        MotionProcessor.mapTargetValue(AudioTarget.flangerRate, -9.81),
        closeTo(0.2, 1e-9),
      );
      expect(
        MotionProcessor.mapTargetValue(AudioTarget.flangerRate, 9.81),
        closeTo(8.0, 1e-9),
      );
    });

    test('omits None targets and applies inversion to all active targets', () {
      final processor = MotionProcessor();
      final config = MotionMappingConfig(
        axes: {
          MotionAxis.x: AxisMapping(target: AudioTarget.none),
          MotionAxis.y: AxisMapping(target: AudioTarget.vibrato, inverted: true),
          MotionAxis.z: AxisMapping(
            target: AudioTarget.pan,
            sensitivity: 2.0,
            inverted: true,
          ),
        },
      );

      // Drive several samples to settle near (+9.81, +9.81, +9.81).
      Map<AudioTarget, double> resolved = {};
      for (var i = 0; i < 20; i++) {
        resolved = processor.process((x: 9.81, y: 9.81, z: 9.81), config);
      }

      expect(resolved.containsKey(AudioTarget.none), isFalse);
      expect(resolved.containsKey(AudioTarget.frequency), isFalse);
      // Inverted +9.81 -> -9.81 -> vibrato 0.0 and pan -1.0.
      expect(resolved[AudioTarget.vibrato], 0.0);
      expect(resolved[AudioTarget.pan], closeTo(-1.0, 1e-6));
    });

    test('evaluates shared targets deterministically in X -> Y -> Z order', () {
      final processor = MotionProcessor();
      final config = MotionMappingConfig(
        axes: {
          MotionAxis.x: AxisMapping(target: AudioTarget.pan),
          MotionAxis.y: AxisMapping(target: AudioTarget.pan),
          MotionAxis.z: AxisMapping(target: AudioTarget.pan),
        },
      );

      final resolved = processor.process((x: 9.81, y: -9.81, z: 4.905), config);
      // Z smoothed = 4.905 * 0.25 = 1.22625 -> bipolar = 0.125 (wins over X and Y).
      expect(resolved[AudioTarget.pan], closeTo(0.125, 1e-6));
    });

    test('ignores NaN and Infinity without poisoning EMA state', () {
      expect(
        AxisMapping(target: AudioTarget.pan, sensitivity: double.nan).sensitivity,
        1.0,
      );
      expect(MotionProcessor.bipolar(double.nan), 0.0);
      expect(MotionProcessor.unipolar(double.infinity), 0.5);

      final processor = MotionProcessor();
      final config = MotionPresets.classicTheremin.config;

      processor.process((x: 9.81, y: -4.905, z: 4.905), config);
      final prevX = processor.smoothedValues[MotionAxis.x]!;
      final prevY = processor.smoothedValues[MotionAxis.y]!;
      final prevZ = processor.smoothedValues[MotionAxis.z]!;

      final resolved = processor.process((
        x: double.nan,
        y: double.infinity,
        z: double.negativeInfinity,
      ), config);
      expect(processor.smoothedValues[MotionAxis.x], closeTo(prevX, 1e-9));
      expect(processor.smoothedValues[MotionAxis.y], closeTo(prevY, 1e-9));
      expect(processor.smoothedValues[MotionAxis.z], closeTo(prevZ, 1e-9));
      expect(resolved[AudioTarget.vibrato]!.isFinite, isTrue);
      expect(resolved[AudioTarget.frequency]!.isFinite, isTrue);
      expect(resolved[AudioTarget.volume]!.isFinite, isTrue);
    });
  });
}
