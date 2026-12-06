import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_durations.dart';
import '../../../core/constants/app_icon_registry.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/utils/budget_name_localizer.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/money_input_formatter.dart';
import '../../../core/widgets/receipt_reveal.dart';
import '../../../core/extensions/localization_extension.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../home/widgets/home_header_backdrop.dart';
import '../../profile/controllers/profile_controller.dart';
import '../controllers/budget_controller.dart';
import '../services/budget_cycle_helper.dart';
import '../services/budget_save_error_message.dart';
import '../widgets/budget_progress_row.dart';
import 'budget_history_screen.dart';

class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key, this.isActive = true});
  final bool isActive;

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen>
    with TickerProviderStateMixin {
  static const _fillDuration = Duration(milliseconds: 420);
  late final _topicFill =
      AnimationController(vsync: this, duration: _fillDuration);
  late final _overviewFill =
      AnimationController(vsync: this, duration: _fillDuration);
  bool _entryPending = true;

  @override
  void didUpdateWidget(BudgetScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _entryPending = true;
      _topicFill.reset();
      _overviewFill.reset();
    }
  }

  void _playFill(AnimationController fill) {
    if (MediaQuery.disableAnimationsOf(context)) {
      fill.value = 1;
    } else {
      fill.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _topicFill.dispose();
    _overviewFill.dispose();
    super.dispose();
  }

  final _scroll = ScrollController();
  static const _headerHeight = 72.0;
  bool loaded = false;
  bool isOverviewExpanded = false;
  bool _themesExpanded = true;
  String? _openThemeId;
  bool _deleteDialogOpen = false;
  static const List<Color> _colorOptions = [
    AppColors.primaryBlue,
    AppColors.income,
    AppColors.expense,
    AppColors.warning,
    AppColors.primaryPurple,
    Color(0xFF5E5CE6),
    AppColors.primaryPink,
    Color(0xFF1CC5C0),
    Color(0xFFF6D32D),
    Color(0xFFA1A1AA),
  ];
  static const List<IconData> _iconOptions = [
    Icons.account_balance_wallet_rounded,
    Icons.shopping_cart_rounded,
    Icons.shopping_bag_rounded,
    Icons.home_rounded,
    Icons.directions_car_rounded,
    Icons.restaurant_rounded,
    Icons.theater_comedy_rounded,
    Icons.favorite_rounded,
    Icons.school_rounded,
    Icons.work_rounded,
    Icons.flight_rounded,
    Icons.card_giftcard_rounded,
    Icons.sports_esports_rounded,
    Icons.checkroom_rounded,
    Icons.medication_rounded,
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _topicFill.value = 1;
      _overviewFill.value = 1;
    }

    if (!loaded) {
      final uid = context.read<AuthController>().user?.uid;

      if (uid != null) {
        context.read<BudgetController>().load(uid);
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

  Future<void> _confirmDeleteBudget({
    required String uid,
    required String budgetId,
    required String budgetName,
  }) async {
    if (!mounted || _deleteDialogOpen) return;

    final l10n = context.l10n;
    _deleteDialogOpen = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        constraints: const BoxConstraints(maxWidth: 340),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        backgroundColor: AppColors.card(dialogContext),
        titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
        contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
        actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        title: Text(l10n.deleteBudgetQuestion),
        content: Text(l10n.deleteBudgetWarning(budgetName)),
        scrollable: true,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.expense),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    ).whenComplete(() => _deleteDialogOpen = false);

    if (ok != true) return;
    if (!mounted) return;

    try {
      await context.read<BudgetController>().deleteBudget(
            uid: uid,
            budgetId: budgetId,
          );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: AppDurations.snackBar,
          content: Text(l10n.budgetDeleted(budgetName)),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: AppDurations.snackBar,
          content: Text(context.l10n.cannotDeleteBudget(e.toString())),
        ),
      );
    }
  }

  double _parseMoneyInput({
    required String raw,
    required String currency,
  }) {
    final cleaned = currency == 'USD'
        ? raw.replaceAll(',', '').replaceAll(RegExp(r'[^0-9.]'), '')
        : raw.replaceAll(RegExp(r'[^0-9]'), '');
    return double.tryParse(cleaned) ?? 0;
  }

  String _formatAmountForInput({
    required double amountVnd,
    required String currency,
  }) {
    final normalizedCurrency = AppCurrencyFormatter.normalizeCurrency(currency);
    final displayAmount = AppCurrencyFormatter.fromVnd(
      amountVnd: amountVnd,
      currency: normalizedCurrency,
    );

    if (normalizedCurrency == 'USD') {
      final usdPattern = NumberFormat('#,##0.##', 'en_US');
      return usdPattern.format(displayAmount);
    }

    return NumberFormat.decimalPattern('vi_VN').format(displayAmount.round());
  }

  String _periodLabel(BuildContext context, String value) {
    switch (value) {
      case 'daily':
        return context.l10n.daily;
      case 'weekly':
        return context.l10n.weekly;
      case 'biweekly':
        return context.l10n.biweekly;
      case 'monthly':
        return context.l10n.monthly;
      case 'yearly':
        return context.l10n.yearly;
      case 'custom':
        return context.l10n.custom;
      default:
        return context.l10n.monthly;
    }
  }

  String _budgetTypeLabel(BuildContext context, String value) {
    return value == 'category' ? context.l10n.category : context.l10n.total;
  }

  Future<void> _showEditBudgetDialog({
    required String uid,
    required String budgetId,
    required String currentName,
    required double currentLimitAmountVnd,
    required int currentIconCodePoint,
    required String currentColorHex,
    required String currentPeriod,
    required String currentBudgetType,
    DateTime? currentStartDate,
    DateTime? currentEndDate,
    String? currentCategoryKey,
  }) async {
    if (!mounted) return;
    final l10n = context.l10n;
    final currency = context.read<ProfileController>().currency;
    final nameController = TextEditingController(text: currentName);
    final amountController = TextEditingController(
      text: _formatAmountForInput(
        amountVnd: currentLimitAmountVnd,
        currency: currency,
      ),
    );
    Color selectedColor = _parseHexColor(currentColorHex);
    IconData selectedIcon = _budgetIcon(currentIconCodePoint);
    String selectedPeriod = currentPeriod;
    String selectedBudgetType = currentBudgetType;

    final updated = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            final initialColor = _parseHexColor(currentColorHex);
            final rawName = nameController.text.trim();
            final rawAmount = amountController.text.trim();
            final parsedInputAmount = _parseMoneyInput(
              raw: rawAmount,
              currency: currency,
            );
            final parsedAmountVnd = AppCurrencyFormatter.toVnd(
              inputAmount: parsedInputAmount,
              currency: currency,
            );
            final hasChanged = rawName != currentName.trim() ||
                (parsedAmountVnd - currentLimitAmountVnd).abs() >= 1 ||
                selectedIcon.codePoint != currentIconCodePoint ||
                selectedPeriod != currentPeriod ||
                selectedBudgetType != currentBudgetType ||
                selectedColor.toARGB32() != initialColor.toARGB32();
            final canSubmit =
                rawName.isNotEmpty && parsedInputAmount > 0 && hasChanged;
            final labelEmphasisColor =
                AppColors.isDark(dialogContext) ? Colors.white : Colors.black;
            final baseBorder = OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide:
                  BorderSide(color: AppColors.innerBorder(dialogContext)),
            );
            final focusedBorder = OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: selectedColor,
                width: 1.4,
              ),
            );

            InputDecoration editDecoration({
              required String label,
              String? hint,
              String? suffix,
              bool emphasizedLabel = false,
            }) {
              final labelEmphasisStyle =
                  AppTextStyles.body(dialogContext).copyWith(
                color: labelEmphasisColor,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              );
              return InputDecoration(
                labelText: label,
                hintText: hint,
                suffixText: suffix,
                floatingLabelBehavior: FloatingLabelBehavior.always,
                labelStyle: emphasizedLabel
                    ? labelEmphasisStyle
                    : AppTextStyles.body(dialogContext).copyWith(
                        color: AppColors.textPrimary(dialogContext),
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                floatingLabelStyle: emphasizedLabel
                    ? labelEmphasisStyle
                    : AppTextStyles.body(dialogContext).copyWith(
                        color: selectedColor,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                filled: true,
                fillColor: AppColors.surface(dialogContext),
                enabledBorder: baseBorder,
                border: baseBorder,
                focusedBorder: focusedBorder,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
              );
            }

            return AlertDialog(
              titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 16),
              title: Text(
                l10n.editBudget,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.pageTitle(dialogContext).copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: labelEmphasisColor,
                  height: 1.2,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => setDialogState(() {}),
                      decoration: editDecoration(
                        label: l10n.budgetNameLabel,
                        hint: l10n.budgetNameHint,
                        emphasizedLabel: true,
                      ),
                    ),
                    const SizedBox(height: 22),
                    TextField(
                      controller: amountController,
                      onChanged: (_) => setDialogState(() {}),
                      keyboardType: TextInputType.numberWithOptions(
                        decimal: currency == 'USD',
                      ),
                      inputFormatters: [
                        MoneyInputFormatter(
                          allowDecimal: currency == 'USD',
                          maxDigits: currency == 'USD' ? 7 : 12,
                        ),
                      ],
                      decoration: editDecoration(
                        label: l10n.budgetAmountLabel,
                        hint: AppCurrencyFormatter.formatInputHint(currency),
                        suffix: AppCurrencyFormatter.symbol(currency),
                        emphasizedLabel: true,
                      ),
                    ),
                    const SizedBox(height: 22),
                    DropdownButtonFormField<String>(
                      initialValue: selectedPeriod,
                      borderRadius: BorderRadius.circular(16),
                      dropdownColor: AppColors.card(dialogContext),
                      decoration: editDecoration(
                        label: l10n.period,
                        emphasizedLabel: true,
                      ),
                      items: const [
                        'daily',
                        'weekly',
                        'biweekly',
                        'monthly',
                        'yearly',
                        'custom',
                      ].map((value) {
                        return DropdownMenuItem(
                          value: value,
                          child: Text(_periodLabel(dialogContext, value)),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        setDialogState(() => selectedPeriod = value);
                      },
                    ),
                    const SizedBox(height: 22),
                    DropdownButtonFormField<String>(
                      initialValue: selectedBudgetType,
                      borderRadius: BorderRadius.circular(16),
                      dropdownColor: AppColors.card(dialogContext),
                      decoration: editDecoration(
                        label: l10n.budgetType,
                        emphasizedLabel: true,
                      ),
                      items: const ['total', 'category'].map((value) {
                        return DropdownMenuItem(
                          value: value,
                          child: Text(_budgetTypeLabel(dialogContext, value)),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        setDialogState(() => selectedBudgetType = value);
                      },
                    ),
                    const SizedBox(height: 20),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        l10n.color,
                        style: AppTextStyles.caption(dialogContext).copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _colorOptions.map((color) {
                        final selected =
                            selectedColor.toARGB32() == color.toARGB32();
                        return GestureDetector(
                          onTap: () =>
                              setDialogState(() => selectedColor = color),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selected
                                    ? Colors.white
                                    : Colors.transparent,
                                width: 2,
                              ),
                              boxShadow: selected
                                  ? [
                                      BoxShadow(
                                        color: color.withValues(alpha: 0.25),
                                        blurRadius: 8,
                                      ),
                                    ]
                                  : null,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        l10n.icon,
                        style: AppTextStyles.caption(dialogContext).copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _iconOptions.map((icon) {
                        final selected =
                            selectedIcon.codePoint == icon.codePoint;
                        return GestureDetector(
                          onTap: () =>
                              setDialogState(() => selectedIcon = icon),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: selected
                                  ? selectedColor.withValues(alpha: 0.16)
                                  : AppColors.surface(dialogContext),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selected
                                    ? selectedColor
                                    : AppColors.innerBorder(dialogContext),
                              ),
                            ),
                            child: Icon(
                              icon,
                              size: 18,
                              color: selected
                                  ? selectedColor
                                  : AppColors.textSecondary(dialogContext),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () =>
                                Navigator.pop(dialogContext, false),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Text(l10n.cancel),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: canSubmit
                                ? () => Navigator.pop(dialogContext, true)
                                : null,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                              backgroundColor: selectedColor,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Text(l10n.update),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            );
          },
        );
      },
    );

    if (updated != true) return;
    if (!mounted) return;

    final rawName = nameController.text.trim();
    final rawAmount = amountController.text.trim();
    if (rawName.isEmpty) {
      _showSnack(l10n.pleaseEnterBudgetName);
      return;
    }
    if (rawAmount.isEmpty) {
      _showSnack(l10n.pleaseEnterBudgetAmount);
      return;
    }

    final inputAmount = _parseMoneyInput(raw: rawAmount, currency: currency);
    if (inputAmount <= 0) {
      _showSnack(l10n.budgetAmountPositive);
      return;
    }

    final amountVnd = AppCurrencyFormatter.toVnd(
      inputAmount: inputAmount,
      currency: currency,
    );

    final hasChanged = rawName != currentName.trim() ||
        (amountVnd - currentLimitAmountVnd).abs() >= 1 ||
        selectedIcon.codePoint != currentIconCodePoint ||
        selectedPeriod != currentPeriod ||
        selectedBudgetType != currentBudgetType ||
        selectedColor.toARGB32() != _parseHexColor(currentColorHex).toARGB32();
    if (!hasChanged) {
      _showSnack(l10n.budgetUnchanged);
      return;
    }

    try {
      final isEn = Localizations.localeOf(context).languageCode == 'en';
      await context.read<BudgetController>().updateBudget(
            uid: uid,
            budgetId: budgetId,
            name: rawName,
            limitAmount: amountVnd,
            iconCodePoint: selectedIcon.codePoint,
            colorHex:
                '#${selectedColor.toARGB32().toRadixString(16).substring(2).toUpperCase()}',
            period: selectedPeriod,
            budgetType: selectedBudgetType,
            startDate: currentStartDate,
            endDate: currentEndDate,
            categoryKey: currentCategoryKey,
            inputLocaleIsEnglish: isEn,
          );
      if (!mounted) return;
      _showSnack(l10n.budgetUpdated);
    } catch (e) {
      if (!mounted) return;
      final messages = context.l10n;
      _showSnack(messages.budgetSaveErrorMessage(e, fallback: messages.cannotUpdateBudget));
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: AppDurations.snackBar,
        content: Text(message),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final budget = context.watch<BudgetController>();
    if (_entryPending &&
        widget.isActive &&
        !budget.isLoading &&
        budget.budgets.isNotEmpty) {
      _entryPending = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !widget.isActive) return;
        _playFill(_topicFill);
        if (isOverviewExpanded) _playFill(_overviewFill);
      });
    }
    final currency = context.watch<ProfileController>().currency;
    final uid = context.read<AuthController>().user?.uid;

    final totalLimit = budget.budgets.fold<double>(
      0,
      (sum, item) => sum + item.limitAmount,
    );

    final totalSpent = budget.budgets.fold<double>(
      0,
      (sum, item) => sum + item.spentAmount,
    );

    final totalRemaining = totalLimit - totalSpent;

    final overviewPercent =
        totalLimit > 0 && totalSpent > 0 ? totalSpent / totalLimit : 0.0;

    final overBudgetCount = budget.budgets.where((item) {
      return item.limitAmount > 0 && item.spentAmount > item.limitAmount;
    }).length;

    final safeBudgetCount = budget.budgets.where((item) {
      return item.limitAmount > 0 && item.spentAmount <= item.limitAmount;
    }).length;

    final topBudgetItems = [...budget.budgets]
      ..sort((a, b) => b.spentAmount.compareTo(a.spentAmount));

    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            budget.isLoading
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : ListView(
                    controller: _scroll,
                    cacheExtent: 800,
                    padding: const EdgeInsets.fromLTRB(
                      14,
                      _headerHeight + 8,
                      14,
                      AppSizes.bottomNavSafePadding,
                    ),
                    children: [
                      _BudgetOverviewTheme(
                          child: _BudgetOverviewCard(
                        fill: _overviewFill,
                        userName: context.watch<ProfileController>().user?.name,
                        dateOfBirth: context
                            .watch<ProfileController>()
                            .user
                            ?.dateOfBirth,
                        totalSpentText: AppCurrencyFormatter.formatFromVnd(
                          amountVnd: totalSpent,
                          currency: currency,
                        ),
                        totalLimitText: AppCurrencyFormatter.formatFromVnd(
                          amountVnd: totalLimit,
                          currency: currency,
                        ),
                        totalRemainingText: AppCurrencyFormatter.formatFromVnd(
                          amountVnd: totalRemaining < 0 ? 0 : totalRemaining,
                          currency: currency,
                        ),
                        percent: overviewPercent,
                        budgetCount: budget.budgets.length,
                        safeBudgetCount: safeBudgetCount,
                        overBudgetCount: overBudgetCount,
                        isExpanded: isOverviewExpanded,
                        onToggleExpanded: () {
                          setState(() {
                            isOverviewExpanded = !isOverviewExpanded;
                            if (isOverviewExpanded) _playFill(_overviewFill);
                          });
                        },
                        items: topBudgetItems.take(2).map((item) {
                          final itemColor = _parseHexColor(item.colorHex);
                          final itemIcon = _budgetIcon(item.iconCodePoint);
                          final displayName = BudgetNameLocalizer.display(
                            context,
                            item.name,
                            budgetNameEn: item.nameEn,
                          );

                          final itemPercent = item.limitAmount <= 0
                              ? 0.0
                              : (item.spentAmount / item.limitAmount)
                                  .clamp(0.0, 1.0)
                                  .toDouble();

                          return _BudgetOverviewItemData(
                            title: displayName,
                            icon: itemIcon,
                            color: itemColor,
                            spentText: AppCurrencyFormatter.formatFromVnd(
                              amountVnd: item.spentAmount,
                              currency: currency,
                            ),
                            limitText: AppCurrencyFormatter.formatFromVnd(
                              amountVnd: item.limitAmount,
                              currency: currency,
                            ),
                            percent: itemPercent,
                            isOverLimit: item.limitAmount > 0 &&
                                item.spentAmount > item.limitAmount,
                            periodText: _periodLabel(context, item.period),
                          );
                        }).toList(),
                      )),
                      ...<Widget>[
                        const SizedBox(height: 14),
                        if (budget.errorMessage != null)
                          _ErrorCard(
                            message: context.l10n
                                .loadBudgetError(budget.errorMessage!),
                          )
                        else if (budget.budgets.isEmpty)
                          const _EmptyBudgetCard()
                        else ...[
                          _SectionTitle(
                            title: l10n.personalThemes,
                            expanded: _themesExpanded,
                            onTap: () => setState(() {
                              _themesExpanded = !_themesExpanded;
                              _openThemeId = null;
                            }),
                          ),
                          const SizedBox(height: 10),
                          ...budget.budgets.asMap().entries.map((entry) {
                            final item = entry.value;
                            final budgetColor = _parseHexColor(item.colorHex);
                            final budgetIcon = _budgetIcon(item.iconCodePoint);
                            final displayName = BudgetNameLocalizer.display(
                              context,
                              item.name,
                              budgetNameEn: item.nameEn,
                            );

                            final double percent = item.limitAmount <= 0
                                ? 0.0
                                : item.spentAmount / item.limitAmount;

                            final bool isOverLimit = item.limitAmount > 0 &&
                                item.spentAmount > item.limitAmount;

                            final remaining =
                                item.limitAmount - item.spentAmount;

                            final delete = uid == null
                                ? null
                                : () => _confirmDeleteBudget(
                                      uid: uid,
                                      budgetId: item.id,
                                      budgetName: displayName,
                                    );
                            final expanded =
                                _themesExpanded || _openThemeId == item.id;
                            final isLast =
                                entry.key == budget.budgets.length - 1;
                            Widget buildCard(bool joined) => _BudgetItemCard(
                                  fill: _topicFill,
                                  key: ValueKey(item.id),
                                  expanded: expanded,
                                  joined: joined,
                                  onHeaderTap: _themesExpanded
                                      ? null
                                      : () => setState(() => _openThemeId =
                                          _openThemeId == item.id
                                              ? null
                                              : item.id),
                                  isLast: isLast,
                                  title: displayName,
                                  icon: budgetIcon,
                                  color: budgetColor,
                                  percent: percent,
                                  isOverLimit: isOverLimit,
                                  remainingText:
                                      AppCurrencyFormatter.formatFromVnd(
                                    amountVnd: remaining < 0 ? 0 : remaining,
                                    currency: currency,
                                  ),
                                  limitText: AppCurrencyFormatter.formatFromVnd(
                                    amountVnd: item.limitAmount,
                                    currency: currency,
                                  ),
                                  spentText: AppCurrencyFormatter.formatFromVnd(
                                    amountVnd: item.spentAmount,
                                    currency: currency,
                                  ),
                                  periodText: _BudgetItemCard.formatPeriod(
                                    BudgetCycleHelper.getCurrentCycle(item),
                                    isVietnamese:
                                        Localizations.localeOf(context)
                                                .languageCode ==
                                            'vi',
                                  ),
                                  onAnalyze: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => BudgetHistoryScreen(
                                          budget: item,
                                          budgetName: item.name,
                                          budgetNameEn: item.nameEn,
                                          limitAmount: item.limitAmount,
                                          iconCodePoint: item.iconCodePoint,
                                          colorHex: item.colorHex,
                                        ),
                                      ),
                                    );
                                  },
                                  onEdit: uid == null
                                      ? null
                                      : () => _showEditBudgetDialog(
                                            uid: uid,
                                            budgetId: item.id,
                                            currentName: displayName,
                                            currentLimitAmountVnd:
                                                item.limitAmount,
                                            currentIconCodePoint:
                                                item.iconCodePoint,
                                            currentColorHex: item.colorHex,
                                            currentPeriod: item.period,
                                            currentBudgetType: item.budgetType,
                                            currentStartDate: item.startDate,
                                            currentEndDate: item.endDate,
                                            currentCategoryKey:
                                                item.categoryKey,
                                          ),
                                  onDelete: delete,
                                );
                            return delete == null
                                ? buildCard(false)
                                : _SwipeBudgetDelete(
                                    key: ValueKey(item.id),
                                    expanded: expanded,
                                    bottomGap: expanded || isLast ? 10 : 0,
                                    onDelete: delete,
                                    buildCard: buildCard,
                                  );
                          }),
                        ],
                      ].map((child) => Padding(
                          key: child.key == null ? null : ValueKey(child.key),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: child)),
                    ],
                  ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: HomeHeaderBackdrop(
                scroll: _scroll,
                background: AppColors.background(context),
                child: SizedBox(
                    height: _headerHeight,
                    child: const Padding(
                        padding: EdgeInsets.fromLTRB(20, 12, 20, 0),
                        child: _BudgetHeader())),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BudgetHeader extends StatelessWidget {
  const _BudgetHeader();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      children: [
        Expanded(
          child: Text(
            l10n.budgetTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.pageTitle(context),
          ),
        ),
        const SizedBox(width: 12),
        GestureDetector(
          onTap: () {
            HapticFeedback.lightImpact();
            Navigator.pushNamed(context, RouteNames.createBudget);
          },
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primaryBlue,
              border: Border.all(
                color: Colors.white.withValues(
                  alpha: AppColors.isDark(context) ? 0.14 : 0.90,
                ),
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primaryBlue.withValues(alpha: 0.32),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Icon(
              Icons.add_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
      ],
    );
  }
}

class _BudgetOverviewItemData {
  final String title;
  final IconData icon;
  final Color color;
  final String spentText;
  final String limitText;
  final double percent;
  final bool isOverLimit;
  final String periodText;

  const _BudgetOverviewItemData({
    required this.title,
    required this.icon,
    required this.color,
    required this.spentText,
    required this.limitText,
    required this.percent,
    required this.isOverLimit,
    required this.periodText,
  });
}

// The overview uses its original navy surfaces independently of the app theme.
class _BudgetOverviewTheme extends StatelessWidget {
  const _BudgetOverviewTheme({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness == Brightness.light) return child;
    return Theme(
      data: theme.copyWith(
          colorScheme: theme.colorScheme.copyWith(
        surface: const Color(0xFF141722),
        surfaceContainer: const Color(0xFF171A26),
        outlineVariant: const Color(0xFF222636),
        onSurface: Colors.white,
        onSurfaceVariant: const Color(0xFFA3A6B2),
      )),
      child: child,
    );
  }
}

class _BudgetOverviewCard extends StatelessWidget {
  final Animation<double> fill;
  final String? userName;
  final DateTime? dateOfBirth;
  final String totalSpentText;
  final String totalLimitText;
  final String totalRemainingText;
  final double percent;
  final int budgetCount;
  final int safeBudgetCount;
  final int overBudgetCount;
  final bool isExpanded;
  final VoidCallback onToggleExpanded;
  final List<_BudgetOverviewItemData> items;

  const _BudgetOverviewCard({
    required this.fill,
    this.userName,
    this.dateOfBirth,
    required this.totalSpentText,
    required this.totalLimitText,
    required this.totalRemainingText,
    required this.percent,
    required this.budgetCount,
    required this.safeBudgetCount,
    required this.overBudgetCount,
    required this.isExpanded,
    required this.onToggleExpanded,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isEnglish = Localizations.localeOf(context).languageCode == 'en';
    final now = DateTime.now();
    final validThru =
        '${now.month.toString().padLeft(2, '0')}/${(now.year % 100).toString().padLeft(2, '0')}';
    final lastFourDigits = dateOfBirth != null
        ? '${dateOfBirth!.day.toString().padLeft(2, '0')}${dateOfBirth!.month.toString().padLeft(2, '0')}'
        : '3923';

    return Column(
      // Lay out the main card on top and paint it over the receipt's edge.
      verticalDirection: VerticalDirection.up,
      children: [
        ReceiptReveal(
          expanded: isExpanded,
          background: AppColors.card(context),
          border: Color.lerp(AppColors.border(context),
              AppColors.textSecondary(context), 0.26)!,
          child: AnimatedBuilder(
              animation: fill,
              builder: (context, _) {
                final fraction = Curves.easeOutCubic.transform(fill.value);
                final shown = percent * fraction;
                return Column(
                  children: [
                    SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text(
                              '${(shown * 100).round()}%',
                              style: TextStyle(
                                color: percent >= 1.0
                                    ? AppColors.expense
                                    : AppColors.primaryBlue,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              l10n.budgetOverview,
                              textAlign: TextAlign.end,
                              style: AppTextStyles.cardTitle(context).copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        )),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: shown.clamp(0.0, 1.0).toDouble(),
                        minHeight: 6,
                        backgroundColor: AppColors.surface(context),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          percent >= 1
                              ? AppColors.expense
                              : AppColors.primaryBlue,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _OverviewMiniInfo(
                            icon: Icons.north_east_rounded,
                            text: totalLimitText,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _OverviewMiniInfo(
                            icon: Icons.spa_rounded,
                            text: totalRemainingText,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: (overBudgetCount > 0
                                    ? AppColors.expense
                                    : AppColors.income)
                                .withValues(alpha: 0.12),
                            borderRadius:
                                BorderRadius.circular(AppSizes.radiusPill),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                overBudgetCount > 0
                                    ? Icons.warning_amber_rounded
                                    : Icons.check_circle_rounded,
                                color: overBudgetCount > 0
                                    ? AppColors.expense
                                    : AppColors.income,
                                size: 15,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                overBudgetCount > 0
                                    ? '$overBudgetCount'
                                    : '$safeBudgetCount',
                                style: TextStyle(
                                  color: overBudgetCount > 0
                                      ? AppColors.expense
                                      : AppColors.income,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (items.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Divider(
                        color: AppColors.innerBorder(context),
                        height: 1,
                      ),
                      const SizedBox(height: 12),
                      Column(
                        children: items.map((item) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _BudgetOverviewMiniItem(
                                item: item, fraction: fraction),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                );
              }),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF4A90E2).withValues(
                        alpha: AppColors.isDark(context) ? 0.28 : 0.22,
                      ),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: CustomPaint(
                  foregroundPainter: const _DebitCardBorderPainter(
                    borderColor: Color(0xFF7EACDB),
                    borderWidth: 1.2,
                    cornerRadius: 28,
                    cutoutSize: 72,
                  ),
                  child: ClipPath(
                    clipper: const _DebitCardClipper(
                      cornerRadius: 28,
                      cutoutSize: 72,
                    ),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFFE2F0FD),
                            Color(0xFFC0E2FF),
                          ],
                        ),
                      ),
                      child: CustomPaint(
                        painter: const _CardSquigglePainter(
                          color: Color(0xFFA6D3FF),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                const _MastercardLogo(),
                                const Spacer(),
                                Padding(
                                  padding: const EdgeInsets.only(right: 56),
                                  child: Text(
                                    l10n.budgetOverview,
                                    style: const TextStyle(
                                      color: Color(0xFF13345A),
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '••••  ••••  ••••  $lastFourDigits',
                              style: const TextStyle(
                                color: Color(0xFF385A7F),
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.8,
                              ),
                            ),
                            const SizedBox(height: 28),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        totalSpentText,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Color(0xFF0C2440),
                                          fontSize: 26,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: -0.5,
                                          height: 1.1,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        userName?.isNotEmpty == true
                                            ? userName!
                                            : l10n.you,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Color(0xFF385A7F),
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      isEnglish ? 'Valid Thru' : 'Hiệu lực',
                                      style: const TextStyle(
                                        color: Color(0xFF4B6E94),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      validThru,
                                      style: const TextStyle(
                                        color: Color(0xFF0C2440),
                                        fontSize: 17,
                                        fontWeight: FontWeight.w900,
                                        height: 1.1,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onToggleExpanded,
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.isDark(context)
                            ? AppColors.darkBorder
                            : const Color(0xFF162B44),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.textSecondary(context),
                          width: 1.5,
                        ),
                      ),
                      child: AnimatedRotation(
                        turns: isExpanded ? 0.125 : 0,
                        duration: const Duration(milliseconds: 220),
                        child: const Icon(
                          Icons.north_east_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MastercardLogo extends StatelessWidget {
  const _MastercardLogo();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      height: 25,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: Container(
              width: 25,
              height: 25,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFFEB001B),
              ),
            ),
          ),
          Positioned(
            left: 15,
            top: 0,
            bottom: 0,
            child: Container(
              width: 25,
              height: 25,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFF79E1B).withValues(alpha: 0.92),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CardSquigglePainter extends CustomPainter {
  final Color color;

  const _CardSquigglePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path();
    final w = size.width;
    final h = size.height;

    path.moveTo(w * 0.12, h * 0.35);
    path.cubicTo(
      w * 0.25,
      h * 0.28,
      w * 0.20,
      h * 0.65,
      w * 0.42,
      h * 0.62,
    );
    path.cubicTo(
      w * 0.55,
      h * 0.60,
      w * 0.50,
      h * 0.30,
      w * 0.64,
      h * 0.55,
    );
    path.cubicTo(
      w * 0.72,
      h * 0.72,
      w * 0.85,
      h * 0.65,
      w * 0.96,
      h * 0.50,
    );

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CardSquigglePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _DebitCardClipper extends CustomClipper<Path> {
  final double cornerRadius;
  final double cutoutSize;

  const _DebitCardClipper({
    this.cornerRadius = 28,
    this.cutoutSize = 72,
  });

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    final r = cornerRadius;
    final cut = cutoutSize;
    const fillet = 14.0;

    final path = Path();
    path.moveTo(r, 0);

    path.lineTo(w - cut - fillet, 0);

    path.quadraticBezierTo(
      w - cut,
      0,
      w - cut,
      fillet,
    );

    path.arcToPoint(
      Offset(w - fillet, cut),
      radius: Radius.circular(cut - fillet),
      clockwise: false,
    );

    path.quadraticBezierTo(
      w,
      cut,
      w,
      cut + fillet,
    );

    path.lineTo(w, h - r);

    path.arcToPoint(
      Offset(w - r, h),
      radius: Radius.circular(r),
      clockwise: true,
    );

    path.lineTo(r, h);

    path.arcToPoint(
      Offset(0, h - r),
      radius: Radius.circular(r),
      clockwise: true,
    );

    path.lineTo(0, r);

    path.arcToPoint(
      Offset(r, 0),
      radius: Radius.circular(r),
      clockwise: true,
    );

    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant _DebitCardClipper oldClipper) => false;
}

class _DebitCardBorderPainter extends CustomPainter {
  final Color borderColor;
  final double borderWidth;
  final double cornerRadius;
  final double cutoutSize;

  const _DebitCardBorderPainter({
    required this.borderColor,
    this.borderWidth = 1.2,
    this.cornerRadius = 28,
    this.cutoutSize = 72,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final clipper = _DebitCardClipper(
      cornerRadius: cornerRadius,
      cutoutSize: cutoutSize,
    );
    final path = clipper.getClip(size);
    final paint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _DebitCardBorderPainter oldDelegate) =>
      oldDelegate.borderColor != borderColor ||
      oldDelegate.borderWidth != borderWidth ||
      oldDelegate.cornerRadius != cornerRadius ||
      oldDelegate.cutoutSize != cutoutSize;
}

class _OverviewMiniInfo extends StatelessWidget {
  final IconData icon;
  final String text;

  const _OverviewMiniInfo({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          color: AppColors.textSecondary(context),
          size: 13,
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.textPrimary(context),
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _BudgetTopicIcon extends StatelessWidget {
  const _BudgetTopicIcon(
      {required this.icon,
      required this.color,
      required this.size,
      required this.iconSize});
  final IconData icon;
  final Color color;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            shape: BoxShape.circle, color: color.withValues(alpha: 0.15)),
        child: Icon(icon, size: iconSize, color: color),
      );
}

class _BudgetOverviewMiniItem extends StatelessWidget {
  final double fraction;
  final _BudgetOverviewItemData item;

  const _BudgetOverviewMiniItem({
    required this.fraction,
    required this.item,
  });

  @override
  Widget build(BuildContext context) {
    final progressColor =
        item.isOverLimit ? AppColors.expense : AppColors.primaryBlue;

    return Row(
      children: [
        _BudgetTopicIcon(
            icon: item.icon, color: item.color, size: 28, iconSize: 16),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.body(context).copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2.5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface(context),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      item.periodText,
                      style: TextStyle(
                        color: AppColors.textSecondary(context),
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        height: 1,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: item.percent * fraction,
                  minHeight: 4,
                  backgroundColor: AppColors.surface(context),
                  valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 95,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                item.spentText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: item.isOverLimit
                      ? AppColors.expense
                      : AppColors.textPrimary(context),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${item.limitText} • ${(item.percent * fraction * 100).round()}%',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: AppColors.textSecondary(context),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  height: 1,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BudgetItemCard extends StatelessWidget {
  final Animation<double> fill;
  final bool expanded;
  final bool joined;
  final VoidCallback? onHeaderTap;
  final bool isLast;
  final String title;
  final IconData icon;
  final Color color;
  final double percent;
  final bool isOverLimit;
  final String remainingText;
  final String limitText;
  final String spentText;
  final VoidCallback? onDelete;
  final VoidCallback? onAnalyze;
  final VoidCallback? onEdit;

  const _BudgetItemCard({
    required this.fill,
    super.key,
    required this.expanded,
    required this.joined,
    required this.onHeaderTap,
    required this.isLast,
    required this.title,
    required this.icon,
    required this.color,
    required this.percent,
    required this.isOverLimit,
    required this.remainingText,
    required this.limitText,
    required this.spentText,
    required this.periodText,
    required this.onDelete,
    required this.onAnalyze,
    required this.onEdit,
  });

  final String periodText;

  static String formatPeriod(
    BudgetCycleInfo cycle, {
    required bool isVietnamese,
  }) {
    final prefix = isVietnamese ? 'T' : '';
    final start = cycle.startDate;
    final end = cycle.endDate;
    final startMonth = '$prefix${start.month}/${start.year}';
    if (start.year == end.year && start.month == end.month) return startMonth;
    return '$startMonth – $prefix${end.month}/${end.year}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final headerForeground = AppColors.textPrimary(context);

    const duration = Duration(milliseconds: 220);
    const overlapDepth = 12.0;
    final isOverlapped = !expanded && !isLast;
    // Stacked outlines extend behind the next card. Give the last card that
    // same height through its layout so the full bottom edge stays visible.
    final headerPadding = !expanded && isLast ? 10 + overlapDepth / 2 : 10.0;
    final cardRadius = joined
        ? const BorderRadius.horizontal(left: Radius.circular(20))
        : BorderRadius.vertical(
            top: const Radius.circular(20),
            bottom: Radius.circular(isOverlapped ? 14 : 20),
          );
    return AnimatedPadding(
      duration: duration,
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.fromLTRB(
        isOverlapped ? 2 : 0,
        0,
        isOverlapped ? 2 : 0,
        isOverlapped ? 0 : 10,
      ),
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          bottom: isOverlapped ? -overlapDepth : 0,
          child: DecoratedBox(
              decoration: BoxDecoration(
            color: AppColors.card(context),
            borderRadius: cardRadius,
            border: Border.all(
              color: Color.lerp(
                AppColors.border(context),
                AppColors.textSecondary(context),
                0.2,
              )!,
              width: 1.25,
            ),
          )),
        ),
        AnimatedSize(
            duration: duration,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                    button: onHeaderTap != null,
                    expanded: onHeaderTap == null ? null : expanded,
                    child: Material(
                        type: MaterialType.transparency,
                        borderRadius: cardRadius,
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                            borderRadius: cardRadius,
                            onTap: onHeaderTap,
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 14, vertical: headerPadding),
                              child: Row(
                                children: [
                                  _BudgetTopicIcon(
                                      icon: icon,
                                      color: color,
                                      size: 34,
                                      iconSize: 19),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      title,
                                      style: AppTextStyles.cardTitle(context)
                                          .copyWith(
                                        color: headerForeground,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          periodText,
                                          textAlign: TextAlign.end,
                                          style: AppTextStyles.caption(context)
                                              .copyWith(
                                            color: headerForeground,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          limitText,
                                          textAlign: TextAlign.end,
                                          style:
                                              AppTextStyles.cardTitle(context)
                                                  .copyWith(
                                            color: headerForeground,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            )))),
                if (expanded)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 0, 12),
                    child: Column(
                      children: [
                        Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: AnimatedBuilder(
                                animation: fill,
                                builder: (_, __) => BudgetProgressRow(
                                    ratio: percent *
                                        Curves.easeOutCubic
                                            .transform(fill.value),
                                    color: color))),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.remainingAmount(remainingText),
                                style: AppTextStyles.caption(context),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${l10n.usedAmount}: $spentText',
                                textAlign: TextAlign.end,
                                style: AppTextStyles.caption(context).copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: isOverLimit
                                      ? AppColors.expense
                                      : headerForeground,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Builder(
                              builder: (iconContext) {
                                return Material(
                                    type: MaterialType.transparency,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(999),
                                      onTap: () async {
                                        final RenderBox button = iconContext
                                            .findRenderObject()! as RenderBox;
                                        final overlayState =
                                            Overlay.maybeOf(iconContext);
                                        final overlayObject =
                                            overlayState != null
                                                ? overlayState.context
                                                    .findRenderObject()
                                                : Navigator.of(iconContext)
                                                    .overlay
                                                    ?.context
                                                    .findRenderObject();
                                        if (overlayObject is! RenderBox) return;

                                        final RelativeRect position =
                                            RelativeRect.fromRect(
                                          Rect.fromPoints(
                                            button.localToGlobal(
                                              Offset.zero,
                                              ancestor: overlayObject,
                                            ),
                                            button.localToGlobal(
                                              button.size
                                                  .bottomRight(Offset.zero),
                                              ancestor: overlayObject,
                                            ),
                                          ),
                                          Offset.zero & overlayObject.size,
                                        );

                                        final value = await showMenu<String>(
                                          context: iconContext,
                                          position: position,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(16),
                                            side: BorderSide(
                                              color: AppColors.innerBorder(
                                                  context),
                                            ),
                                          ),
                                          color: AppColors.card(context),
                                          elevation: 8,
                                          items: [
                                            PopupMenuItem<String>(
                                              value: 'analyze',
                                              enabled: onAnalyze != null,
                                              child: Row(
                                                children: [
                                                  Icon(
                                                    Icons.analytics_outlined,
                                                    size: 18,
                                                    color: onAnalyze == null
                                                        ? AppColors
                                                            .textSecondary(
                                                                context)
                                                        : color,
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(context
                                                      .l10n.budgetAnalysis),
                                                ],
                                              ),
                                            ),
                                            PopupMenuItem<String>(
                                              value: 'edit',
                                              enabled: onEdit != null,
                                              child: Row(
                                                children: [
                                                  Icon(
                                                    Icons.edit_outlined,
                                                    size: 18,
                                                    color: onEdit == null
                                                        ? AppColors
                                                            .textSecondary(
                                                                context)
                                                        : AppColors.textPrimary(
                                                            context),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(context.l10n.editBudget),
                                                ],
                                              ),
                                            ),
                                            PopupMenuItem<String>(
                                              value: 'delete',
                                              enabled: onDelete != null,
                                              child: Row(
                                                children: [
                                                  Icon(
                                                    Icons
                                                        .delete_outline_rounded,
                                                    size: 18,
                                                    color: onDelete == null
                                                        ? AppColors
                                                            .textSecondary(
                                                                context)
                                                        : AppColors.expense,
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(context
                                                      .l10n.deleteBudget),
                                                ],
                                              ),
                                            ),
                                          ],
                                        );

                                        if (!iconContext.mounted) return;
                                        switch (value) {
                                          case 'analyze':
                                            onAnalyze?.call();
                                            break;
                                          case 'edit':
                                            onEdit?.call();
                                            break;
                                          case 'delete':
                                            onDelete?.call();
                                            break;
                                          default:
                                            break;
                                        }
                                      },
                                      child: SizedBox(
                                        width: 44,
                                        height: 44,
                                        child: Icon(
                                          Icons.more_vert_rounded,
                                          color:
                                              AppColors.textSecondary(context),
                                          size: 20,
                                        ),
                                      ),
                                    ));
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            )),
      ]),
    );
  }
}

class _SwipeBudgetDelete extends StatefulWidget {
  const _SwipeBudgetDelete({
    super.key,
    required this.expanded,
    required this.bottomGap,
    required this.onDelete,
    required this.buildCard,
  });

  final double bottomGap;
  final bool expanded;
  final Future<void> Function() onDelete;
  final Widget Function(bool joined) buildCard;

  @override
  State<_SwipeBudgetDelete> createState() => _SwipeBudgetDeleteState();
}

class _SwipeBudgetDeleteState extends State<_SwipeBudgetDelete>
    with SingleTickerProviderStateMixin {
  static const _actionWidth = 76.0;
  static const _extraTravel = 18.0;
  bool _isOpen = false;
  bool _startedOpen = false;
  bool _confirming = false;
  Timer? _expanding;
  late final _reveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
    upperBound: _actionWidth + _extraTravel,
  );

  void _settle(bool open) {
    if (_confirming) return;
    _isOpen = open;
    final target = open ? _actionWidth : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _reveal.value = target;
    } else {
      _reveal.animateTo(target, curve: Curves.easeOutCubic);
    }
  }

  Future<void> _confirmDelete() async {
    if (_confirming) return;
    _confirming = true;
    _reveal.stop();
    try {
      if (_reveal.value > _actionWidth) {
        if (MediaQuery.disableAnimationsOf(context)) {
          _reveal.value = _actionWidth;
        } else {
          await _reveal
              .animateTo(_actionWidth,
                  duration: const Duration(milliseconds: 150),
                  curve: Curves.easeOutCubic)
              .orCancel;
        }
      }
      if (!mounted) return;
      await widget.onDelete();
    } on TickerCanceled {
      // The card was removed during the return animation.
    } finally {
      _confirming = false;
      if (mounted) _settle(false);
    }
  }

  @override
  void didUpdateWidget(_SwipeBudgetDelete oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.expanded == oldWidget.expanded) return;
    _expanding?.cancel();
    _isOpen = false;
    _startedOpen = false;
    _reveal.value = 0;
    if (widget.expanded) {
      _expanding = Timer(const Duration(milliseconds: 220), () {
        setState(() => _expanding = null);
      });
    }
  }

  bool _canStart(Offset position) {
    if (!widget.expanded || _expanding?.isActive == true || _confirming) {
      return false;
    }
    final size = context.size!;
    final rect =
        Rect.fromLTWH(0, 0, size.width, size.height - widget.bottomGap);
    return RRect.fromRectAndRadius(rect, const Radius.circular(20))
        .contains(position);
  }

  @override
  void dispose() {
    _expanding?.cancel();
    _reveal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final restingCard = widget.buildCard(false);
    final joinedCard = widget.buildCard(true);
    return TapRegion(
      groupId: this,
      onTapOutside: (_) => _settle(false),
      child: RawGestureDetector(
        gestures: {
          if (widget.expanded && _expanding?.isActive != true)
            _BudgetSwipeRecognizer:
                GestureRecognizerFactoryWithHandlers<_BudgetSwipeRecognizer>(
              _BudgetSwipeRecognizer.new,
              (gesture) => gesture
                ..canStart = _canStart
                ..allowRight = (() => _isOpen || _reveal.value > 0)
                ..dragStartBehavior = DragStartBehavior.down
                ..onStart = (_) {
                  if (_confirming) return;
                  _startedOpen = _isOpen;
                  _reveal.stop();
                }
                ..onUpdate = (details) {
                  if (_confirming) return;
                  final maxOffset =
                      _startedOpen ? _reveal.upperBound : _actionWidth;
                  _reveal.value =
                      (_reveal.value - details.delta.dx).clamp(0.0, maxOffset);
                }
                ..onEnd = (_) async {
                  if (_startedOpen && _reveal.value >= _actionWidth + 12) {
                    await _confirmDelete();
                  } else {
                    _settle(_reveal.value >= _actionWidth / 2);
                  }
                }
                ..onCancel = () => _settle(_isOpen),
            )
        },
        child: AnimatedBuilder(
          animation: _reveal,
          builder: (context, _) {
            final offset = _reveal.value.clamp(0.0, _actionWidth);
            final extra = _reveal.value - offset;
            return ClipRect(
              clipper: const _BudgetSwipeClipper(),
              child: Transform.translate(
                  offset: Offset(-extra, 0),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      if (offset > 0)
                        Positioned(
                          top: 0,
                          right: 0,
                          bottom: widget.bottomGap,
                          width: offset,
                          child: ClipRect(
                            child: OverflowBox(
                              alignment: Alignment.centerRight,
                              minWidth: _actionWidth,
                              maxWidth: _actionWidth,
                              child: Material(
                                color: AppColors.expense,
                                borderRadius: const BorderRadius.horizontal(
                                  right: Radius.circular(20),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: TextButton(
                                  style: TextButton.styleFrom(
                                    foregroundColor:
                                        Theme.of(context).colorScheme.onError,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 4),
                                  ),
                                  onPressed: offset >= _actionWidth
                                      ? _confirmDelete
                                      : null,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(Icons.delete_outline_rounded,
                                          size: 19),
                                      Text(context.l10n.delete,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      Transform.translate(
                        offset: Offset(-offset, 0),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            IgnorePointer(
                              ignoring: offset > 0,
                              child: offset > 0 ? joinedCard : restingCard,
                            ),
                            if (offset > 0)
                              Positioned.fill(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => _settle(false),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  )),
            );
          },
        ),
      ),
    );
  }
}

class _BudgetSwipeRecognizer extends HorizontalDragGestureRecognizer {
  _BudgetSwipeRecognizer() {
    onlyAcceptDragOnThreshold = true;
  }

  late bool Function(Offset) canStart;
  late bool Function() allowRight;
  int? _pointer;
  Offset _origin = Offset.zero;
  Offset _travel = Offset.zero;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      _pointer == null &&
      canStart(event.localPosition) &&
      super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _pointer = event.pointer;
    _origin = event.position;
    _travel = Offset.zero;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer == _pointer && event is PointerMoveEvent) {
      _travel = event.position - _origin;
    }
    super.handleEvent(event);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
          PointerDeviceKind kind, double? slop) =>
      (allowRight() || _travel.dx < 0) &&
      _travel.dx.abs() >= 24 &&
      _travel.dx.abs() >= 1.75 * _travel.dy.abs() &&
      super.hasSufficientGlobalDistanceToAccept(kind, slop);

  @override
  void didStopTrackingLastPointer(int pointer) {
    super.didStopTrackingLastPointer(pointer);
    _pointer = null;
  }
}

class _BudgetSwipeClipper extends CustomClipper<Rect> {
  const _BudgetSwipeClipper();

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width, size.height + 20);

  @override
  bool shouldReclip(_BudgetSwipeClipper oldClipper) => false;
}

class _EmptyBudgetCard extends StatelessWidget {
  const _EmptyBudgetCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 26,
      ),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(AppSizes.radiusLarge),
        border: Border.all(
          color: AppColors.border(context),
        ),
      ),
      child: Column(
        children: [
          Icon(
            Icons.wallet_giftcard_outlined,
            size: 60,
            color: AppColors.textSecondary(context).withValues(alpha: 0.72),
          ),
          const SizedBox(height: 16),
          Text(
            context.l10n.noBudgetThemes,
            textAlign: TextAlign.center,
            style: AppTextStyles.pageTitle(context).copyWith(
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.l10n.noBudgetThemesSubtitle,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySecondary(context).copyWith(
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;

  final bool expanded;
  final VoidCallback onTap;

  const _SectionTitle(
      {required this.title, required this.expanded, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Flexible(
          child: Semantics(
              button: true,
              expanded: expanded,
              child: InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(title,
                          style: AppTextStyles.sectionTitle(context).copyWith(
                              fontSize: 17, fontWeight: FontWeight.w800)))))),
      Semantics(
        label: title,
        expanded: expanded,
        child: IconButton(
          onPressed: onTap,
          icon: Icon(
            expanded
                ? Icons.keyboard_arrow_up_rounded
                : Icons.keyboard_arrow_down_rounded,
            color: AppColors.textSecondary(context),
          ),
        ),
      ),
    ]);
  }
}

class _ErrorCard extends StatelessWidget {
  final String message;

  const _ErrorCard({
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSizes.cardPadding),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(AppSizes.radiusLarge),
        border: Border.all(
          color: AppColors.border(context),
        ),
      ),
      child: Text(
        message,
        style: AppTextStyles.body(context),
      ),
    );
  }
}
