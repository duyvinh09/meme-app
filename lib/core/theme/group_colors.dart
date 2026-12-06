import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

class GroupColors {
  GroupColors(BuildContext context, Color groupColor)
      : accent = Color.lerp(groupColor, AppColors.textPrimary(context),
            AppColors.isDark(context) ? .18 : .40)!,
        tint = Color.alphaBlend(
            groupColor.withValues(alpha: .10), AppColors.card(context)),
        strongTint = Color.alphaBlend(
            groupColor.withValues(alpha: .26), AppColors.card(context)),
        outline = groupColor.withValues(alpha: .38);

  final Color accent;
  final Color tint;
  final Color strongTint;
  final Color outline;
}
