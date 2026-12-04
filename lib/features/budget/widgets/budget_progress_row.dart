import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';

import '../../../core/constants/app_text_styles.dart';

class BudgetProgressRow extends StatelessWidget {
  const BudgetProgressRow(
      {super.key, required this.ratio, required this.color});

  final double ratio;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final percentText = '${(ratio < 0 ? 0 : ratio * 100).round()}%';
    final track = AppColors.isDark(context)
        ? AppColors.innerBorder(context)
        : AppColors.lightInnerBorder;
    return Row(
      children: [
        Expanded(
          child: ExcludeSemantics(
            child: LinearProgressIndicator(
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
              value: ratio.clamp(0.0, 1.0).toDouble(),
              backgroundColor: track,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          percentText,
          style: AppTextStyles.caption(context).copyWith(
            color: AppColors.textPrimary(context),
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
