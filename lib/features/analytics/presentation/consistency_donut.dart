import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../domain/habit_analytics.dart';

class ConsistencyDonut extends StatelessWidget {
  const ConsistencyDonut({
    super.key,
    required this.stats,
    this.habitCount,
    this.summary,
  });
  final Widget? summary;
  final HabitAnalytics stats;
  final int? habitCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final track = Color.alphaBlend(
      colors.primary.withValues(alpha: .18),
      colors.surfaceContainerHighest,
    );
    Widget metric(Color color, String label, int value) => Row(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: const SizedBox.square(dimension: 10),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$value',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(label, style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
      ],
    );
    return Row(
      children: [
        Expanded(
          flex: summary == null ? 6 : 5,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 208),
              child: AspectRatio(
                aspectRatio: 1,
                child: RepaintBoundary(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: stats.score),
                    curve: Curves.easeOutCubic,
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 520),
                    builder: (_, score, child) => CustomPaint(
                      painter: _Ring(score, colors.primary, track),
                      child: child,
                    ),
                    child: FractionallySizedBox(
                      widthFactor: .64,
                      heightFactor: .64,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              stats.total == 0
                                  ? '—'
                                  : '${(stats.score * 100).round()}%',
                              style: theme.textTheme.displaySmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                letterSpacing: -1.5,
                              ),
                            ),
                            Text(
                              summary == null ? 'of goals' : 'Consistency',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          flex: summary == null ? 4 : 5,
          child:
              summary ??
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  metric(colors.primary, 'Completed', stats.completed),
                  metric(track, 'Missed', stats.missed),
                  if (habitCount != null)
                    Text(
                      '$habitCount ${habitCount == 1 ? "habit" : "habits"}',
                      style: theme.textTheme.labelMedium,
                    ),
                ],
              ),
        ),
      ],
    );
  }
}

class _Ring extends CustomPainter {
  const _Ring(this.value, this.active, this.track);
  final double value;
  final Color active, track;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final width = size.shortestSide * .125;
    final radius = (size.shortestSide - width) / 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    if (value == 0 || value == 1) {
      canvas.drawCircle(
        center,
        radius,
        paint..color = value == 1 ? active : track,
      );
      return;
    }
    final fillPaint = Paint()..style = PaintingStyle.fill;
    const start = -math.pi / 2;
    const turn = 2 * math.pi;
    final sweep = turn * value;
    // Round the corners independently so tiny slices keep the same ring width.
    final small = math.min(sweep, turn - sweep);
    final gap = math.min(4 / radius, small * .25);
    final outer = radius + width / 2;
    final inner = radius - width / 2;
    final corner = math.min(width / 2, inner * (small - gap) * .48);
    void segment(double angle, double span, Color color) {
      final a = angle + gap / 2, b = angle + span - gap / 2;
      Offset point(double theta, double r) =>
          center + Offset.fromDirection(theta, r);
      final path = Path();
      void bend(double theta, double r, Offset to) {
        final c = point(theta, r);
        path.quadraticBezierTo(c.dx, c.dy, to.dx, to.dy);
      }

      void line(Offset p) => path.lineTo(p.dx, p.dy);
      path.arcTo(
        Rect.fromCircle(center: center, radius: outer),
        a + corner / outer,
        b - a - 2 * corner / outer,
        true,
      );
      bend(b, outer, point(b, outer - corner));
      line(point(b, inner + corner));
      bend(b, inner, point(b - corner / inner, inner));
      path.arcTo(
        Rect.fromCircle(center: center, radius: inner),
        b - corner / inner,
        a - b + 2 * corner / inner,
        false,
      );
      bend(a, inner, point(a, inner + corner));
      line(point(a, outer - corner));
      bend(a, outer, point(a + corner / outer, outer));
      path.close();
      canvas.drawPath(path, fillPaint..color = color);
    }

    segment(start, sweep, active);
    segment(start + sweep, turn - sweep, track);
  }

  @override
  bool shouldRepaint(_Ring old) =>
      old.value != value || old.active != active || old.track != track;
}
