import 'dart:async';
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_icon_registry.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/budget_name_localizer.dart';
import '../../../core/extensions/localization_extension.dart';
import '../../profile/controllers/profile_controller.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../stats/controllers/stats_controller.dart';
import '../../stats/screens/category_detail_screen.dart';
import '../../../data/models/transaction_model.dart';
import '../../../data/models/budget_model.dart';
import '../services/budget_cycle_helper.dart';
import '../widgets/budget_cycle_countdown.dart';
import '../services/budget_cash_flow_series.dart';
import '../widgets/budget_cash_flow_chart.dart';

class BudgetHistoryScreen extends StatefulWidget {
  final BudgetModel? budget;
  final String budgetName;
  final String? budgetNameEn;
  final double limitAmount;
  final int iconCodePoint;
  final String colorHex;

  const BudgetHistoryScreen({
    super.key,
    this.budget,
    required this.budgetName,
    this.budgetNameEn,
    required this.limitAmount,
    required this.iconCodePoint,
    required this.colorHex,
  });

  @override
  State<BudgetHistoryScreen> createState() => _BudgetHistoryScreenState();
}

class _BudgetHistoryScreenState extends State<BudgetHistoryScreen> {
  int selectedPeriodCount = 6;
  DateTime? selectedPeriodStart;
  bool loaded = false;
  Timer? _midnightTimer;

  @override
  void initState() {
    super.initState();
    _scheduleDayChange();
  }

  void _scheduleDayChange() {
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    _midnightTimer = Timer(midnight.difference(now), () {
      setState(() {});
      _scheduleDayChange();
    });
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();
    super.dispose();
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

  Color _parseHexColor(String? hex) {
    if (hex == null || hex.trim().isEmpty) {
      return AppColors.primaryBlue;
    }

    var cleaned = hex.trim().replaceAll('#', '');

    if (cleaned.length == 6) {
      cleaned = 'FF$cleaned';
    }

    if (cleaned.length != 8) {
      return AppColors.primaryBlue;
    }

    try {
      return Color(int.parse(cleaned, radix: 16));
    } catch (_) {
      return AppColors.primaryBlue;
    }
  }

  IconData _budgetIcon(int codePoint) {
    if (codePoint <= 0) {
      return Icons.account_balance_wallet_outlined;
    }

    return AppIconRegistry.fromCodePoint(codePoint);
  }

  BudgetModel get _budget =>
      widget.budget ??
      BudgetModel(
        id: '',
        userId: '',
        name: widget.budgetName,
        nameEn: widget.budgetNameEn,
        iconCodePoint: widget.iconCodePoint,
        colorHex: widget.colorHex,
        limitAmount: widget.limitAmount,
        spentAmount: 0,
        isDefault: false,
        createdAt: DateTime.fromMillisecondsSinceEpoch(0),
        period: 'monthly',
        budgetType: 'category',
      );

  List<_BudgetPeriodData> _buildPeriods(
    BudgetModel budget,
    List<TransactionModel> transactions,
    DateTime now,
  ) {
    final isEn = Localizations.localeOf(context).languageCode == 'en';

    final historyCycles = BudgetCycleHelper.getHistoricalCycles(
      budget,
      transactions,
      count: selectedPeriodCount,
      refDate: now,
      isEnglish: isEn,
    );

    return historyCycles.map((cycle) {
      final isCurrent =
          !now.isBefore(cycle.startDate) && !now.isAfter(cycle.endDate);

      return _BudgetPeriodData(
        date: cycle.startDate,
        endDate: cycle.endDate,
        total: cycle.spentAmount,
        isCurrent: isCurrent,
        isOverLimit: cycle.isOverLimit,
        percent: cycle.percent,
        label: cycle.label,
        shortLabel: cycle.shortLabel,
      );
    }).toList();
  }

  String _monthLabel(DateTime date) {
    final isEn = Localizations.localeOf(context).languageCode == 'en';
    return isEn
        ? 'Month ${date.month}/${date.year}'
        : 'Tháng ${date.month}/${date.year}';
  }

  String _shortMonthLabel(DateTime date) {
    final isEn = Localizations.localeOf(context).languageCode == 'en';
    return isEn ? 'M${date.month}' : 'T${date.month}';
  }

  double _average(List<_BudgetPeriodData> periods) {
    if (periods.isEmpty) return 0;

    final total = periods.fold<double>(
      0,
      (sum, item) => sum + item.total,
    );

    return total / periods.length;
  }

  int _overCount(List<_BudgetPeriodData> periods) {
    return periods.where((item) => item.isOverLimit).length;
  }

  double _bestValue(List<_BudgetPeriodData> periods) {
    if (periods.isEmpty) return 0;

    return periods.map((e) => e.total).reduce(math.min);
  }

  double _worstValue(List<_BudgetPeriodData> periods) {
    if (periods.isEmpty) return 0;

    return periods.map((e) => e.total).reduce(math.max);
  }

  @override
  Widget build(BuildContext context) {
    final currency = context.watch<ProfileController>().currency;
    final color = _parseHexColor(widget.colorHex);
    final icon = _budgetIcon(widget.iconCodePoint);
    final stats = context.watch<StatsController>();
    final l10n = context.l10n;

    final budget = _budget;
    final now = DateTime.now();
    final chartPeriods = _buildPeriods(budget, stats.transactions, now);
    final periods = chartPeriods
        .where((period) => !period.endDate.isBefore(budget.createdAt))
        .toList();

    if (stats.isLoading) {
      return Scaffold(
        backgroundColor: AppColors.background(context),
        body: const SafeArea(
          child: Center(
            child: CircularProgressIndicator(),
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

    String periodLimitText(String? period, double limitAmount) {
      final String periodName;
      switch (period) {
        case 'daily':
          periodName = l10n.daily;
          break;
        case 'weekly':
          periodName = l10n.weekly;
          break;
        case 'biweekly':
          periodName = l10n.biweekly;
          break;
        case 'yearly':
          periodName = l10n.yearly;
          break;
        case 'custom':
          periodName = l10n.custom;
          break;
        case 'monthly':
        default:
          periodName = l10n.monthly;
          break;
      }
      return '${money(limitAmount)} / $periodName';
    }

    final selected =
        chartPeriods.where((p) => p.date == selectedPeriodStart).firstOrNull ??
            chartPeriods.where((p) => p.isCurrent).firstOrNull ??
            (chartPeriods.isNotEmpty && now.isBefore(chartPeriods.first.date)
                ? chartPeriods.first
                : chartPeriods.lastOrNull);
    String compactMoney(double value) =>
        AppCurrencyFormatter.formatCompactFromVnd(
            amountVnd: value, currency: currency);

    final average = _average(periods);
    final best = _bestValue(periods);
    final worst = _worstValue(periods);
    final overCount = _overCount(periods);

    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            16,
            12,
            16,
            AppSizes.bottomNavSafePadding,
          ),
          children: [
            _HistoryHeader(
              title: l10n.budgetHistory,
              onBack: () => Navigator.pop(context),
            ),
            const SizedBox(height: 14),
            _BudgetSummaryCard(
              budgetName: BudgetNameLocalizer.display(
                context,
                widget.budgetName,
                budgetNameEn: widget.budgetNameEn,
              ),
              countdown: BudgetCycleCountdown(budget: budget, now: now),
              limitText: periodLimitText(
                widget.budget?.period ?? 'monthly',
                widget.limitAmount,
              ),
              icon: icon,
              color: color,
              averageText: money(average),
              overText: '$overCount/${periods.length}',
              bestText: money(best),
              worstText: money(worst),
            ),
            const SizedBox(height: 12),
            _PeriodCountSelector(
              selected: selectedPeriodCount,
              onChanged: (value) {
                setState(() {
                  selectedPeriodCount = value;
                  if (budget.period == 'custom' ||
                      !chartPeriods
                          .skip(math.max(0, chartPeriods.length - value))
                          .any((p) => p.date == selectedPeriodStart)) {
                    selectedPeriodStart = null;
                  }
                });
              },
            ),
            const SizedBox(height: 12),
            _BudgetChartCard(
              periods: chartPeriods,
              selectedStart: selected?.date,
              onSelect: (item) => setState(() =>
                  selectedPeriodStart = item.isCurrent ? null : item.date),
              period: budget.period,
              limitAmount: widget.limitAmount,
              color: color,
              compactMoney: compactMoney,
              monthLabel: _shortMonthLabel,
            ),
            const SizedBox(height: 12),
            if (selected != null) ...[
              BudgetCashFlowChart(
                key: ValueKey(selected.date),
                series: BudgetCashFlowSeries.forPeriod(
                    budget: budget,
                    transactions: stats.transactions,
                    start: selected.date,
                    end: selected.endDate,
                    now: now),
                periodLabel: selected.label ?? _monthLabel(selected.date),
                color: color,
                money: money,
                compactMoney: compactMoney,
              ),
              const SizedBox(height: 12),
            ],
            _PeriodDetailCard(
              periods: periods.reversed.toList(),
              limitAmount: widget.limitAmount,
              money: money,
              monthLabel: _monthLabel,
              onPeriodTap: (item) {
                HapticFeedback.lightImpact();
                final list = BudgetCycleHelper.expensesInPeriod(
                  budget,
                  stats.transactions,
                  startDate: item.date,
                  endDate: item.endDate,
                ).toList()
                  ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => CategoryDetailScreen(
                      category: BudgetNameLocalizer.display(
                        context,
                        widget.budgetName,
                        budgetNameEn: widget.budgetNameEn,
                      ),
                      type: 'expense',
                      periodTitle: item.label ?? _monthLabel(item.date),
                      transactions: list,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryHeader extends StatelessWidget {
  final String title;
  final VoidCallback onBack;

  const _HistoryHeader({
    required this.title,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              onBack();
            },
            borderRadius: BorderRadius.circular(AppSizes.radiusXLarge),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.card(context),
                border: Border.all(
                  color: AppColors.border(context),
                ),
              ),
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                color: AppColors.textPrimary(context),
                size: 16,
              ),
            ),
          ),
        ),
        Text(
          title,
          textAlign: TextAlign.center,
          style: AppTextStyles.pageTitle(context).copyWith(
            fontSize: 19,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _BudgetSummaryCard extends StatelessWidget {
  final String budgetName;
  final String limitText;
  final BudgetCycleCountdown countdown;
  final IconData icon;
  final Color color;
  final String averageText;
  final String overText;
  final String bestText;
  final String worstText;

  const _BudgetSummaryCard({
    required this.budgetName,
    required this.limitText,
    required this.countdown,
    required this.icon,
    required this.color,
    required this.averageText,
    required this.overText,
    required this.bestText,
    required this.worstText,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.border(context),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: 0.16),
                ),
                child: Icon(
                  icon,
                  color: color,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      budgetName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.cardTitle(context).copyWith(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      limitText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySecondary(context).copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    countdown,
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Divider(
            height: 1,
            color: AppColors.border(context),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _SummaryMetric(
                  icon: Icons.show_chart_rounded,
                  iconColor: AppColors.primaryBlue,
                  value: averageText,
                  label: l10n.average,
                ),
              ),
              Expanded(
                child: _SummaryMetric(
                  icon: Icons.warning_amber_rounded,
                  iconColor: AppColors.expense,
                  value: overText,
                  label: l10n.overBudget,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _SummaryMetric(
                  icon: Icons.arrow_downward_rounded,
                  iconColor: AppColors.income,
                  value: bestText,
                  label: l10n.bestPeriod,
                ),
              ),
              Expanded(
                child: _SummaryMetric(
                  icon: Icons.arrow_upward_rounded,
                  iconColor: AppColors.expense,
                  value: worstText,
                  label: l10n.worstPeriod,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  const _SummaryMetric({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(
          icon,
          color: iconColor,
          size: 20,
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: AppTextStyles.cardTitle(context).copyWith(
            fontSize: 15.5,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: AppTextStyles.bodySecondary(context).copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _PeriodCountSelector extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onChanged;

  const _PeriodCountSelector({
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    const values = [3, 6, 9];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.border(context),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              context.l10n.periodCount,
              style: AppTextStyles.bodySecondary(context).copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Row(
            children: values.map((value) {
              final active = value == selected;

              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onChanged(value);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 44,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: active
                          ? AppColors.primaryBlue
                          : AppColors.surface(context),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: active
                            ? AppColors.primaryBlue
                            : AppColors.innerBorder(context),
                      ),
                    ),
                    child: Text(
                      '$value',
                      style: TextStyle(
                        color: active ? Colors.white : AppColors.primaryBlue,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _BudgetChartCard extends StatefulWidget {
  final DateTime? selectedStart;
  final ValueChanged<_BudgetPeriodData> onSelect;
  final String period;
  final List<_BudgetPeriodData> periods;
  final double limitAmount;
  final Color color;
  final String Function(double value) compactMoney;
  final String Function(DateTime date) monthLabel;

  const _BudgetChartCard({
    required this.periods,
    required this.selectedStart,
    required this.onSelect,
    required this.period,
    required this.limitAmount,
    required this.color,
    required this.compactMoney,
    required this.monthLabel,
  });

  @override
  State<_BudgetChartCard> createState() => _BudgetChartCardState();
}

class _BudgetChartCardState extends State<_BudgetChartCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    );
    _animation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutQuart,
    );
    _animController.forward();
  }

  @override
  void didUpdateWidget(covariant _BudgetChartCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.periods.length != widget.periods.length ||
        oldWidget.periods.lastOrNull?.date != widget.periods.lastOrNull?.date) {
      _animController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final periods = widget.periods;
    final headerYear = periods.isNotEmpty &&
        const {'daily', 'weekly', 'biweekly', 'monthly'}
            .contains(widget.period);
    String yearHeading() {
      final first = periods.first.date;
      final last = periods.last.endDate;
      if (first.year == last.year) return '${last.year}';
      if (widget.period == 'monthly') {
        String monthYear(DateTime date) =>
            '${date.month.toString().padLeft(2, '0')}/${date.year}';
        return '${monthYear(first)} – ${monthYear(last)}';
      }
      return '${first.year} – ${last.year}';
    }

    final maxSpent =
        periods.isEmpty ? 0.0 : periods.map((e) => e.total).reduce(math.max);

    final maxY = math.max(
          widget.limitAmount <= 0 ? 1 : widget.limitAmount,
          maxSpent <= 0 ? 1 : maxSpent,
        ) *
        1.22;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.border(context),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OverflowBar(
            spacing: 12,
            overflowSpacing: 4,
            alignment: MainAxisAlignment.spaceBetween,
            overflowAlignment: OverflowBarAlignment.end,
            children: [
              Text(
                l10n.compareOverPeriods,
                style: AppTextStyles.sectionTitle(context).copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (headerYear)
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: widget.color.withValues(alpha: 0.10),
                    border:
                        Border.all(color: widget.color.withValues(alpha: 0.35)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    child: Text(
                      yearHeading(),
                      style: AppTextStyles.caption(context).copyWith(
                        color: widget.color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 10,
              children: [
                _LegendItem(
                  color: AppColors.warning,
                  label: l10n.budgetChartLimit,
                  isLine: true,
                ),
                _LegendItem(
                  color: AppColors.income,
                  label: l10n.withinBudgetLegend,
                ),
                _LegendItem(
                  color: AppColors.expense,
                  label: l10n.overBudgetLegend,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 230,
            child: AnimatedBuilder(
              animation: _animation,
              builder: (context, _) {
                final animValue = _animation.value;
                final axisHeight = headerYear ? 26.0 : 40.0;
                return Stack(fit: StackFit.expand, children: [
                  BarChart(
                    BarChartData(
                      alignment: BarChartAlignment.spaceAround,
                      maxY: maxY,
                      minY: 0,
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        horizontalInterval: maxY / 4,
                        getDrawingHorizontalLine: (value) {
                          return FlLine(
                            color: AppColors.border(context),
                            strokeWidth: 1,
                          );
                        },
                      ),
                      borderData: FlBorderData(
                        show: false,
                      ),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: axisHeight,
                            getTitlesWidget: (value, meta) {
                              final index = value.toInt();

                              if (index < 0 || index >= periods.length) {
                                return const SizedBox.shrink();
                              }

                              final item = periods[index];
                              final slotWidth =
                                  meta.parentAxisSize / periods.length;
                              final compactDates = const {
                                    'daily',
                                    'weekly',
                                    'biweekly'
                                  }.contains(widget.period) &&
                                  slotWidth <
                                      MediaQuery.textScalerOf(context)
                                          .scale(52);
                              final sameMonth = index > 0 &&
                                  periods[index - 1].date.month ==
                                      item.date.month;
                              final label = compactDates && sameMonth
                                  ? item.date.day.toString().padLeft(2, '0')
                                  : item.shortLabel ??
                                      widget.monthLabel(item.date);
                              final year = item.date.year.toString();
                              final selected =
                                  item.date == widget.selectedStart;
                              return Semantics(
                                  button: true,
                                  selected: selected,
                                  label: item.label,
                                  child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => widget.onSelect(item),
                                      child: Container(
                                        padding: const EdgeInsets.only(
                                            top: 4, bottom: 2),
                                        decoration: BoxDecoration(
                                            color: selected
                                                ? widget.color
                                                    .withValues(alpha: 0.15)
                                                : null,
                                            borderRadius:
                                                BorderRadius.circular(6)),
                                        child: SizedBox(
                                          width: slotWidth,
                                          child: Padding(
                                            padding: EdgeInsets.symmetric(
                                                horizontal:
                                                    compactDates ? 3 : 0),
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Text(
                                                headerYear || label == year
                                                    ? label
                                                    : '$label\n$year',
                                                textAlign: TextAlign.center,
                                                style: AppTextStyles.caption(
                                                        context)
                                                    .copyWith(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      )));
                            },
                          ),
                        ),
                      ),
                      extraLinesData: ExtraLinesData(
                        horizontalLines: [
                          if (widget.limitAmount > 0)
                            HorizontalLine(
                              y: widget.limitAmount,
                              color: AppColors.warning,
                              strokeWidth: 1.4,
                              dashArray: [8, 6],
                            ),
                        ],
                      ),
                      barGroups: periods.asMap().entries.map((entry) {
                        final index = entry.key;
                        final item = entry.value;
                        final barColor = item.isOverLimit
                            ? AppColors.expense
                            : AppColors.income;

                        return BarChartGroupData(
                          x: index,
                          barRods: [
                            BarChartRodData(
                              toY: item.total * animValue,
                              borderSide: item.date == widget.selectedStart
                                  ? BorderSide(color: widget.color, width: 1.6)
                                  : BorderSide.none,
                              backDrawRodData: BackgroundBarChartRodData(
                                  show: true,
                                  toY: maxY.toDouble(),
                                  color: Colors.transparent),
                              width: periods.length > 6 ? 14 : 26,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(6),
                              ),
                              color: barColor,
                            ),
                          ],
                        );
                      }).toList(),
                      barTouchData: BarTouchData(
                        enabled: true,
                        allowTouchBarBackDraw: true,
                        handleBuiltInTouches: false,
                        touchCallback: (event, response) {
                          final hit = response?.spot;
                          if (event is FlTapUpEvent && hit != null) {
                            widget.onSelect(periods[hit.touchedBarGroupIndex]);
                          }
                        },
                      ),
                    ),
                    duration: Duration.zero,
                  ),
                  if (periods.isNotEmpty)
                    Positioned.fill(
                      bottom: axisHeight,
                      child: IgnorePointer(
                        child: LayoutBuilder(builder: (context, bounds) {
                          final slotWidth = bounds.maxWidth / periods.length;
                          return Stack(children: [
                            for (final (index, item) in periods.indexed)
                              if (item.total > 0)
                                Positioned(
                                  left: index * slotWidth + 2,
                                  width: math.max(0, slotWidth - 4),
                                  top: 0,
                                  bottom: bounds.maxHeight *
                                          (item.total * animValue / maxY) +
                                      4,
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                          widget.compactMoney(item.total),
                                          maxLines: 1,
                                          softWrap: false,
                                          style: TextStyle(
                                              color: AppColors.textSecondary(
                                                  context),
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800)),
                                    ),
                                  ),
                                ),
                          ]);
                        }),
                      ),
                    ),
                ]);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final bool isLine;

  const _LegendItem({
    required this.color,
    required this.label,
    this.isLine = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isLine)
          Container(
            width: 14,
            height: 2.5,
            color: color,
          )
        else
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
        const SizedBox(width: 5),
        Text(
          label,
          style: AppTextStyles.bodySecondary(context).copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _PeriodDetailCard extends StatelessWidget {
  final List<_BudgetPeriodData> periods;
  final double limitAmount;
  final String Function(double value) money;
  final String Function(DateTime date) monthLabel;
  final void Function(_BudgetPeriodData item) onPeriodTap;

  const _PeriodDetailCard({
    required this.periods,
    required this.limitAmount,
    required this.money,
    required this.monthLabel,
    required this.onPeriodTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.border(context),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.periodDetail,
            style: AppTextStyles.sectionTitle(context).copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          ...periods.map((item) {
            return _PeriodDetailItem(
              item: item,
              limitAmount: limitAmount,
              money: money,
              monthLabel: monthLabel,
              onTap: () => onPeriodTap(item),
            );
          }),
        ],
      ),
    );
  }
}

class _PeriodDetailItem extends StatelessWidget {
  final _BudgetPeriodData item;
  final double limitAmount;
  final String Function(double value) money;
  final String Function(DateTime date) monthLabel;
  final VoidCallback onTap;

  const _PeriodDetailItem({
    required this.item,
    required this.limitAmount,
    required this.money,
    required this.monthLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final color = item.isOverLimit ? AppColors.expense : AppColors.primaryBlue;
    final remaining = limitAmount - item.total;
    final percentText = limitAmount <= 0
        ? '0%'
        : '${((item.total / limitAmount) * 100).toStringAsFixed(0)}%';

    const radius = Radius.circular(16);

    return Material(
      color: Colors.transparent,
      borderRadius: const BorderRadius.all(radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: const BorderRadius.all(radius),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: item.isCurrent
                ? AppColors.primaryBlue.withValues(alpha: 0.10)
                : AppColors.surface(context).withValues(
                    alpha: AppColors.isDark(context) ? 0.72 : 0.92,
                  ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: item.isCurrent
                  ? AppColors.primaryBlue.withValues(alpha: 0.42)
                  : item.isOverLimit
                      ? AppColors.expense.withValues(alpha: 0.35)
                      : AppColors.innerBorder(context),
              width: item.isCurrent ? 1.2 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: AppColors.isDark(context) ? 0.10 : 0.03,
                ),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 4,
                  decoration: BoxDecoration(
                    color: item.isOverLimit
                        ? AppColors.expense
                        : item.isCurrent
                            ? AppColors.primaryBlue
                            : AppColors.income,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      bottomLeft: Radius.circular(16),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            if (item.isCurrent) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryBlue,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  l10n.currentPeriod,
                                  maxLines: 1,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w900,
                                    height: 1,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Text(
                              item.label ?? monthLabel(item.date),
                              maxLines: 1,
                              softWrap: false,
                              style: AppTextStyles.cardTitle(context).copyWith(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                height: 1,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    money(item.total),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      color: item.isOverLimit
                                          ? AppColors.expense
                                          : AppColors.textPrimary(context),
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                      height: 1.05,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    percentText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.right,
                                    style:
                                        AppTextStyles.caption(context).copyWith(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      height: 1,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.textSecondary(context),
                              size: 18,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: item.percent,
                            minHeight: 6,
                            backgroundColor: AppColors.card(context),
                            valueColor: AlwaysStoppedAnimation<Color>(color),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  if (item.isOverLimit) ...[
                                    const Icon(
                                      Icons.warning_amber_rounded,
                                      color: AppColors.expense,
                                      size: 15,
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        l10n.overBudgetWarning,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: AppColors.expense,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ] else ...[
                                    Expanded(
                                      child: Text(
                                        l10n.remainingLabel(money(
                                            remaining < 0 ? 0 : remaining)),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style:
                                            AppTextStyles.bodySecondary(context)
                                                .copyWith(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                l10n.budgetLimitLabel(money(limitAmount)),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.right,
                                style: AppTextStyles.bodySecondary(context)
                                    .copyWith(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BudgetPeriodData {
  final DateTime date;
  final DateTime endDate;
  final double total;
  final bool isCurrent;
  final bool isOverLimit;
  final double percent;
  final String? label;
  final String? shortLabel;

  const _BudgetPeriodData({
    required this.date,
    required this.endDate,
    required this.total,
    required this.isCurrent,
    required this.isOverLimit,
    required this.percent,
    this.label,
    this.shortLabel,
  });
}
