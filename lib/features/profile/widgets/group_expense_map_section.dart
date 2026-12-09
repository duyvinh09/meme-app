import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/extensions/localization_extension.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/group_expense_badge.dart';
import '../../../data/models/transaction_model.dart';
import '../../../data/repositories/transaction_repository.dart';
import '../models/group_expense_timeline.dart';
import 'group_expense_playback_map.dart';

typedef _ExpensePeriod = ({int? year, int? month});

const _ExpensePeriod _allTime = (year: null, month: null);

class GroupExpenseMapSection extends StatefulWidget {
  const GroupExpenseMapSection({
    super.key,
    required this.groupId,
    required this.currency,
  });

  final String groupId;
  final String currency;

  @override
  State<GroupExpenseMapSection> createState() => _GroupExpenseMapSectionState();
}

class _GroupExpenseMapSectionState extends State<GroupExpenseMapSection> {
  late Stream<List<TransactionModel>> _transactions = _openTransactions();

  Stream<List<TransactionModel>> _openTransactions() => context
      .read<TransactionRepository>()
      .streamGroupTransactions(widget.groupId);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(
                  start: 5, end: 5, bottom: 10),
              child: Text(l10n.groupExpenseMapTitle,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800)),
            ),
            StreamBuilder<List<TransactionModel>>(
              stream: _transactions,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const SizedBox(
                      height: 160,
                      child: Center(child: CircularProgressIndicator()));
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(l10n.groupExpenseMapLoadError,
                              textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: () => setState(
                                () => _transactions = _openTransactions()),
                            child: Text(l10n.groupExpenseMapRetry),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const SizedBox(
                      height: 160,
                      child: Center(child: CircularProgressIndicator()));
                }
                return _GroupExpensePlayback(
                  transactions: snapshot.data!,
                  currency: widget.currency,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupExpensePlayback extends StatefulWidget {
  const _GroupExpensePlayback({
    required this.transactions,
    required this.currency,
  });

  final List<TransactionModel> transactions;
  final String currency;

  @override
  State<_GroupExpensePlayback> createState() => _GroupExpensePlaybackState();
}

class _GroupExpensePlaybackState extends State<_GroupExpensePlayback>
    with SingleTickerProviderStateMixin {
  static const _stepInterval = Duration(milliseconds: 460);

  late final AnimationController _transition = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 440),
    value: 1,
  );
  late final AppLifecycleListener _lifecycle;
  late Map<DateTime, List<TransactionModel>> _months;
  late _ExpensePeriod _period;
  late GroupExpenseTimeline _timeline;
  late GroupExpenseFrame _frame;
  int? _areaIndex;
  int _cameraRequest = 0;
  Timer? _timer;
  int _step = 0;
  double _counterStart = 0;
  bool _animateStep = false;
  bool _animateSegment = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onInactive: _pause);
    _months = GroupExpenseTimeline.expensesByMonth(widget.transactions);
    _openPeriod(_latestPeriod);
  }

  @override
  void didUpdateWidget(covariant _GroupExpensePlayback oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.transactions, widget.transactions)) return;
    _months = GroupExpenseTimeline.expensesByMonth(widget.transactions);
    final expenses = _expensesFor(_period);
    if (expenses.isEmpty && _period != _allTime) {
      _openPeriod(_latestPeriod);
      return;
    }
    final viewingFullPeriod = _step == _timeline.length && !_isPlaying;
    final currentId = _frame.transaction?.id;
    final areaIndex = _areaIndex;
    final areaAnchor =
        areaIndex == null ? null : _timeline.areas[areaIndex].positions.first;
    _timeline = GroupExpenseTimeline(expenses);
    final currentIndex =
        _timeline.transactions.indexWhere((tx) => tx.id == currentId);
    _step = viewingFullPeriod
        ? _timeline.length
        : currentIndex < 0
            ? _step.clamp(0, _timeline.length)
            : currentIndex + 1;
    _setFrameWithoutAnimation();
    _areaIndex = _timeline.areaIndexOf(areaAnchor) ??
        (areaIndex == null ? null : _frameArea);
    if (_step == _timeline.length) _cancelTimer();
  }

  _ExpensePeriod get _latestPeriod {
    final latest = _months.keys.fold<DateTime?>(
      null,
      (latest, month) =>
          latest == null || month.isAfter(latest) ? month : latest,
    );
    return (year: latest?.year, month: latest?.month);
  }

  Iterable<TransactionModel> _expensesFor(_ExpensePeriod period) {
    final year = period.year;
    final month = period.month;
    if (year == null) return _months.values.expand((expenses) => expenses);
    if (month != null) return _months[DateTime(year, month)] ?? const [];
    return _months.entries
        .where((entry) => entry.key.year == year)
        .expand((entry) => entry.value);
  }

  int? get _frameArea {
    if (_frame.path.isNotEmpty) return _timeline.areaIndexOf(_frame.path.last);
    return _timeline.areas.isEmpty ? null : 0;
  }

  void _openPeriod(_ExpensePeriod period) {
    _cancelTimer();
    _period = period;
    _timeline = GroupExpenseTimeline(_expensesFor(period));
    _step = _timeline.length;
    _setFrameWithoutAnimation();
    _areaIndex = _frameArea;
    _cameraRequest++;
  }

  void _setFrameWithoutAnimation() {
    _frame = _timeline.frameAt(_step);
    _counterStart = _frame.total;
    _animateStep = false;
    _animateSegment = false;
    _transition.stop();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _cancelTimer();
    _transition.dispose();
    super.dispose();
  }

  bool get _isPlaying => _timer != null;

  double get _displayedTotal =>
      _counterStart +
      (_frame.total - _counterStart) *
          Curves.easeOutCubic.transform(_transition.value);

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _pause() {
    if (_isPlaying) setState(_cancelTimer);
  }

  void _togglePlayback() {
    if (_isPlaying) {
      _pause();
      return;
    }
    if (_step == _timeline.length) _goTo(0, animate: false);
    setState(() {
      _areaIndex = _frameArea;
      _cameraRequest++;
      _timer = Timer.periodic(_stepInterval, (_) {
        _goTo(_step + 1);
      });
    });
  }

  void _seek(double value) {
    _pause();
    _goTo(value.round(), animate: false);
  }

  void _stepBy(int difference) {
    _pause();
    _goTo(_step + difference);
  }

  void _goTo(int value, {bool animate = true}) {
    final target = value.clamp(0, _timeline.length);
    if (target == _step) return;
    final next = _timeline.frameAt(target);
    final shouldAnimate = animate && !MediaQuery.disableAnimationsOf(context);
    final advances = target == _step + 1;
    setState(() {
      _counterStart = shouldAnimate ? _displayedTotal : next.total;
      _animateStep = shouldAnimate && advances;
      _animateSegment = _animateStep && next.path.length > _frame.path.length;
      _frame = next;
      _step = target;
      _areaIndex = _frameArea;
      if (target == _timeline.length) _cancelTimer();
    });
    if (shouldAnimate) {
      unawaited(_transition.forward(from: 0));
    } else {
      _transition.stop();
    }
  }

  String _money(double amount) => AppCurrencyFormatter.formatFromVnd(
        amountVnd: amount,
        currency: widget.currency,
      );

  String _periodLabel(_ExpensePeriod period) {
    final year = period.year;
    final month = period.month;
    if (year == null) return context.l10n.groupExpenseMapAllTime;
    if (month == null) return context.l10n.groupExpenseMapYear(year);
    return DateFormat.yMMM(Localizations.localeOf(context).toLanguageTag())
        .format(DateTime(year, month));
  }

  Future<void> _pickPeriod() async {
    _pause();
    final monthsByYear = <int, List<int>>{};
    for (final date in _months.keys) {
      (monthsByYear[date.year] ??= []).add(date.month);
    }
    final years = monthsByYear.keys.toList()..sort((a, b) => b.compareTo(a));
    final periods = <_ExpensePeriod>[
      _allTime,
      for (final year in years) ...[
        (year: year, month: null),
        for (final month in monthsByYear[year]!..sort((a, b) => b.compareTo(a)))
          (year: year, month: month),
      ],
    ];
    final selected = await _showPicker(
      title: context.l10n.groupExpenseMapPeriod,
      selectedIndex: periods.indexOf(_period),
      labels: [
        for (final period in periods)
          _MapPickerOption(_periodLabel(period), nested: period.month != null),
      ],
    );
    if (!mounted || selected == null) return;
    final period = periods[selected];
    if (period != _period && _expensesFor(period).isNotEmpty) {
      setState(() => _openPeriod(period));
    }
  }

  Future<void> _pickArea() async {
    _pause();
    final l10n = context.l10n;
    final period = _period;
    final areas = _timeline.areas;
    final selected = await _showPicker(
      title: l10n.groupExpenseMapChooseArea,
      selectedIndex: (_areaIndex ?? -1) + 1,
      labels: [
        _MapPickerOption(l10n.groupExpenseMapAllAreas),
        for (final (index, area) in areas.indexed)
          _MapPickerOption(
            area.samplePlace.isEmpty
                ? l10n.groupExpenseMapAreaNumber(index + 1)
                : area.samplePlace,
            subtitle:
                l10n.groupExpenseMapAreaSummary(area.count, _money(area.total)),
          ),
      ],
    );
    if (!mounted || selected == null || _period != period) return;
    final areaIndex = selected == 0
        ? null
        : _timeline.areaIndexOf(areas[selected - 1].positions.first);
    if (selected != 0 && areaIndex == null) return;
    setState(() {
      _step = _timeline.length;
      _setFrameWithoutAnimation();
      _areaIndex = areaIndex;
      _cameraRequest++;
    });
  }

  Future<int?> _showPicker({
    required String title,
    required int selectedIndex,
    required List<_MapPickerOption> labels,
  }) =>
      showModalBottomSheet<int>(
        context: context,
        backgroundColor: AppColors.card(context),
        showDragHandle: true,
        builder: (context) => SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child:
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: labels.length,
                  itemBuilder: (context, index) {
                    final label = labels[index];
                    return ListTile(
                      contentPadding: EdgeInsetsDirectional.only(
                        start: label.nested ? 32 : 16,
                        end: 16,
                      ),
                      title: Text(label.title),
                      subtitle:
                          label.subtitle == null ? null : Text(label.subtitle!),
                      selected: index == selectedIndex,
                      trailing: index == selectedIndex
                          ? const Icon(Icons.check_rounded)
                          : null,
                      onTap: () => Navigator.of(context).pop(index),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (_timeline.length == 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(context.l10n.groupExpenseMapEmpty,
              textAlign: TextAlign.center),
        ),
      );
    }
    final selectedArea =
        _areaIndex == null ? null : _timeline.areas[_areaIndex!];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSummary(context),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) => SizedBox(
            height: _timeline.allPositions.isEmpty
                ? 190
                : (constraints.maxWidth * 1.02).clamp(280.0, 430.0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: ColoredBox(
                color: AppColors.surface(context),
                child: GroupExpensePlaybackMap(
                  timeline: _timeline,
                  frame: _frame,
                  transition: _transition,
                  animateStep: _animateStep,
                  animateSegment: _animateSegment,
                  currency: widget.currency,
                  areaIndex: _areaIndex,
                  cameraRequest: _cameraRequest,
                ),
              ),
            ),
          ),
        ),
        if (_timeline.areas.length > 1)
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: _pickArea,
                icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
                iconAlignment: IconAlignment.end,
                label: Text(
                  _areaIndex == null
                      ? context.l10n.groupExpenseMapAllAreas
                      : context.l10n.groupExpenseMapAreaNumber(_areaIndex! + 1),
                ),
              ),
              if (selectedArea != null)
                Text(
                  context.l10n.groupExpenseMapAreaSummary(
                    selectedArea.count,
                    _money(selectedArea.total),
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
          ),
        const SizedBox(height: 6),
        _buildControls(context),
      ],
    );
  }

  Widget _buildSummary(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedBuilder(
                animation: _transition,
                builder: (context, child) => Semantics(
                  label: '${l10n.groupExpenseMapSpent} ${_money(_frame.total)}',
                  excludeSemantics: true,
                  child: Text(
                    _money(_displayedTotal),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              Text(
                '$_step/${_timeline.length}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppColors.textSecondary(context),
                ),
                semanticsLabel:
                    l10n.groupExpenseMapProgress(_step, _timeline.length),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Semantics(
            label: l10n.groupExpenseMapPeriod,
            child: TextButton.icon(
              onPressed: _pickPeriod,
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
              iconAlignment: IconAlignment.end,
              label: Text(_periodLabel(_period)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildControls(BuildContext context) {
    final l10n = context.l10n;
    final playing = _isPlaying;
    final atEnd = _step == _timeline.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Slider(
          activeColor: AppColors.expenseDark,
          value: _step.toDouble(),
          max: _timeline.length.toDouble(),
          semanticFormatterCallback: (value) =>
              l10n.groupExpenseMapProgress(value.round(), _timeline.length),
          onChangeStart: (_) => _pause(),
          onChanged: _seek,
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              tooltip: l10n.groupExpenseMapPrevious,
              onPressed: _step > 0 ? () => _stepBy(-1) : null,
              icon: const Icon(Icons.skip_previous_rounded),
            ),
            IconButton.filled(
              tooltip: playing
                  ? l10n.groupExpenseMapPause
                  : atEnd
                      ? l10n.groupExpenseMapReplay
                      : l10n.groupExpenseMapPlay,
              onPressed: _togglePlayback,
              icon: Icon(playing
                  ? Icons.pause_rounded
                  : atEnd
                      ? Icons.replay_rounded
                      : Icons.play_arrow_rounded),
            ),
            IconButton(
              tooltip: l10n.groupExpenseMapNext,
              onPressed: atEnd ? null : () => _stepBy(1),
              icon: const Icon(Icons.skip_next_rounded),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _ExpenseStepSummary(
          frame: _frame,
          formattedAmount: _frame.transaction == null
              ? null
              : _money(_frame.transaction!.amount),
        ),
      ],
    );
  }
}

class _MapPickerOption {
  const _MapPickerOption(this.title, {this.subtitle, this.nested = false});

  final String title;
  final String? subtitle;
  final bool nested;
}

class _ExpenseStepSummary extends StatelessWidget {
  const _ExpenseStepSummary(
      {required this.frame, required this.formattedAmount});

  final GroupExpenseFrame frame;
  final String? formattedAmount;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final transaction = frame.transaction;
    final theme = Theme.of(context);
    final locationName = transaction?.locationName.trim() ?? '';
    final place = frame.activeLocation == null
        ? l10n.groupExpenseMapUnlocatedStep
        : locationName.isEmpty
            ? l10n.groupExpenseMapPinnedStep
            : locationName;
    final transactionDate = transaction == null
        ? null
        : DateFormat.yMd(
            Localizations.localeOf(context).toLanguageTag(),
          ).add_Hm().format(transaction.createdAt.toLocal());
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              transaction == null ? l10n.groupExpenseMapReady : place,
              style: theme.textTheme.titleSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 3),
            Text(
              transaction == null
                  ? l10n.groupExpenseMapSubtitle
                  : '${groupExpenseCategoryName(context, transaction)} · −$formattedAmount · $transactionDate',
              style: theme.textTheme.bodySmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (transaction != null) ...[
              const SizedBox(height: 6),
              GroupExpenseBadge(groupName: transaction.groupName),
            ],
          ],
        ),
      ),
    );
  }
}
