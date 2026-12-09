import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_sizes.dart';
import '../extensions/localization_extension.dart';
import '../theme/group_colors.dart';

class GroupExpenseBadge extends StatelessWidget {
  const GroupExpenseBadge({super.key, this.groupName, this.compact = false});

  final String? groupName;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final name = groupName?.trim() ?? '';
    final l10n = context.l10n;
    final colors = GroupColors(context, AppColors.primaryBlue);
    return Semantics(
      label: name.isEmpty ? l10n.groupExpense : '${l10n.groupExpense} · $name',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.tint,
          borderRadius: BorderRadius.circular(AppSizes.radiusPill),
          border: Border.all(color: colors.outline),
        ),
        child: compact
            ? SizedBox.square(
                dimension: 16,
                child:
                    Icon(Icons.groups_rounded, size: 11, color: colors.accent),
              )
            : Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.groups_rounded, size: 13, color: colors.accent),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        name.isEmpty ? l10n.groupBadge : name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.textPrimary(context),
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
