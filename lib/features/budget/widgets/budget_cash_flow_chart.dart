import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/localization_extension.dart';
import '../services/budget_cash_flow_series.dart';

class BudgetCashFlowChart extends StatefulWidget {
  const BudgetCashFlowChart(
      {super.key,
      required this.series,
      required this.periodLabel,
      required this.color,
      required this.money,
      required this.compactMoney});

  final BudgetCashFlowSeries series;
  final String periodLabel;
  final Color color;
  final String Function(double) money;
  final String Function(double) compactMoney;

  @override
  State<BudgetCashFlowChart> createState() => _BudgetCashFlowChartState();
}

class _BudgetCashFlowChartState extends State<BudgetCashFlowChart> {
  DateTime? _selectedTime;
  double? _dragX;

  void _selectAt(double dx, double width, {required bool dragging}) {
    final points = widget.series.points;
    if (width <= 0 || points.isEmpty) return;
    final x = (dx / width).clamp(0.0, 1.0) * (points.length - 1);
    final time = points[x.round()].time;
    final dragX = dragging ? x : null;
    if (_selectedTime == time && _dragX == dragX) return;
    setState(() {
      _selectedTime = time;
      _dragX = dragX;
    });
  }

  void _endDrag() {
    if (_dragX != null) setState(() => _dragX = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final points = widget.series.points;
    final locale = Localizations.localeOf(context).toString();
    final timeFormat = switch (widget.series.unit) {
      BudgetTimeUnit.hour => DateFormat.Hm(locale),
      BudgetTimeUnit.day => DateFormat.Md(locale),
      BudgetTimeUnit.month => DateFormat.yM(locale),
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: AppColors.card(context),
          border: Border.all(color: AppColors.border(context)),
          borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        OverflowBar(
            alignment: MainAxisAlignment.spaceBetween,
            spacing: 8,
            overflowSpacing: 4,
            children: [
              Text(l10n.budgetCashFlowChartTitle,
                  style: AppTextStyles.sectionTitle(context)
                      .copyWith(fontSize: 16)),
              Text(widget.periodLabel,
                  style: AppTextStyles.caption(context).copyWith(
                      color: widget.color, fontWeight: FontWeight.w800)),
            ]),
        const SizedBox(height: 10),
        if (points.isEmpty)
          Text(l10n.budgetInactiveInPeriod,
              style: AppTextStyles.bodySecondary(context))
        else ...[
          Wrap(spacing: 18, runSpacing: 4, children: [
            _legendItem(context, l10n.expense, AppColors.expense),
            _legendItem(context, l10n.income, AppColors.income),
          ]),
          const SizedBox(height: 8),
          _plot(context, timeFormat),
        ]
      ]),
    );
  }

  Widget _legendItem(BuildContext context, String label, Color color) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
          width: 26,
          height: 3,
          decoration: BoxDecoration(
              color: color, borderRadius: BorderRadius.circular(2))),
      const SizedBox(width: 6),
      Text(label, style: AppTextStyles.caption(context)),
    ]);
  }

  Widget _plot(BuildContext context, DateFormat timeFormat) {
    final l10n = context.l10n;
    final points = widget.series.points;
    final minY = points.fold<double>(
        0, (low, p) => math.min(low, math.min(p.income, p.expense)));
    final maxY = points.fold<double>(
        0, (high, p) => math.max(high, math.max(p.income, p.expense)));
    final span = maxY == minY ? 1.0 : maxY - minY;
    const hidden = AxisTitles(sideTitles: SideTitles(showTitles: false));
    LineChartBarData line(
            Color lineColor, double Function(BudgetCashFlowPoint) amount) =>
        LineChartBarData(
          spots: [
            for (var i = 0; i < points.length; i++)
              FlSpot(i.toDouble(), amount(points[i]))
          ],
          color: lineColor,
          barWidth: 2.5,
          dotData: FlDotData(
              checkToShowDot: (spot, bar) =>
                  points.length <= 12 || spot == bar.spots.last,
              getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                  radius: 3,
                  color: AppColors.card(context),
                  strokeWidth: 2,
                  strokeColor: lineColor)),
          belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    lineColor.withValues(alpha: 0.22),
                    lineColor.withValues(alpha: 0.02)
                  ])),
        );
    final bars = [
      line(AppColors.income, (p) => p.income),
      line(AppColors.expense, (p) => p.expense),
    ];
    final index = points.indexWhere((p) => p.time == _selectedTime);
    final selected = index < 0 ? points.length - 1 : index;
    final point = points[selected];
    final interval = span / 3;
    final axisStyle = AppTextStyles.caption(context).copyWith(fontSize: 10);
    final ruler = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    var labelWidth = 0.0;
    final lowTick = ((minY - span * 0.04) / interval).ceil();
    final highTick = ((maxY + span * 0.08) / interval).floor();
    for (var tick = lowTick; tick <= highTick; tick++) {
      if (minY == maxY && tick != 0) continue;
      ruler.text = TextSpan(
          text: widget.compactMoney(tick * interval), style: axisStyle);
      ruler.layout();
      labelWidth = math.max(labelWidth, ruler.width);
    }
    ruler.dispose();
    const axisLabelGap = 12.0;
    final axisWidth = labelWidth.ceilToDouble() + axisLabelGap;
    final detailStyle =
        AppTextStyles.caption(context).copyWith(fontWeight: FontWeight.w700);
    final guideX =
        (_dragX ?? selected.toDouble()).clamp(0.0, points.length - 1.0);
    final fraction = points.length == 1 ? 0.5 : guideX / (points.length - 1);
    Widget amountRow(double amount, Color color) => Text(
          '\u25cf  ${widget.compactMoney(amount)}',
          style: detailStyle.copyWith(color: color),
        );
    return Column(children: [
      Padding(
        padding: EdgeInsets.only(left: axisWidth),
        child: Align(
          alignment: Alignment(2 * fraction - 1, 0),
          child: Semantics(
            label:
                '${timeFormat.format(point.time)}, ${l10n.income}: ${widget.money(point.income)}, ${l10n.expense}: ${widget.money(point.expense)}',
            excludeSemantics: true,
            child: Container(
              key: const ValueKey('cashFlowCallout'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.surface(context),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  amountRow(point.income, AppColors.income),
                  amountRow(point.expense, AppColors.expense),
                ],
              ),
            ),
          ),
        ),
      ),
      SizedBox(
          height: 160,
          child: Stack(fit: StackFit.expand, children: [
            IgnorePointer(
                child: LineChart(
                    LineChartData(
                      minX: points.length == 1 ? -0.5 : 0,
                      maxX: points.length == 1
                          ? 0.5
                          : (points.length - 1).toDouble(),
                      minY: minY - span * 0.04,
                      maxY: maxY + span * 0.08,
                      gridData: FlGridData(
                          drawVerticalLine: false,
                          horizontalInterval: span / 3,
                          getDrawingHorizontalLine: (_) => FlLine(
                              color: AppColors.border(context),
                              strokeWidth: 1,
                              dashArray: [4, 4])),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                          topTitles: hidden,
                          rightTitles: hidden,
                          bottomTitles: hidden,
                          leftTitles: AxisTitles(
                              sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: axisWidth,
                                  interval: span / 3,
                                  minIncluded: false,
                                  maxIncluded: false,
                                  getTitlesWidget: (value, meta) => maxY ==
                                              minY &&
                                          value != 0
                                      ? const SizedBox.shrink()
                                      : Padding(
                                          padding: const EdgeInsets.only(
                                              right: axisLabelGap),
                                          child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              alignment: Alignment.centerRight,
                                              child: Text(
                                                  widget.compactMoney(value),
                                                  style: axisStyle)))))),
                      extraLinesData: ExtraLinesData(verticalLines: [
                        VerticalLine(
                            x: guideX,
                            color: AppColors.textSecondary(context),
                            strokeWidth: 1,
                            dashArray: [4, 3]),
                      ], horizontalLines: [
                        HorizontalLine(
                            y: 0,
                            color: AppColors.textSecondary(context)
                                .withValues(alpha: 0.55),
                            strokeWidth: 1)
                      ]),
                      lineBarsData: bars,
                      lineTouchData: const LineTouchData(enabled: false),
                    ),
                    duration: Duration.zero)),
            Positioned.fill(
                left: axisWidth,
                child: LayoutBuilder(
                  builder: (context, bounds) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (event) => _selectAt(
                        event.localPosition.dx, bounds.maxWidth,
                        dragging: false),
                    onHorizontalDragStart: (event) => _selectAt(
                        event.localPosition.dx, bounds.maxWidth,
                        dragging: true),
                    onHorizontalDragUpdate: (event) => _selectAt(
                        event.localPosition.dx, bounds.maxWidth,
                        dragging: true),
                    onHorizontalDragEnd: (_) => _endDrag(),
                    onHorizontalDragCancel: _endDrag,
                  ),
                )),
          ])),
      Padding(
          padding: EdgeInsets.only(left: axisWidth, top: 4),
          child: Row(
              mainAxisAlignment: points.length == 1
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.spaceBetween,
              children: [
                Text(timeFormat.format(points.first.time),
                    style: AppTextStyles.caption(context)),
                if (points.length >= 5)
                  Text(timeFormat.format(points[(points.length - 1) ~/ 2].time),
                      style: AppTextStyles.caption(context)),
                if (points.length > 1)
                  Text(timeFormat.format(points.last.time),
                      style: AppTextStyles.caption(context)),
              ])),
    ]);
  }
}
