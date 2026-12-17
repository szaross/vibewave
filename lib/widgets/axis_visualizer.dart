import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../audio/motion_mapping.dart';
import '../audio/synth_player.dart';

Color axisColor(MotionAxis axis) => switch (axis) {
  MotionAxis.x => const Color(0xFFFF6B8B),
  MotionAxis.y => const Color(0xFF34D399),
  MotionAxis.z => const Color(0xFF818CF8),
};

class AxisVisualizer extends StatelessWidget {
  const AxisVisualizer({
    super.key = const Key('axis_visualizer'),
    required this.player,
  });

  final SynthPlayer player;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: Listenable.merge([player, player.axisLevels]),
      builder: (context, _) {
        final levels = player.axisLevels.value;
        final mapping = player.motionMapping;

        return LayoutBuilder(
          builder: (context, constraints) {
            final sideBySide = constraints.maxWidth >= 320;
            final gizmoSize = sideBySide ? 124.0 : 112.0;

            final gizmo = Container(
              key: const Key('axis_3d_gizmo'),
              width: gizmoSize,
              height: gizmoSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colorScheme.surfaceContainerLowest,
                border: Border.all(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
              child: CustomPaint(
                painter: _Axis3DPainter(
                  x: levels.x,
                  y: levels.y,
                  z: levels.z,
                  gridColor: colorScheme.outlineVariant.withValues(alpha: 0.35),
                  orbColor: colorScheme.primary,
                ),
              ),
            );

            final bars = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                _AxisMeterRow(
                  axis: MotionAxis.x,
                  level: levels.x,
                  mapping: mapping[MotionAxis.x],
                  valueText: player.formatTargetValue(
                    mapping[MotionAxis.x].target,
                  ),
                ),
                const SizedBox(height: 10),
                _AxisMeterRow(
                  axis: MotionAxis.y,
                  level: levels.y,
                  mapping: mapping[MotionAxis.y],
                  valueText: player.formatTargetValue(
                    mapping[MotionAxis.y].target,
                  ),
                ),
                const SizedBox(height: 10),
                _AxisMeterRow(
                  axis: MotionAxis.z,
                  level: levels.z,
                  mapping: mapping[MotionAxis.z],
                  valueText: player.formatTargetValue(
                    mapping[MotionAxis.z].target,
                  ),
                ),
              ],
            );

            if (sideBySide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  gizmo,
                  const SizedBox(width: 16),
                  Expanded(child: bars),
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: gizmo),
                const SizedBox(height: 14),
                bars,
              ],
            );
          },
        );
      },
    );
  }
}

class _AxisMeterRow extends StatelessWidget {
  const _AxisMeterRow({
    required this.axis,
    required this.level,
    required this.mapping,
    required this.valueText,
  });

  final MotionAxis axis;
  final double level;
  final AxisMapping mapping;
  final String valueText;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final color = axisColor(axis);
    final isMapped = mapping.target != AudioTarget.none;
    final displayLevel = (mapping.inverted ? -level : level).clamp(-1.0, 1.0);

    return Column(
      key: Key('axis_meter_${axis.name}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: isMapped ? 0.22 : 0.08),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: color.withValues(alpha: isMapped ? 0.85 : 0.3),
                ),
              ),
              child: Text(
                axis.label,
                style: textTheme.labelSmall?.copyWith(
                  color: isMapped
                      ? color
                      : colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                mapping.target.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: isMapped
                      ? colorScheme.onSurface
                      : colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              valueText,
              style: textTheme.labelSmall?.copyWith(
                color: isMapped
                    ? colorScheme.onSurface
                    : colorScheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        SizedBox(
          height: 10,
          child: CustomPaint(
            painter: _BipolarBarPainter(
              value: displayLevel,
              color: isMapped
                  ? color
                  : colorScheme.outlineVariant.withValues(alpha: 0.6),
              trackColor: colorScheme.surfaceContainerHighest,
              centerTickColor: colorScheme.outline.withValues(alpha: 0.6),
            ),
          ),
        ),
      ],
    );
  }
}

class _BipolarBarPainter extends CustomPainter {
  const _BipolarBarPainter({
    required this.value,
    required this.color,
    required this.trackColor,
    required this.centerTickColor,
  });

  final double value;
  final Color color;
  final Color trackColor;
  final Color centerTickColor;

  @override
  void paint(Canvas canvas, Size size) {
    final trackHeight = 6.0;
    final top = (size.height - trackHeight) / 2;
    final trackRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, top, size.width, trackHeight),
      const Radius.circular(3),
    );
    canvas.drawRRect(trackRect, Paint()..color = trackColor);

    final centerX = size.width / 2;
    final clamped = value.isFinite ? value.clamp(-1.0, 1.0) : 0.0;
    final targetX = centerX + clamped * (size.width / 2 - 4);

    if (clamped.abs() > 0.005) {
      final left = math.min(centerX, targetX);
      final right = math.max(centerX, targetX);
      final fillRect = RRect.fromRectAndRadius(
        Rect.fromLTRB(left, top, right, top + trackHeight),
        const Radius.circular(3),
      );
      canvas.drawRRect(fillRect, Paint()..color = color.withValues(alpha: 0.85));
    }

    // Center zero tick.
    canvas.drawLine(
      Offset(centerX, 1),
      Offset(centerX, size.height - 1),
      Paint()
        ..color = centerTickColor
        ..strokeWidth = 1.2,
    );

    // Live position dot.
    canvas.drawCircle(
      Offset(targetX, size.height / 2),
      4.0,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_BipolarBarPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor;
}

class _Axis3DPainter extends CustomPainter {
  const _Axis3DPainter({
    required this.x,
    required this.y,
    required this.z,
    required this.gridColor,
    required this.orbColor,
  });

  final double x;
  final double y;
  final double z;
  final Color gridColor;
  final Color orbColor;

  // Isometric-style 3D -> 2D projection where:
  // +X goes right-down, +Y goes straight up, +Z goes left-down (toward viewer).
  Offset _project(Offset center, double radius, double px, double py, double pz) {
    const cos30 = 0.8660254;
    const sin30 = 0.5;
    final sx = (px * cos30 - pz * cos30) * radius * 0.85;
    final sy = (-py + (px * sin30 + pz * sin30) * 0.7) * radius * 0.85;
    return Offset(center.dx + sx, center.dy + sy);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.44;

    // Guide rings for spatial reference.
    final gridPaint = Paint()
      ..color = gridColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(center, radius * 0.85, gridPaint);
    canvas.drawOval(
      Rect.fromCenter(
        center: center,
        width: radius * 1.7,
        height: radius * 0.62,
      ),
      gridPaint,
    );

    final cx = x.isFinite ? x.clamp(-1.0, 1.0) : 0.0;
    final cy = y.isFinite ? y.clamp(-1.0, 1.0) : 0.0;
    final cz = z.isFinite ? z.clamp(-1.0, 1.0) : 0.0;

    // Draw full faint axis rails (-1 to +1) and highlighted active segments.
    _drawAxis(
      canvas,
      center,
      radius,
      axis: MotionAxis.x,
      dir: (1, 0, 0),
      value: cx,
    );
    _drawAxis(
      canvas,
      center,
      radius,
      axis: MotionAxis.y,
      dir: (0, 1, 0),
      value: cy,
    );
    _drawAxis(
      canvas,
      center,
      radius,
      axis: MotionAxis.z,
      dir: (0, 0, 1),
      value: cz,
    );

    // Combined 3D vector (clamped to unit sphere so it stays inside the gizmo).
    final mag = math.sqrt(cx * cx + cy * cy + cz * cz);
    final scale = mag > 1.0 ? 1.0 / mag : 1.0;
    final vx = cx * scale;
    final vy = cy * scale;
    final vz = cz * scale;

    final tip = _project(center, radius, vx, vy, vz);
    final floorProjection = _project(center, radius, vx, 0, vz);

    // Vertical drop line to X-Z plane for depth perception.
    canvas.drawLine(
      floorProjection,
      tip,
      Paint()
        ..color = orbColor.withValues(alpha: 0.35)
        ..strokeWidth = 1.2,
    );
    canvas.drawCircle(
      floorProjection,
      2.2,
      Paint()..color = orbColor.withValues(alpha: 0.45),
    );

    // Combined 3D vector line from origin to tip.
    canvas.drawLine(
      center,
      tip,
      Paint()
        ..color = orbColor
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    // Glowing live vector orb.
    canvas.drawCircle(
      tip,
      9.0,
      Paint()..color = orbColor.withValues(alpha: 0.25),
    );
    canvas.drawCircle(tip, 4.8, Paint()..color = orbColor);

    // Origin dot.
    canvas.drawCircle(center, 2.5, Paint()..color = gridColor.withValues(alpha: 0.9));
  }

  void _drawAxis(
    Canvas canvas,
    Offset center,
    double radius, {
    required MotionAxis axis,
    required (double, double, double) dir,
    required double value,
  }) {
    final color = axisColor(axis);
    final posTip = _project(center, radius, dir.$1, dir.$2, dir.$3);
    final negTip = _project(center, radius, -dir.$1, -dir.$2, -dir.$3);

    // Faint full axis rail.
    canvas.drawLine(
      negTip,
      posTip,
      Paint()
        ..color = color.withValues(alpha: 0.25)
        ..strokeWidth = 1.2,
    );

    // Active component highlight along this axis.
    if (value.abs() > 0.01) {
      final activeTip = _project(
        center,
        radius,
        dir.$1 * value,
        dir.$2 * value,
        dir.$3 * value,
      );
      canvas.drawLine(
        center,
        activeTip,
        Paint()
          ..color = color.withValues(alpha: 0.95)
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(activeTip, 2.6, Paint()..color = color);
    }

    // Axis letter near positive tip.
    final labelPos = _project(
      center,
      radius * 1.15,
      dir.$1,
      dir.$2,
      dir.$3,
    );
    final painter = TextPainter(
      text: TextSpan(
        text: axis.label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset(labelPos.dx - painter.width / 2, labelPos.dy - painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(_Axis3DPainter oldDelegate) =>
      oldDelegate.x != x ||
      oldDelegate.y != y ||
      oldDelegate.z != z ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.orbColor != orbColor;
}
