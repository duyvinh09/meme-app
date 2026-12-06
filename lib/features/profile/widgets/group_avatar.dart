import 'package:flutter/material.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/extensions/localization_extension.dart';
import '../../../core/theme/group_colors.dart';

class GroupAvatar extends StatelessWidget {
  const GroupAvatar({
    super.key,
    required this.color,
    required this.isOwner,
    this.size = 68,
    this.child,
    this.shape = BoxShape.rectangle,
  });

  factory GroupAvatar.listTile({required Color color, required bool isOwner}) {
    return GroupAvatar(
        color: color,
        isOwner: isOwner,
        size: 50,
        child: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                color.withValues(alpha: 0.24),
                color.withValues(alpha: 0.10),
              ],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: color.withValues(alpha: 0.35),
              width: 1.2,
            ),
          ),
          child: Icon(
            Icons.groups_2_rounded,
            color: color,
            size: 26,
          ),
        ));
  }

  final Color color;
  final bool isOwner;
  final double size;
  final Widget? child;
  final BoxShape shape;

  @override
  Widget build(BuildContext context) {
    final surface = AppColors.card(context);
    final colors = GroupColors(context, color);
    final badgeSize = (size * .4).clamp(21.0, 30.0).toDouble();

    final circular = shape == BoxShape.circle;
    return SizedBox(
      width: circular ? size : size + 16,
      height: circular ? size : size + 10,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          child ??
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: colors.strongTint,
                  border: Border.all(
                    color: circular ? color : colors.outline,
                    width: circular ? (size * .055 * .9).clamp(2.0, 4.0) : 1,
                  ),
                  shape: shape,
                  borderRadius: shape == BoxShape.circle
                      ? null
                      : BorderRadius.circular(size * .26),
                ),
                child: Icon(IconsaxPlusLinear.people,
                    color: colors.accent, size: size * .57),
              ),
          if (isOwner)
            Positioned(
              right: 0,
              top: 0,
              child: Tooltip(
                message: context.l10n.groupOwner,
                triggerMode: TooltipTriggerMode.tap,
                child: SizedBox.square(
                  dimension: 44,
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Container(
                      width: badgeSize,
                      height: badgeSize,
                      decoration: BoxDecoration(
                        color: surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: colors.outline),
                      ),
                      child: Icon(IconsaxPlusLinear.crown,
                          size: badgeSize * .60,
                          color: child == null ? colors.accent : color),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
