import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A grey placeholder with a soft shimmer, shaped like the content it stands
/// in for. The shimmer stops when the system asks for reduced motion.
class SkeletonBox extends StatefulWidget {
  final double? width;
  final double height;
  final BorderRadius? radius;
  const SkeletonBox({super.key, this.width, this.height = 16, this.radius});

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: widget.radius ?? AppRadius.small,
            color: Color.lerp(
              palette.skeleton,
              palette.skeletonHighlight,
              _controller.value,
            ),
          ),
        ),
      ),
    );
  }
}

/// Placeholder shaped like a stay card or a trip row.
class SkeletonCard extends StatelessWidget {
  final bool photo;
  const SkeletonCard({super.key, this.photo = true});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (photo) const SkeletonBox(height: 150, radius: BorderRadius.zero),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SkeletonBox(width: 180, height: 18),
                const SizedBox(height: AppSpacing.sm),
                const SkeletonBox(width: 120),
                if (!photo) ...[
                  const SizedBox(height: AppSpacing.sm),
                  const SkeletonBox(width: 90),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A column of [SkeletonCard]s used while a list loads.
class SkeletonList extends StatelessWidget {
  final bool photo;
  final int count;
  const SkeletonList({super.key, this.photo = true, this.count = 3});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          for (var i = 0; i < count; i++) ...[
            SkeletonCard(photo: photo),
            const SizedBox(height: AppSpacing.md),
          ],
        ],
      ),
    );
  }
}
