import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_durations.dart';
import '../../../core/constants/app_icon_registry.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/localization_extension.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/money_input_formatter.dart';
import '../../../core/widgets/custom_button.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../profile/controllers/profile_controller.dart';
import '../../profile/controllers/user_category_controller.dart';
import '../controllers/budget_controller.dart';
import '../services/budget_cycle_helper.dart';
import '../services/budget_save_error_message.dart';

class CreateBudgetScreen extends StatefulWidget {
  const CreateBudgetScreen({super.key});

  @override
  State<CreateBudgetScreen> createState() => _CreateBudgetScreenState();
}

class _CreateBudgetScreenState extends State<CreateBudgetScreen> {
  final nameController = TextEditingController();
  final amountController = TextEditingController();
  final FocusNode amountFocusNode = FocusNode();

  String period = 'monthly';
  String budgetType = 'category';
  Color selectedColor = AppColors.primaryBlue;
  IconData selectedIcon = Icons.account_balance_wallet_rounded;
  String? selectedCategoryKey;

  DateTime startDate = DateTime.now();
  DateTime endDate = DateTime.now().add(const Duration(days: 30));
  bool _loadedCategories = false;
  bool _isCreating = false;

  List<_PeriodOption> get periodOptions => [
        _PeriodOption('daily', context.l10n.daily, Icons.wb_sunny_outlined),
        _PeriodOption(
            'weekly', context.l10n.weekly, Icons.calendar_view_week_outlined),
        _PeriodOption(
            'biweekly', context.l10n.biweekly, Icons.date_range_outlined),
        _PeriodOption(
            'monthly', context.l10n.monthly, Icons.calendar_month_outlined),
        _PeriodOption('yearly', context.l10n.yearly, Icons.event_note_outlined),
        _PeriodOption(
            'custom', context.l10n.custom, Icons.edit_calendar_outlined),
      ];

  static const List<Color> colorOptions = [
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

  static const List<IconData> iconOptions = [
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
    if (!_loadedCategories) {
      final uid = context.read<AuthController>().user?.uid;
      if (uid != null) {
        context.read<UserCategoryController>().load(uid);
      }
      _loadedCategories = true;
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    amountController.dispose();
    amountFocusNode.dispose();
    super.dispose();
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

  String _periodDescription(String p) {
    final isEn = Localizations.localeOf(context).languageCode == 'en';
    switch (p) {
      case 'daily':
        return isEn ? 'Resets at midnight' : 'Làm mới lúc 0 giờ';
      case 'weekly':
        return isEn ? 'Mon – Sun' : 'Thứ Hai – Chủ Nhật';
      case 'biweekly':
        return isEn ? 'Every 14 days' : 'Mỗi 14 ngày';
      case 'yearly':
        return isEn ? 'Jan 1 – Dec 31' : '01/01 – 31/12';
      case 'custom':
        return isEn ? 'Selected date range' : 'Theo ngày đã chọn';
      case 'monthly':
      default:
        return isEn ? 'Day 1 – month end' : 'Ngày 1 – cuối tháng';
    }
  }

  Future<void> _pickStartDate() async {
    HapticFeedback.selectionClick();
    final picked = await showDatePicker(
      context: context,
      initialDate: startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (ctx, child) => _datePickerTheme(ctx, child),
    );
    if (picked != null) {
      setState(() {
        startDate = picked;
        if (endDate.isBefore(startDate)) {
          endDate = startDate.add(const Duration(days: 30));
        }
      });
    }
  }

  Future<void> _pickEndDate() async {
    HapticFeedback.selectionClick();
    final picked = await showDatePicker(
      context: context,
      initialDate: endDate.isBefore(startDate) ? startDate : endDate,
      firstDate: startDate,
      lastDate: DateTime(2100),
      builder: (ctx, child) => _datePickerTheme(ctx, child),
    );
    if (picked != null) {
      setState(() {
        endDate = picked;
      });
    }
  }

  Widget _datePickerTheme(BuildContext ctx, Widget? child) {
    final isDark = AppColors.isDark(ctx);
    return Theme(
      data: Theme.of(ctx).copyWith(
        colorScheme: isDark
            ? ColorScheme.dark(
                primary: selectedColor,
                surface: AppColors.card(ctx),
              )
            : ColorScheme.light(
                primary: selectedColor,
                surface: AppColors.card(ctx),
              ),
      ),
      child: child ?? const SizedBox.shrink(),
    );
  }

  List<_CategoryOption> _buildCategoryOptions(BuildContext context) {
    final l10n = context.l10n;
    final List<_CategoryOption> list = [
      _CategoryOption(
        key: 'Ăn uống',
        displayName: l10n.food,
        icon: Icons.restaurant_rounded,
        color: AppColors.income,
        nameEn: 'Food',
      ),
      _CategoryOption(
        key: 'Mua sắm',
        displayName: l10n.shopping,
        icon: Icons.shopping_bag_rounded,
        color: AppColors.primaryPink,
        nameEn: 'Shopping',
      ),
      _CategoryOption(
        key: 'Đi lại',
        displayName: l10n.transport,
        icon: Icons.directions_car_rounded,
        color: AppColors.primaryBlue,
        nameEn: 'Transport',
      ),
      _CategoryOption(
        key: 'Giải trí',
        displayName: l10n.entertainment,
        icon: Icons.theater_comedy_rounded,
        color: AppColors.warning,
        nameEn: 'Entertainment',
      ),
      _CategoryOption(
        key: 'Học tập',
        displayName: l10n.education,
        icon: Icons.school_rounded,
        color: AppColors.primaryPurple,
        nameEn: 'Education',
      ),
      _CategoryOption(
        key: 'Khác',
        displayName: l10n.other,
        icon: Icons.more_horiz_rounded,
        color: const Color(0xFFAAAAAA),
        nameEn: 'Other',
      ),
    ];

    try {
      final userCatController = context.watch<UserCategoryController>();
      for (final uc in userCatController.categoriesForExpense()) {
        Color c;
        final hex = uc.colorHex.replaceAll('#', '');
        if (hex.length == 6) {
          c = Color(int.parse('FF$hex', radix: 16));
        } else {
          c = AppColors.primaryBlue;
        }

        final isEn = Localizations.localeOf(context).languageCode == 'en';
        final dName =
            (isEn && uc.nameEn != null && uc.nameEn!.trim().isNotEmpty)
                ? uc.nameEn!
                : uc.name;

        list.add(_CategoryOption(
          key: uc.name,
          displayName: dName,
          icon: AppIconRegistry.fromCodePoint(uc.iconCodePoint),
          color: c,
          nameEn: uc.nameEn,
        ));
      }
    } catch (_) {}

    return list;
  }

  void _onCategorySelected(_CategoryOption cat) {
    HapticFeedback.selectionClick();
    setState(() {
      selectedCategoryKey = cat.key;
      nameController.text = cat.displayName;
      selectedIcon = cat.icon;
      selectedColor = cat.color;
    });
  }

  void _applyPresetAmount(double amount, String currency) {
    HapticFeedback.selectionClick();
    final formatter = currency == 'USD'
        ? NumberFormat('#,##0.##', 'en_US')
        : NumberFormat.decimalPattern('vi_VN');
    setState(() {
      final total =
          _parseMoneyInput(raw: amountController.text, currency: currency) +
              amount;
      if (total >= (currency == 'USD' ? 10000000 : 1000000000000)) return;
      final text = formatter.format(total);
      amountController.value = TextEditingValue(
          text: text, selection: TextSelection.collapsed(offset: text.length));
    });
  }

  Future<void> _createBudget() async {
    final uid = context.read<AuthController>().user?.uid;
    if (uid == null) return;

    final rawName = nameController.text.trim();
    final rawAmount = amountController.text.trim();

    if (rawName.isEmpty) {
      _showSnack(context.l10n.pleaseEnterBudgetName);
      return;
    }

    if (rawAmount.isEmpty) {
      _showSnack(context.l10n.pleaseEnterBudgetAmount);
      return;
    }

    if (period == 'custom' && endDate.isBefore(startDate)) {
      final isEn = Localizations.localeOf(context).languageCode == 'en';
      _showSnack(isEn
          ? 'End date must be on or after start date'
          : 'Ngày kết thúc phải sau hoặc bằng ngày bắt đầu');
      return;
    }

    final budget = context.read<BudgetController>();
    final currency = context.read<ProfileController>().currency;

    final inputAmount = _parseMoneyInput(
      raw: rawAmount,
      currency: currency,
    );

    if (inputAmount <= 0) {
      _showSnack(context.l10n.budgetAmountPositive);
      return;
    }

    final amount = AppCurrencyFormatter.toVnd(
      inputAmount: inputAmount,
      currency: currency,
    );

    final effectiveBudgetType =
        (budgetType == 'total' && BudgetCycleHelper.isTotalBudgetName(rawName))
            ? 'total'
            : 'category';

    setState(() {
      _isCreating = true;
    });

    try {
      await budget.createBudget(
        uid: uid,
        name: rawName,
        iconCodePoint: selectedIcon.codePoint,
        colorHex:
            '#${selectedColor.toARGB32().toRadixString(16).substring(2).toUpperCase()}',
        limitAmount: amount,
        period: period,
        budgetType: effectiveBudgetType,
        startDate: period == 'custom'
            ? startDate
            : (period == 'biweekly' ? startDate : null),
        endDate: period == 'custom' ? endDate : null,
        categoryKey:
            effectiveBudgetType == 'category' ? selectedCategoryKey : null,
        inputLocaleIsEnglish:
            Localizations.localeOf(context).languageCode == 'en',
      );

      if (!mounted) return;
      HapticFeedback.mediumImpact();
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isCreating = false;
      });
      final l10n = context.l10n;
      _showSnack(l10n.budgetSaveErrorMessage(e, fallback: l10n.cannotCreateBudget));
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
    final canSubmit = amountController.text.trim().isNotEmpty &&
        nameController.text.trim().isNotEmpty &&
        !_isCreating;
    final isEn = Localizations.localeOf(context).languageCode == 'en';
    final categories = _buildCategoryOptions(context);
    final currency = context.watch<ProfileController>().currency;
    final cardEnd = Color.lerp(selectedColor,
        AppColors.isDark(context) ? Colors.black : Colors.white, .35)!;
    final ink =
        Color.lerp(selectedColor, cardEnd, .5)!.computeLuminance() > .179
            ? Colors.black87
            : Colors.white;

    return Scaffold(
      backgroundColor: AppColors.background(context),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: SafeArea(
          child: _CreateBudgetTopBar(
            onCancel: () => Navigator.pop(context),
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [selectedColor, cardEnd])),
                    child: Stack(children: [
                      Positioned(
                          right: -15,
                          bottom: -25,
                          child: ExcludeSemantics(
                              child: Icon(selectedIcon,
                                  size: 140,
                                  color: Colors.white.withValues(alpha: .12)))),
                      Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color:
                                          Colors.white.withValues(alpha: .22),
                                      border:
                                          Border.all(color: Colors.white38)),
                                  child:
                                      Icon(selectedIcon, color: ink, size: 22)),
                              const SizedBox(width: 8),
                              Expanded(
                                  flex: 3,
                                  child: _CardField(
                                      controller: nameController,
                                      hint: context.l10n.budgetNamePreview,
                                      ink: ink,
                                      onChanged: (_) => setState(() {}))),
                              const SizedBox(width: 6),
                              Expanded(
                                  flex: 2,
                                  child: _BudgetCardMenu(
                                    ink: ink,
                                    icon: Icons.repeat_rounded,
                                    iconSize: 14,
                                    value: period,
                                    label: periodOptions
                                        .firstWhere(
                                            (option) => option.value == period)
                                        .label,
                                    choices: {
                                      for (final option in periodOptions)
                                        option.value: option.label
                                    },
                                    onSelected: (value) =>
                                        setState(() => period = value),
                                  )),
                            ]),
                            const SizedBox(height: 4),
                            Align(
                                alignment: Alignment.centerRight,
                                child: Text(
                                  _periodDescription(period),
                                  textAlign: TextAlign.end,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: ink,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600),
                                )),
                            const SizedBox(height: 24),
                            Text(context.l10n.budgetAmountLabel,
                                style: TextStyle(
                                    color: ink,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12)),
                            Row(children: [
                              Flexible(
                                  child: IntrinsicWidth(
                                      child: _CardField(
                                          controller: amountController,
                                          focusNode: amountFocusNode,
                                          currency: currency,
                                          hint: '0',
                                          ink: ink,
                                          onChanged: (_) => setState(() {})))),
                              const SizedBox(width: 4),
                              Text(AppCurrencyFormatter.symbol(currency),
                                  style: TextStyle(
                                      color: ink,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 20))
                            ]),
                            const SizedBox(height: 8),
                            Row(children: [
                              Expanded(
                                  flex: 2,
                                  child: _QuickAmountPresets(
                                    currency: currency,
                                    onSelectAmount: (value) =>
                                        _applyPresetAmount(value, currency),
                                  )),
                              const SizedBox(width: 6),
                              Expanded(
                                  child: _BudgetCardMenu(
                                ink: ink,
                                icon: Icons.arrow_drop_down,
                                value: budgetType,
                                label: budgetType == 'total'
                                    ? context.l10n.total
                                    : (isEn ? 'By category' : 'Theo mục'),
                                choices: {
                                  'category': context.l10n.category,
                                  'total': context.l10n.total
                                },
                                onSelected: (value) {
                                  setState(() {
                                    budgetType = value;
                                    if (value == 'category') {
                                      if (categories.isNotEmpty &&
                                          selectedCategoryKey == null) {
                                        _onCategorySelected(categories.first);
                                      }
                                    } else {
                                      selectedCategoryKey = null;
                                      if (nameController.text.isEmpty) {
                                        nameController.text = isEn
                                            ? 'Total Expenses'
                                            : 'Tổng chi tiêu';
                                      }
                                    }
                                  });
                                },
                              )),
                            ]),
                          ]),
                    ]),
                  ),

                  if (budgetType == 'category') ...[
                    const SizedBox(height: 14),
                    _CategoryGridSelector(
                      categories: categories,
                      selectedKey: selectedCategoryKey,
                      onSelected: _onCategorySelected,
                    ),
                  ],

                  if (period == 'custom') ...[
                    const SizedBox(height: 14),
                    _CustomDateRangeCard(
                      startDate: startDate,
                      endDate: endDate,
                      selectedColor: selectedColor,
                      onTapStart: _pickStartDate,
                      onTapEnd: _pickEndDate,
                    ),
                  ],

                  const SizedBox(height: 22),

                  // 6. Visual Theme & Style
                  _SectionHeader(
                    icon: Icons.palette_rounded,
                    title: isEn ? 'Theme & Icon' : 'Màu sắc & Biểu tượng',
                    accentColor: selectedColor,
                  ),
                  const SizedBox(height: 12),
                  _ColorPaletteRow(
                    colors: colorOptions,
                    selectedColor: selectedColor,
                    onSelectColor: (c) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        selectedColor = c;
                      });
                    },
                  ),
                  const SizedBox(height: 14),
                  _IconPickerGrid(
                    icons: iconOptions,
                    selectedIcon: selectedIcon,
                    selectedColor: selectedColor,
                    onSelectIcon: (ic) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        selectedIcon = ic;
                      });
                    },
                  ),
                ],
              ),
            ),

            // Bottom Fixed CTA Action Bar
            _BottomActionBar(
              selectedColor: selectedColor,
              canSubmit: canSubmit,
              isCreating: _isCreating,
              onSubmit: _createBudget,
              buttonText: context.l10n.createBudget,
            ),
          ],
        ),
      ),
    );
  }
}

// -------------------------------------------------------------
// UI SUBCOMPONENTS
// -------------------------------------------------------------

class _CreateBudgetTopBar extends StatelessWidget {
  final VoidCallback onCancel;

  const _CreateBudgetTopBar({
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    const backButtonWidth = 48.0;

    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.background(context),
        border: Border(
          bottom: BorderSide(
            color: AppColors.border(context).withValues(alpha: 0.6),
            width: 0.7,
          ),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: backButtonWidth,
            child: Center(
                child: IconButton(
              style: IconButton.styleFrom(
                minimumSize: const Size.square(backButtonWidth),
                backgroundColor: AppColors.card(context),
                shape: CircleBorder(
                    side: BorderSide(color: AppColors.border(context))),
              ),
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              icon: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 20,
                color: AppColors.textPrimary(context),
              ),
              onPressed: () {
                HapticFeedback.lightImpact();
                onCancel();
              },
            )),
          ),
          Expanded(
              child: Text(
            context.l10n.addBudget,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.pageTitle(context).copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          )),
          const SizedBox(width: backButtonWidth),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color accentColor;

  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.14),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: 14,
            color: accentColor,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: AppTextStyles.sectionTitle(context).copyWith(
            fontSize: 14.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _CardField extends StatelessWidget {
  const _CardField(
      {required this.controller,
      required this.hint,
      required this.ink,
      required this.onChanged,
      this.currency,
      this.focusNode});
  final TextEditingController controller;
  final String hint;
  final Color ink;
  final ValueChanged<String> onChanged;
  final String? currency;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final amount = currency != null;
    final style = TextStyle(
        color: ink, fontSize: amount ? 27 : 16.5, fontWeight: FontWeight.w900);
    return TextField(
        controller: controller,
        focusNode: focusNode,
        onChanged: onChanged,
        cursorColor: ink,
        style: style,
        keyboardType: amount
            ? TextInputType.numberWithOptions(decimal: currency == 'USD')
            : TextInputType.text,
        inputFormatters: amount
            ? [
                MoneyInputFormatter(
                    allowDecimal: currency == 'USD',
                    maxDigits: currency == 'USD' ? 7 : 12)
              ]
            : null,
        textInputAction: amount ? TextInputAction.done : TextInputAction.next,
        decoration: InputDecoration(
            isCollapsed: true,
            hintText: hint,
            hintStyle: style,
            filled: false,
            contentPadding: EdgeInsets.zero,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none));
  }
}

class _BudgetCardMenu extends StatelessWidget {
  const _BudgetCardMenu({
    required this.ink,
    required this.icon,
    this.iconSize = 24,
    required this.value,
    required this.label,
    required this.choices,
    required this.onSelected,
  });

  final Color ink;
  final IconData icon;
  final double iconSize;
  final String value;
  final String label;
  final Map<String, String> choices;
  final ValueChanged<String> onSelected;

  static const _radius = 12.0;

  Future<void> _open(BuildContext context) async {
    final navigator = Navigator.of(context);
    final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
    final button = context.findRenderObject()! as RenderBox;
    final anchor =
        button.localToGlobal(Offset.zero, ancestor: overlay) & button.size;
    final media = MediaQuery.of(context);
    final available = media.padding
        .deflateRect(
          media.viewInsets.deflateRect(Offset.zero & overlay.size),
        )
        .deflate(8);
    final style = DefaultTextStyle.of(context).style.copyWith(
          color: AppColors.textPrimary(context),
          fontSize: 14,
          fontWeight: FontWeight.w700,
        );
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: media.textScaler,
      maxLines: 1,
    );
    var labelWidth = 0.0;
    var labelHeight = 0.0;
    for (final label in choices.values) {
      painter.text = TextSpan(text: label, style: style);
      painter.layout();
      if (painter.width > labelWidth) labelWidth = painter.width;
      if (painter.height > labelHeight) labelHeight = painter.height;
    }
    painter.dispose();
    const verticalPadding = 4.0;
    final width = (labelWidth.ceilToDouble() + 46).clamp(0.0, available.width);
    final rowHeight = (labelHeight + 12).clamp(44.0, double.infinity);
    final menuHeight = choices.length * rowHeight + 2 * verticalPadding;
    if (available.height <= 0 || width == 0) return;
    final left =
        (anchor.right - width).clamp(available.left, available.right - width);
    final below = available.bottom - anchor.bottom;
    final above = anchor.top - available.top;
    final visibleHeight = menuHeight.clamp(0.0, available.height);
    final preferredTop = below >= menuHeight || below >= above
        ? anchor.bottom
        : anchor.top - visibleHeight;
    final top =
        preferredTop.clamp(available.top, available.bottom - visibleHeight);

    final selected = await showMenu<String>(
      context: context,
      position: RelativeRect.fromSize(
        Rect.fromLTWH(left, top, width, 0),
        overlay.size,
      ),
      constraints: BoxConstraints(
        minWidth: width,
        maxWidth: width,
        maxHeight: available.height,
      ),
      menuPadding: const EdgeInsets.symmetric(vertical: verticalPadding),
      color: AppColors.card(context).withValues(alpha: .96),
      surfaceTintColor: Colors.transparent,
      elevation: 4,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(_radius)),
      clipBehavior: Clip.antiAlias,
      items: [
        for (final choice in choices.entries)
          PopupMenuItem(
            value: choice.key,
            height: rowHeight,
            padding: EdgeInsets.zero,
            child: Semantics(
              selected: choice.key == value,
              child: Container(
                height: rowHeight,
                color: choice.key == value
                    ? AppColors.primaryBlue.withValues(alpha: .14)
                    : null,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(children: [
                  Expanded(
                      child: Text(choice.value,
                          style: style,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis)),
                  const SizedBox(width: 8),
                  SizedBox(
                      width: 16,
                      child: choice.key == value
                          ? const Icon(Icons.check_rounded,
                              size: 16, color: AppColors.primaryBlueDark)
                          : null),
                ]),
              ),
            ),
          ),
      ],
    );
    if (!context.mounted || selected == null) return;
    HapticFeedback.selectionClick();
    onSelected(selected);
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(_radius);
    return Material(
      color: AppColors.surface(context).withValues(alpha: .30),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
            color: AppColors.innerBorder(context).withValues(alpha: .45)),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: () => _open(context),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(children: [
              Expanded(
                  child: Text(label,
                      style: TextStyle(
                          color: ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis)),
              Icon(icon, size: iconSize, color: ink),
            ]),
          ),
        ),
      ),
    );
  }
}

class _QuickAmountPresets extends StatelessWidget {
  final String currency;
  final ValueChanged<double> onSelectAmount;

  const _QuickAmountPresets({
    required this.currency,
    required this.onSelectAmount,
  });

  @override
  Widget build(BuildContext context) {
    final presets = currency == 'USD'
        ? [50.0, 100.0, 200.0, 500.0]
        : [500000.0, 1000000.0, 2000000.0, 5000000.0];

    String formatPreset(double val) {
      if (currency == 'USD') {
        return '\$${val.toInt()}';
      }
      if (val >= 1000000) {
        return '${(val / 1000000).toStringAsFixed(val % 1000000 == 0 ? 0 : 1)}tr';
      }
      return '${(val / 1000).toInt()}k';
    }

    return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: presets.map((amount) {
            return InkWell(
              onTap: () => onSelectAmount(amount),
              borderRadius: BorderRadius.circular(AppSizes.radiusPill),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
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
                    Icon(Icons.add_rounded,
                        size: 12, color: AppColors.textPrimary(context)),
                    const SizedBox(width: 3),
                    Text(
                      formatPreset(amount),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ));
  }
}

class _CategoryGridSelector extends StatelessWidget {
  final List<_CategoryOption> categories;
  final String? selectedKey;
  final ValueChanged<_CategoryOption> onSelected;

  const _CategoryGridSelector({
    required this.categories,
    required this.selectedKey,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.border(context),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            Localizations.localeOf(context).languageCode == 'en'
                ? 'Select a Category'
                : 'Chọn danh mục áp dụng',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary(context),
            ),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
              builder: (context, constraints) => Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: categories.map((cat) {
                      final isSelected = selectedKey != null &&
                          (selectedKey == cat.key ||
                              selectedKey!.toLowerCase() ==
                                  cat.key.toLowerCase());

                      return Semantics(
                          label: cat.displayName,
                          selected: isSelected,
                          button: true,
                          child: InkWell(
                            onTap: () => onSelected(cat),
                            borderRadius: BorderRadius.circular(12),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              width: (constraints.maxWidth - 16) / 3,
                              height:
                                  (MediaQuery.textScalerOf(context).scale(12) +
                                          16)
                                      .clamp(44.0, double.infinity),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 5),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? cat.color.withValues(alpha: 0.18)
                                    : AppColors.surface(context),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected
                                      ? cat.color
                                      : AppColors.innerBorder(context),
                                  width: isSelected ? 1.6 : 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    cat.icon,
                                    size: 15,
                                    color: isSelected
                                        ? cat.color
                                        : AppColors.textSecondary(context),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                      child: ExcludeSemantics(
                                          child: Text(
                                    cat.displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: isSelected
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: isSelected
                                          ? (AppColors.isDark(context)
                                              ? Colors.white
                                              : cat.color)
                                          : AppColors.textPrimary(context),
                                    ),
                                  ))),
                                ],
                              ),
                            ),
                          ));
                    }).toList(),
                  )),
        ],
      ),
    );
  }
}

class _CustomDateRangeCard extends StatelessWidget {
  final DateTime startDate;
  final DateTime endDate;
  final Color selectedColor;
  final VoidCallback onTapStart;
  final VoidCallback onTapEnd;

  const _CustomDateRangeCard({
    required this.startDate,
    required this.endDate,
    required this.selectedColor,
    required this.onTapStart,
    required this.onTapEnd,
  });

  String _format(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final isEn = Localizations.localeOf(context).languageCode == 'en';
    final totalDays = endDate.difference(startDate).inDays + 1;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selectedColor.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.date_range_rounded,
                size: 18,
                color: selectedColor,
              ),
              const SizedBox(width: 8),
              Text(
                isEn ? 'Custom Date Range' : 'Khoảng thời gian áp dụng',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary(context),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: selectedColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isEn ? '$totalDays days' : '$totalDays ngày',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: selectedColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: onTapStart,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.surface(context),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border(context)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEn ? 'Start date' : 'Từ ngày',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary(context),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _format(startDate),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: 16,
                  color: Color(0xFFAAAAAA),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: onTapEnd,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.surface(context),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border(context)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEn ? 'End date' : 'Đến ngày',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary(context),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _format(endDate),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ColorPaletteRow extends StatelessWidget {
  final List<Color> colors;
  final Color selectedColor;
  final ValueChanged<Color> onSelectColor;

  const _ColorPaletteRow({
    required this.colors,
    required this.selectedColor,
    required this.onSelectColor,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: colors.map((color) {
          final selected = selectedColor.toARGB32() == color.toARGB32();

          return Padding(
            padding: const EdgeInsets.only(right: 10),
            child: GestureDetector(
              onTap: () => onSelectColor(color),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color,
                  border: Border.all(
                    color: selected ? Colors.white : AppColors.border(context),
                    width: selected ? 2.5 : 1,
                  ),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: color.withValues(alpha: 0.35),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                child: selected
                    ? const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 18,
                      )
                    : null,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _IconPickerGrid extends StatelessWidget {
  final List<IconData> icons;
  final IconData selectedIcon;
  final Color selectedColor;
  final ValueChanged<IconData> onSelectIcon;

  const _IconPickerGrid({
    required this.icons,
    required this.selectedIcon,
    required this.selectedColor,
    required this.onSelectIcon,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: icons.map((icon) {
        final selected = selectedIcon == icon;

        return GestureDetector(
          onTap: () => onSelectIcon(icon),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? selectedColor : AppColors.surface(context),
              border: Border.all(
                color:
                    selected ? selectedColor : AppColors.innerBorder(context),
              ),
            ),
            child: Icon(
              icon,
              color: selected ? Colors.white : AppColors.textSecondary(context),
              size: 19,
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _BottomActionBar extends StatelessWidget {
  final Color selectedColor;
  final bool canSubmit;
  final bool isCreating;
  final VoidCallback onSubmit;
  final String buttonText;

  const _BottomActionBar({
    required this.selectedColor,
    required this.canSubmit,
    required this.isCreating,
    required this.onSubmit,
    required this.buttonText,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.background(context),
        border: Border(
          top: BorderSide(
            color: AppColors.border(context).withValues(alpha: 0.6),
            width: 0.7,
          ),
        ),
      ),
      child: CustomButton(
        text: buttonText,
        isLoading: isCreating,
        onPressedAsync: canSubmit ? () async => onSubmit() : null,
        backgroundColor: selectedColor,
        foregroundColor: AppColors.foregroundOnAccent(selectedColor),
        height: 50,
        borderRadius: 16,
      ),
    );
  }
}

class _CategoryOption {
  final String key;
  final String displayName;
  final IconData icon;
  final Color color;
  final String? nameEn;

  const _CategoryOption({
    required this.key,
    required this.displayName,
    required this.icon,
    required this.color,
    this.nameEn,
  });
}

class _PeriodOption {
  final String value;
  final String label;
  final IconData icon;

  const _PeriodOption(this.value, this.label, this.icon);
}
