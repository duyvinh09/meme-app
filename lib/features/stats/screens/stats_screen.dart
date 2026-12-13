import 'dart:async';
import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../auth/controllers/auth_controller.dart';
import '../../home/widgets/home_header_backdrop.dart';
import '../controllers/stats_controller.dart';
import '../../../data/models/transaction_model.dart';
import 'category_detail_screen.dart';
import 'transaction_map_screen.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/receipt_reveal.dart';
import '../../profile/controllers/profile_controller.dart';
import '../widgets/transaction_map_panel.dart';
import '../widgets/monthly_comparison_card.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/localization_extension.dart';
import '../../../core/utils/budget_name_localizer.dart';

enum _MoneyType {
  expense,
  income,
}

enum _ViewMode {
  month,
  year,
}

enum _StatsContentTab {
  category,
  map,
}

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key, this.isActive = true});

  final bool isActive;

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  final _scroll = ScrollController();
  static const _headerHeight = 72.0;
  bool loaded = false;
  bool mapInteractionEnabled = false;
  bool _mapOpened = false;
  Timer? _mapWarmupTimer;

  _MoneyType selectedType = _MoneyType.expense;
  _ViewMode selectedViewMode = _ViewMode.month;
  DateTime selectedDate = DateTime.now();
  _StatsContentTab selectedContentTab = _StatsContentTab.category;

  final List<Color> pieColors = const [
    Color(0xFFFF7A7A),
    Color(0xFF7DDC86),
    Color(0xFF79AFFF),
    Color(0xFFFFC857),
    Color(0xFFB68CFF),
    Color(0xFF59D4C8),
    Color(0xFFFF8FD8),
    Color(0xFFFFA45B),
  ];

  @override
  void initState() {
    super.initState();
    if (widget.isActive) _scheduleMapWarmup();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (!loaded) {
      final uid = context.read<AuthController>().user?.uid;
      if (uid != null) {
        context.read<StatsController>().load(uid);
      }
      loaded = true;
    }
  }

  @override
  void didUpdateWidget(covariant StatsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive && !widget.isActive) {
      mapInteractionEnabled = false;
      _mapWarmupTimer?.cancel();
    }
    if (!oldWidget.isActive && widget.isActive) _scheduleMapWarmup();
  }

  void _scheduleMapWarmup() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.isActive || _mapOpened) return;
      // Give the statistics screen time to paint before native SDK startup.
      _mapWarmupTimer = Timer(const Duration(milliseconds: 250), () {
        if (!mounted || !widget.isActive || _mapOpened) return;
        unawaited(TransactionMapPanel.warmUpAndroid());
      });
    });
  }

  @override
  void dispose() {
    _mapWarmupTimer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  bool _isSameMonth(DateTime date, DateTime selected) {
    return date.year == selected.year && date.month == selected.month;
  }

  bool _isSameYear(DateTime date, DateTime selected) {
    return date.year == selected.year;
  }

  DateTime _previousPeriod(DateTime date) {
    if (selectedViewMode == _ViewMode.month) {
      return DateTime(date.year, date.month - 1);
    }

    return DateTime(date.year - 1);
  }

  DateTime _nextPeriod(DateTime date) {
    if (selectedViewMode == _ViewMode.month) {
      return DateTime(date.year, date.month + 1);
    }

    return DateTime(date.year + 1);
  }

  DateTime _backPeriod(DateTime date) {
    if (selectedViewMode == _ViewMode.month) {
      return DateTime(date.year, date.month - 1);
    }

    return DateTime(date.year - 1);
  }

  bool _matchesMoneyType(dynamic tx, _MoneyType moneyType) {
    if (tx is TransactionModel) {
      return moneyType == _MoneyType.expense
          ? tx.isPersonalExpense
          : tx.isPersonalIncome;
    }
    if (moneyType == _MoneyType.expense) {
      final isGroupExp = tx.isGroupExpense == true;
      final isGroupContrib = tx.isGroupContribution == true;
      return (tx.type == 'expense' && !isGroupExp) || isGroupContrib;
    } else {
      final isGroupContrib = tx.isGroupContribution == true;
      return tx.type == 'income' && !isGroupContrib;
    }
  }

  List<TransactionModel> _filterTransactions(
    List<TransactionModel> transactions,
    DateTime date,
  ) {
    return transactions.where((tx) {
      final samePeriod = selectedViewMode == _ViewMode.month
          ? _isSameMonth(tx.createdAt, date)
          : _isSameYear(tx.createdAt, date);

      return samePeriod && _matchesMoneyType(tx, selectedType);
    }).toList();
  }

  List<dynamic> _filterTransactionsByType(
    List<dynamic> transactions,
    DateTime date,
    _MoneyType type,
  ) {
    return transactions.where((tx) {
      final samePeriod = selectedViewMode == _ViewMode.month
          ? _isSameMonth(tx.createdAt, date)
          : _isSameYear(tx.createdAt, date);

      return samePeriod && _matchesMoneyType(tx, type);
    }).toList();
  }

  double _getTotal(List<dynamic> transactions) {
    return transactions.fold<double>(
      0,
      (sum, tx) => sum + tx.amount,
    );
  }

  Map<String, double> _groupByCategory(List<dynamic> transactions) {
    final result = <String, double>{};

    for (final tx in transactions) {
      result[tx.category] = (result[tx.category] ?? 0) + tx.amount;
    }

    return result;
  }

  Color? _parseColorHex(String? value) {
    if (value == null || value.trim().isEmpty) return null;

    var cleaned = value.trim().replaceAll('#', '');

    if (cleaned.length == 6) {
      cleaned = 'FF$cleaned';
    }

    if (cleaned.length != 8) return null;

    try {
      return Color(int.parse(cleaned, radix: 16));
    } catch (_) {
      return null;
    }
  }

  Color _fallbackCategoryColor(String category, int index) {
    final defaultColor = _defaultCategoryColor(category);

    if (defaultColor != null) {
      return defaultColor;
    }

    return pieColors[index % pieColors.length];
  }

  Color? _defaultCategoryColor(String category) {
    switch (category) {
      case 'Ăn uống':
      case 'Food':
        return AppColors.income;
      case 'Mua sắm':
      case 'Shopping':
        return AppColors.primaryPink;
      case 'Đi lại':
      case 'Transport':
        return AppColors.primaryBlue;
      case 'Giải trí':
      case 'Entertainment':
        return AppColors.warning;
      case 'Học tập':
      case 'Education':
        return AppColors.primaryPurple;
      case 'Lương':
      case 'Salary':
        return AppColors.income;
      case 'Quà tặng':
      case 'Gift':
        return AppColors.expense;
      case 'Khác':
      case 'Other':
        return const Color(0xFFAAAAAA);
      default:
        return null;
    }
  }

  String _localizedCategoryLabel(String category) {
    final l10n = context.l10n;
    switch (category.trim()) {
      case 'Ăn uống':
      case 'Food':
        return l10n.food;
      case 'Mua sắm':
      case 'Shopping':
        return l10n.shopping;
      case 'Đi lại':
      case 'Transport':
        return l10n.transport;
      case 'Giải trí':
      case 'Entertainment':
        return l10n.entertainment;
      case 'Học tập':
      case 'Education':
        return l10n.education;
      case 'Lương':
      case 'Salary':
        return l10n.salary;
      case 'Quà tặng':
      case 'Gift':
        return l10n.gift;
      case 'Khác':
      case 'Other':
        return l10n.other;
      default:
        return BudgetNameLocalizer.display(context, category);
    }
  }

  Color _categoryColorFromTransactions({
    required String category,
    required List<dynamic> transactions,
    required int fallbackIndex,
  }) {
    for (final tx in transactions) {
      if (tx is! TransactionModel) continue;
      if (tx.category != category) continue;

      final savedColor = _parseColorHex(tx.categoryColorHex);

      if (savedColor != null) {
        return savedColor;
      }
    }

    return _fallbackCategoryColor(category, fallbackIndex);
  }

  double _getChangePercent(double current, double previous) {
    if (previous == 0 && current == 0) return 0;
    if (previous == 0 && current > 0) return 100;

    return ((current - previous) / previous) * 100;
  }

  String _formatPeriodTitle() {
    if (selectedViewMode == _ViewMode.month) {
      return context.l10n.monthYear(selectedDate.month, selectedDate.year);
    }

    return '${context.l10n.year} ${selectedDate.year}';
  }

  bool _isCurrentPeriod() {
    final now = DateTime.now();

    if (selectedViewMode == _ViewMode.month) {
      return selectedDate.year == now.year && selectedDate.month == now.month;
    }

    return selectedDate.year == now.year;
  }

  void _goToCurrentPeriod() {
    final now = DateTime.now();

    setState(() {
      selectedDate = DateTime(now.year, now.month);
    });
  }

  Future<void> _showPeriodPicker() async {
    if (selectedViewMode == _ViewMode.month) {
      await _showMonthYearPicker();
    } else {
      await _showYearPicker();
    }
  }

  Future<void> _showMonthYearPicker() async {
    final now = DateTime.now();
    int selectedYear = selectedDate.year;

    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: _StatsPalette.of(context).cardBackground,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(28),
        ),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final palette = _StatsPalette.of(context);

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                        color: palette.textSecondary.withValues(alpha: 0.22),
                        borderRadius:
                            BorderRadius.circular(AppSizes.radiusPill),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Text(
                          context.l10n.selectMonthStats,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            Navigator.pop(
                              sheetContext,
                              DateTime(now.year, now.month),
                            );
                          },
                          child: Text(context.l10n.current),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: palette.innerTileBackground,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: palette.innerTileBorder,
                        ),
                      ),
                      child: Row(
                        children: [
                          _SmallIconButton(
                            icon: Icons.chevron_left_rounded,
                            onTap: () {
                              HapticFeedback.lightImpact();
                              setSheetState(() {
                                selectedYear--;
                              });
                            },
                            palette: palette,
                          ),
                          Expanded(
                            child: Center(
                              child: Text(
                                '$selectedYear',
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                          _SmallIconButton(
                            icon: Icons.chevron_right_rounded,
                            onTap: () {
                              HapticFeedback.lightImpact();
                              setSheetState(() {
                                selectedYear++;
                              });
                            },
                            palette: palette,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: 12,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 2.25,
                      ),
                      itemBuilder: (context, index) {
                        final month = index + 1;

                        final isSelected = selectedYear == selectedDate.year &&
                            month == selectedDate.month;

                        final isCurrent =
                            selectedYear == now.year && month == now.month;

                        return InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () {
                            HapticFeedback.lightImpact();
                            Navigator.pop(
                              sheetContext,
                              DateTime(selectedYear, month),
                            );
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primaryBlue
                                      .withValues(alpha: 0.16)
                                  : palette.innerTileBackground,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.primaryBlue
                                    : isCurrent
                                        ? AppColors.primaryBlue
                                            .withValues(alpha: 0.45)
                                        : palette.innerTileBorder,
                                width: isSelected ? 1.6 : 1,
                              ),
                            ),
                            child: Text(
                              context.l10n.monthLabel(month),
                              style: TextStyle(
                                color: isSelected
                                    ? AppColors.primaryBlue
                                    : palette.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (picked == null || !mounted) return;

    setState(() {
      selectedDate = DateTime(picked.year, picked.month);
    });
  }

  Future<void> _showYearPicker() async {
    final now = DateTime.now();

    int startYear = selectedDate.year - 5;

    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: _StatsPalette.of(context).cardBackground,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(28),
        ),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final palette = _StatsPalette.of(context);

            final years = List.generate(
              12,
              (index) => startYear + index,
            );

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                        color: palette.textSecondary.withValues(alpha: 0.22),
                        borderRadius:
                            BorderRadius.circular(AppSizes.radiusPill),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Text(
                          context.l10n.selectYearStats,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            Navigator.pop(
                              sheetContext,
                              DateTime(now.year, now.month),
                            );
                          },
                          child: Text(context.l10n.current),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              HapticFeedback.lightImpact();
                              setSheetState(() {
                                startYear -= 12;
                              });
                            },
                            icon: const Icon(Icons.chevron_left_rounded),
                            label: Text(context.l10n.olderYears),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              HapticFeedback.lightImpact();
                              setSheetState(() {
                                startYear += 12;
                              });
                            },
                            icon: const Icon(Icons.chevron_right_rounded),
                            label: Text(context.l10n.newerYears),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: years.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 2.3,
                      ),
                      itemBuilder: (context, index) {
                        final year = years[index];

                        final isSelected = year == selectedDate.year;
                        final isCurrent = year == now.year;

                        return InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () {
                            HapticFeedback.lightImpact();
                            Navigator.pop(
                              sheetContext,
                              DateTime(year, selectedDate.month),
                            );
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primaryBlue
                                      .withValues(alpha: 0.16)
                                  : palette.innerTileBackground,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.primaryBlue
                                    : isCurrent
                                        ? AppColors.primaryBlue
                                            .withValues(alpha: 0.45)
                                        : palette.innerTileBorder,
                                width: isSelected ? 1.6 : 1,
                              ),
                            ),
                            child: Text(
                              '$year',
                              style: TextStyle(
                                color: isSelected
                                    ? AppColors.primaryBlue
                                    : palette.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (picked == null || !mounted) return;

    setState(() {
      selectedDate = DateTime(picked.year, picked.month);
    });
  }

  String _formatCompareTitle() {
    if (selectedViewMode == _ViewMode.month) {
      return context.l10n.compareToPreviousMonth;
    }

    return context.l10n.compareToPreviousYear;
  }

  String _getChartTitle() {
    final isExpense = selectedType == _MoneyType.expense;

    if (selectedViewMode == _ViewMode.month) {
      return isExpense
          ? context.l10n.expenseByCategoryMonth
          : context.l10n.incomeByCategoryMonth;
    }

    return isExpense
        ? context.l10n.expenseByCategoryYear
        : context.l10n.incomeByCategoryYear;
  }

  String _getEmptyChartText() {
    final isExpense = selectedType == _MoneyType.expense;

    if (selectedViewMode == _ViewMode.month) {
      return isExpense
          ? context.l10n.noExpenseDataMonth
          : context.l10n.noIncomeDataMonth;
    }

    return isExpense
        ? context.l10n.noExpenseDataYear
        : context.l10n.noIncomeDataYear;
  }

  String _getAnalysisText(double percent) {
    final isExpense = selectedType == _MoneyType.expense;
    final absPercent = percent.abs().toStringAsFixed(1);

    if (percent == 0) {
      return isExpense
          ? context.l10n.expenseNoChange
          : context.l10n.incomeNoChange;
    }

    if (percent > 0) {
      return isExpense
          ? context.l10n.expenseMore(absPercent)
          : context.l10n.incomeMore(absPercent);
    }

    return isExpense
        ? context.l10n.expenseLess(absPercent)
        : context.l10n.incomeLess(absPercent);
  }

  double _getRawPercent(
    double value,
    List<MapEntry<String, double>> entries,
  ) {
    final total = entries.fold<double>(0, (sum, item) => sum + item.value);
    if (total <= 0) return 0.0;
    return (value / total) * 100.0;
  }

  String _formatPercent(double rawPercent) {
    if (rawPercent <= 0) return '0%';
    if (rawPercent >= 100) return '100%';
    final rounded = (rawPercent * 10).round() / 10;
    if (rounded % 1 == 0) {
      return '${rounded.toInt()}%';
    }
    return '${rounded.toStringAsFixed(1)}%';
  }

  @override
  Widget build(BuildContext context) {
    final stats = context.watch<StatsController>();
    final currency = context.watch<ProfileController>().currency;
    final palette = _StatsPalette.of(context);

    String money(double value) {
      return AppCurrencyFormatter.formatFromVnd(
        amountVnd: value,
        currency: currency,
      );
    }

    String moneyCompactTop(double value) {
      return AppCurrencyFormatter.truncateFormattedMoneyDigits(
        money(value),
        7,
      );
    }

    final currentTransactions = _filterTransactions(
      stats.transactions,
      selectedDate,
    );

    final previousTransactions = _filterTransactions(
      stats.transactions,
      _previousPeriod(selectedDate),
    );

    final currentTotal = _getTotal(currentTransactions);
    final previousTotal = _getTotal(previousTransactions);
    final changePercent = _getChangePercent(currentTotal, previousTotal);

    final incomeTotal = _getTotal(
      _filterTransactionsByType(
        stats.transactions,
        selectedDate,
        _MoneyType.income,
      ),
    );

    final expenseTotal = _getTotal(
      _filterTransactionsByType(
        stats.transactions,
        selectedDate,
        _MoneyType.expense,
      ),
    );

    final categoryEntries = _groupByCategory(currentTransactions)
        .entries
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final categoryColorMap = <String, Color>{};

    for (int i = 0; i < categoryEntries.length; i++) {
      final category = categoryEntries[i].key;

      categoryColorMap[category] = _categoryColorFromTransactions(
        category: category,
        transactions: currentTransactions,
        fallbackIndex: i,
      );
    }

    final isExpense = selectedType == _MoneyType.expense;

    final mainColor = isExpense ? AppColors.expense : AppColors.income;

    Iterable<Widget> detailRows() =>
        categoryEntries.asMap().entries.map((entry) {
          final index = entry.key;
          final item = entry.value;
          final rawPercent = _getRawPercent(item.value, categoryEntries);
          final percentText = _formatPercent(rawPercent);

          final categoryTransactions = currentTransactions
              .where((tx) => tx.category == item.key)
              .cast<TransactionModel>()
              .toList();

          final color = categoryColorMap[item.key] ??
              _fallbackCategoryColor(item.key, index);

          final isVi = Localizations.localeOf(context).languageCode == 'vi';
          final subtitle = isExpense
              ? (isVi
                  ? '$percentText tổng chi tiêu'
                  : '$percentText of total expense')
              : (isVi
                  ? '$percentText tổng thu nhập'
                  : '$percentText of total income');

          return _DetailCategoryTile(
            color: color,
            title: _localizedCategoryLabel(item.key),
            subtitle: subtitle,
            value: money(item.value),
            palette: palette,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CategoryDetailScreen(
                    category: item.key,
                    type: selectedType.name,
                    periodTitle: _formatPeriodTitle(),
                    transactions: categoryTransactions,
                    categoryAccent: color,
                  ),
                ),
              );
            },
          );
        });

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            stats.isLoading
                ? Center(
                    child: CircularProgressIndicator(
                      color: palette.textPrimary,
                    ),
                  )
                : ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(
                        16, _headerHeight + 10, 16, 190),
                    children: [
                      _RowSegment(
                        useOriginalAccent: true,
                        selectedIndex:
                            selectedViewMode == _ViewMode.month ? 0 : 1,
                        labels: [context.l10n.month, context.l10n.year],
                        icons: const [
                          Icons.calendar_view_month_rounded,
                          Icons.calendar_today_rounded,
                        ],
                        onChanged: (index) {
                          setState(() {
                            selectedViewMode =
                                index == 0 ? _ViewMode.month : _ViewMode.year;

                            selectedDate = DateTime(
                              selectedDate.year,
                              selectedDate.month,
                            );
                          });
                        },
                        palette: palette,
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: palette.cardBackground,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: palette.cardBorder),
                        ),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _PeriodSelector(
                                title: _formatPeriodTitle(),
                                palette: palette,
                                showCurrentButton: !_isCurrentPeriod(),
                                currentButtonText:
                                    selectedViewMode == _ViewMode.month
                                        ? context.l10n.backToThisMonth
                                        : context.l10n.backToThisYear,
                                onTapTitle: _showPeriodPicker,
                                onGoCurrent: _goToCurrentPeriod,
                                onPrevious: () {
                                  setState(() {
                                    selectedDate = _backPeriod(selectedDate);
                                  });
                                },
                                onNext: () {
                                  setState(() {
                                    selectedDate = _nextPeriod(selectedDate);
                                  });
                                },
                              ),
                              const SizedBox(height: 8),
                              _MoneyTypeSelector(
                                selectedType: selectedType,
                                incomeAmount: moneyCompactTop(incomeTotal),
                                expenseAmount: moneyCompactTop(expenseTotal),
                                onChanged: (type) {
                                  setState(() {
                                    selectedType = type;
                                  });
                                },
                                palette: palette,
                              ),
                              const SizedBox(height: 8),
                              Divider(height: 1, color: palette.cardBorder),
                              const SizedBox(height: 8),
                              _AnalysisCard(
                                title: isExpense
                                    ? context.l10n.totalExpenseLabel
                                    : context.l10n.totalIncomeLabel,
                                amount: money(currentTotal),
                                previousAmount: money(previousTotal),
                                compareText: _formatCompareTitle(),
                                analysisText: _getAnalysisText(changePercent),
                                percent: changePercent,
                                accent: mainColor,
                                palette: palette,
                              ),
                            ]),
                      ),
                      const SizedBox(height: 14),
                      MonthlyComparisonCard(
                        transactions: stats.transactions,
                        referenceDate: selectedDate,
                        currency: currency,
                        cardBackground: palette.cardBackground,
                        cardBorder: palette.cardBorder,
                        textPrimary: palette.textPrimary,
                        textSecondary: palette.textSecondary,
                        innerTileBackground: palette.innerTileBackground,
                        innerTileBorder: palette.innerTileBorder,
                      ),
                      const SizedBox(height: 18),
                      _RowSegment(
                        selectedIndex: selectedContentTab.index,
                        labels: [context.l10n.categories, context.l10n.map],
                        icons: const [
                          Icons.pie_chart_rounded,
                          Icons.map_rounded,
                        ],
                        onChanged: (value) {
                          setState(() {
                            selectedContentTab = _StatsContentTab.values[value];
                            if (selectedContentTab == _StatsContentTab.map) {
                              _mapOpened = true;
                            }
                            mapInteractionEnabled = false;
                          });
                        },
                        palette: palette,
                      ),
                      const SizedBox(height: 18),
                      Stack(children: [
                        if (_mapOpened)
                          Offstage(
                              offstage:
                                  selectedContentTab != _StatsContentTab.map,
                              child: _SafeMapPanel(
                                palette: palette,
                                interactionEnabled: mapInteractionEnabled,
                                onToggleInteraction: () {
                                  if (!widget.isActive) return;
                                  setState(() {
                                    mapInteractionEnabled =
                                        !mapInteractionEnabled;
                                  });
                                },
                                transactions: currentTransactions,
                                allTransactions: stats.transactions,
                                selectedDate: selectedDate,
                                onMonthChanged: (newDate) {
                                  setState(() {
                                    selectedDate = newDate;
                                  });
                                },
                              )),
                        if (selectedContentTab != _StatsContentTab.map)
                          _InteractiveStatsPieChartCard(
                            categoryEntries: categoryEntries,
                            categoryColorMap: categoryColorMap,
                            fallbackCategoryColor: _fallbackCategoryColor,
                            localizedCategoryLabel: _localizedCategoryLabel,
                            getRawPercent: (val) =>
                                _getRawPercent(val, categoryEntries),
                            formatPercent: _formatPercent,
                            money: money,
                            isExpense: isExpense,
                            currentTotal: currentTotal,
                            mainColor: mainColor,
                            palette: palette,
                            chartTitle: _getChartTitle(),
                            periodTitle: _formatPeriodTitle(),
                            emptyChartText: _getEmptyChartText(),
                          ),
                      ]),
                      const SizedBox(height: 18),
                      if (selectedContentTab != _StatsContentTab.map &&
                          categoryEntries.isNotEmpty) ...[
                        Text(
                          isExpense
                              ? context.l10n.expenseDetails
                              : context.l10n.incomeDetails,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (selectedContentTab != _StatsContentTab.map &&
                          categoryEntries.isNotEmpty)
                        ...detailRows(),
                    ],
                  ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: HomeHeaderBackdrop(
                scroll: _scroll,
                background: palette.background,
                child: SizedBox(
                    height: _headerHeight,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Row(children: [
                        Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: palette.cardBackground,
                                border: Border.all(color: palette.cardBorder)),
                            child: Icon(Icons.bar_chart_rounded,
                                color: palette.textPrimary)),
                        const SizedBox(width: 14),
                        Expanded(
                            child: Text(
                          context.l10n.statsTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.pageTitle(context),
                        )),
                      ]),
                    )),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SafeMapPanel extends StatelessWidget {
  final _StatsPalette palette;
  final bool interactionEnabled;
  final VoidCallback onToggleInteraction;
  final List<TransactionModel> transactions;
  final List<TransactionModel>? allTransactions;
  final DateTime? selectedDate;
  final ValueChanged<DateTime>? onMonthChanged;

  const _SafeMapPanel({
    required this.palette,
    required this.interactionEnabled,
    required this.onToggleInteraction,
    required this.transactions,
    this.allTransactions,
    this.selectedDate,
    this.onMonthChanged,
  });

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final mapHeight = (screenHeight * 0.44).clamp(310.0, 420.0);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final overlayBg = isDark
        ? const Color(0xFF161922).withValues(alpha: 0.48)
        : Colors.white.withValues(alpha: 0.52);
    final overlayBorder = isDark
        ? Colors.white.withValues(alpha: 0.18)
        : const Color(0xFFD1D5DB).withValues(alpha: 0.55);
    final overlayTextColor = isDark ? Colors.white : const Color(0xFF1F2937);
    final overlayShadow = isDark
        ? Colors.black.withValues(alpha: 0.14)
        : Colors.black.withValues(alpha: 0.05);

    return Container(
      margin: const EdgeInsets.only(bottom: 28),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: palette.cardBackground,
        borderRadius: BorderRadius.circular(AppSizes.radiusLarge),
        border: Border.all(
          color: palette.cardBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: Theme.of(context).brightness == Brightness.dark
                  ? 0.18
                  : 0.045,
            ),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                Icons.map_rounded,
                color: palette.textPrimary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.l10n.transactionMap,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: SizedBox(
              height: mapHeight,
              width: double.infinity,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      ignoring: !interactionEnabled,
                      child: TransactionMapPanel(
                        transactions: transactions,
                        showFullScreenButton: false,
                      ),
                    ),
                  ),
                  if (!interactionEnabled)
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onToggleInteraction,
                        child: Container(
                          color: Colors.transparent,
                          alignment: Alignment.center,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 5.5,
                            ),
                            decoration: BoxDecoration(
                              color: overlayBg,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: overlayBorder,
                                width: 0.8,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: overlayShadow,
                                  blurRadius: 6,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.touch_app_rounded,
                                  color: AppColors.primaryBlue,
                                  size: 14,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  context.l10n.tapToControlMap,
                                  style: TextStyle(
                                    color: overlayTextColor,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (interactionEnabled)
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: onToggleInteraction,
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5.5,
                            ),
                            decoration: BoxDecoration(
                              color: overlayBg,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: const Color(0xFF388AF6)
                                    .withValues(alpha: isDark ? 0.65 : 0.50),
                                width: 1.0,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: overlayShadow,
                                  blurRadius: 6,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.lock_open_rounded,
                                  color: Color(0xFF388AF6),
                                  size: 13,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  context.l10n.controlling,
                                  style: TextStyle(
                                    color: overlayTextColor,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () async {
                          final picked = await Navigator.push<DateTime>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => TransactionMapScreen(
                                transactions: transactions,
                                allTransactions: allTransactions,
                                initialMonth: selectedDate,
                                onMonthChanged: onMonthChanged,
                              ),
                            ),
                          );
                          if (picked != null && context.mounted) {
                            onMonthChanged?.call(picked);
                          }
                        },
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: overlayBg,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: overlayBorder,
                              width: 0.8,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: overlayShadow,
                                blurRadius: 6,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.fullscreen_rounded,
                            color: overlayTextColor,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            interactionEnabled
                ? context.l10n.tapControllingToDisable
                : context.l10n.recentTransactionsOverview,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _InteractiveStatsPieChartCard extends StatefulWidget {
  final List<MapEntry<String, double>> categoryEntries;
  final Map<String, Color> categoryColorMap;
  final Color Function(String, int) fallbackCategoryColor;
  final String Function(String) localizedCategoryLabel;
  final double Function(double) getRawPercent;
  final String Function(double) formatPercent;
  final String Function(double) money;
  final bool isExpense;
  final double currentTotal;
  final Color mainColor;
  final _StatsPalette palette;
  final String chartTitle;
  final String periodTitle;
  final String emptyChartText;

  const _InteractiveStatsPieChartCard({
    required this.categoryEntries,
    required this.categoryColorMap,
    required this.fallbackCategoryColor,
    required this.localizedCategoryLabel,
    required this.getRawPercent,
    required this.formatPercent,
    required this.money,
    required this.isExpense,
    required this.currentTotal,
    required this.mainColor,
    required this.palette,
    required this.chartTitle,
    required this.periodTitle,
    required this.emptyChartText,
  });

  @override
  State<_InteractiveStatsPieChartCard> createState() =>
      _InteractiveStatsPieChartCardState();
}

class _InteractiveStatsPieChartCardState
    extends State<_InteractiveStatsPieChartCard>
    with SingleTickerProviderStateMixin {
  int _touchedPieIndex = -1;
  bool _legendExpanded = false;
  late AnimationController _lineAnimController;
  late Animation<double> _lineAnimation;

  @override
  void initState() {
    super.initState();
    _lineAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _lineAnimation = CurvedAnimation(
      parent: _lineAnimController,
      curve: Curves.easeOutCubic,
    );
    _lineAnimController.forward();
  }

  bool _areEntriesEqual(
    List<MapEntry<String, double>> a,
    List<MapEntry<String, double>> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i].key != b[i].key || (a[i].value - b[i].value).abs() > 0.001) {
        return false;
      }
    }
    return true;
  }

  @override
  void didUpdateWidget(covariant _InteractiveStatsPieChartCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_areEntriesEqual(oldWidget.categoryEntries, widget.categoryEntries) ||
        oldWidget.isExpense != widget.isExpense ||
        oldWidget.periodTitle != widget.periodTitle) {
      _touchedPieIndex = -1;
      _lineAnimController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _lineAnimController.dispose();
    super.dispose();
  }

  void _handleSectionTap(int index) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_touchedPieIndex == index) {
        _touchedPieIndex = -1;
        _lineAnimController.forward(from: 0.0);
      } else {
        _touchedPieIndex = index;
        _lineAnimController.forward(from: 0.0);
      }
    });
  }

  void _resetSelection() {
    if (_touchedPieIndex != -1) {
      HapticFeedback.selectionClick();
      setState(() {
        _touchedPieIndex = -1;
        _lineAnimController.forward(from: 0.0);
      });
    }
  }

  void _processDirectTap(
    Offset localPosition,
    Offset center,
    List<MapEntry<String, double>> entries,
  ) {
    final dx = localPosition.dx - center.dx;
    final dy = localPosition.dy - center.dy;
    final distance = math.sqrt(dx * dx + dy * dy);

    // Chạm vào tâm lỗ tròn (< 48px) -> reset về mặc định
    if (distance < 48) {
      _resetSelection();
      return;
    }

    // Chạm vào vành bánh hoặc vùng nhãn (48px -> 180px)
    if (distance >= 48 && distance <= 180) {
      double angle = math.atan2(dy, dx);
      double normalizedAngle = angle - (-math.pi / 2);
      while (normalizedAngle < 0) {
        normalizedAngle += 2 * math.pi;
      }
      while (normalizedAngle >= 2 * math.pi) {
        normalizedAngle -= 2 * math.pi;
      }

      final total = entries.fold<double>(0, (sum, e) => sum + e.value);
      if (total > 0) {
        double accum = 0;
        for (int i = 0; i < entries.length; i++) {
          final sweep = (entries[i].value / total) * (2 * math.pi);
          if (normalizedAngle >= accum && normalizedAngle < accum + sweep) {
            _handleSectionTap(i);
            return;
          }
          accum += sweep;
        }
      }
    } else {
      _resetSelection();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final entries = widget.categoryEntries;
    final colorMap = widget.categoryColorMap;
    final fallbackColor = widget.fallbackCategoryColor;
    final localized = widget.localizedCategoryLabel;
    final isExpense = widget.isExpense;
    final mainColor = widget.mainColor;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        color: palette.cardBackground,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: palette.cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: Theme.of(context).brightness == Brightness.dark
                  ? 0.18
                  : 0.045,
            ),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.chartTitle,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: mainColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: mainColor.withValues(alpha: 0.18),
                  ),
                ),
                child: Text(
                  widget.periodTitle,
                  style: TextStyle(
                    color: mainColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (entries.isEmpty)
            SizedBox(
              height: 260,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.innerTileBackground,
                        border: Border.all(color: palette.innerTileBorder),
                      ),
                      child: Icon(
                        Icons.pie_chart_outline_rounded,
                        color: palette.textSecondary,
                        size: 34,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      widget.emptyChartText,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            LayoutBuilder(
              builder: (context, constraints) {
                final labelWidth = _CategoryLeaderLinePainter.labelWidth(
                    constraints.maxWidth, 82);
                final visible = entries
                    .where((entry) =>
                        widget.getRawPercent(entry.value) >=
                        _CategoryLeaderLinePainter.minimumOverviewPercent)
                    .take(_CategoryLeaderLinePainter.maxOverviewCallouts);
                double overviewHeight = 16;
                double selectedHeight = 0;
                for (final entry in visible) {
                  overviewHeight += _CategoryLeaderLinePainter.labelHeight(
                          localized(entry.key), labelWidth) +
                      8;
                }
                if (_touchedPieIndex >= 0 &&
                    _touchedPieIndex < entries.length) {
                  selectedHeight = _CategoryLeaderLinePainter.labelHeight(
                          localized(entries[_touchedPieIndex].key),
                          labelWidth) +
                      16;
                }
                final height =
                    math.max(280.0, math.max(overviewHeight, selectedHeight));
                final center = Offset(constraints.maxWidth / 2, height / 2);
                return SizedBox(
                    height: height,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (details) => _processDirectTap(
                        details.localPosition,
                        center,
                        entries,
                      ),
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          PieChart(
                            PieChartData(
                              centerSpaceRadius: 52,
                              sectionsSpace: 3,
                              startDegreeOffset: -90,
                              borderData: FlBorderData(show: false),
                              pieTouchData: PieTouchData(enabled: false),
                              sections: entries.asMap().entries.map((entry) {
                                final index = entry.key;
                                final item = entry.value;
                                final color = colorMap[item.key] ??
                                    fallbackColor(item.key, index);

                                final isSelected = _touchedPieIndex == index;
                                final isAnySelected = _touchedPieIndex != -1;

                                final double radius;
                                final Color sectionColor;
                                final BorderSide borderSide;

                                if (isSelected) {
                                  radius = 40;
                                  sectionColor = color;
                                  borderSide = const BorderSide(
                                    color: Colors.white,
                                    width: 2.5,
                                  );
                                } else if (isAnySelected) {
                                  radius = 26;
                                  sectionColor = color.withValues(alpha: 0.22);
                                  borderSide = BorderSide.none;
                                } else {
                                  radius = 30;
                                  sectionColor = color;
                                  borderSide = BorderSide.none;
                                }

                                return PieChartSectionData(
                                  value: item.value,
                                  color: sectionColor,
                                  radius: radius,
                                  borderSide: borderSide,
                                  showTitle: false,
                                );
                              }).toList(),
                            ),
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutCubic,
                          ),
                          Positioned.fill(
                            child: IgnorePointer(
                              child: AnimatedBuilder(
                                animation: _lineAnimation,
                                builder: (context, child) {
                                  return CustomPaint(
                                    painter: _CategoryLeaderLinePainter(
                                      entries: entries,
                                      categoryColorMap: colorMap,
                                      fallbackColor: fallbackColor,
                                      localizedCategory: localized,
                                      getRawPercent: widget.getRawPercent,
                                      formatPercent: widget.formatPercent,
                                      textPrimary: palette.textPrimary,
                                      outerRadius: 82,
                                      animationProgress: _lineAnimation.value,
                                      selectedCategoryKey: (_touchedPieIndex >=
                                                  0 &&
                                              _touchedPieIndex < entries.length)
                                          ? entries[_touchedPieIndex].key
                                          : null,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          IgnorePointer(
                            child: _ChartCenterInfo(
                              title: (_touchedPieIndex >= 0 &&
                                      _touchedPieIndex < entries.length)
                                  ? localized(entries[_touchedPieIndex].key)
                                  : (isExpense
                                      ? context.l10n.totalExpenseLabel
                                      : context.l10n.totalIncomeLabel),
                              amount: (_touchedPieIndex >= 0 &&
                                      _touchedPieIndex < entries.length)
                                  ? widget
                                      .money(entries[_touchedPieIndex].value)
                                  : widget.money(widget.currentTotal),
                              percentText: (_touchedPieIndex >= 0 &&
                                      _touchedPieIndex < entries.length)
                                  ? widget.formatPercent(widget.getRawPercent(
                                      entries[_touchedPieIndex].value,
                                    ))
                                  : null,
                              accent: (_touchedPieIndex >= 0 &&
                                      _touchedPieIndex < entries.length)
                                  ? (colorMap[entries[_touchedPieIndex].key] ??
                                      fallbackColor(
                                          entries[_touchedPieIndex].key,
                                          _touchedPieIndex))
                                  : mainColor,
                              palette: palette,
                              isSelected: _touchedPieIndex >= 0 &&
                                  _touchedPieIndex < entries.length,
                            ),
                          ),
                        ],
                      ),
                    ));
              },
            ),
            Semantics(
                button: true,
                expanded: _legendExpanded,
                child: InkWell(
                  onTap: () =>
                      setState(() => _legendExpanded = !_legendExpanded),
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(children: [
                        Expanded(
                            child: Text(
                                Localizations.localeOf(context).languageCode ==
                                        'vi'
                                    ? 'Chi tiết theo danh mục'
                                    : 'Category breakdown',
                                style: TextStyle(
                                    color: palette.textPrimary,
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800))),
                        Icon(
                            _legendExpanded
                                ? Icons.expand_less
                                : Icons.expand_more,
                            color: palette.textSecondary),
                      ])),
                )),
            HeightReveal(
              expanded: _legendExpanded,
              child: Column(
                children: entries.asMap().entries.map((entry) {
                  final index = entry.key;
                  final item = entry.value;
                  final rawPercent = widget.getRawPercent(item.value);
                  final percentText = widget.formatPercent(rawPercent);

                  final color =
                      colorMap[item.key] ?? fallbackColor(item.key, index);

                  return _ChartLegendTile(
                    color: color,
                    title: localized(item.key),
                    percentText: percentText,
                    rawPercent: rawPercent,
                    amount: widget.money(item.value),
                    palette: palette,
                    isSelected: _touchedPieIndex == index,
                    isAnySelected: _touchedPieIndex != -1,
                    onTap: () => _handleSectionTap(index),
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChartCenterInfo extends StatelessWidget {
  final String title;
  final String amount;
  final String? percentText;
  final Color accent;
  final _StatsPalette palette;
  final bool isSelected;

  const _ChartCenterInfo({
    required this.title,
    required this.amount,
    this.percentText,
    required this.accent,
    required this.palette,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      width: 98,
      height: 98,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: palette.cardBackground,
        border: Border.all(
          color: isSelected
              ? accent.withValues(alpha: 0.85)
              : accent.withValues(alpha: 0.16),
          width: isSelected ? 2.0 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: isSelected ? 0.20 : 0.08),
            blurRadius: isSelected ? 18 : 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (isSelected && percentText != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                percentText!,
                style: TextStyle(
                  color: accent,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(height: 2),
          ],
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected ? accent : palette.textSecondary,
              fontSize: isSelected ? 11.0 : 10.5,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w700,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            amount,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: isSelected ? 11.5 : 12.0,
              fontWeight: FontWeight.w900,
              height: 1.15,
            ),
          ),
          if (isSelected)
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(
                Icons.close_rounded,
                size: 10,
                color: palette.textSecondary.withValues(alpha: 0.6),
              ),
            ),
        ],
      ),
    );
  }
}

class _CalloutPoint {
  final String label;
  final String percentText;
  final Color color;
  final double midAngle;
  final Offset startPoint;
  final bool isRightSide;
  final TextPainter textPainter;
  final TextPainter percentPainter;
  final double preferredY;
  double targetY;
  Offset elbowPoint;
  Offset textAnchor;

  _CalloutPoint({
    required this.label,
    required this.percentText,
    required this.color,
    required this.midAngle,
    required this.startPoint,
    required this.isRightSide,
    required this.textPainter,
    required this.percentPainter,
    required this.preferredY,
    required this.targetY,
    required this.elbowPoint,
    required this.textAnchor,
  });
}

class _CategoryLeaderLinePainter extends CustomPainter {
  static const minimumOverviewPercent = 1.5;
  static const maxOverviewCallouts = 6;

  static double _elbowDistance(double width, double radius) =>
      math.min(radius + 18, math.max(radius + 6, width / 2 - 48));

  static double labelWidth(double width, double radius) =>
      math.max(1.0, width / 2 - _elbowDistance(width, radius) - 12);

  static double labelHeight(String label, double width) {
    final painter = TextPainter(
      text: TextSpan(
          text: label,
          style: const TextStyle(
              fontSize: 11, fontWeight: FontWeight.w800, height: 1.15)),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: width);
    final height = painter.height + 16;
    painter.dispose();
    return height;
  }

  final List<MapEntry<String, double>> entries;
  final Map<String, Color> categoryColorMap;
  final Color Function(String, int) fallbackColor;
  final String Function(String) localizedCategory;
  final double Function(double) getRawPercent;
  final String Function(double) formatPercent;
  final Color textPrimary;
  final double outerRadius;
  final double animationProgress;
  final String? selectedCategoryKey;

  _CategoryLeaderLinePainter({
    required this.entries,
    required this.categoryColorMap,
    required this.fallbackColor,
    required this.localizedCategory,
    required this.getRawPercent,
    required this.formatPercent,
    required this.textPrimary,
    required this.outerRadius,
    this.animationProgress = 1.0,
    this.selectedCategoryKey,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (entries.isEmpty || animationProgress <= 0.0) return;

    final center = Offset(size.width / 2, size.height / 2);
    final total = entries.fold<double>(0, (sum, e) => sum + e.value);
    if (total <= 0) return;

    double currentAngle = -math.pi / 2;
    const double totalAngle = 2 * math.pi;

    final double clearRadius = outerRadius + 6.0;
    final elbowDistance = _elbowDistance(size.width, outerRadius);
    final maxLabelWidth = labelWidth(size.width, outerRadius);
    final List<_CalloutPoint> rawPoints = [];

    for (int i = 0; i < entries.length; i++) {
      final entry = entries[i];
      final sweep = (entry.value / total) * totalAngle;
      final rawMidAngle = currentAngle + sweep / 2;
      final rawPercent = getRawPercent(entry.value);

      final showCallout = selectedCategoryKey == null
          ? rawPercent >= minimumOverviewPercent &&
              rawPoints.length < maxOverviewCallouts
          : entry.key == selectedCategoryKey && rawPercent > 0;
      if (showCallout) {
        // Chuẩn hoá góc về [-pi, pi]
        double midAngle = rawMidAngle;
        while (midAngle > math.pi) {
          midAngle -= 2 * math.pi;
        }
        while (midAngle < -math.pi) {
          midAngle += 2 * math.pi;
        }

        final color =
            categoryColorMap[entry.key] ?? fallbackColor(entry.key, i);
        final cosVal = math.cos(midAngle);
        final sinVal = math.sin(midAngle);

        final bool isRight = cosVal >= 0;
        final bool isSelected =
            selectedCategoryKey != null && entry.key == selectedCategoryKey;

        final double sliceOuterRadius =
            isSelected ? outerRadius + 6 : outerRadius;
        final startPoint = Offset(
          center.dx + sliceOuterRadius * cosVal,
          center.dy + sliceOuterRadius * sinVal,
        );

        final preferredY = center.dy + (clearRadius + 4) * sinVal;

        final textPainter = TextPainter(
          text: TextSpan(
            text: localizedCategory(entry.key),
            style: TextStyle(
              color: isSelected ? color : textPrimary.withValues(alpha: 0.90),
              fontSize: 11.0,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w700,
              height: 1.15,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: maxLabelWidth);
        final percentPainter = TextPainter(
          text: TextSpan(
            text: formatPercent(rawPercent),
            style: TextStyle(
              color: color,
              fontSize: isSelected ? 12.0 : 11.0,
              fontWeight: FontWeight.w900,
              height: 1.2,
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();
        if (percentPainter.width > maxLabelWidth) {
          percentPainter.textScaler =
              TextScaler.linear(maxLabelWidth / percentPainter.width);
          percentPainter.layout();
        }

        rawPoints.add(_CalloutPoint(
          label: localizedCategory(entry.key),
          percentText: formatPercent(rawPercent),
          color: color,
          midAngle: midAngle,
          startPoint: startPoint,
          isRightSide: isRight,
          textPainter: textPainter,
          percentPainter: percentPainter,
          preferredY: preferredY,
          targetY: preferredY,
          elbowPoint: Offset.zero,
          textAnchor: Offset.zero,
        ));
      }

      currentAngle += sweep;
    }

    if (rawPoints.isEmpty) return;

    // Tách riêng bên trái và bên phải để xử lý giãn cách chống đè chữ
    final leftPoints = rawPoints.where((p) => !p.isRightSide).toList()
      ..sort((a, b) => a.preferredY.compareTo(b.preferredY));
    final rightPoints = rawPoints.where((p) => p.isRightSide).toList()
      ..sort((a, b) => a.preferredY.compareTo(b.preferredY));

    _resolveVerticalCollisions(leftPoints, size.height);
    _resolveVerticalCollisions(rightPoints, size.height);

    for (final item in rawPoints) {
      final isRight = item.isRightSide;
      final elbowX = center.dx + (isRight ? elbowDistance : -elbowDistance);

      item.elbowPoint = Offset(elbowX, item.targetY);
      item.textAnchor = Offset(elbowX + (isRight ? 6.0 : -6.0), item.targetY);

      final bool isSelected = selectedCategoryKey != null &&
          item.label == localizedCategory(selectedCategoryKey!);
      final bool isDimmed = selectedCategoryKey != null && !isSelected;

      _drawRoutedCallout(
        canvas: canvas,
        size: size,
        center: center,
        clearRadius: clearRadius,
        item: item,
        isSelected: isSelected,
        isDimmed: isDimmed,
      );
      item.textPainter.dispose();
      item.percentPainter.dispose();
    }
  }

  void _resolveVerticalCollisions(
      List<_CalloutPoint> items, double canvasHeight) {
    if (items.isEmpty) return;
    double halfHeight(_CalloutPoint item) =>
        (item.textPainter.height + item.percentPainter.height) / 2;
    double gap(int index) =>
        halfHeight(items[index - 1]) + halfHeight(items[index]) + 8;
    final minY = 8 + halfHeight(items.first);
    final maxY = canvasHeight - 8 - halfHeight(items.last);

    // Lượt 1: Đẩy xuống từ trên xuống dưới
    for (int i = 1; i < items.length; i++) {
      final requiredY = items[i - 1].targetY + gap(i);
      if (items[i].targetY < requiredY) {
        items[i].targetY = requiredY;
      }
    }

    // Lượt 2: Đẩy ngược lên nếu điểm cuối vượt mép dưới
    if (items.last.targetY > maxY) {
      items.last.targetY = maxY;
      for (int i = items.length - 2; i >= 0; i--) {
        final requiredY = items[i + 1].targetY - gap(i + 1);
        if (items[i].targetY > requiredY) {
          items[i].targetY = requiredY;
        }
      }
    }

    // Lượt 3: Đảm bảo điểm đầu không vượt quá mép trên
    if (items.first.targetY < minY) {
      items.first.targetY = minY;
      for (int i = 1; i < items.length; i++) {
        final requiredY = items[i - 1].targetY + gap(i);
        if (items[i].targetY < requiredY) {
          items[i].targetY = requiredY;
        }
      }
    }
  }

  void _drawRoutedCallout({
    required Canvas canvas,
    required Size size,
    required Offset center,
    required double clearRadius,
    required _CalloutPoint item,
    required bool isSelected,
    required bool isDimmed,
  }) {
    if (animationProgress <= 0.0) return;

    final double lineOpacity = (isDimmed ? 0.20 : 1.0).clamp(0.0, 1.0);

    final linePaint = Paint()
      ..color = item.color.withValues(alpha: lineOpacity)
      ..strokeWidth = isSelected ? 2.0 : 1.3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final path = Path();
    // 1. Điểm gốc: Từ mép ngoài lát bánh
    path.moveTo(item.startPoint.dx, item.startPoint.dy);

    // 2. Điểm đệm tia hướng tâm thoát ra ngoài bánh
    final stemX = center.dx + clearRadius * math.cos(item.midAngle);
    final stemY = center.dy + clearRadius * math.sin(item.midAngle);
    path.lineTo(stemX, stemY);
    final railX = center.dx +
        (item.isRightSide ? 1 : -1) *
            math.min(clearRadius, (item.elbowPoint.dx - center.dx).abs());
    path.lineTo(railX, stemY);

    // 3. Đoạn gấp khúc ngang hướng về nhãn
    path
      ..lineTo(item.elbowPoint.dx, item.elbowPoint.dy)
      ..lineTo(item.textAnchor.dx, item.textAnchor.dy);

    // Giai đoạn 1: Vẽ thân đường dẫn (0.0 -> 0.65)
    final double lineProgress = (animationProgress / 0.65).clamp(0.0, 1.0);
    if (lineProgress > 0.01) {
      if (lineProgress < 0.999) {
        for (final metric in path.computeMetrics()) {
          final extractLen = metric.length * lineProgress;
          final animatedSubPath = metric.extractPath(0, extractLen);
          canvas.drawPath(animatedSubPath, linePaint);
        }
      } else {
        canvas.drawPath(path, linePaint);
      }
    }

    // Giai đoạn 2: Chấm tròn elbow dot mọc ra và bung nở (0.30 -> 0.70)
    if (animationProgress > 0.30) {
      final dotProgress = ((animationProgress - 0.30) / 0.40).clamp(0.0, 1.0);
      final double dotRadius = (isSelected ? 3.6 : 2.4) * dotProgress;
      final dotPaint = Paint()
        ..color = item.color.withValues(alpha: lineOpacity * dotProgress)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;
      canvas.drawCircle(item.elbowPoint, dotRadius, dotPaint);

      if (isSelected) {
        final ringPaint = Paint()
          ..color = item.color.withValues(alpha: 0.35 * dotProgress)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..isAntiAlias = true;
        canvas.drawCircle(item.elbowPoint, dotRadius + 3.0, ringPaint);
      }
    }

    // Giai đoạn 3: Nhãn chữ (Text + %) trượt nhẹ từ tâm ra và mờ dần vào vị trí (0.45 -> 1.0)
    if (animationProgress > 0.45) {
      final textProgress = ((animationProgress - 0.45) / 0.55).clamp(0.0, 1.0);
      final textPainter = item.textPainter;
      final percentPainter = item.percentPainter;
      final labelWidth = math.max(textPainter.width, percentPainter.width);
      final labelHeight = textPainter.height + percentPainter.height;

      double textX = item.isRightSide
          ? item.textAnchor.dx + 4
          : item.textAnchor.dx - 4 - labelWidth;

      if (item.isRightSide) {
        if (textX + labelWidth > size.width - 2.0) {
          textX = size.width - 2.0 - labelWidth;
        }
      } else {
        if (textX < 2.0) {
          textX = 2.0;
        }
      }

      final double textY = item.targetY - labelHeight / 2;
      final effectiveTextAlpha = (isDimmed ? 0.22 : 1.0) * textProgress;

      if (effectiveTextAlpha < 0.99) {
        canvas.saveLayer(
          Rect.fromLTWH(
            textX - 2,
            textY - 2,
            labelWidth + 4,
            labelHeight + 4,
          ),
          Paint()..color = Color.fromRGBO(255, 255, 255, effectiveTextAlpha),
        );
      }
      textPainter.paint(
          canvas,
          Offset(
              textX + (item.isRightSide ? 0 : labelWidth - textPainter.width),
              textY));
      percentPainter.paint(
          canvas,
          Offset(
              textX +
                  (item.isRightSide ? 0 : labelWidth - percentPainter.width),
              textY + textPainter.height));
      if (effectiveTextAlpha < 0.99) canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _CategoryLeaderLinePainter oldDelegate) {
    return oldDelegate.entries != entries ||
        oldDelegate.categoryColorMap != categoryColorMap ||
        oldDelegate.textPrimary != textPrimary ||
        oldDelegate.animationProgress != animationProgress ||
        oldDelegate.selectedCategoryKey != selectedCategoryKey;
  }
}

class _ChartLegendTile extends StatelessWidget {
  final Color color;
  final String title;
  final String percentText;
  final double rawPercent;
  final String amount;
  final _StatsPalette palette;
  final bool isSelected;
  final bool isAnySelected;
  final VoidCallback? onTap;

  const _ChartLegendTile({
    required this.color,
    required this.title,
    required this.percentText,
    required this.rawPercent,
    required this.amount,
    required this.palette,
    this.isSelected = false,
    this.isAnySelected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final double opacity = (isAnySelected && !isSelected) ? 0.45 : 1.0;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: opacity,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: isSelected
                ? color.withValues(alpha: 0.10)
                : palette.innerTileBackground,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isSelected
                  ? color.withValues(alpha: 0.60)
                  : palette.innerTileBorder,
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Container(
                    width: 13,
                    height: 13,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: (rawPercent / 100).clamp(0.0, 1.0),
                        minHeight: 5,
                        backgroundColor: color.withValues(alpha: 0.10),
                        valueColor: AlwaysStoppedAnimation<Color>(color),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    percentText,
                    style: TextStyle(
                      color: color,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    amount,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoneyTypeSelector extends StatelessWidget {
  final _MoneyType selectedType;
  final String incomeAmount;
  final String expenseAmount;
  final ValueChanged<_MoneyType> onChanged;
  final _StatsPalette palette;

  const _MoneyTypeSelector({
    required this.selectedType,
    required this.incomeAmount,
    required this.expenseAmount,
    required this.onChanged,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _MoneyTypeCard(
            title: context.l10n.expense,
            amount: expenseAmount,
            icon: Icons.north_east_rounded,
            accent: const Color(0xFFFF7A7A),
            selected: selectedType == _MoneyType.expense,
            onTap: () {
              HapticFeedback.selectionClick();
              onChanged(_MoneyType.expense);
            },
            palette: palette,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _MoneyTypeCard(
            title: context.l10n.income,
            amount: incomeAmount,
            icon: Icons.south_west_rounded,
            accent: const Color(0xFF7DDC86),
            selected: selectedType == _MoneyType.income,
            onTap: () {
              HapticFeedback.selectionClick();
              onChanged(_MoneyType.income);
            },
            palette: palette,
          ),
        ),
      ],
    );
  }
}

class _MoneyTypeCard extends StatelessWidget {
  final String title;
  final String amount;
  final IconData icon;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;
  final _StatsPalette palette;

  const _MoneyTypeCard({
    required this.title,
    required this.amount,
    required this.icon,
    required this.accent,
    required this.selected,
    required this.onTap,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color:
            selected ? accent.withValues(alpha: 0.08) : palette.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected ? accent.withValues(alpha: 0.68) : palette.cardBorder,
          width: selected ? 1.4 : 1,
        ),
        boxShadow: [
          if (selected)
            BoxShadow(
              color: accent.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
        ],
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? accent : accent.withValues(alpha: 0.14),
                ),
                child: Icon(
                  icon,
                  color: selected ? Colors.white : accent,
                  size: 16,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected ? accent : palette.textSecondary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      amount,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected ? accent : palette.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnalysisCard extends StatelessWidget {
  final String title;
  final String amount;
  final String previousAmount;
  final String compareText;
  final String analysisText;
  final double percent;
  final Color accent;
  final _StatsPalette palette;

  const _AnalysisCard({
    required this.title,
    required this.amount,
    required this.previousAmount,
    required this.compareText,
    required this.analysisText,
    required this.percent,
    required this.accent,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final isUp = percent > 0;
    final percentText = '${percent.abs().toStringAsFixed(1)}%';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: TextStyle(
                color: palette.textSecondary, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(
          amount,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 28,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.16),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isUp
                          ? Icons.trending_up_rounded
                          : Icons.trending_down_rounded,
                      color: accent,
                      size: 14,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        '$percentText $compareText',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                context.l10n.previousPeriodAmount(previousAmount),
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ]),
        const SizedBox(height: 4),
        Text(
          analysisText,
          style: TextStyle(
            color: palette.textSecondary,
            fontSize: 13,
            fontWeight: FontWeight.w500,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 4),
      ],
    );
  }
}

class _PeriodSelector extends StatelessWidget {
  final String title;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onTapTitle;
  final VoidCallback onGoCurrent;
  final bool showCurrentButton;
  final String currentButtonText;
  final _StatsPalette palette;

  const _PeriodSelector({
    required this.title,
    required this.onPrevious,
    required this.onNext,
    required this.onTapTitle,
    required this.onGoCurrent,
    required this.showCurrentButton,
    required this.currentButtonText,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final currentButton = Tooltip(
      message: currentButtonText,
      child: SizedBox.square(
        dimension: 34,
        child: IconButton(
          onPressed: () {
            HapticFeedback.lightImpact();
            onGoCurrent();
          },
          style: IconButton.styleFrom(
            minimumSize: const Size.square(34),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            foregroundColor: AppColors.primaryBlue,
            backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.12),
            side: BorderSide(
                color: AppColors.primaryBlue.withValues(alpha: 0.28)),
          ),
          icon: const Icon(Icons.today_rounded, size: 20),
        ),
      ),
    );
    final titleStyle = TextStyle(
        color: palette.textPrimary,
        fontSize: 14.5,
        fontWeight: FontWeight.w800);
    return LayoutBuilder(builder: (context, constraints) {
      final measure = TextPainter(
          text: TextSpan(text: title, style: titleStyle),
          textScaler: MediaQuery.textScalerOf(context),
          textDirection: Directionality.of(context))
        ..layout();
      // Account for both arrow buttons, the calendar and its mirror,
      // the dropdown chevron and the horizontal padding.
      final inline = constraints.maxWidth >= measure.width + 208;
      measure.dispose();
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
            child: Row(
              children: [
                _SmallIconButton(
                  icon: Icons.chevron_left_rounded,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    onPrevious();
                  },
                  palette: palette,
                ),
                if (showCurrentButton && inline) const SizedBox(width: 38),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      onTapTitle();
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(width: 22),
                          Flexible(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: titleStyle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: palette.textSecondary,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (showCurrentButton && inline) ...[
                  currentButton,
                  const SizedBox(width: 4),
                ],
                _SmallIconButton(
                  icon: Icons.chevron_right_rounded,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    onNext();
                  },
                  palette: palette,
                ),
              ],
            ),
          ),
          if (showCurrentButton && !inline)
            Align(alignment: Alignment.centerRight, child: currentButton),
        ],
      );
    });
  }
}

class _SmallIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final _StatsPalette palette;

  const _SmallIconButton({
    required this.icon,
    required this.onTap,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: palette.innerTileBackground,
          shape: BoxShape.circle,
          border: Border.all(color: palette.innerTileBorder),
        ),
        child: Icon(
          icon,
          color: palette.textPrimary,
          size: 20,
        ),
      ),
    );
  }
}

class _RowSegment extends StatelessWidget {
  final bool useOriginalAccent;
  final int selectedIndex;
  final List<String> labels;
  final List<IconData>? icons;
  final ValueChanged<int> onChanged;
  final _StatsPalette palette;

  const _RowSegment({
    this.useOriginalAccent = false,
    required this.selectedIndex,
    required this.labels,
    this.icons,
    required this.onChanged,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final trackBg = isDark ? const Color(0xFF1B1E28) : const Color(0xFFF1F5F9);

    final trackBorder =
        isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE2E8F0);

    return Container(
      padding: const EdgeInsets.all(3.5),
      decoration: BoxDecoration(
        color: trackBg,
        borderRadius: BorderRadius.circular(AppSizes.radiusPill),
        border: Border.all(
          color: trackBorder,
          width: 1.0,
        ),
      ),
      child: Row(
        children: List.generate(labels.length, (index) {
          final selected = selectedIndex == index;
          final blueSelection = selected && (useOriginalAccent || !isDark);
          final icon =
              (icons != null && index < icons!.length) ? icons![index] : null;

          return Expanded(
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                onChanged(index);
              },
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(
                  gradient: blueSelection
                      ? const LinearGradient(
                          colors: [Color(0xFF0099FF), Color(0xFF0066FF)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : null,
                  color: selected && !blueSelection
                      ? AppColors.darkSelectedSurface
                      : null,
                  borderRadius: BorderRadius.circular(AppSizes.radiusPill),
                  boxShadow: blueSelection
                      ? [
                          BoxShadow(
                            color:
                                const Color(0xFF007AFF).withValues(alpha: 0.32),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[
                      Icon(
                        icon,
                        size: 15,
                        color: selected
                            ? (blueSelection
                                ? Colors.white
                                : AppColors.primaryBlue)
                            : (isDark
                                ? Colors.white60
                                : const Color(0xFF64748B)),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Flexible(
                      child: Text(
                        labels[index],
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: selected
                              ? (blueSelection
                                  ? Colors.white
                                  : AppColors.primaryBlue)
                              : (isDark
                                  ? Colors.white70
                                  : const Color(0xFF475569)),
                          fontSize: 12.5,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w600,
                          letterSpacing: -0.1,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _DetailCategoryTile extends StatelessWidget {
  final Color color;
  final String title;
  final String subtitle;
  final String value;
  final _StatsPalette palette;
  final VoidCallback? onTap;

  const _DetailCategoryTile({
    required this.color,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.palette,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: palette.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            HapticFeedback.lightImpact();
            onTap?.call();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  value,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  color: palette.textSecondary,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatsPalette {
  final Color background;
  final Color cardBackground;
  final Color cardBorder;
  final Color innerTileBackground;
  final Color innerTileBorder;
  final Color textPrimary;
  final Color textSecondary;

  const _StatsPalette({
    required this.background,
    required this.cardBackground,
    required this.cardBorder,
    required this.innerTileBackground,
    required this.innerTileBorder,
    required this.textPrimary,
    required this.textSecondary,
  });

  factory _StatsPalette.of(BuildContext context) {
    return _StatsPalette(
      background: AppColors.background(context),
      cardBackground: AppColors.card(context),
      cardBorder: AppColors.border(context),
      innerTileBackground: AppColors.surface(context),
      innerTileBorder: AppColors.innerBorder(context),
      textPrimary: AppColors.textPrimary(context),
      textSecondary: AppColors.textSecondary(context),
    );
  }
}
