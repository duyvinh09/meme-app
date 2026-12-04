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
      overlap: 10,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        padding: const EdgeInsets.fromLTRB(10, 18, 10, 8),
        decoration: ShapeDecoration(
          color: background,
          shape: _ReceiptBorder(BorderSide(color: border, width: 1.25)),
        ),
        child: child,
      ),
    );
  }
}

class _ReceiptBorder extends Border {
  const _ReceiptBorder(BorderSide side) : super.fromBorderSide(side);

  @override
  bool get preferPaintInterior => false;

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final teeth = (rect.width / 12).round().clamp(1, 500);
    final pitch = rect.width / teeth;
    final path = Path()
      ..moveTo(rect.left, rect.top)
      ..lineTo(rect.right, rect.top)
      ..lineTo(rect.right, rect.bottom - 4);
    for (var i = 0; i < teeth; i++) {
      path.lineTo(rect.right - (i + 0.5) * pitch, rect.bottom);
      path.lineTo(rect.right - (i + 1) * pitch, rect.bottom - 4);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Rect rect,
      {TextDirection? textDirection,
      BoxShape shape = BoxShape.rectangle,
      BorderRadius? borderRadius}) {
    canvas.drawPath(getOuterPath(rect.deflate(top.width / 2)), top.toPaint());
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
