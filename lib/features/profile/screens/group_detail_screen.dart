import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_durations.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/localization_extension.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/group_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/budget_name_localizer.dart';
import '../../../data/models/transaction_model.dart';
import '../../../data/repositories/transaction_repository.dart';
import '../../../data/repositories/user_repository.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/utils/app_toast.dart';
import '../../../data/repositories/chat_repository.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../chat/widgets/mute_chat_sheet.dart';
import '../../home/screens/moment_viewer_screen.dart';
import '../../profile/controllers/profile_controller.dart';
import '../../capture/screens/camera_screen.dart';
import '../widgets/group_avatar.dart';
import '../widgets/group_expense_map_section.dart';
import 'edit_group_screen.dart';

class GroupDetailScreen extends StatefulWidget {
  final Map<String, dynamic> groupData;

  const GroupDetailScreen({
    super.key,
    required this.groupData,
  });

  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen> {
  Color _parseHexColor(String hex) {
    final cleaned = hex.replaceAll('#', '');

    if (cleaned.length == 6) {
      return Color(int.parse('FF$cleaned', radix: 16));
    }

    return AppColors.primaryBlue;
  }

  String _formatCreatedAt(BuildContext context, dynamic value) {
    if (value is Timestamp) {
      final date = value.toDate();
      return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
    }

    return context.l10n.unknown;
  }

  double _toDouble(dynamic value) {
    if (value is int) return value.toDouble();
    if (value is double) return value;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0;
  }

  String _cachedMemberIdsKey = '';
  Future<List<Map<String, dynamic>>>? _cachedMembersFuture;

  Future<List<Map<String, dynamic>>> _getMembersFuture(List<String> memberIds) {
    final sortedKey = (List<String>.from(memberIds)..sort()).join(',');
    if (_cachedMembersFuture == null || _cachedMemberIdsKey != sortedKey) {
      _cachedMemberIdsKey = sortedKey;
      _cachedMembersFuture = _loadMembersByIds(memberIds);
    }
    return _cachedMembersFuture!;
  }

  Future<List<Map<String, dynamic>>> _loadMembersByIds(
    List<String> memberIds,
  ) async {
    final repo = context.read<UserRepository>();
    final validIds = memberIds
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final results = await Future.wait(
      validIds.map((uid) async {
        try {
          final user = await repo.getUserProfile(uid);
          if (user != null) {
            return {
              'uid': user.uid,
              'name': user.name,
              'username': user.username,
              'email': user.email,
              'avatarUrl': user.avatarUrl,
            };
          }
        } catch (_) {}

        return {
          'uid': uid,
          'name': 'Thành viên',
          'username': '',
          'email': '',
          'avatarUrl': '',
        };
      }),
    );

    return results;
  }

  @override
  Widget build(BuildContext context) {
    final initialGroupId =
        (widget.groupData['id'] ?? widget.groupData['groupId'] ?? '')
            .toString();
    final myUid = context.read<AuthController>().user?.uid;
    final currency = context.watch<ProfileController>().currency;

    if (initialGroupId.isEmpty || myUid == null) {
      return Scaffold(
        backgroundColor: AppColors.background(context),
        body: Center(
          child: Text(
            context.l10n.groupNotFound,
            style: AppTextStyles.body(context),
          ),
        ),
      );
    }

    String money(double value) {
      return AppCurrencyFormatter.formatFromVnd(
        amountVnd: value,
        currency: currency,
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: SafeArea(
        child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(myUid)
              .collection('groups')
              .doc(initialGroupId)
              .snapshots(),
          builder: (streamContext, snapshot) {
            final latestData = snapshot.data?.data();

            final groupData = latestData == null
                ? widget.groupData
                : {
                    ...widget.groupData,
                    ...latestData,
                    'id': initialGroupId,
                  };

            final groupName =
                (groupData['name'] ?? context.l10n.group).toString();
            final colorHex = (groupData['color'] ?? '#79AFFF').toString();
            final createdAt = groupData['createdAt'];

            final memberIds = (groupData['memberIds'] as List?)
                    ?.map((e) => e.toString())
                    .toList() ??
                [];

            final memberCount = _toDouble(
              groupData['memberCount'] ?? memberIds.length,
            ).toInt();

            final goalAmount = _toDouble(groupData['goalAmount']);
            final currentAmount = _toDouble(groupData['currentAmount']);
            final spentAmount = _toDouble(groupData['spentAmount']);
            final remainingBalance = currentAmount - spentAmount;

            final memberContributions = Map<String, dynamic>.from(
              groupData['memberContributions'] ?? {},
            );
            final memberSpent = Map<String, dynamic>.from(
              groupData['memberSpent'] ?? {},
            );

            final progress = goalAmount <= 0
                ? 0.0
                : (currentAmount / goalAmount).clamp(0.0, 1.0).toDouble();

            final ownerUid = (groupData['ownerUid'] ?? '').toString();
            final groupId = (groupData['id'] ?? '').toString();
            final isOwner = myUid == ownerUid;

            final groupColor = _parseHexColor(colorHex);
            final membersFuture = _getMembersFuture(memberIds);
            final createdAtText = _formatCreatedAt(context, createdAt);

            return FutureBuilder<List<Map<String, dynamic>>>(
              future: membersFuture,
              builder: (futureContext, membersSnapshot) {
                final isLoadingMembers =
                    membersSnapshot.connectionState == ConnectionState.waiting;

                final members = membersSnapshot.data ?? [];

                return RefreshIndicator(
                  color: GroupColors(context, groupColor).accent,
                  onRefresh: () async {
                    if (mounted) {
                      setState(() {
                        _cachedMemberIdsKey = '';
                        _cachedMembersFuture = null;
                      });
                    }
                  },
                  child: CustomScrollView(slivers: [
                    PinnedHeaderSliver(
                        child: ColoredBox(
                            color: AppColors.background(context),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                AppSizes.pagePadding,
                                12,
                                AppSizes.pagePadding,
                                8,
                              ),
                              child: Row(
                                children: [
                                  _TopCircleButton(
                                    icon: Icons.arrow_back_ios_new_rounded,
                                    onTap: () {
                                      HapticFeedback.lightImpact();
                                      Navigator.pop(context);
                                    },
                                  ),
                                  Expanded(
                                    child: Text(
                                      context.l10n.groupDetails,
                                      textAlign: TextAlign.center,
                                      style: AppTextStyles.pageTitle(context),
                                    ),
                                  ),
                                  _GroupActionsMenu(
                                    isOwner: isOwner,
                                    groupId: groupId,
                                    myUid: myUid,
                                    onDetails: () => showModalBottomSheet<void>(
                                      context: context,
                                      useSafeArea: true,
                                      isScrollControlled: true,
                                      showDragHandle: true,
                                      backgroundColor: AppColors.card(context),
                                      builder: (_) => _GroupInfoSheet(
                                        color: groupColor,
                                        createdAt: createdAtText,
                                        members: membersFuture,
                                        ownerUid: ownerUid,
                                      ),
                                    ),
                                    onEdit: () async {
                                      final changed = await Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => EditGroupScreen(
                                            groupData: groupData,
                                          ),
                                        ),
                                      );

                                      if (changed == true && mounted) {
                                        setState(() {
                                          _cachedMemberIdsKey = '';
                                          _cachedMembersFuture = null;
                                        });
                                      }
                                    },
                                    onDeleteOrLeave: () async {
                                      if (groupId.isEmpty) return;

                                      final messenger =
                                          ScaffoldMessenger.of(context);
                                      final l10n = context.l10n;
                                      final repo =
                                          context.read<UserRepository>();
                                      final navigator = Navigator.of(context);

                                      final ok = await showDialog<bool>(
                                        context: context,
                                        builder: (dialogCtx) => AlertDialog(
                                          title: Text(
                                            isOwner
                                                ? l10n.deleteGroup
                                                : l10n.leaveGroup,
                                          ),
                                          content: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              Text(
                                                isOwner
                                                    ? l10n
                                                        .deleteGroupConfirmation
                                                    : l10n
                                                        .leaveGroupConfirmation,
                                              ),
                                              const SizedBox(height: 22),
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: OutlinedButton(
                                                      onPressed: () =>
                                                          Navigator.pop(
                                                              dialogCtx, false),
                                                      style: OutlinedButton
                                                          .styleFrom(
                                                        minimumSize: const Size
                                                            .fromHeight(48),
                                                        shape:
                                                            RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(14),
                                                        ),
                                                      ),
                                                      child: Text(l10n.cancel),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Expanded(
                                                    child: FilledButton(
                                                      style: FilledButton
                                                          .styleFrom(
                                                        minimumSize: const Size
                                                            .fromHeight(48),
                                                        backgroundColor:
                                                            AppColors.expense,
                                                        foregroundColor:
                                                            Colors.white,
                                                        shape:
                                                            RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(14),
                                                        ),
                                                      ),
                                                      onPressed: () =>
                                                          Navigator.pop(
                                                              dialogCtx, true),
                                                      child: Text(
                                                        isOwner
                                                            ? l10n.deleteGroup
                                                            : l10n.leaveGroup,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      );

                                      if (ok != true) return;

                                      try {
                                        if (isOwner) {
                                          await repo.deleteGroup(
                                            myUid: myUid,
                                            groupId: groupId,
                                          );
                                        } else {
                                          await repo.leaveGroup(
                                            myUid: myUid,
                                            groupId: groupId,
                                          );
                                        }

                                        if (!mounted) return;

                                        messenger.showSnackBar(
                                          SnackBar(
                                            duration: AppDurations.snackBar,
                                            content: Text(
                                              isOwner
                                                  ? l10n.groupDeleted
                                                  : l10n.youLeftGroup,
                                            ),
                                          ),
                                        );

                                        navigator.pop(true);
                                      } catch (e) {
                                        if (!mounted) return;

                                        messenger.showSnackBar(
                                          SnackBar(
                                            duration: AppDurations.snackBar,
                                            content: Text(
                                              isOwner
                                                  ? l10n.cannotDeleteGroup(
                                                      e.toString())
                                                  : l10n.cannotLeaveGroup(
                                                      e.toString()),
                                            ),
                                          ),
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ))),
                    SliverPadding(
                        padding: const EdgeInsets.fromLTRB(
                            AppSizes.pagePadding, 10, AppSizes.pagePadding, 28),
                        sliver: SliverList.list(children: [
                          GroupHeroCard(
                            groupName: groupName,
                            memberCount: memberCount,
                            isOwner: isOwner,
                            groupColor: groupColor,
                            onOpenChat: () => Navigator.pushNamed(
                              context,
                              RouteNames.groupChatConversation,
                              arguments: {
                                'groupId': groupId,
                                'groupName': groupName,
                                'groupColor': colorHex,
                                'memberUids': memberIds,
                              },
                            ),
                          ),
                          const SizedBox(height: 18),
                          _GoalProgressCard(
                            groupColor: groupColor,
                            currentAmount: currentAmount,
                            currentAmountText: money(currentAmount),
                            spentAmount: spentAmount,
                            spentAmountText: money(spentAmount),
                            remainingBalance: remainingBalance,
                            remainingBalanceText: money(remainingBalance),
                            goalAmountText: money(goalAmount),
                            progress: progress,
                            onAddContribution: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => AppTheme.photoTheme(
                                    context,
                                    CameraScreen(
                                      initialType: 'expense',
                                      initialPrivacy: 'group',
                                      initialGroupId: groupId,
                                      initialGroupName: groupName,
                                      initialGroupMemberIds: memberIds,
                                      lockType: true,
                                      lockPrivacy: true,
                                      isGroupContribution: true,
                                    )),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          _GroupFundStatisticsCard(
                            groupId: groupId,
                            groupColor: groupColor,
                            currency: currency,
                            money: money,
                            goalAmount: goalAmount,
                          ),
                          const SizedBox(height: 12),
                          if (groupId.isNotEmpty)
                            GroupExpenseMapSection(
                              key: ValueKey(('expense-map', groupId)),
                              groupId: groupId,
                              currency: currency,
                            ),
                          const SizedBox(height: 18),
                          GroupTransactionActivitySection(
                            key: ValueKey(groupId),
                            groupId: groupId,
                            groupColor: groupColor,
                            currency: currency,
                            members: members,
                            money: money,
                            myUid: myUid,
                          ),
                          const SizedBox(height: 18),
                          _MembersContributionCard(
                            members: members,
                            isLoadingMembers: isLoadingMembers,
                            goalAmount: goalAmount,
                            memberContributions: memberContributions,
                            memberSpent: memberSpent,
                            groupColor: groupColor,
                            money: money,
                            toDouble: _toDouble,
                            isOwner: isOwner,
                            myUid: myUid,
                            groupId: groupId,
                            onMemberKicked: () {
                              setState(() {
                                _cachedMemberIdsKey = '';
                                _cachedMembersFuture = null;
                              });
                            },
                          ),
                        ])),
                  ]),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class GroupHeroCard extends StatelessWidget {
  final bool isOwner;
  final String groupName;
  final int memberCount;
  final Color groupColor;
  final VoidCallback? onOpenChat;

  const GroupHeroCard({
    super.key,
    required this.isOwner,
    required this.groupName,
    required this.memberCount,
    required this.groupColor,
    this.onOpenChat,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = GroupColors(context, groupColor);

    return _SectionCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        children: [
          GroupAvatar(
              color: groupColor,
              isOwner: isOwner,
              size: 94,
              child: Container(
                width: 94,
                height: 94,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  color: groupColor.withValues(alpha: 0.18),
                ),
                child: Icon(
                  Icons.groups_2_rounded,
                  color: groupColor,
                  size: 46,
                ),
              )),
          const SizedBox(height: 10),
          Text(groupName,
              textAlign: TextAlign.center,
              style:
                  AppTextStyles.sectionTitle(context).copyWith(fontSize: 20)),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              _GroupMetaBadge(
                icon: IconsaxPlusLinear.profile_2user,
                label: l10n.membersCount(memberCount),
                foreground: AppColors.textSecondary(context),
                background: AppColors.surface(context),
              ),
              if (isOwner)
                _GroupMetaBadge(
                  icon: IconsaxPlusLinear.crown,
                  label: l10n.groupOwnerShort,
                  foreground: groupColor,
                  background: colors.tint,
                  border: colors.outline,
                ),
            ],
          ),
          if (onOpenChat != null) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: 236,
              child: OutlinedButton.icon(
                onPressed: onOpenChat,
                icon: const Icon(IconsaxPlusLinear.message_text, size: 18),
                label: Text(l10n.groupChatOpen, textAlign: TextAlign.center),
                style: OutlinedButton.styleFrom(
                  foregroundColor: colors.accent,
                  backgroundColor: colors.tint,
                  side: BorderSide(color: colors.outline),
                  shape: const StadiumBorder(),
                  textStyle: AppTextStyles.body(context)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _GroupMetaBadge extends StatelessWidget {
  const _GroupMetaBadge({
    required this.icon,
    required this.label,
    required this.foreground,
    required this.background,
    this.border,
  });

  final IconData icon;
  final String label;
  final Color foreground;
  final Color background;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: ShapeDecoration(
        color: background,
        shape: StadiumBorder(
            side:
                border == null ? BorderSide.none : BorderSide(color: border!)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: foreground),
        const SizedBox(width: 6),
        Flexible(
            child: Text(label,
                style: AppTextStyles.caption(context).copyWith(
                    fontSize: 13,
                    color: foreground,
                    fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

class _GoalProgressCard extends StatelessWidget {
  final Color groupColor;
  final double currentAmount;
  final String currentAmountText;
  final double spentAmount;
  final String spentAmountText;
  final double remainingBalance;
  final String remainingBalanceText;
  final String goalAmountText;
  final double progress;
  final VoidCallback onAddContribution;

  const _GoalProgressCard({
    required this.groupColor,
    required this.currentAmount,
    required this.currentAmountText,
    required this.spentAmount,
    required this.spentAmountText,
    required this.remainingBalance,
    required this.remainingBalanceText,
    required this.goalAmountText,
    required this.progress,
    required this.onAddContribution,
  });

  @override
  Widget build(BuildContext context) {
    final colors = GroupColors(context, groupColor);
    final isSurplus = remainingBalance >= 0;
    final balanceStatusColor = isSurplus ? AppColors.income : AppColors.expense;

    return _SectionCard(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.tint,
                ),
                child: Icon(
                  Icons.account_balance_wallet_rounded,
                  color: colors.accent,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.groupFinancialOverview,
                      style: AppTextStyles.sectionTitle(context).copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.l10n.groupFundBalanceAndProgress,
                      style: AppTextStyles.caption(context).copyWith(
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: balanceStatusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppSizes.radiusPill),
                  border: Border.all(
                    color: balanceStatusColor.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isSurplus
                          ? Icons.check_circle_rounded
                          : Icons.warning_amber_rounded,
                      color: balanceStatusColor,
                      size: 13,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isSurplus
                          ? context.l10n.groupFundSurplus
                          : context.l10n.groupFundDeficit,
                      style: TextStyle(
                        color: balanceStatusColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            context.l10n.groupFundRemaining,
            style: AppTextStyles.bodySecondary(context).copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  remainingBalanceText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.pageTitle(context).copyWith(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: isSurplus
                        ? AppColors.textPrimary(context)
                        : AppColors.expense,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
            decoration: BoxDecoration(
              color: AppColors.surface(context),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppColors.innerBorder(context),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.savings_outlined,
                            size: 14,
                            color: AppColors.income,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            context.l10n.groupTotalContributed,
                            style: AppTextStyles.caption(context).copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          currentAmountText,
                          style: TextStyle(
                            color: AppColors.income,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: AppColors.innerBorder(context),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.receipt_long_outlined,
                            size: 14,
                            color: spentAmount > 0
                                ? AppColors.expense
                                : AppColors.textSecondary(context),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            context.l10n.groupTotalSpent,
                            style: AppTextStyles.caption(context).copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          spentAmountText,
                          style: TextStyle(
                            color: spentAmount > 0
                                ? AppColors.expense
                                : AppColors.textSecondary(context),
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: AppColors.innerBorder(context),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.flag_outlined,
                            size: 14,
                            color: colors.accent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            context.l10n.groupGoal,
                            style: AppTextStyles.caption(context).copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          goalAmountText,
                          style: TextStyle(
                            color: colors.accent,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.l10n.groupGoalProgress,
                style: AppTextStyles.caption(context).copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                context.l10n.reachedPercentage((progress * 100).round()),
                style: AppTextStyles.caption(context).copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: colors.accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSizes.radiusPill),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0.0, end: progress),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 8,
                backgroundColor: AppColors.innerBorder(context),
                valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onAddContribution,
              icon: const Icon(Icons.add_card_rounded, size: 18),
              label: Text(context.l10n.addContribution),
              style: FilledButton.styleFrom(
                backgroundColor: colors.tint,
                foregroundColor: colors.accent,
                side: BorderSide(color: colors.outline),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSizes.radiusPill),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupFundStatisticsCard extends StatefulWidget {
  final String groupId;
  final Color groupColor;
  final String currency;
  final String Function(double value) money;
  final double goalAmount;

  const _GroupFundStatisticsCard({
    required this.groupId,
    required this.groupColor,
    required this.currency,
    required this.money,
    required this.goalAmount,
  });

  @override
  State<_GroupFundStatisticsCard> createState() =>
      _GroupFundStatisticsCardState();
}

class _GroupFundStatisticsCardState extends State<_GroupFundStatisticsCard>
    with SingleTickerProviderStateMixin {
  final GlobalKey _cardKey = GlobalKey();
  late AnimationController _controller;
  late Animation<double> _curvedAnimation;
  bool _hasAnimated = false;
  ScrollPosition? _scrollPosition;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _curvedAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkVisibility());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final newPosition = Scrollable.maybeOf(context)?.position;
    if (_scrollPosition != newPosition) {
      _scrollPosition?.removeListener(_checkVisibility);
      _scrollPosition = newPosition;
      _scrollPosition?.addListener(_checkVisibility);
    }
  }

  void _checkVisibility() {
    if (_hasAnimated || !mounted) return;
    final box = _cardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _checkVisibility();
      });
      return;
    }

    try {
      final position = box.localToGlobal(Offset.zero);
      final screenHeight = MediaQuery.of(context).size.height;

      // Card is in or entering viewport
      if (position.dy < screenHeight - 30 &&
          position.dy + box.size.height > 30) {
        _hasAnimated = true;
        _controller.forward();
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _scrollPosition?.removeListener(_checkVisibility);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = GroupColors(context, widget.groupColor);
    final txRepo = context.read<TransactionRepository>();

    return StreamBuilder<List<TransactionModel>>(
      stream: txRepo.streamGroupTransactions(widget.groupId),
      builder: (ctx, snapshot) {
        final allTxs = snapshot.data ?? [];

        // Tiền nạp/góp vào quỹ nhóm
        final contributionTxs = allTxs
            .where((tx) =>
                tx.isGroupContribution ||
                tx.category == 'Quỹ nhóm' ||
                tx.category == 'Group Fund' ||
                (tx.privacy == 'group' && tx.type == 'income'))
            .toList();

        // Tiền chi tiêu từ quỹ nhóm
        final expenseTxs = allTxs
            .where((tx) =>
                tx.isGroupExpense ||
                (tx.privacy == 'group' &&
                    tx.type == 'expense' &&
                    !tx.isGroupContribution &&
                    tx.category != 'Quỹ nhóm' &&
                    tx.category != 'Group Fund'))
            .toList();

        double totalContributed = 0;
        for (final tx in contributionTxs) {
          totalContributed += tx.amount;
        }

        double totalSpent = 0;
        final Map<String, double> categorySpentMap = {};
        for (final tx in expenseTxs) {
          totalSpent += tx.amount;
          final cat = tx.category.trim().isNotEmpty
              ? tx.category.trim()
              : context.l10n.groupExpense;
          categorySpentMap[cat] = (categorySpentMap[cat] ?? 0) + tx.amount;
        }

        final remainingFund = totalContributed - totalSpent;
        final isSurplus = remainingFund >= 0;

        // Tính tỷ lệ % phân bổ quỹ
        final double spentRatio = totalContributed > 0
            ? (totalSpent / totalContributed).clamp(0.0, 1.0)
            : (totalSpent > 0 ? 1.0 : 0.0);
        final double remainingRatio = totalContributed > 0
            ? (remainingFund > 0 ? remainingFund / totalContributed : 0.0)
                .clamp(0.0, 1.0)
            : 0.0;

        // Sắp xếp top danh mục chi tiêu
        final sortedCategories = categorySpentMap.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        final topCategories = sortedCategories.take(4).toList();

        return Container(
          key: _cardKey,
          child: _SectionCard(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.tint,
                      ),
                      child: Icon(
                        Icons.analytics_rounded,
                        color: colors.accent,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.groupStatsContributionAndExpense,
                            style: AppTextStyles.sectionTitle(context).copyWith(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            context.l10n.groupStatsFundFlowSubtitle,
                            style: AppTextStyles.caption(context).copyWith(
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // 2 Thẻ lớn: Tổng Góp & Tổng Chi
                Row(
                  children: [
                    // Cột Góp
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 14, horizontal: 12),
                        decoration: BoxDecoration(
                          color: AppColors.income.withValues(alpha: 0.09),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: AppColors.income.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    color: AppColors.income,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.arrow_downward_rounded,
                                    color: Colors.white,
                                    size: 12,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    context.l10n.groupTotalContributed,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        AppTextStyles.caption(context).copyWith(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                      color: AppColors.income,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            FittedBox(
                              alignment: Alignment.centerLeft,
                              fit: BoxFit.scaleDown,
                              child: Text(
                                widget.money(totalContributed),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.income,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              context.l10n.groupContributionCount(
                                  contributionTxs.length),
                              style: AppTextStyles.caption(context).copyWith(
                                fontSize: 11,
                                color: AppColors.textSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Cột Chi
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 14, horizontal: 12),
                        decoration: BoxDecoration(
                          color: AppColors.expense.withValues(alpha: 0.09),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: AppColors.expense.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    color: AppColors.expense,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.arrow_upward_rounded,
                                    color: Colors.white,
                                    size: 12,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    context.l10n.groupTotalSpent,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        AppTextStyles.caption(context).copyWith(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                      color: AppColors.expense,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            FittedBox(
                              alignment: Alignment.centerLeft,
                              fit: BoxFit.scaleDown,
                              child: Text(
                                widget.money(totalSpent),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.expense,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              context.l10n.groupExpenseCount(expenseTxs.length),
                              style: AppTextStyles.caption(context).copyWith(
                                fontSize: 11,
                                color: AppColors.textSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Thanh tỷ lệ Quỹ (Fund Allocation Bar) với Animation chạy khi cuộn tới
                if (totalContributed > 0 || totalSpent > 0) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surface(context),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.innerBorder(context),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              context.l10n.groupFundUsageRatio,
                              style: AppTextStyles.caption(context).copyWith(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              isSurplus
                                  ? context.l10n.groupSurplusWithAmount(
                                      widget.money(remainingFund))
                                  : context.l10n.groupDeficitWithAmount(
                                      widget.money(remainingFund.abs())),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: isSurplus
                                    ? AppColors.income
                                    : AppColors.expense,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        // Multi-segment Bar with Animation
                        AnimatedBuilder(
                          animation: _curvedAnimation,
                          builder: (context, _) {
                            final anim = _curvedAnimation.value;
                            final currentSpent = spentRatio * anim;
                            final currentRemaining = remainingRatio * anim;
                            final currentEmpty =
                                (1.0 - currentSpent - currentRemaining)
                                    .clamp(0.0, 1.0);

                            return ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(AppSizes.radiusPill),
                              child: Container(
                                height: 8,
                                color: AppColors.innerBorder(context),
                                child: Row(
                                  children: [
                                    if (spentRatio > 0)
                                      Flexible(
                                        flex: (currentSpent * 1000)
                                            .toInt()
                                            .clamp(0, 1000),
                                        child: Container(
                                          color: AppColors.expense,
                                        ),
                                      ),
                                    if (remainingRatio > 0)
                                      Flexible(
                                        flex: (currentRemaining * 1000)
                                            .toInt()
                                            .clamp(0, 1000),
                                        child: Container(
                                          color: AppColors.income,
                                        ),
                                      ),
                                    if (currentEmpty > 0.001)
                                      Flexible(
                                        flex: (currentEmpty * 1000)
                                            .toInt()
                                            .clamp(0, 1000),
                                        child: const SizedBox.shrink(),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: AppColors.expense,
                                    shape: BoxShape.circle,
                                  ),
                                  child: null,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  context.l10n.groupSpentPercent(
                                      (spentRatio * 100).toStringAsFixed(1)),
                                  style: AppTextStyles.caption(context)
                                      .copyWith(fontSize: 11),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: AppColors.income,
                                    shape: BoxShape.circle,
                                  ),
                                  child: null,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  context.l10n.groupRemainingPercent(
                                      (remainingRatio * 100)
                                          .toStringAsFixed(1)),
                                  style: AppTextStyles.caption(context)
                                      .copyWith(fontSize: 11),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],

                // Top danh mục chi tiêu của quỹ với Animation chạy mượt mà
                if (topCategories.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    context.l10n.groupTopSpendingCategories,
                    style: AppTextStyles.caption(context).copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...topCategories.map((entry) {
                    final catName =
                        BudgetNameLocalizer.display(context, entry.key);
                    final catAmount = entry.value;
                    final catRatio = totalSpent > 0
                        ? (catAmount / totalSpent).clamp(0.0, 1.0)
                        : 0.0;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                catName,
                                style: AppTextStyles.body(context).copyWith(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${widget.money(catAmount)} (${(catRatio * 100).toStringAsFixed(0)}%)',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.expense,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          AnimatedBuilder(
                            animation: _curvedAnimation,
                            builder: (context, _) => ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(AppSizes.radiusPill),
                              child: LinearProgressIndicator(
                                value: (catRatio * _curvedAnimation.value)
                                    .clamp(0.0, 1.0),
                                minHeight: 5,
                                backgroundColor: AppColors.innerBorder(context),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  AppColors.expense.withValues(alpha: 0.8),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class GroupTransactionActivitySection extends StatefulWidget {
  final String groupId;
  final Color groupColor;
  final String currency;
  final List<Map<String, dynamic>> members;
  final String Function(double value) money;
  final String myUid;

  const GroupTransactionActivitySection({
    super.key,
    required this.groupId,
    required this.groupColor,
    required this.currency,
    required this.members,
    required this.money,
    required this.myUid,
  });

  @override
  State<GroupTransactionActivitySection> createState() =>
      _GroupTransactionActivitySectionState();
}

class _GroupTransactionActivitySectionState
    extends State<GroupTransactionActivitySection> {
  // 0: Tất cả, 1: Đã góp (+), 2: Đã chi (-)
  int _activeFilter = 0;
  static const _pageSize = 7;
  int _page = 0;
  late final _transactions = context
      .read<TransactionRepository>()
      .streamGroupTransactions(widget.groupId);

  void _selectFilter(int value) {
    if (value == _activeFilter) return;
    setState(() {
      _activeFilter = value;
      _page = 0;
    });
  }

  String _formatDateTime(BuildContext context, DateTime dt) {
    final locale = Localizations.localeOf(context).languageCode;
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year;
    if (locale == 'vi') {
      return '$hh:$mm • $d/$m/$y';
    } else {
      return '$d/$m/$y • $hh:$mm';
    }
  }

  Map<String, dynamic>? _findMember(String uid) {
    for (final m in widget.members) {
      if ((m['uid'] ?? '').toString() == uid) {
        return m;
      }
    }
    return null;
  }

  bool _isContribution(TransactionModel tx) {
    return tx.isGroupContribution ||
        tx.category == 'Quỹ nhóm' ||
        tx.category == 'Group Fund' ||
        (tx.privacy == 'group' && tx.type == 'income');
  }

  bool _isExpense(TransactionModel tx) {
    return tx.isGroupExpense ||
        (tx.privacy == 'group' &&
            tx.type == 'expense' &&
            !tx.isGroupContribution &&
            tx.category != 'Quỹ nhóm' &&
            tx.category != 'Group Fund');
  }

  @override
  Widget build(BuildContext context) {
    final colors = GroupColors(context, widget.groupColor);
    return _SectionCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.tint,
                ),
                child: Icon(
                  Icons.receipt_long_rounded,
                  color: colors.accent,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.l10n.groupActivitiesAndTransactions,
                  style: AppTextStyles.sectionTitle(context).copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          StreamBuilder<List<TransactionModel>>(
            stream: _transactions,
            builder: (ctx, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: CircularProgressIndicator(),
                  ),
                );
              }

              final allTransactions = snapshot.data ?? [];
              final contributions =
                  allTransactions.where(_isContribution).toList();
              final expenses = allTransactions.where(_isExpense).toList();

              final validTransactions = allTransactions
                  .where((tx) => _isContribution(tx) || _isExpense(tx))
                  .toList();
              final filtered = switch (_activeFilter) {
                1 => contributions,
                2 => expenses,
                _ => validTransactions,
              };
              filtered.sort((a, b) {
                final time = b.createdAt.compareTo(a.createdAt);
                return time != 0 ? time : a.id.compareTo(b.id);
              });
              final pages = (filtered.length + _pageSize - 1) ~/ _pageSize;
              if (snapshot.hasData) {
                _page = pages == 0 ? 0 : _page.clamp(0, pages - 1);
              }
              final displayTransactions =
                  filtered.skip(_page * _pageSize).take(_pageSize);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Filter tabs
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildFilterChip(
                          label: context.l10n.groupFilterAllWithCount(
                              validTransactions.length),
                          isSelected: _activeFilter == 0,
                          onTap: () => _selectFilter(0),
                          activeColor: colors.accent,
                        ),
                        const SizedBox(width: 8),
                        _buildFilterChip(
                          label: context.l10n.groupFilterContributedWithCount(
                              contributions.length),
                          isSelected: _activeFilter == 1,
                          onTap: () => _selectFilter(1),
                          activeColor: AppColors.income,
                        ),
                        const SizedBox(width: 8),
                        _buildFilterChip(
                          label: context.l10n
                              .groupFilterSpentWithCount(expenses.length),
                          isSelected: _activeFilter == 2,
                          onTap: () => _selectFilter(2),
                          activeColor: AppColors.expense,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (displayTransactions.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          vertical: 24, horizontal: 16),
                      decoration: BoxDecoration(
                        color: AppColors.surface(context),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: AppColors.innerBorder(context),
                        ),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            _activeFilter == 1
                                ? Icons.savings_outlined
                                : (_activeFilter == 2
                                    ? Icons.shopping_bag_outlined
                                    : Icons.receipt_long_outlined),
                            size: 40,
                            color: AppColors.textSecondary(context)
                                .withValues(alpha: 0.5),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _activeFilter == 1
                                ? context.l10n.groupNoContributionsYet
                                : (_activeFilter == 2
                                    ? context.l10n.groupNoExpensesYet
                                    : context.l10n.groupNoFundTransactionsYet),
                            style: AppTextStyles.body(context).copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _activeFilter == 1
                                ? context.l10n.groupNoContributionsDesc
                                : (_activeFilter == 2
                                    ? context.l10n.groupNoExpensesDesc
                                    : context.l10n.groupNoFundTransactionsDesc),
                            textAlign: TextAlign.center,
                            style: AppTextStyles.caption(context).copyWith(
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Column(
                      children: displayTransactions.map((tx) {
                        final isContribution = _isContribution(tx);
                        final isMe = tx.userId == widget.myUid;
                        final actor = _findMember(tx.userId);
                        final actorName = isMe
                            ? context.l10n.you
                            : (actor != null
                                ? (actor['name'] ??
                                        actor['username'] ??
                                        context.l10n.member)
                                    .toString()
                                : context.l10n.member);
                        final actorAvatar =
                            (actor?['avatarUrl'] ?? '').toString();

                        final imgUrl = tx.imageUrl.isNotEmpty
                            ? tx.imageUrl
                            : (tx.thumbnailUrl.isNotEmpty
                                ? tx.thumbnailUrl
                                : tx.mediaUrl);
                        final hasImage = imgUrl.isNotEmpty;

                        final categoryDisplay = isContribution
                            ? context.l10n.groupFundDeposit
                            : (tx.category.isNotEmpty
                                ? BudgetNameLocalizer.display(
                                    context, tx.category)
                                : context.l10n.groupExpense);

                        final purpose = tx.caption.trim().isNotEmpty
                            ? tx.caption.trim()
                            : (tx.note.trim().isNotEmpty ? tx.note.trim() : '');

                        final actionColor = isContribution
                            ? AppColors.income
                            : AppColors.expense;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: AppColors.surface(context),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.innerBorder(context),
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () {
                              if (hasImage) {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => MomentViewerScreen(
                                      transactions: [tx],
                                      initialIndex: 0,
                                    ),
                                  ),
                                );
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: Container(
                                      width: 50,
                                      height: 50,
                                      decoration: BoxDecoration(
                                        color:
                                            actionColor.withValues(alpha: 0.12),
                                      ),
                                      child: hasImage
                                          ? Image.network(
                                              imgUrl,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  Icon(
                                                isContribution
                                                    ? Icons.savings_rounded
                                                    : Icons.receipt_rounded,
                                                color: actionColor,
                                                size: 24,
                                              ),
                                            )
                                          : Icon(
                                              isContribution
                                                  ? Icons.savings_rounded
                                                  : Icons.receipt_rounded,
                                              color: actionColor,
                                              size: 24,
                                            ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          categoryDisplay,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTextStyles.body(context)
                                              .copyWith(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                          ),
                                        ),
                                        if (purpose.isNotEmpty) ...[
                                          const SizedBox(height: 3),
                                          Text(
                                            purpose,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style:
                                                AppTextStyles.caption(context)
                                                    .copyWith(
                                              fontSize: 12,
                                              color:
                                                  AppColors.textPrimary(context)
                                                      .withValues(alpha: 0.85),
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            CircleAvatar(
                                              radius: 8,
                                              backgroundColor:
                                                  AppColors.card(context),
                                              backgroundImage: actorAvatar
                                                      .isNotEmpty
                                                  ? CachedNetworkImageProvider(
                                                      actorAvatar)
                                                  : null,
                                              child: actorAvatar.isEmpty
                                                  ? const Icon(Icons.person,
                                                      size: 9)
                                                  : null,
                                            ),
                                            const SizedBox(width: 5),
                                            Expanded(
                                              child: Text(
                                                '$actorName • ${_formatDateTime(context, tx.createdAt)}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTextStyles.caption(
                                                        context)
                                                    .copyWith(
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        isContribution
                                            ? '+${widget.money(tx.amount)}'
                                            : '-${widget.money(tx.amount)}',
                                        style: TextStyle(
                                          color: actionColor,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      if (hasImage) ...[
                                        const SizedBox(height: 4),
                                        Icon(
                                          Icons.photo_library_outlined,
                                          size: 14,
                                          color:
                                              AppColors.textSecondary(context),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  if (pages > 1)
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      IconButton(
                        tooltip: MaterialLocalizations.of(context)
                            .previousPageTooltip,
                        onPressed:
                            _page > 0 ? () => setState(() => _page--) : null,
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Text('${_page + 1} / $pages',
                          style: AppTextStyles.body(context)),
                      IconButton(
                        tooltip:
                            MaterialLocalizations.of(context).nextPageTooltip,
                        onPressed: _page + 1 < pages
                            ? () => setState(() => _page++)
                            : null,
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ]),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    required Color activeColor,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? activeColor.withValues(alpha: 0.16)
              : AppColors.surface(context),
          borderRadius: BorderRadius.circular(AppSizes.radiusPill),
          border: Border.all(
            color: isSelected ? activeColor : AppColors.innerBorder(context),
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected ? activeColor : AppColors.textSecondary(context),
          ),
        ),
      ),
    );
  }
}

class _MembersContributionCard extends StatelessWidget {
  final List<Map<String, dynamic>> members;
  final bool isLoadingMembers;
  final double goalAmount;
  final Map<String, dynamic> memberContributions;
  final Map<String, dynamic> memberSpent;
  final Color groupColor;
  final String Function(double value) money;
  final double Function(dynamic value) toDouble;
  final bool isOwner;
  final String myUid;
  final String groupId;
  final VoidCallback? onMemberKicked;

  const _MembersContributionCard({
    required this.members,
    required this.isLoadingMembers,
    required this.goalAmount,
    required this.memberContributions,
    required this.memberSpent,
    required this.groupColor,
    required this.money,
    required this.toDouble,
    this.isOwner = false,
    this.myUid = '',
    this.groupId = '',
    this.onMemberKicked,
  });

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.contributingMembers,
            style: AppTextStyles.sectionTitle(context),
          ),
          const SizedBox(height: 14),
          if (isLoadingMembers)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: CircularProgressIndicator(),
              ),
            )
          else if (members.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                context.l10n.noMembersYet,
                style: AppTextStyles.bodySecondary(context).copyWith(
                  fontSize: 15,
                ),
              ),
            )
          else
            ...members.map((member) {
              final memberUid = (member['uid'] ?? '').toString();

              final paidAmount = toDouble(
                memberContributions[memberUid],
              );
              final spentAmount = toDouble(
                memberSpent[memberUid],
              );

              final paidProgress = goalAmount <= 0
                  ? 0.0
                  : (paidAmount / goalAmount).clamp(0.0, 1.0).toDouble();

              final avatarUrl = (member['avatarUrl'] ?? '').toString();
              final username = (member['username'] ?? '').toString();
              final name = (member['name'] ?? context.l10n.user).toString();

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: AppColors.surface(context),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: AppColors.innerBorder(context),
                  ),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  leading: CircleAvatar(
                    radius: 24,
                    backgroundColor: AppColors.card(context),
                    backgroundImage: avatarUrl.isNotEmpty
                        ? CachedNetworkImageProvider(avatarUrl)
                        : null,
                    child: avatarUrl.isEmpty
                        ? Icon(
                            Icons.person,
                            color: AppColors.textSecondary(context),
                          )
                        : null,
                  ),
                  title: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.body(context).copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  trailing: (isOwner &&
                          memberUid != myUid &&
                          memberUid.isNotEmpty)
                      ? IconButton(
                          icon: const Icon(
                            Icons.person_remove_rounded,
                            size: 20,
                            color: AppColors.expense,
                          ),
                          tooltip: context.l10n.removeMember,
                          onPressed: () async {
                            final l10n = context.l10n;
                            final messenger = ScaffoldMessenger.of(context);
                            final repo = context.read<UserRepository>();

                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (dialogCtx) => AlertDialog(
                                title: Text(l10n.removeMemberQuestion),
                                content: Text(
                                  l10n.removeMemberConfirmation(name),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(dialogCtx, false),
                                    child: Text(l10n.cancel),
                                  ),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.expense,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    onPressed: () =>
                                        Navigator.pop(dialogCtx, true),
                                    child: Text(l10n.removeMember),
                                  ),
                                ],
                              ),
                            );

                            if (ok != true) return;

                            try {
                              await repo.removeMemberFromGroup(
                                myUid: myUid,
                                groupId: groupId,
                                memberUid: memberUid,
                              );
                              messenger.showSnackBar(
                                SnackBar(
                                  duration: AppDurations.snackBar,
                                  content: Text(l10n.memberRemoved),
                                ),
                              );
                              onMemberKicked?.call();
                            } catch (e) {
                              messenger.showSnackBar(
                                SnackBar(
                                  duration: AppDurations.snackBar,
                                  content: Text(
                                      l10n.cannotRemoveMember(e.toString())),
                                ),
                              );
                            }
                          },
                        )
                      : null,
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (username.isNotEmpty)
                        Text(
                          '@$username',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.caption(context),
                        ),
                      const SizedBox(height: 7),
                      ClipRRect(
                        borderRadius:
                            BorderRadius.circular(AppSizes.radiusPill),
                        child: LinearProgressIndicator(
                          value: paidProgress,
                          minHeight: 5,
                          backgroundColor: AppColors.innerBorder(context),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            GroupColors(context, groupColor).accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.income.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${context.l10n.groupTotalContributed}: ${money(paidAmount)}',
                              style: const TextStyle(
                                color: AppColors.income,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (spentAmount > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    AppColors.expense.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${context.l10n.groupTotalSpent}: ${money(spentAmount)}',
                                style: const TextStyle(
                                  color: AppColors.expense,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          if (paidAmount > 0 || spentAmount > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: (paidAmount >= spentAmount
                                        ? AppColors.income
                                        : Colors.amber.shade700)
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                paidAmount >= spentAmount
                                    ? context.l10n.groupMemberSurplus(
                                        money(paidAmount - spentAmount))
                                    : context.l10n.groupMemberDeficit(
                                        money(spentAmount - paidAmount)),
                                style: TextStyle(
                                  color: paidAmount >= spentAmount
                                      ? AppColors.income
                                      : Colors.amber.shade800,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _GroupActionsMenu extends StatelessWidget {
  final bool isOwner;
  final String groupId;
  final String myUid;
  final VoidCallback onEdit;
  final VoidCallback onDetails;
  final VoidCallback onDeleteOrLeave;

  const _GroupActionsMenu({
    required this.isOwner,
    required this.groupId,
    required this.myUid,
    required this.onEdit,
    required this.onDetails,
    required this.onDeleteOrLeave,
  });

  @override
  Widget build(BuildContext context) {
    final isEn = Localizations.localeOf(context).languageCode == 'en';
    final width = (104 + MediaQuery.textScalerOf(context).scale(116)).clamp(
      0.0,
      MediaQuery.sizeOf(context).width - 32,
    );
    final rowStyle = MenuItemButton.styleFrom(
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      textStyle:
          AppTextStyles.body(context).copyWith(fontWeight: FontWeight.w600),
    );
    return MenuAnchor(
      alignmentOffset: Offset(-width, 0),
      style: MenuStyle(
        alignment: AlignmentDirectional.bottomEnd,
        minimumSize: WidgetStatePropertyAll(Size(width, 0)),
        maximumSize: WidgetStatePropertyAll(Size(width, double.infinity)),
        elevation: const WidgetStatePropertyAll(3),
        backgroundColor: WidgetStatePropertyAll(AppColors.card(context)),
        padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(vertical: 2, horizontal: 3)),
        shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
        side: WidgetStatePropertyAll(
            BorderSide(color: AppColors.border(context))),
      ),
      builder: (_, controller, __) => Tooltip(
        message: context.l10n.groupOptions,
        child: _TopCircleButton(
            icon: Icons.more_horiz_rounded,
            onTap: () =>
                controller.isOpen ? controller.close() : controller.open()),
      ),
      menuChildren: [
        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('chats')
              .doc(groupId)
              .snapshots(),
          builder: (_, snapshot) {
            final repo = context.read<ChatRepository>();
            final muted = repo.isChatMuted(snapshot.data?.data(), myUid);
            return MenuItemButton(
              style: rowStyle,
              onPressed: !snapshot.hasData || snapshot.hasError
                  ? null
                  : () async {
                      if (!muted) {
                        await MuteChatSheet.show(context,
                            chatId: groupId,
                            myUid: myUid,
                            isCurrentlyMuted: false,
                            isGroup: true);
                        return;
                      }
                      try {
                        await repo.unmuteChat(chatId: groupId, uid: myUid);
                        if (context.mounted) {
                          AppToast.show(
                              context,
                              isEn
                                  ? 'Unmuted group notifications'
                                  : 'Đã bật thông báo nhóm',
                              icon: Icons.notifications_active_rounded);
                        }
                      } catch (_) {
                        if (context.mounted) {
                          AppToast.show(
                              context,
                              isEn
                                  ? 'Could not update notifications'
                                  : 'Không thể cập nhật thông báo');
                        }
                      }
                    },
              child: SizedBox(
                // Account for the menu inset (3) and button padding (10) on each side.
                width: (width - 26).clamp(0.0, double.infinity),
                child: Row(
                  children: [
                    Expanded(child: Text(isEn ? 'Notifications' : 'Thông báo')),
                    const SizedBox(width: 8),
                    IgnorePointer(
                      child: Switch(
                        value: !muted,
                        onChanged: snapshot.hasData ? (_) {} : null,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        MenuItemButton(
            style: rowStyle,
            onPressed: onDetails,
            leadingIcon: const Icon(Icons.info_outline_rounded, size: 18),
            child: Text(context.l10n.groupDetails)),
        MenuItemButton(
            style: rowStyle,
            onPressed: onEdit,
            leadingIcon: const Icon(Icons.edit_outlined),
            child: Text(context.l10n.editGroup)),
        const Divider(height: 1),
        MenuItemButton(
            style: rowStyle,
            onPressed: onDeleteOrLeave,
            leadingIcon: Icon(
                isOwner
                    ? Icons.delete_outline_rounded
                    : Icons.exit_to_app_rounded,
                color: AppColors.expense),
            child: Text(
                isOwner ? context.l10n.deleteGroup : context.l10n.leaveGroup,
                style: const TextStyle(color: AppColors.expense))),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _SectionCard({
    required this.child,
    required this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(AppSizes.radiusXLarge),
        border: Border.all(
          color: AppColors.border(context),
        ),
      ),
      child: child,
    );
  }
}

class _TopCircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _TopCircleButton({
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSizes.radiusXLarge),
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.card(context),
          border: Border.all(
            color: AppColors.border(context),
          ),
        ),
        child: Icon(
          icon,
          color: AppColors.textPrimary(context),
          size: 20,
        ),
      ),
    );
  }
}

class _GroupInfoSheet extends StatelessWidget {
  const _GroupInfoSheet(
      {required this.color,
      required this.createdAt,
      required this.members,
      required this.ownerUid});
  final Color color;
  final String createdAt;
  final Future<List<Map<String, dynamic>>> members;
  final String ownerUid;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final dateLabel = Localizations.localeOf(context).languageCode == 'vi'
        ? 'Ngày lập'
        : 'Created';
    return SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .75),
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: members,
            builder: (_, snapshot) => ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              children: [
                Text(l10n.groupDetails,
                    style: AppTextStyles.pageTitle(context)),
                const SizedBox(height: 14),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  _InfoChip(
                      icon: Icons.palette_rounded,
                      text: l10n.groupColor,
                      color: color),
                  _InfoChip(
                      icon: Icons.calendar_today_outlined,
                      text: '$dateLabel: $createdAt',
                      color: AppColors.textSecondary(context)),
                ]),
                const SizedBox(height: 18),
                Text(l10n.members, style: AppTextStyles.sectionTitle(context)),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const Center(child: CircularProgressIndicator())
                else if (snapshot.hasError)
                  Text(Localizations.localeOf(context).languageCode == 'vi'
                      ? 'Không thể tải danh sách thành viên.'
                      : 'Could not load group members.')
                else if (snapshot.data?.isEmpty ?? true)
                  Text(l10n.noMembersYet)
                else
                  for (final member in snapshot.requireData)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.person_outline,
                          color: AppColors.textSecondary(context)),
                      title: Text(
                          (member['name'] ?? member['username'] ?? l10n.member)
                              .toString()),
                      subtitle: member['uid'] == ownerUid
                          ? Text(l10n.groupOwner,
                              style: AppTextStyles.caption(context).copyWith(
                                  color: GroupColors(context, color).accent))
                          : null,
                    ),
              ],
            ),
          ),
        ));
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _InfoChip({
    required this.icon,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        borderRadius: BorderRadius.circular(AppSizes.radiusPill),
        border: Border.all(
          color: AppColors.innerBorder(context),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 8),
          Text(
            text,
            style: AppTextStyles.caption(context).copyWith(
              color: AppColors.textPrimary(context),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
