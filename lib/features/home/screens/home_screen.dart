import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/localization_extension.dart';
import '../../../core/routes/route_names.dart';
import '../../../data/models/transaction_model.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../budget/controllers/budget_controller.dart';
import '../../profile/controllers/profile_controller.dart';
import '../../profile/widgets/avatar_with_frame.dart';
import '../controllers/home_controller.dart';
import '../services/daily_moment_service.dart';
import '../widgets/balance_card.dart';
import '../widgets/calendar_section.dart';
import '../widgets/home_header_backdrop.dart';
import '../widgets/recent_transaction_card.dart';
import '../widgets/shake_photo_memory_tray.dart';
import '../widgets/streak_card.dart';

enum RecentTxSortFilter {
  newest,
  expenseDesc,
  expenseAsc,
  incomeDesc,
  incomeAsc,
}

class HomeScreen extends StatefulWidget {
  final bool isActive;

  const HomeScreen({
    super.key,
    this.isActive = true,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  static const double _headerHeight = 64;
  final _scroll = ScrollController();
  final _greetingKey = GlobalKey();
  final _inHeader = ValueNotifier(false);

  double? _greetingThreshold;

  void _measureGreeting() {
    final box = _greetingKey.currentContext?.findRenderObject();
    if (!_scroll.hasClients || box is! RenderBox || !box.hasSize) return;
    final top = RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset;
    _greetingThreshold = top - _headerHeight;
    _syncGreeting();
  }

  void _syncGreeting() {
    final threshold = _greetingThreshold;
    if (threshold != null && _scroll.hasClients) {
      _inHeader.value = _scroll.offset >= threshold;
    }
  }

  bool loaded = false;
  Timer? _timeUpdateTimer;
  static const int _pageSize = 7;
  int _currentPage = 1;
  RecentTxSortFilter _recentFilter = RecentTxSortFilter.newest;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_syncGreeting);
    WidgetsBinding.instance.addObserver(this);
    // Tự động cập nhật greeting theo thời gian thực mỗi phút
    _timeUpdateTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Cập nhật lại ngay khi người dùng quay lại app từ màn hình khác / background
      if (mounted) {
        setState(() {});
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timeUpdateTimer?.cancel();
    _scroll.dispose();
    _inHeader.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (!loaded) {
      final uid = context.read<AuthController>().user?.uid;
      if (uid != null) {
        context.read<HomeController>().load(uid);
        context.read<BudgetController>().load(uid);
      }
      loaded = true;
    }
  }

  String _getFilterLabel(RecentTxSortFilter filter, String lang) {
    final isVi = lang != 'en';
    switch (filter) {
      case RecentTxSortFilter.newest:
        return isVi ? 'Mới nhất' : 'Newest';
      case RecentTxSortFilter.expenseDesc:
        return isVi ? 'Chi nhiều' : 'Top Expense';
      case RecentTxSortFilter.expenseAsc:
        return isVi ? 'Chi ít' : 'Low Expense';
      case RecentTxSortFilter.incomeDesc:
        return isVi ? 'Thu nhiều' : 'Top Income';
      case RecentTxSortFilter.incomeAsc:
        return isVi ? 'Thu ít' : 'Low Income';
    }
  }

  Widget _buildPaginationControls({
    required int currentPage,
    required int totalPages,
    required String languageCode,
  }) {
    final isDark = AppColors.isDark(context);
    final isVi = languageCode == 'vi';

    final List<dynamic> pages = [];
    if (totalPages <= 5) {
      for (int i = 1; i <= totalPages; i++) {
        pages.add(i);
      }
    } else {
      if (currentPage <= 3) {
        pages.addAll([1, 2, 3, '...', totalPages]);
      } else if (currentPage >= totalPages - 2) {
        pages.addAll([1, '...', totalPages - 2, totalPages - 1, totalPages]);
      } else {
        pages.addAll([1, '...', currentPage, '...', totalPages]);
      }
    }

    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _PaginationArrowButton(
                  icon: Icons.chevron_left_rounded,
                  enabled: currentPage > 1,
                  onTap: () {
                    if (currentPage > 1) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _currentPage = currentPage - 1;
                      });
                    }
                  },
                ),
                const SizedBox(width: 4),
                ...pages.map((p) {
                  if (p is String) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Text(
                        '...',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                    );
                  }
                  final pageNum = p as int;
                  final isSelected = pageNum == currentPage;

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2.5),
                    child: InkWell(
                      onTap: () {
                        if (!isSelected) {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _currentPage = pageNum;
                          });
                        }
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primaryBlue
                              : (isDark
                                  ? Colors.white.withValues(alpha: 0.06)
                                  : Colors.black.withValues(alpha: 0.04)),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primaryBlue
                                : AppColors.border(context),
                            width: isSelected ? 1.2 : 0.8,
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: AppColors.primaryBlue
                                        .withValues(alpha: 0.35),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        child: Text(
                          '$pageNum',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight:
                                isSelected ? FontWeight.w800 : FontWeight.w600,
                            color: isSelected
                                ? Colors.white
                                : AppColors.textPrimary(context),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(width: 4),
                _PaginationArrowButton(
                  icon: Icons.chevron_right_rounded,
                  enabled: currentPage < totalPages,
                  onTap: () {
                    if (currentPage < totalPages) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _currentPage = currentPage + 1;
                      });
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isVi
                ? 'Trang $currentPage / $totalPages'
                : 'Page $currentPage of $totalPages',
            textAlign: TextAlign.center,
            style: AppTextStyles.caption(context).copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary(context).withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips(String languageCode) {
    final filters = [
      (
        filter: RecentTxSortFilter.newest,
        icon: Icons.schedule_rounded,
        color: AppColors.textPrimary(context),
      ),
      (
        filter: RecentTxSortFilter.expenseDesc,
        icon: Icons.arrow_downward_rounded,
        color: AppColors.expense,
      ),
      (
        filter: RecentTxSortFilter.expenseAsc,
        icon: Icons.arrow_upward_rounded,
        color: AppColors.expense,
      ),
      (
        filter: RecentTxSortFilter.incomeDesc,
        icon: Icons.arrow_upward_rounded,
        color: AppColors.income,
      ),
      (
        filter: RecentTxSortFilter.incomeAsc,
        icon: Icons.arrow_downward_rounded,
        color: AppColors.income,
      ),
    ];

    final isDark = AppColors.isDark(context);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: filters.map((item) {
          final isSelected = _recentFilter == item.filter;
          final label = _getFilterLabel(item.filter, languageCode);

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() {
                  _recentFilter = item.filter;
                  _currentPage = 1;
                });
              },
              borderRadius: BorderRadius.circular(AppSizes.radiusPill),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: isSelected
                      ? item.color.withValues(alpha: isDark ? 0.22 : 0.12)
                      : AppColors.card(context),
                  borderRadius: BorderRadius.circular(AppSizes.radiusPill),
                  border: Border.all(
                    color: isSelected
                        ? item.color.withValues(alpha: 0.6)
                        : AppColors.border(context),
                    width: isSelected ? 1.2 : 0.8,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: item.color.withValues(alpha: 0.15),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      item.icon,
                      size: 13.5,
                      color: isSelected
                          ? item.color
                          : AppColors.textSecondary(context),
                    ),
                    const SizedBox(width: 4.5),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: isSelected
                            ? item.color
                            : AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final home = context.watch<HomeController>();
    final profileController = context.watch<ProfileController>();
    final budgetController = context.watch<BudgetController>();

    final localeLang = Localizations.localeOf(context).languageCode;
    final languageCode = profileController.languageCode.isNotEmpty
        ? profileController.languageCode
        : localeLang;

    final momentData = DailyMomentService.resolveMoment(
      context: context,
      profile: home.profile,
      transactions: home.transactions,
      budgets: budgetController.budgets,
      languageCode: languageCode,
    );

    final avatarUrl = home.profile?.avatarUrl ?? '';
    final now = DateTime.now();
    final sevenDaysAgo = DateTime(now.year, now.month, now.day)
        .subtract(const Duration(days: 6));
    final recentTransactions = home.transactions
        .where((tx) => !tx.createdAt.isBefore(sevenDaysAgo))
        .toList();

    List<TransactionModel> filteredRecent = List.from(recentTransactions);
    switch (_recentFilter) {
      case RecentTxSortFilter.newest:
        filteredRecent.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
      case RecentTxSortFilter.expenseDesc:
        filteredRecent = filteredRecent
            .where((tx) => tx.isPersonalExpense || tx.type == 'expense')
            .toList()
          ..sort((a, b) => b.amount.compareTo(a.amount));
        break;
      case RecentTxSortFilter.expenseAsc:
        filteredRecent = filteredRecent
            .where((tx) => tx.isPersonalExpense || tx.type == 'expense')
            .toList()
          ..sort((a, b) => a.amount.compareTo(b.amount));
        break;
      case RecentTxSortFilter.incomeDesc:
        filteredRecent = filteredRecent
            .where((tx) => tx.isPersonalIncome || tx.type == 'income')
            .toList()
          ..sort((a, b) => b.amount.compareTo(a.amount));
        break;
      case RecentTxSortFilter.incomeAsc:
        filteredRecent = filteredRecent
            .where((tx) => tx.isPersonalIncome || tx.type == 'income')
            .toList()
          ..sort((a, b) => a.amount.compareTo(b.amount));
        break;
    }

    final isDark = AppColors.isDark(context);
    final totalItems = filteredRecent.length;
    final totalPages = (totalItems / _pageSize).ceil().clamp(1, 999999).toInt();
    if (_currentPage > totalPages) {
      _currentPage = totalPages;
    }
    final startIndex = (_currentPage - 1) * _pageSize;
    final displayedTransactions =
        filteredRecent.skip(startIndex).take(_pageSize).toList();

    final greeting = '${momentData.greetingIcon}  ${momentData.greetingText}';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _measureGreeting();
    });
    final background = isDark ? const Color(0xFF0D1829) : Colors.white;
    final headerTint = isDark ? const Color(0xFF17334F) : background;
    return Scaffold(
      backgroundColor: background,
      body: home.isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : SafeArea(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SingleChildScrollView(
                    controller: _scroll,
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: Stack(
                      // Let the extended gradient paint into the viewport during overscroll.
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          top: -1000,
                          left: 0,
                          right: 0,
                          height: 1380,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: isDark
                                    ? const [0.0, 0.724, 0.833, 0.930, 1.0]
                                    : const [0.0, 0.724, 0.820, 0.915, 1.0],
                                colors: [
                                  if (isDark) ...const [
                                    Color(0xFF1A385C),
                                    Color(0xFF1A385C),
                                    Color(0xFF172F4E),
                                    Color(0xFF11233B),
                                  ] else ...const [
                                    Color(0xFFBFE1FF),
                                    Color(0xFFBFE1FF),
                                    Color(0xFFCFE8FF),
                                    Color(0xFFF2F8FF),
                                  ],
                                  background,
                                ],
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSizes.pagePadding,
                            _headerHeight + 12,
                            AppSizes.pagePadding,
                            AppSizes.bottomNavSafePadding,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ValueListenableBuilder<bool>(
                                key: _greetingKey,
                                valueListenable: _inHeader,
                                child: Text(greeting,
                                    style:
                                        AppTextStyles.bodySecondary(context)),
                                builder: (_, pinned, child) => Visibility(
                                  visible: !pinned,
                                  maintainState: true,
                                  maintainAnimation: true,
                                  maintainSize: true,
                                  child: child!,
                                ),
                              ),
                              const SizedBox(height: AppSizes.sectionGap),
                              BalanceCard(
                                transactions: home.transactions,
                              ),
                              const SizedBox(height: AppSizes.sectionGap),
                              StreakCard(
                                streak: home.profile?.currentStreak ?? 0,
                                lastActiveDate: home.profile?.lastActiveDate,
                                onStartTap: () {
                                  Navigator.pushNamed(
                                      context, RouteNames.addTransaction);
                                },
                              ),
                              const SizedBox(height: AppSizes.sectionGap),
                              _SectionContainer(
                                clipBehavior: Clip.antiAlias,
                                child: const CalendarSection(),
                              ),
                              const SizedBox(height: AppSizes.sectionGap),
                              ShakePhotoMemoryTray(
                                transactions: home.transactions,
                                isActive: widget.isActive,
                              ),
                              const SizedBox(height: AppSizes.sectionGap),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          context.l10n.recentTransactions,
                                          style: AppTextStyles.sectionTitle(
                                              context),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          languageCode == 'vi'
                                              ? '7 ngày gần đây'
                                              : 'Last 7 days',
                                          style: AppTextStyles.caption(context)
                                              .copyWith(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                            color: AppColors.textSecondary(
                                                context),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (filteredRecent.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? AppColors.primaryBlue
                                                .withValues(alpha: 0.18)
                                            : AppColors.primaryBlue
                                                .withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(
                                            AppSizes.radiusPill),
                                        border: Border.all(
                                          color: AppColors.primaryBlue
                                              .withValues(alpha: 0.3),
                                          width: 0.8,
                                        ),
                                      ),
                                      child: Text(
                                        languageCode == 'vi'
                                            ? '$totalItems giao dịch'
                                            : '$totalItems txs',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primaryBlue,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: AppSizes.gapMedium),
                              _buildFilterChips(languageCode),
                              const SizedBox(height: AppSizes.gapMedium),
                              if (displayedTransactions.isEmpty)
                                const _EmptyTransactionCard()
                              else ...[
                                ...displayedTransactions.map((e) =>
                                    RecentTransactionCard(transaction: e)),
                                if (totalPages > 1)
                                  _buildPaginationControls(
                                    currentPage: _currentPage,
                                    totalPages: totalPages,
                                    languageCode: languageCode,
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: HomeHeaderBackdrop(
                      scroll: _scroll,
                      background: headerTint,
                      child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSizes.pagePadding),
                          child: SizedBox(
                              height: _headerHeight,
                              child: Row(children: [
                                AvatarWithFrame(
                                    accountId: home.profile?.uid,
                                    name: home.profile?.name,
                                    avatarUrl: avatarUrl,
                                    frameId:
                                        home.profile?.avatarFrame ?? 'plain',
                                    size: 38),
                                const SizedBox(width: 12),
                                Expanded(
                                    child: ValueListenableBuilder<bool>(
                                        valueListenable: _inHeader,
                                        builder:
                                            (context, pinned, _) =>
                                                AnimatedSwitcher(
                                                  layoutBuilder:
                                                      (current, outgoing) =>
                                                          Stack(
                                                    alignment:
                                                        AlignmentDirectional
                                                            .centerStart,
                                                    children: [
                                                      if (pinned) ...outgoing,
                                                      if (current != null)
                                                        current,
                                                    ],
                                                  ),
                                                  duration: const Duration(
                                                      milliseconds: 180),
                                                  transitionBuilder: (child,
                                                          animation) =>
                                                      FadeTransition(
                                                          opacity: animation,
                                                          child: SlideTransition(
                                                              position: Tween(
                                                                      begin: const Offset(
                                                                          0,
                                                                          0.18),
                                                                      end: Offset
                                                                          .zero)
                                                                  .animate(
                                                                      animation),
                                                              child: child)),
                                                  child: Align(
                                                      key: ValueKey(pinned),
                                                      alignment:
                                                          AlignmentDirectional
                                                              .centerStart,
                                                      child: Text(
                                                          pinned
                                                              ? greeting
                                                              : home.profile?.name ??
                                                                  context
                                                                      .l10n.you,
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: pinned
                                                              ? AppTextStyles
                                                                  .bodySecondary(
                                                                      context)
                                                              : AppTextStyles.pageTitle(
                                                                      context)
                                                                  .copyWith(
                                                                      fontSize:
                                                                          22))),
                                                ))),
                                const SizedBox(width: 8),
                                _TopActionButton(
                                    scroll: _scroll,
                                    icon: Icons.calendar_month_outlined,
                                    onTap: () => Navigator.pushNamed(
                                        context, RouteNames.calendar)),
                              ]))),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _SectionContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Clip clipBehavior;

  const _SectionContainer({
    required this.child,
    this.padding,
    this.clipBehavior = Clip.none,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      clipBehavior: clipBehavior,
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(AppSizes.radiusLarge),
        border: Border.all(
          color: AppColors.border(context),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: AppColors.isDark(context) ? 0.16 : 0.04,
            ),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _TopActionButton extends StatelessWidget {
  final ScrollController scroll;
  final IconData icon;
  final VoidCallback onTap;

  const _TopActionButton({
    required this.scroll,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(AppSizes.radiusMedium),
      child: SizedBox.square(
        dimension: 48,
        child: AnimatedBuilder(
          animation: scroll,
          builder: (context, child) => Padding(
            padding:
                EdgeInsets.all(2 * HomeHeaderBackdrop.scrollProgress(scroll)),
            child: child,
          ),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.card(context),
              borderRadius: BorderRadius.circular(AppSizes.radiusMedium),
              border: Border.all(
                color: AppColors.border(context),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: AppColors.isDark(context) ? 0.16 : 0.04,
                  ),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Icon(
              icon,
              size: 22,
              color: AppColors.textPrimary(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyTransactionCard extends StatelessWidget {
  const _EmptyTransactionCard();

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';

    return _SectionContainer(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark
                  ? AppColors.primaryBlue.withValues(alpha: 0.16)
                  : AppColors.primaryBlue.withValues(alpha: 0.08),
              border: Border.all(
                color: AppColors.primaryBlue.withValues(alpha: 0.2),
                width: 1.2,
              ),
            ),
            child: const Icon(
              Icons.receipt_long_rounded,
              color: AppColors.primaryBlue,
              size: 32,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            context.l10n.noTransactions,
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionTitle(context).copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            context.l10n.addFirstTransaction,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySecondary(context).copyWith(
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              Navigator.pushNamed(context, RouteNames.addTransaction);
            },
            borderRadius: BorderRadius.circular(AppSizes.radiusPill),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.primaryBlue,
                borderRadius: BorderRadius.circular(AppSizes.radiusPill),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryBlue.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.add_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isVi ? 'Thêm giao dịch ngay' : 'Add transaction now',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PaginationArrowButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  const _PaginationArrowButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);

    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(AppSizes.radiusSmall),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: enabled
              ? (isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.04))
              : (isDark
                  ? Colors.white.withValues(alpha: 0.02)
                  : Colors.black.withValues(alpha: 0.02)),
          borderRadius: BorderRadius.circular(AppSizes.radiusSmall),
          border: Border.all(
            color: enabled
                ? AppColors.border(context)
                : AppColors.border(context).withValues(alpha: 0.3),
            width: 0.8,
          ),
        ),
        child: Icon(
          icon,
          size: 19,
          color: enabled
              ? AppColors.textPrimary(context)
              : AppColors.textSecondary(context).withValues(alpha: 0.35),
        ),
      ),
    );
  }
}
