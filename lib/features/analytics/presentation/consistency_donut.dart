import 'dart:math' as math;
import 'package:expressive_ui_kit/expressive_ui_kit.dart';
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
      colors.primary.withValues(alpha: .16),
      colors.surfaceContainerHighest,
    );

    Widget metricCard({
      required Color background,
      required Color foreground,
      required IconData icon,
      required String label,
      required int value,
      required double radius,
    }) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: foreground.withValues(alpha: .12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 16, color: foreground),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$value',
                  style: METypography.emphasize(
                    theme.textTheme.titleLarge!,
                  ).copyWith(color: foreground, height: 1.05),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: foreground.withValues(alpha: .82),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final donut = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 196),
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
                widthFactor: .62,
                heightFactor: .62,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        stats.total == 0
                            ? '—'
                            : '${(stats.score * 100).round()}%',
                        style: METypography.emphasize(
                          theme.textTheme.displaySmall!,
                        ).copyWith(letterSpacing: -1.6, height: 1),
                      ),
                      const SizedBox(height: 2),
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
    );

    final rightPane =
        summary ??
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            metricCard(
              background: colors.primaryContainer,
              foreground: colors.onPrimaryContainer,
              icon: Icons.check_rounded,
              label: 'Completed',
              value: stats.completed,
              radius: MECorners.largeIncreased,
            ),
            metricCard(
              background: colors.surfaceContainerHighest,
              foreground: colors.onSurface,
              icon: Icons.close_rounded,
              label: 'Missed',
              value: stats.missed,
              radius: MECorners.medium,
            ),
            if (habitCount != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: ShapeDecoration(
                    color: colors.secondaryContainer,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    '$habitCount ${habitCount == 1 ? "habit" : "habits"}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSecondaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        );

    return LayoutBuilder(
      builder: (context, bounds) {
        if (bounds.maxWidth < 252) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              SizedBox(height: 164, child: donut),
              rightPane,
            ],
          );
        }
        return Row(
          children: [
            Expanded(flex: summary == null ? 5 : 5, child: donut),
            const SizedBox(width: 14),
            Expanded(flex: summary == null ? 5 : 6, child: rightPane),
          ],
        );
      },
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
    final width = size.shortestSide * .14;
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
    final gap = math.min(4.5 / radius, small * .25);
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
