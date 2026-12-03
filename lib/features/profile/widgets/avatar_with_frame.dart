import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/avatar_frames.dart';
import '../../../core/services/avatar_color_store.dart';
import '../../../core/widgets/app_avatar.dart';
import 'avatar_frame_painter.dart';

class AvatarWithFrame extends StatelessWidget {
  final String avatarUrl;
  final String? name;
  final String? accountId;

  static String initials(String? name) {
    final words = (name ?? '').trim().split(RegExp(r'\s+'));
    if (words.first.isEmpty) return '';
    final first = words.first.characters.first;
    final last = words.length > 1 ? words.last.characters.first : '';
    return '$first$last'.toUpperCase().characters.take(2).toString();
  }

  final String? frameId;

  /// Original avatar diameter; ornaments may extend slightly beyond the rim.
  final double size;
  final VoidCallback? onTap;
  final IconData placeholderIcon;
  final bool showGlow;

  const AvatarWithFrame({
    super.key,
    required this.avatarUrl,
    this.name,
    this.accountId,
    this.frameId,
    this.size = 54.0,
    this.onTap,
    this.placeholderIcon = Icons.person_rounded,
    this.showGlow = true,
  });

  @override
  Widget build(BuildContext context) {
    final frame = AvatarFrames.getById(frameId);
    final url = avatarUrl.trim();
    final isHighTier = frame.requiredStreak >= 100;
    final isUltraTier = frame.requiredStreak >= 400;
    final borderWidth =
        (size * (isUltraTier ? 0.075 : (isHighTier ? 0.065 : 0.055)))
            .clamp(2.0, 5.5);
    final innerPadding = (borderWidth * 0.9).clamp(2.0, 4.0);

    final avatarCore = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: frame.gradient,
        boxShadow: showGlow && frame.glowColor != Colors.transparent
            ? [
                BoxShadow(
                  color: frame.glowColor.withValues(alpha: 0.18),
                  blurRadius: 2,
                  spreadRadius: 0,
                ),
              ]
            : null,
      ),
      child: Padding(
        padding: EdgeInsets.all(innerPadding),
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.card(context),
          ),
          padding: const EdgeInsets.all(2.0),
          child: CircleAvatar(
            backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.12),
            backgroundImage:
                url.isNotEmpty ? CachedNetworkImageProvider(url) : null,
            child: url.isEmpty
                ? AvatarInitials(
                    name,
                    accountId: accountId,
                    placeholderIcon: placeholderIcon,
                    style: TextStyle(
                      color: AppColors.primaryBlue,
                      fontWeight: FontWeight.w800,
                      fontSize: size * 0.42,
                    ),
                  )
                : null,
          ),
        ),
      ),
    );

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: CustomPaint(
        painter: AvatarFramePainter(
          frame: frame,
          size: size,
          showGlow: showGlow,
        ),
        child: avatarCore,
      ),
    );
  }
}

class AvatarInitials extends StatelessWidget {
  const AvatarInitials(
    this.name, {
    super.key,
    required this.style,
    this.accountId,
    this.placeholderIcon = Icons.person_rounded,
  });

  final String? name;
  final String? accountId;
  final TextStyle style;
  final IconData placeholderIcon;

  @override
  Widget build(BuildContext context) {
    final letters = AvatarWithFrame.initials(name);
    final id = accountId;
    final background =
        id == null || id.isEmpty ? null : AvatarColorStore.background(id);
    final color = background == null
        ? style.color
        : AvatarColorStore.foreground(background);
    final child = letters.isNotEmpty
        ? AvatarInitialLabel(
            letters,
            style: style.copyWith(
              color: color,
              fontSize: (style.fontSize ?? 14) * 1.15,
            ),
          )
        : Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Icon(placeholderIcon, size: style.fontSize, color: color),
            ),
          );
    if (background == null) return child;
    return ClipOval(child: ColoredBox(color: background, child: child));
  }
}
