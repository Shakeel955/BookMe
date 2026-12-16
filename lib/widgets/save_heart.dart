import 'package:flutter/material.dart';

/// Heart button that pops when a stay is saved. The pop is skipped when the
/// system asks for reduced motion.
class SaveHeart extends StatefulWidget {
  final bool saved;
  final VoidCallback onPressed;
  const SaveHeart({super.key, required this.saved, required this.onPressed});

  @override
  State<SaveHeart> createState() => _SaveHeartState();
}

class _SaveHeartState extends State<SaveHeart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  @override
  void didUpdateWidget(SaveHeart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.saved &&
        !oldWidget.saved &&
        !MediaQuery.disableAnimationsOf(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1, end: 1.35), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.35, end: 1), weight: 50),
    ]).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    return IconButton.filledTonal(
      tooltip: widget.saved ? 'Remove saved stay' : 'Save stay',
      onPressed: widget.onPressed,
      icon: ScaleTransition(
        scale: scale,
        child: Icon(
          widget.saved ? Icons.favorite : Icons.favorite_border,
          color: widget.saved ? Theme.of(context).colorScheme.error : null,
        ),
      ),
    );
  }
}
