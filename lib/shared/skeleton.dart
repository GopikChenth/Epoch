import 'package:expressive_ui_kit/expressive_ui_kit.dart';
import 'package:flutter/material.dart';
import 'spacing.dart';

/// Shared single-ticker, compositor-only skeleton pulse.
///
/// Uses one [FadeTransition] inside a [RepaintBoundary] instead of per-box
/// gradient shaders/tickers so loading states stay smooth on desktop and mobile.
class SkeletonPulse extends StatefulWidget {
  const SkeletonPulse({super.key, required this.child});
  final Widget child;

  @override
  State<SkeletonPulse> createState() => _SkeletonPulseState();
}

class _SkeletonPulseState extends State<SkeletonPulse>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _opacity;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disable = MediaQuery.disableAnimationsOf(context);
    if (disable) {
      _controller?.dispose();
      _controller = null;
      _opacity = null;
      return;
    }
    if (_controller == null) {
      final controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 950),
      )..repeat(reverse: true);
      _controller = controller;
      _opacity = Tween<double>(begin: .5, end: 1).animate(
        CurvedAnimation(parent: controller, curve: Curves.easeInOut),
      );
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final opacity = _opacity;
    return Semantics(
      label: 'Loading',
      container: true,
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: opacity == null
              ? Opacity(opacity: .75, child: widget.child)
              : FadeTransition(opacity: opacity, child: widget.child),
        ),
      ),
    );
  }
}

class _Bone extends StatelessWidget {
  const _Bone({
    this.width,
    required this.height,
    this.radius,
    this.circle = false,
  });

  final double? width;
  final double height;
  final double? radius;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: circle ? height : width,
      height: height,
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle
            ? null
            : BorderRadius.circular(radius ?? height / 2),
      ),
    );
  }
}

class HabitListSkeleton extends StatelessWidget {
  const HabitListSkeleton({super.key, this.count = 4});
  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SkeletonPulse(
      child: Column(
        spacing: Spacing.compact,
        children: List.generate(
          count,
          (_) => Container(
            padding: const EdgeInsets.fromLTRB(12, 14, 16, 12),
            decoration: BoxDecoration(
              color: colors.surfaceContainer,
              borderRadius: BorderRadius.circular(MECorners.extraLarge),
            ),
            child: Column(
              spacing: 14,
              children: [
                Row(
                  children: [
                    const _Bone(height: 28, radius: 10, width: 28),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 6,
                        children: const [
                          _Bone(width: 140, height: 15),
                          _Bone(width: 72, height: 11),
                        ],
                      ),
                    ),
                    const _Bone(width: 34, height: 18),
                    const SizedBox(width: 10),
                    const _Bone(height: 40, radius: 14, width: 40),
                  ],
                ),
                Row(
                  spacing: 6,
                  children: List.generate(
                    7,
                    (_) => const Expanded(
                      child: _Bone(height: 44, radius: 16),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TaskListSkeleton extends StatelessWidget {
  const TaskListSkeleton({super.key, this.count = 5});
  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const large = Radius.circular(MECorners.large);
    const small = Radius.circular(MECorners.extraSmall);
    return SkeletonPulse(
      child: Column(
        spacing: 2,
        children: List.generate(count, (i) {
          final radius = count == 1
              ? const BorderRadius.all(large)
              : i == 0
              ? const BorderRadius.vertical(top: large, bottom: small)
              : i == count - 1
              ? const BorderRadius.vertical(top: small, bottom: large)
              : const BorderRadius.all(small);
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: radius,
            ),
            child: Row(
              children: [
                const _Bone(width: 20, height: 20, radius: 4),
                const SizedBox(width: 16),
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: _Bone(width: i.isEven ? 180 : 128, height: 15),
                  ),
                ),
                const SizedBox(width: 16),
                const _Bone(height: 20, circle: true),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class GitHubActivitySkeleton extends StatelessWidget {
  const GitHubActivitySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card.filled(
      margin: const EdgeInsets.only(top: 12),
      color: colors.surfaceContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SkeletonPulse(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Row(
                children: const [
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: _Bone(width: 148, height: 18),
                    ),
                  ),
                  _Bone(height: 36, circle: true),
                ],
              ),
              const _Bone(height: 40, radius: 20),
              Row(
                spacing: 12,
                children: List.generate(
                  3,
                  (_) => Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
                      children: const [
                        _Bone(width: 44, height: 24),
                        _Bone(width: 72, height: 11),
                      ],
                    ),
                  ),
                ),
              ),
              const _Bone(height: 144, radius: 14),
              const _Bone(width: 160, height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class GitHubProjectListSkeleton extends StatelessWidget {
  const GitHubProjectListSkeleton({super.key, this.count = 4});
  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SkeletonPulse(
      child: Column(
        spacing: 8,
        children: List.generate(
          count,
          (_) => Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              spacing: 10,
              children: [
                const _Bone(width: 36, height: 36, radius: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: const [
                      _Bone(width: 160, height: 14),
                      _Bone(width: 92, height: 11),
                    ],
                  ),
                ),
                const _Bone(width: 54, height: 10, radius: 3),
                const _Bone(width: 28, height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AnalyticsSkeleton extends StatelessWidget {
  const AnalyticsSkeleton({
    super.key,
    this.habit = false,
    this.embedded = false,
  });

  final bool habit;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget panel(Widget child) => Card.filled(
      margin: EdgeInsets.zero,
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MECorners.extraLarge),
      ),
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: SkeletonPulse(
          child: ListView(
            primary: embedded ? false : null,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            children: [
              if (habit) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Bone(width: 56, height: 56, radius: 20),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 8,
                        children: const [
                          _Bone(width: 180, height: 24),
                          _Bone(width: 140, height: 14),
                          _Bone(width: 120, height: 22),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              const Center(child: _Bone(width: 196, height: 44, radius: 22)),
              const SizedBox(height: 12),
              const _Bone(height: 44, radius: 22),
              const SizedBox(height: 16),
              panel(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 14,
                  children: [
                    Row(
                      children: const [
                        Expanded(
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: _Bone(width: 120, height: 20),
                          ),
                        ),
                        _Bone(width: 72, height: 22),
                      ],
                    ),
                    LayoutBuilder(
                      builder: (context, bounds) {
                        final tiles = Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 8,
                          children: [
                            const _Bone(height: 48, radius: 20),
                            const _Bone(height: 48, radius: 12),
                            if (habit) const _Bone(height: 48, radius: 12),
                          ],
                        );
                        if (bounds.maxWidth < 252) {
                          return Column(
                            spacing: 14,
                            children: [
                              const _Bone(height: 148, circle: true),
                              tiles,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            const Expanded(
                              child: Center(
                                child: _Bone(height: 140, circle: true),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(child: tiles),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              panel(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: const [
                    _Bone(width: 132, height: 20),
                    _Bone(height: 196, radius: 16),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              panel(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    const _Bone(width: 152, height: 20),
                    const _Bone(height: 40, radius: 20),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      spacing: 6,
                      children: [
                        for (final h in const [40.0, 74.0, 56.0, 88.0, 48.0, 66.0, 32.0])
                          Expanded(child: _Bone(height: h, radius: 14)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GymSetsSkeleton extends StatelessWidget {
  const GymSetsSkeleton({super.key, this.count = 3});
  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SkeletonPulse(
      child: Column(
        spacing: 8,
        children: List.generate(
          count,
          (_) => Container(
            height: 72,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(MECorners.large),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: const [
                      _Bone(width: 128, height: 15),
                      _Bone(width: 72, height: 12),
                    ],
                  ),
                ),
                const _Bone(height: 32, circle: true),
                const SizedBox(width: 8),
                const _Bone(height: 32, circle: true),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
