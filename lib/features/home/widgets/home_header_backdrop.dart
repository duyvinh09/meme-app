import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

class HomeHeaderBackdrop extends StatelessWidget {
  const HomeHeaderBackdrop({
    super.key,
    required this.scroll,
    required this.background,
    required this.child,
  });

  final ScrollController scroll;
  final Color background;
  final Widget child;

  static double scrollProgress(ScrollController scroll) {
    final offset = scroll.hasClients ? scroll.offset : 0.0;
    return Curves.easeInOut.transform((offset / 72).clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: scroll,
      child: child,
      builder: (context, foreground) {
        final progress = scrollProgress(scroll);
        return ClipRect(
          child: BackdropFilter(
            enabled: progress > 0,
            filter:
                ImageFilter.blur(sigmaX: 16 * progress, sigmaY: 16 * progress),
            child: ColoredBox(
              color: background.withValues(alpha: 0.72 * progress),
              child: foreground!,
            ),
          ),
        );
      },
    );
  }
}
