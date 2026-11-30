import 'package:flutter/material.dart';

/// A narrower panel that feeds out from the bottom edge of the preceding card.
class ReceiptReveal extends StatelessWidget {
  const ReceiptReveal({
    super.key,
    required this.expanded,
    required this.background,
    required this.border,
    required this.child,
  });

  final bool expanded;
  final Color background;
  final Color border;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return HeightReveal._(
      expanded: expanded,
      alignment: Alignment.bottomCenter,
      duration: const Duration(milliseconds: 300),
      overlap: 6,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 9),
        padding: const EdgeInsets.fromLTRB(12, 18, 12, 12),
        decoration: BoxDecoration(
          color: background,
          border: Border.all(color: border, width: 1.25),
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(8),
            bottom: Radius.circular(18),
          ),
        ),
        child: child,
      ),
    );
  }
}

/// Reveals content from the top while animating its occupied height.
class HeightReveal extends StatelessWidget {
  const HeightReveal({super.key, required this.expanded, required this.child})
      : alignment = Alignment.topCenter,
        duration = const Duration(milliseconds: 260),
        overlap = 0;

  const HeightReveal._({
    required this.expanded,
    required this.child,
    required this.alignment,
    required this.duration,
    required this.overlap,
  });

  final bool expanded;
  final Widget child;
  final Alignment alignment;
  final Duration duration;
  final double overlap;

  @override
  Widget build(BuildContext context) {
    final target = expanded ? 1.0 : 0.0;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: target, end: target),
      duration:
          MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration,
      curve: Curves.easeInOutCubic,
      child: child,
      builder: (context, progress, panel) {
        if (progress == 0) return const SizedBox.shrink();
        // Bottom alignment moves the whole sheet up behind the clip as the
        // visible height decreases. The following widgets track that height.
        return Transform.translate(
          offset: Offset(0, -overlap * progress),
          child: ClipRect(
            child: Align(
              alignment: alignment,
              heightFactor: progress,
              child: IgnorePointer(
                ignoring: !expanded,
                child: ExcludeSemantics(excluding: !expanded, child: panel),
              ),
            ),
          ),
        );
      },
    );
  }
}
