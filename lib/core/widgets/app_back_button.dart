import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

class AppBackButton extends StatelessWidget {
  final VoidCallback? onTap;
  final bool showBorder;
  static const double size = 48;

  const AppBackButton({
    super.key,
    this.onTap,
    this.showBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: MaterialLocalizations.of(context).backButtonTooltip,
      child: SizedBox.square(
        dimension: size,
        child: Material(
          color: AppColors.card(context),
          shape: CircleBorder(
            side: showBorder
                ? BorderSide(color: AppColors.border(context))
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap ?? () => Navigator.pop(context),
            child: Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 20,
              color: AppColors.textPrimary(context),
            ),
          ),
        ),
      ),
    );
  }
}
