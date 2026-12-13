import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../../../core/extensions/localization_extension.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_durations.dart';
import '../../../core/constants/app_icon_registry.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/services/post_publishing_service.dart';
import '../../../data/models/transaction_model.dart';
import '../../../core/services/tflite_service.dart';
import '../../../core/utils/app_toast.dart';
import '../../../core/utils/budget_name_localizer.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/repositories/user_repository.dart';
import '../../../services/genz_caption_service.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../budget/controllers/budget_controller.dart';
import '../../budget/services/budget_cycle_helper.dart';
import '../../profile/controllers/user_category_controller.dart';
import '../../home/widgets/streak_milestone_dialog.dart';
import '../../profile/controllers/profile_controller.dart';
import '../../profile/widgets/avatar_with_frame.dart';
import '../../../core/services/failed_post_service.dart';
import '../../../data/models/failed_post_model.dart';
import '../controllers/capture_controller.dart';
import '../controllers/receipt_scan_controller.dart';
import '../models/receipt_autofill_policy.dart';
import '../models/receipt_scan_result.dart';
import '../models/image_category_policy.dart';
import '../widgets/receipt_scan_feedback.dart';
import '../widgets/budget_limit_dialog.dart';
import '../models/photobooth_preview_capture.dart';
import '../services/photobooth_canvas.dart';
import '../widgets/amount_calculator_keypad_sheet.dart';
import 'camera_screen.dart';
import 'square_crop_screen.dart';

class PreviewScreen extends StatefulWidget {
  static ImageProvider photoProvider(File file) =>
      ResizeImage(FileImage(file), width: 800);

  final File? imageFile;
  final Future<File> Function(File)? prepareMedia;
  final bool mirrorPendingPhoto;
  final PhotoboothPreviewCapture? photobooth;
  final bool scanReceipt;
  final ReceiptScanSnapshot? receiptSnapshot;
  final File? originalImageFile;
  final SquareCropState? initialCropState;
  final bool isFromGallery;
  final File? videoFile;
  final String mediaType;
  final int? durationMs;
  final String? initialType;
  final String? initialPrivacy;
  final String? initialGroupId;
  final String? initialGroupName;
  final List<String>? initialGroupMemberIds;
  final bool lockType;
  final bool lockPrivacy;
  final bool isGroupContribution;
  final bool isFrontCamera;

  const PreviewScreen({
    super.key,
    required this.imageFile,
    this.prepareMedia,
    this.mirrorPendingPhoto = false,
    this.photobooth,
    this.scanReceipt = false,
    this.receiptSnapshot,
    this.originalImageFile,
    this.initialCropState,
    this.isFromGallery = false,
    this.videoFile,
    this.mediaType = 'image',
    this.durationMs,
    this.initialType,
    this.initialPrivacy,
    this.initialGroupId,
    this.initialGroupName,
    this.initialGroupMemberIds,
    this.lockType = false,
    this.lockPrivacy = false,
    this.isGroupContribution = false,
    this.isFrontCamera = false,
  });

  @override
  State<PreviewScreen> createState() => _PreviewScreenState();
}

class _PreviewScreenState extends State<PreviewScreen> {
  final _receiptScan = ReceiptScanController();
  bool _receiptSnapshotApplied = false;
  int _receiptAmountRevision = 0;
  int _receiptCategoryRevision = 0;
  bool _isAiClassifying = false;
  int _imageCategoryRequest = 0;
  final _categoriesByType = <String, String>{};
  final _manualCategoryTypes = <String>{};
  final amountController = TextEditingController();
  final captionController = TextEditingController();
  String _lastCaptionText = '';
  bool _captionFromRules = false;
  bool _suggestingCaption = false;
  int _captionEditRevision = 0;
  String _captionDraft = '';
  final _recentCaptions = <String>[];
  final ValueNotifier<bool> _hasAmountNotifier = ValueNotifier<bool>(false);

  static const int kMaxAmountDigits = 12;
  static const double kMaxAmountValue = 999999999999;
  static const int kMaxCaptionLength = 70;
  bool _hasShownMaxDigitsWarning = false;

  static const Color _captureBackground = Color(0xFF15171C);

  String type = 'expense';
  String category = 'Ăn uống';
  String privacy = 'private';
  final Set<String> _selectedFriendUids = {};
  String? _selectedGroupId;
  String? _selectedGroupName;
  List<String> _selectedGroupMemberIds = [];
  List<Map<String, dynamic>> _userGroups = [];
  List<Map<String, dynamic>> _friends = [];

  Map<String, dynamic>? get _currentSelectedGroupData {
    if (_selectedGroupId == null || _selectedGroupId!.isEmpty) return null;
    try {
      return _userGroups.firstWhere(
        (g) => (g['id'] ?? g['groupId']) == _selectedGroupId,
      );
    } catch (_) {
      return null;
    }
  }

  double get _currentGroupRemainingBalance {
    final data = _currentSelectedGroupData;
    if (data == null) return 0.0;
    final current = (data['currentAmount'] as num?)?.toDouble() ?? 0.0;
    final spent = (data['spentAmount'] as num?)?.toDouble() ?? 0.0;
    return current - spent;
  }

  bool categoryOpen = false;
  bool _isKeypadOpen = false;
  final ScrollController _previewScrollController = ScrollController();
  bool _loadedBudgets = false;
  bool _loadedUserCategories = false;
  bool _submitTapBusy = false;

  void _openCalculatorKeypad() {
    FocusScope.of(context).unfocus();
    if (!_isKeypadOpen) {
      setState(() {
        _isKeypadOpen = true;
        if (categoryOpen) categoryOpen = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_previewScrollController.hasClients) {
          _previewScrollController.animateTo(
            0,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  void _closeCalculatorKeypad() {
    if (_isKeypadOpen) {
      setState(() => _isKeypadOpen = false);
    }
  }

  double amountValue = 0;

  VideoPlayerController? _videoController;
  bool _isVideoReady = false;

  int? get _effectiveDurationMs {
    if (_videoController != null &&
        _videoController!.value.isInitialized &&
        _videoController!.value.duration > Duration.zero) {
      return _videoController!.value.duration.inMilliseconds;
    }
    return widget.durationMs;
  }

  List<String> _closeFriendUids = [];
  StreamSubscription<List<Map<String, dynamic>>>? _friendsSub;
  StreamSubscription<List<String>>? _closeFriendsSub;
  StreamSubscription<List<Map<String, dynamic>>>? _groupsSub;

  File? _currentImageFile;
  Future<void>? _photoboothResolution;
  Future<void>? _captureResolution;
  File? _preparedCapture;
  File? _originalImageFile;
  SquareCropState? _lastCropState;

  bool get isVideo => widget.mediaType == 'video' && widget.videoFile != null;
  bool get isImage =>
      widget.mediaType == 'image' &&
      (_currentImageFile != null || widget.photobooth != null);

  bool get hasMedia => isImage || isVideo;

  final Map<String, Map<String, dynamic>> categoryMeta = {
    'Ăn uống': {
      'icon': Icons.shopping_cart_outlined,
      'color': AppColors.income,
    },
    'Mua sắm': {
      'icon': Icons.shopping_bag_outlined,
      'color': AppColors.primaryPink,
    },
    'Đi lại': {
      'icon': Icons.directions_bus_outlined,
      'color': AppColors.primaryBlue,
    },
    'Giải trí': {
      'icon': Icons.movie_outlined,
      'color': AppColors.warning,
    },
    'Học tập': {
      'icon': Icons.menu_book_outlined,
      'color': AppColors.primaryPurple,
    },
    'Lương': {
      'icon': Icons.payments_outlined,
      'color': AppColors.income,
    },
    'Quà tặng': {
      'icon': Icons.card_giftcard_rounded,
      'color': AppColors.expense,
    },
    'Khác': {
      'icon': Icons.more_horiz_rounded,
      'color': Color(0xFFAAAAAA),
    },
    'Quỹ nhóm': {
      'icon': Icons.savings_rounded,
      'color': Color(0xFF10B981),
    },
  };

  bool get isContribution {
    return widget.isGroupContribution ||
        (privacy == 'group' &&
            (category == 'Quỹ nhóm' ||
                category == 'Group Fund' ||
                category == context.l10n.groupFundCategory ||
                type == 'income'));
  }

  Color get accentColor {
    if (isContribution) return AppColors.income;
    return type == 'expense' ? AppColors.expense : AppColors.income;
  }

  Color get submitColor {
    if (isContribution) return AppColors.income;
    return type == 'expense' ? AppColors.expense : AppColors.income;
  }

  bool get hasAmountInput {
    return amountController.text.trim().isNotEmpty;
  }

  String get privacyLabel {
    if (privacy == 'group') {
      return _selectedGroupName ?? context.l10n.groupBadge;
    }
    if (privacy == 'private') return context.l10n.private;
    if (privacy == 'close_friends') return context.l10n.closeFriends;
    return context.l10n.everyone;
  }

  IconData get privacyIcon {
    if (privacy == 'group') {
      return Icons.groups_2_rounded;
    }
    if (privacy == 'private') {
      return Icons.lock_outline_rounded;
    }
    if (privacy == 'close_friends') {
      return Icons.star_rounded;
    }
    return Icons.groups_2_outlined;
  }

  IconData get currentCategoryIcon {
    return _iconForCategory(category);
  }

  Color get currentCategoryColor {
    return _colorForCategory(category);
  }

  String _toCanonicalCategory(String label) {
    final l10n = context.l10n;
    final trimmed = label.trim().toLowerCase();
    switch (trimmed) {
      case 'ăn uống':
      case 'food':
        return 'Ăn uống';
      case 'mua sắm':
      case 'shopping':
        return 'Mua sắm';
      case 'đi lại':
      case 'transport':
        return 'Đi lại';
      case 'học tập':
      case 'education':
        return 'Học tập';
      case 'giải trí':
      case 'entertainment':
        return 'Giải trí';
      case 'lương':
      case 'salary':
        return 'Lương';
      case 'quà tặng':
      case 'gift':
        return 'Quà tặng';
      case 'khác':
      case 'other':
        return 'Khác';
      case 'quỹ nhóm':
      case 'group fund':
        return 'Quỹ nhóm';
      default:
        if (trimmed == l10n.food.toLowerCase()) return 'Ăn uống';
        if (trimmed == l10n.shopping.toLowerCase()) return 'Mua sắm';
        if (trimmed == l10n.transport.toLowerCase()) return 'Đi lại';
        if (trimmed == l10n.education.toLowerCase()) return 'Học tập';
        if (trimmed == l10n.entertainment.toLowerCase()) return 'Giải trí';
        if (trimmed == l10n.salary.toLowerCase()) return 'Lương';
        if (trimmed == l10n.gift.toLowerCase()) return 'Quà tặng';
        if (trimmed == l10n.other.toLowerCase()) return 'Khác';
        if (trimmed == l10n.groupFundCategory.toLowerCase()) return 'Quỹ nhóm';
        return label;
    }
  }

  String _localizedCategoryLabel(String categoryValue) {
    final l10n = context.l10n;
    switch (_toCanonicalCategory(categoryValue)) {
      case 'Ăn uống':
        return l10n.food;
      case 'Mua sắm':
        return l10n.shopping;
      case 'Đi lại':
        return l10n.transport;
      case 'Học tập':
        return l10n.education;
      case 'Giải trí':
        return l10n.entertainment;
      case 'Lương':
        return l10n.salary;
      case 'Quà tặng':
        return l10n.gift;
      case 'Khác':
        return l10n.other;
      case 'Quỹ nhóm':
      case 'Group Fund':
        return l10n.groupFundCategory;
      default:
        return BudgetNameLocalizer.display(context, categoryValue);
    }
  }

  @override
  void initState() {
    super.initState();
    captionController.addListener(_onCaptionChanged);
    if (widget.initialType != null) {
      type = widget.initialType!;
    }
    if (widget.initialPrivacy != null) {
      privacy = widget.initialPrivacy!;
    }
    if (widget.initialGroupId != null) {
      _selectedGroupId = widget.initialGroupId;
    }
    if (widget.initialGroupName != null) {
      _selectedGroupName = widget.initialGroupName;
    }
    if (widget.initialGroupMemberIds != null) {
      _selectedGroupMemberIds = widget.initialGroupMemberIds!;
    }
    if (widget.isGroupContribution) {
      category = 'Quỹ nhóm';
    } else if (type == 'income') {
      category = 'Lương';
    }
    _currentImageFile = widget.imageFile;
    _isAiClassifying = _canClassifyCategory;
    final prepare = widget.prepareMedia;
    final source = widget.imageFile ?? widget.videoFile;
    if (prepare != null && source != null) {
      _captureResolution = _resolveCapture(source, prepare);
    }
    final receiptSnapshot = widget.receiptSnapshot;
    if (receiptSnapshot != null) _receiptScan.restoreSnapshot(receiptSnapshot);
    if (widget.photobooth != null) {
      _photoboothResolution = _resolvePhotoboothImage();
    }
    _originalImageFile = widget.originalImageFile;
    _lastCropState = widget.initialCropState;
    _prepareVideoIfNeeded();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.scanReceipt && widget.receiptSnapshot == null) {
        _startReceiptScan();
      }
      unawaited(_autoClassifyCategory());
      final uid = context.read<AuthController>().user?.uid;
      if (uid != null && uid.isNotEmpty) {
        final userRepo = context.read<UserRepository>();

        _friendsSub = userRepo.streamFriends(uid).listen((friendsList) {
          if (mounted) {
            setState(() {
              _friends = friendsList;
            });
          }
        });

        _closeFriendsSub = userRepo.streamCloseFriendIds(uid).listen((ids) {
          if (mounted) {
            setState(() {
              _closeFriendUids = ids;
              if (_closeFriendUids.isEmpty && privacy == 'close_friends') {
                privacy = 'friends';
              }
            });
          }
        });

        _groupsSub = userRepo.streamGroups(uid).listen((groupsList) {
          if (mounted) {
            setState(() {
              _userGroups = groupsList;
            });
          }
        });
      }
    });
  }

  Future<void> _resolveCapture(
      File source, Future<File> Function(File) prepare) async {
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    try {
      final file = await prepare(source);
      if (!mounted) return;
      setState(() {
        _preparedCapture = file;
        if (!isVideo) _currentImageFile = file;
      });
    } catch (error) {
      debugPrint('Captured media preparation failed: $error');
      if (mounted) {
        AppToast.show(
            context,
            isVideo
                ? context.l10n.momentViewerSaveVideoFailed
                : context.l10n.cropFailed);
      }
    }
  }

  Future<void> _resolvePhotoboothImage() async {
    try {
      final file = await widget.photobooth!.file;
      if (file == null) throw StateError('Photobooth capture was cancelled');
      if (!mounted) return;
      setState(() => _currentImageFile = file);
    } catch (error, stack) {
      debugPrint('Preview photobooth export failed: $error\n$stack');
      if (!mounted) return;
      AppToast.show(context, context.l10n.photoboothCaptureError);
    }
  }

  Future<bool> _ensureMediaReady() async {
    if (_captureResolution != null) {
      await _captureResolution;
      if (!mounted || _preparedCapture == null) return false;
    }
    if (widget.photobooth == null) return mounted;
    await _photoboothResolution;
    if (!mounted) return false;
    if (_currentImageFile == null) {
      AppToast.show(context, context.l10n.photoboothCaptureError);
      return false;
    }
    return true;
  }

  Future<void> _openCropEditor() async {
    if (_captureResolution != null && !await _ensureMediaReady()) return;
    if (!mounted) return;
    final imageToCrop = _originalImageFile ?? _currentImageFile;
    if (imageToCrop == null) return;

    SquareCropState? updatedCropState;
    final cropped = await Navigator.push<File>(
      context,
      MaterialPageRoute(
        builder: (_) => SquareCropScreen(
          imageFile: imageToCrop,
          initialState: _lastCropState,
          onStateSaved: (state) {
            updatedCropState = state;
          },
        ),
      ),
    );
    if (cropped != null && mounted) {
      setState(() {
        _currentImageFile = cropped;
        _categoriesByType
            .removeWhere((type, _) => !_manualCategoryTypes.contains(type));
        if (updatedCropState != null) {
          _lastCropState = updatedCropState;
        }
      });
      unawaited(_autoClassifyCategory());
    }
  }

  bool get _canClassifyCategory =>
      !isVideo &&
      (_currentImageFile != null || widget.photobooth != null) &&
      !widget.scanReceipt &&
      widget.receiptSnapshot == null &&
      !widget.isGroupContribution &&
      !(privacy == 'group' && type == 'income') &&
      !_categoriesByType.containsKey(type);

  Future<void> _autoClassifyCategory() async {
    if (!_canClassifyCategory) return;
    final request = ++_imageCategoryRequest;
    final originalType = type;
    setState(() {
      categoryOpen = false;
      _isAiClassifying = true;
    });
    try {
      if (_captureResolution != null && !await _ensureMediaReady()) return;
      if (!mounted || request != _imageCategoryRequest) return;
      final file = _currentImageFile;
      final photobooth = widget.photobooth;
      if (file == null && photobooth == null) return;
      final AiCategoryResult result;
      if (photobooth != null) {
        final bytes = await photobooth.categoryImage;
        if (!mounted ||
            request != _imageCategoryRequest ||
            type != originalType) {
          return;
        }
        result = await TFLiteService.instance.classifyImageBytes(bytes);
      } else {
        result = await TFLiteService.instance.classifyImage(file!.path);
      }
      if (!mounted ||
          request != _imageCategoryRequest ||
          (photobooth == null && file?.path != _currentImageFile?.path) ||
          type != originalType) {
        return;
      }
      final suggested = ImageCategoryPolicy.categoryFor(result,
          type: type,
          manualEdit: _manualCategoryTypes.contains(type),
          isBill: widget.scanReceipt || widget.receiptSnapshot != null,
          isContribution: isContribution);
      setState(() {
        if (suggested != null) _setCategory(suggested);
        _categoriesByType[originalType] = category;
      });
    } catch (error) {
      // Optional suggestion: manual category selection remains available.
      debugPrint('Image category unavailable (${error.runtimeType})');
    } finally {
      if (mounted && request == _imageCategoryRequest) {
        setState(() => _isAiClassifying = false);
      }
    }
  }

  Future<void> _prepareVideoIfNeeded() async {
    if (!isVideo) return;

    final file = widget.videoFile;
    if (file == null) return;

    final controller = VideoPlayerController.file(file);
    _videoController = controller;

    try {
      await controller.initialize();
      if (!mounted) return;
      await controller.setLooping(true);
      if (!mounted) return;
      await controller.setVolume(0);
      if (!mounted) return;
      await controller.play();

      if (!mounted) return;

      setState(() {
        _isVideoReady = true;
      });
    } catch (e) {
      debugPrint('Preview video init error: $e');
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final snapshot = widget.receiptSnapshot;
    if (!_receiptSnapshotApplied && snapshot != null) {
      _receiptSnapshotApplied = true;
      final result = snapshot.result;
      if (result != null) {
        _applyReceiptResult(
            result,
            ReceiptAutofillPolicy(
                amountRevision: _receiptAmountRevision,
                categoryRevision: _receiptCategoryRevision,
                currency: context.read<ProfileController>().currency));
      }
    }

    if (!_loadedBudgets) {
      final uid = context.read<AuthController>().user?.uid;

      if (uid != null) {
        context.read<BudgetController>().load(uid);
      }

      _loadedBudgets = true;
    }

    if (!_loadedUserCategories) {
      final uid = context.read<AuthController>().user?.uid;

      if (uid != null) {
        context.read<UserCategoryController>().load(uid);
      }

      _loadedUserCategories = true;
    }
  }

  @override
  void dispose() {
    _receiptScan.dispose();
    widget.photobooth?.dispose();
    _previewScrollController.dispose();
    _hasAmountNotifier.dispose();
    _friendsSub?.cancel();
    _closeFriendsSub?.cancel();
    _groupsSub?.cancel();
    amountController.dispose();
    captionController.removeListener(_onCaptionChanged);
    captionController.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  List<String> _mergedExpenseCategoryLabels(
    BuildContext context, {
    required bool listen,
  }) {
    final l10n = context.l10n;

    BudgetController budgetController(BuildContext ctx) =>
        listen ? ctx.watch<BudgetController>() : ctx.read<BudgetController>();

    UserCategoryController userCategoryController(BuildContext ctx) => listen
        ? ctx.watch<UserCategoryController>()
        : ctx.read<UserCategoryController>();

    final seen = <String>{};
    final out = <String>[];

    void addRaw(String raw) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return;

      final key = _toCanonicalCategory(trimmed).toLowerCase();
      if (seen.contains(key)) return;

      seen.add(key);
      out.add(trimmed);
    }

    final isGroupMode = privacy == 'group';

    // When in group mode, hide personal budgets and custom categories
    if (!isGroupMode) {
      // 1. Prioritize user created budgets at top (excluding pure overall total budgets)
      for (final budget in budgetController(context).budgets) {
        if (!BudgetCycleHelper.isTotalBudgetName(budget.name)) {
          addRaw(budget.name);
        }
      }

      // 2. User custom categories
      for (final uc in userCategoryController(context).categoriesForExpense()) {
        addRaw(uc.name);
      }
    }

    // 3. Default expense categories
    if (isGroupMode || widget.isGroupContribution) {
      addRaw(l10n.groupFundCategory);
    }
    for (final label in [
      l10n.food,
      l10n.shopping,
      l10n.transport,
      l10n.entertainment,
      l10n.education,
      l10n.other,
    ]) {
      addRaw(label);
    }

    return out;
  }

  List<String> _mergedIncomeCategoryLabels(
    BuildContext context, {
    required bool listen,
  }) {
    final l10n = context.l10n;

    UserCategoryController userCategoryController(BuildContext ctx) => listen
        ? ctx.watch<UserCategoryController>()
        : ctx.read<UserCategoryController>();

    final seen = <String>{};
    final out = <String>[];

    void addRaw(String raw) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return;

      final key = _toCanonicalCategory(trimmed);
      if (seen.contains(key)) return;

      seen.add(key);
      out.add(trimmed);
    }

    final isGroupMode = privacy == 'group';

    if (isGroupMode || widget.isGroupContribution) {
      addRaw(l10n.groupFundCategory);
    }

    for (final label in [
      l10n.salary,
      l10n.gift,
      l10n.other,
    ]) {
      addRaw(label);
    }

    if (!isGroupMode) {
      for (final uc in userCategoryController(context).categoriesForIncome()) {
        addRaw(uc.name);
      }
    }

    return out;
  }

  List<String> currentCategories(BuildContext context) {
    if (type == 'income') {
      return _mergedIncomeCategoryLabels(context, listen: true);
    }

    return _mergedExpenseCategoryLabels(context, listen: true);
  }

  List<String> expenseCategoriesForAction() {
    return _mergedExpenseCategoryLabels(context, listen: false);
  }

  List<String> incomeCategoriesForAction() {
    return _mergedIncomeCategoryLabels(context, listen: false);
  }

  IconData _iconForCategory(String label) {
    final budget = context.read<BudgetController>().findBudgetByName(label);

    if (budget != null) {
      return AppIconRegistry.fromCodePoint(budget.iconCodePoint);
    }

    final userCat = context.read<UserCategoryController>().findByName(label);

    if (userCat != null) {
      return AppIconRegistry.fromCodePoint(userCat.iconCodePoint);
    }

    final lookupLabel = _toCanonicalCategory(label);

    final defaultIcon = categoryMeta[lookupLabel]?['icon'] as IconData?;

    if (defaultIcon != null) {
      return defaultIcon;
    }

    return Icons.account_balance_wallet_outlined;
  }

  Color _colorForCategory(String label) {
    final budget = context.read<BudgetController>().findBudgetByName(label);

    if (budget != null) {
      final cleaned = budget.colorHex.replaceAll('#', '');

      if (cleaned.length == 6) {
        return Color(int.parse('FF$cleaned', radix: 16));
      }
    }

    final userCat = context.read<UserCategoryController>().findByName(label);

    if (userCat != null) {
      final cleaned = userCat.colorHex.replaceAll('#', '');

      if (cleaned.length == 6) {
        return Color(int.parse('FF$cleaned', radix: 16));
      }
    }

    final lookupLabel = _toCanonicalCategory(label);

    final defaultColor = categoryMeta[lookupLabel]?['color'] as Color?;

    if (defaultColor != null) {
      return defaultColor;
    }

    return AppColors.primaryBlue;
  }

  void _closeCaptureFlow() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context, 'close');
    } else {
      Navigator.of(context).pushNamedAndRemoveUntil(
        RouteNames.mainShell,
        (route) => false,
      );
    }
  }

  void _showMaxDigitsWarning() {
    if (_hasShownMaxDigitsWarning) return;
    _hasShownMaxDigitsWarning = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: AppDurations.snackBar,
          content: Text(context.l10n.maxAmountDigits),
          behavior: SnackBarBehavior.floating,
        ),
      );
    });
  }

  String get _captionCategory =>
      isContribution ? 'Quỹ nhóm' : _toCanonicalCategory(category);

  String get _captionLanguage => Localizations.localeOf(context).languageCode;

  void _onCaptionChanged() {
    if (_lastCaptionText == captionController.text) return;
    _lastCaptionText = captionController.text;
    _captionDraft = _lastCaptionText;
    _captionEditRevision++;
    _captionFromRules = false;
  }

  String _setCaption(String text, {required bool fromRules}) {
    final caption = text
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .characters
        .take(kMaxCaptionLength)
        .toString()
        .trimRight();
    _lastCaptionText = caption;
    _captionFromRules = fromRules;
    captionController.value = TextEditingValue(
      text: caption,
      selection: TextSelection.collapsed(offset: caption.length),
    );
    return caption;
  }

  String _suggestCaption() => _setCaption(
        GenZCaptionService.instance.fallbackCaption(
          category: _captionCategory,
          language: _captionLanguage,
          draft: _captionDraft,
          displayed: captionController.text,
        ),
        fromRules: true,
      );

  void _onCaptionWandPressed() {
    if (_suggestingCaption || _submitTapBusy) return;
    _closeCalculatorKeypad();
    unawaited(_generateCaptionSuggestion());
  }

  Future<void> _generateCaptionSuggestion() async {
    final revision = _captionEditRevision;
    final language = _captionLanguage;
    final draft = _captionDraft;
    final displayed = captionController.text;
    final service = GenZCaptionService.instance;
    setState(() => _suggestingCaption = true);
    try {
      final pendingPhoto = _photoboothResolution;
      if (!isVideo && _previewPhoto == null && pendingPhoto != null) {
        await pendingPhoto.timeout(const Duration(seconds: 2),
            onTimeout: () {});
      }
      if (!mounted || _submitTapBusy || revision != _captionEditRevision) {
        return;
      }
      final photo = isVideo ? null : _previewPhoto;
      if (photo == null &&
          displayed.trim().isNotEmpty &&
          (widget.scanReceipt || widget.receiptSnapshot != null)) {
        _showCaptionSuggestionFailure();
        return;
      }
      final category = _captionCategory;
      final result = await service.suggest(
        photo: photo,
        category: category,
        language: language,
        draft: draft,
        recent: [..._recentCaptions, draft, displayed],
      );
      if (!mounted ||
          _submitTapBusy ||
          revision != _captionEditRevision ||
          category != _captionCategory ||
          (!isVideo && photo?.path != _previewPhoto?.path)) {
        return;
      }
      final suggestion = result.poolUnavailable
          ? service.fallbackCaption(
              category: category,
              language: language,
              draft: draft,
              displayed: displayed,
            )
          : result.caption;
      if (suggestion == null || suggestion.trim().isEmpty) {
        _showCaptionSuggestionFailure();
        return;
      }
      final caption =
          _setCaption(suggestion, fromRules: result.poolUnavailable);
      _recentCaptions.add(caption);
      if (_recentCaptions.length > 5) _recentCaptions.removeAt(0);
    } finally {
      if (mounted) setState(() => _suggestingCaption = false);
    }
  }

  void _showCaptionSuggestionFailure() {
    AppToast.show(
      context,
      _captionLanguage == 'en'
          ? 'Could not suggest a caption. You can still write your own.'
          : 'Chưa gợi ý được chú thích. Bạn vẫn có thể tự nhập.',
    );
  }

  void _setCategory(String value) {
    if (value == category) return;
    category = value;
    if (_captionFromRules && !_suggestingCaption) _suggestCaption();
  }

  void _startReceiptScan() {
    // OCR must read exactly the saved image displayed in the preview.
    final file = _currentImageFile;
    if (!mounted ||
        file == null ||
        type != 'expense' ||
        isContribution ||
        _receiptScan.phase == ReceiptScanPhase.loading) {
      return;
    }
    final policy = ReceiptAutofillPolicy(
      amountRevision: _receiptAmountRevision,
      categoryRevision: _receiptCategoryRevision,
      currency: context.read<ProfileController>().currency,
    );
    unawaited(
        _readReceipt(file, policy).catchError((Object error, StackTrace stack) {
      debugPrint('Receipt autofill failed (${error.runtimeType})\n$stack');
      if (mounted) AppToast.show(context, context.l10n.receiptFailed);
    }));
  }

  Future<void> _readReceipt(File file, ReceiptAutofillPolicy policy) async {
    final result = await _receiptScan.scan(file);
    if (!mounted || result == null) return;
    _applyReceiptResult(result, policy);
  }

  void _applyReceiptResult(
      ReceiptScanResult result, ReceiptAutofillPolicy policy) {
    final currency = context.read<ProfileController>().currency;
    final expense = type == 'expense' && !isContribution;
    setState(() {
      final usd = currency == 'USD' && result.usdCents != null;
      final amount = usd ? result.usdCents : result.amountVnd;
      if (amount != null &&
          amount > 0 &&
          amount <= (usd ? kMaxAmountValue * 100 : kMaxAmountValue) &&
          policy.canFillAmount(
              receiptCurrency: usd ? 'USD' : 'VND',
              currentRevision: _receiptAmountRevision,
              currentText: amountController.text,
              currentCurrency: currency,
              isExpense: expense)) {
        amountController.text = usd
            ? result.usdText!
            : NumberFormat.decimalPattern('vi_VN').format(amount);
        _onAmountChanged(amountController.text);
      }
      final suggested = result.category;
      if (suggested != null &&
          policy.canFillCategory(
              currentRevision: _receiptCategoryRevision, isExpense: expense)) {
        _setCategory(suggested.category);
        _categoriesByType[type] = category;
      }
    });
  }

  void _onAmountChanged(String value) {
    _receiptAmountRevision++;
    final currency = context.read<ProfileController>().currency;

    final raw = currency == 'USD'
        ? value.replaceAll(RegExp(r'[^0-9.]'), '')
        : value.replaceAll(RegExp(r'[^0-9]'), '');

    final digitCount = (currency == 'USD' ? raw.split('.').first : raw).length;

    if (digitCount < kMaxAmountDigits) {
      _hasShownMaxDigitsWarning = false;
    }

    final inputAmount = double.tryParse(raw) ?? 0;

    amountValue = AppCurrencyFormatter.toVnd(
      inputAmount: inputAmount,
      currency: currency,
    );

    final hasInput = amountValue > 0;
    if (_hasAmountNotifier.value != hasInput) {
      _hasAmountNotifier.value = hasInput;
    }
  }

  String _formatMoney(double value) {
    final currency = context.read<ProfileController>().currency;

    return AppCurrencyFormatter.formatFromVnd(
      amountVnd: value,
      currency: currency,
    );
  }

  String _formatDurationLabel() {
    final duration = _effectiveDurationMs;

    if (duration == null || duration <= 0) {
      return 'Video';
    }

    final totalSeconds = duration / 1000.0;
    if ((totalSeconds - totalSeconds.round()).abs() < 0.08) {
      return '${totalSeconds.round()}s';
    }
    final seconds = totalSeconds.toStringAsFixed(1);
    return '${seconds}s';
  }

  Future<bool> _confirmIfBudgetWillExceed() async {
    if (type != 'expense' || privacy == 'group') return true;

    final budgetCtrl = context.read<BudgetController>();
    final budget =
        budgetCtrl.findApplicableBudgetForExpense(category: category);

    if (budget == null) return true;
    if (budget.limitAmount <= 0) return true;

    final nextSpent = budget.spentAmount + amountValue;

    if (nextSpent <= budget.limitAmount) return true;

    final overAmount = nextSpent - budget.limitAmount;
    final overText = _formatMoney(overAmount);
    final limitText = _formatMoney(budget.limitAmount);

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => BudgetLimitDialog(
        budgetName: BudgetNameLocalizer.display(context, budget.name,
            budgetNameEn: budget.nameEn),
        limit: limitText,
        over: overText,
      ),
    );

    return ok == true;
  }

  Future<void> _shareMoment() async {
    if (!await _ensureMediaReady() || !mounted) return;
    if (!hasMedia) {
      return;
    }

    try {
      final currency = context.read<ProfileController>().currency;

      final rawAmount = currency == 'USD'
          ? amountController.text.replaceAll(RegExp(r'[^0-9.]'), '')
          : amountController.text.replaceAll(RegExp(r'[^0-9]'), '');

      final inputAmount = double.tryParse(rawAmount) ?? 0;

      final amountVnd = AppCurrencyFormatter.toVnd(
        inputAmount: inputAmount,
        currency: currency,
      );

      final amountText = AppCurrencyFormatter.formatFromVnd(
        amountVnd: amountVnd,
        currency: currency,
      );

      final privacyText = privacy == 'private'
          ? context.l10n.private
          : (privacy == 'close_friends'
              ? context.l10n.closeFriends
              : (privacy == 'group'
                  ? (_selectedGroupName ?? context.l10n.groupBadge)
                  : context.l10n.everyone));

      final shareText = StringBuffer()
        ..writeln('Meme')
        ..writeln()
        ..writeln(context.l10n.shareType(isContribution
            ? context.l10n.groupFundDeposit
            : (type == 'expense' ? context.l10n.expense : context.l10n.income)))
        ..writeln(
            context.l10n.shareCategory(_localizedCategoryLabel(category)));

      if (amountController.text.trim().isNotEmpty) {
        shareText.writeln(context.l10n.shareAmount(
            '${(isContribution ? '+' : (type == 'expense' ? '-' : '+'))}$amountText'));
      }

      final captionText = captionController.text.trim();
      if (captionText.isNotEmpty) {
        shareText.writeln(context.l10n.shareDetails(captionText));
      }

      shareText.writeln(context.l10n.sharePrivacy(privacyText));

      final mediaFile =
          isVideo ? (_preparedCapture ?? widget.videoFile) : _currentImageFile;

      if (mediaFile != null && await mediaFile.exists()) {
        final tempDir = await getTemporaryDirectory();
        final ext = mediaFile.path.split('.').last.toLowerCase();
        final safeExt = ext.isEmpty ? (isVideo ? 'mp4' : 'jpg') : ext;

        final shareFile = File(
          '${tempDir.path}/meme_share_${DateTime.now().millisecondsSinceEpoch}.$safeExt',
        );

        await mediaFile.copy(shareFile.path);

        await SharePlus.instance.share(ShareParams(
          files: [XFile(shareFile.path)],
          text: shareText.toString(),
        ));
        return;
      }

      await SharePlus.instance.share(ShareParams(text: shareText.toString()));
    } catch (_) {
      if (!mounted) return;
      AppToast.show(context, context.l10n.cannotShareNow);
    }
  }

  Future<void> _saveTransaction() async {
    if (!await _ensureMediaReady() || !mounted) return;
    final currentCurrency = context.read<ProfileController>().currency;

    final rawAmount = currentCurrency == 'USD'
        ? amountController.text.replaceAll(RegExp(r'[^0-9.]'), '')
        : amountController.text.replaceAll(RegExp(r'[^0-9]'), '');

    final inputAmount = double.tryParse(rawAmount) ?? 0;

    amountValue = AppCurrencyFormatter.toVnd(
      inputAmount: inputAmount,
      currency: currentCurrency,
    );

    if (amountValue <= 0) {
      AppToast.show(
        context,
        context.l10n.enterValidAmount,
      );
      return;
    }

    if (amountValue > kMaxAmountValue) {
      AppToast.show(
        context,
        context.l10n.amountLimitExceeded,
      );
      return;
    }

    // Kiểm tra số dư quỹ nhóm nếu đang ở tab Chi tiêu cho nhóm (không phải nạp quỹ)
    if (privacy == 'group' &&
        type == 'expense' &&
        !isContribution &&
        _selectedGroupId != null &&
        _selectedGroupId!.isNotEmpty) {
      final remainingBalance = _currentGroupRemainingBalance;
      if (amountValue > remainingBalance) {
        final balText = _formatMoney(remainingBalance);
        AppToast.show(
          context,
          context.l10n.groupExpenseExceedsBalance(balText),
        );
        return;
      }
    }

    final shouldContinue = await _confirmIfBudgetWillExceed();
    if (!shouldContinue || !mounted) return;

    final capture = context.read<CaptureController>();
    final uid = context.read<AuthController>().user?.uid;

    if (uid == null) return;

    if (isVideo && widget.videoFile != null) {
      capture.setVideo(
        _preparedCapture ?? widget.videoFile!,
        durationMs: _effectiveDurationMs,
        isFrontCamera: widget.isFrontCamera,
      );
    } else if (_currentImageFile != null) {
      capture.setImage(
        _currentImageFile!,
        isFrontCamera: widget.isFrontCamera,
      );
    } else {
      capture.clearMedia();
    }

    final selectedIcon = _iconForCategory(category);
    final selectedColor = _colorForCategory(category);

    final selectedColorHex =
        '#${selectedColor.toARGB32().toRadixString(16).substring(2).toUpperCase()}';

    final location = capture.selectedLocation;
    final groupContribution = isContribution;
    final effectiveType = groupContribution ? 'expense' : type;

    // Resolve effective privacy, close friends, and group
    String effectivePrivacy = 'friends';
    List<String> effectiveCloseFriends = const [];
    bool effectiveSharedToFeed = true;
    String? effectiveGroupId;
    String? effectiveGroupName;
    List<String> effectiveGroupMemberIds = const [];

    if (privacy == 'private') {
      effectivePrivacy = 'private';
      effectiveSharedToFeed = false;
    } else if (privacy == 'friends') {
      effectivePrivacy = 'friends';
      effectiveSharedToFeed = true;
    } else if (privacy == 'close_friends') {
      effectivePrivacy = 'close_friends';
      effectiveSharedToFeed = true;
      effectiveCloseFriends = _closeFriendUids;
    } else if (privacy == 'group' && _selectedGroupId != null) {
      effectivePrivacy = 'group';
      effectiveSharedToFeed = true;
      effectiveGroupId = _selectedGroupId;
      effectiveGroupName = _selectedGroupName;
      effectiveGroupMemberIds = _selectedGroupMemberIds;
    } else if (_selectedFriendUids.isNotEmpty) {
      effectivePrivacy = 'close_friends';
      effectiveSharedToFeed = true;
      effectiveCloseFriends = _selectedFriendUids.toList();
    }

    final currentCaption = captionController.text.trim();
    final canonicalCategory = _captionCategory;
    final mediaFile = _currentImageFile ?? _preparedCapture ?? widget.videoFile;

    // Create draft failed post in local persistent storage so it persists if offline/error
    FailedPostModel? draftFailedPost;
    if (mediaFile != null) {
      try {
        draftFailedPost = await FailedPostService.instance.saveFailedPost(
          userId: uid,
          amount: amountValue,
          type: effectiveType,
          category: canonicalCategory,
          caption: currentCaption,
          note: '',
          mediaFile: mediaFile,
          mediaType: isVideo ? 'video' : 'image',
          durationMs: widget.durationMs,
          sharedToFeed: effectiveSharedToFeed,
          privacy: effectivePrivacy,
          closeFriendUids: effectiveCloseFriends,
          groupId: effectiveGroupId,
          groupName: effectiveGroupName,
          groupMemberIds: effectiveGroupMemberIds,
          categoryIconCodePoint: selectedIcon.codePoint,
          categoryColorHex: selectedColorHex,
          locationName: location?.locationName ?? '',
          latitude: location?.latitude,
          longitude: location?.longitude,
          isGroupContribution: groupContribution,
          isGroupExpense: effectivePrivacy == 'group' &&
              !groupContribution &&
              effectiveGroupId != null,
          isFrontCamera: widget.isFrontCamera,
        );
      } catch (e) {
        debugPrint('Failed to save draft failed post: $e');
      }
    }

    // Launch background post publish
    PostPublishingService.instance.publishPost(
      draft: TransactionModel(
        id: draftFailedPost?.id ??
            'upload:$uid:${DateTime.now().microsecondsSinceEpoch}',
        userId: uid,
        amount: amountValue,
        type: effectiveType,
        category: canonicalCategory,
        caption: currentCaption,
        note: '',
        imageUrl: isVideo ? '' : mediaFile?.path ?? '',
        mediaType: isVideo ? 'video' : 'image',
        createdAt: DateTime.now(),
        locationName: location?.locationName ?? '',
        sharedToFeed: effectiveSharedToFeed,
        privacy: effectivePrivacy,
        groupId: effectiveGroupId,
        groupName: effectiveGroupName,
        categoryIconCodePoint: selectedIcon.codePoint,
        categoryColorHex: selectedColorHex,
        isGroupContribution: groupContribution,
      ),
      mediaFile: mediaFile,
      isVideo: isVideo,
      category: canonicalCategory,
      categoryIconCodePoint: selectedIcon.codePoint,
      categoryColorHex: selectedColorHex,
      uploadTask: () async {
        final savedTx = await capture.saveTransaction(
          userId: uid,
          amount: amountValue,
          type: effectiveType,
          category: canonicalCategory,
          caption: currentCaption,
          note: '',
          sharedToFeed: effectiveSharedToFeed,
          privacy: effectivePrivacy,
          closeFriendUids: effectiveCloseFriends,
          groupId: effectiveGroupId,
          groupName: effectiveGroupName,
          groupMemberIds: effectiveGroupMemberIds,
          categoryIconCodePoint: selectedIcon.codePoint,
          categoryColorHex: selectedColorHex,
          locationName: location?.locationName ?? '',
          latitude: location?.latitude,
          longitude: location?.longitude,
          isGroupContribution: groupContribution,
          isFrontCamera: widget.isFrontCamera,
          explicitImageFile: isVideo ? null : mediaFile,
          explicitVideoFile: isVideo ? mediaFile : null,
          explicitMediaType: isVideo ? 'video' : 'image',
        );

        if (savedTx != null) {
          if (draftFailedPost != null) {
            await FailedPostService.instance
                .deleteFailedPost(draftFailedPost.id);
          }
          final unlockedMilestone = capture.consumeLastUnlockedMilestone();
          if (unlockedMilestone != null) {
            final navContext = AppRoutes.navigatorKey.currentContext;
            if (navContext != null && navContext.mounted) {
              unawaited(StreakMilestoneDialog.show(
                navContext,
                milestone: unlockedMilestone,
              ));
            }
          }
        }
        return savedTx;
      },
    );

    if (!mounted) return;
    if (Navigator.canPop(context)) {
      Navigator.pop(context, true);
    } else {
      Navigator.of(context).pushNamedAndRemoveUntil(
        RouteNames.mainShell,
        (route) => false,
      );
    }
  }

  Widget _buildFloatingCategoryMenu(double previewSize) {
    final budgetController = context.watch<BudgetController>();
    final categories = currentCategories(context);
    final isEn = Localizations.localeOf(context).languageCode == 'en';

    final items = categories.map((label) {
      final budget = budgetController.findBudgetByName(label);
      final isCustomBudget = budget != null;

      return {
        'label': label,
        'displayLabel': _localizedCategoryLabel(label),
        'icon': _iconForCategory(label),
        'color': _colorForCategory(label),
        'isCustomBudget': isCustomBudget,
        'badgeText': isCustomBudget ? (isEn ? 'Budget' : 'Ngân sách') : null,
      };
    }).toList();

    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          width: (previewSize * 0.84).clamp(240.0, 340.0),
          constraints: BoxConstraints(
            maxHeight: (previewSize * 0.68).clamp(160.0, 260.0),
          ),
          decoration: BoxDecoration(
            color: const Color(0xFF14161F).withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.22),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.50),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(items.length, (index) {
                final item = items[index];
                final label = item['label'] as String;
                final displayLabel = item['displayLabel'] as String;
                final color = item['color'] as Color;
                final icon = item['icon'] as IconData;
                final badgeText = item['badgeText'] as String?;
                final isSelected = category.trim().toLowerCase() ==
                        label.trim().toLowerCase() ||
                    _toCanonicalCategory(category).toLowerCase() ==
                        _toCanonicalCategory(label).toLowerCase();

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _receiptCategoryRevision++;
                          final isBudget = item['isCustomBudget'] == true;
                          _setCategory(
                              isBudget ? label : _toCanonicalCategory(label));
                          _manualCategoryTypes.add(type);
                          _categoriesByType[type] = category;
                          categoryOpen = false;
                        });
                      },
                      child: Container(
                        height: 46,
                        color: isSelected
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.transparent,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: color.withValues(alpha: 0.22),
                              ),
                              child: Center(
                                child: Icon(
                                  icon,
                                  color: color,
                                  size: 15,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      displayLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: isSelected
                                            ? Colors.white
                                            : Colors.white70,
                                        fontSize: 13.5,
                                        fontWeight: isSelected
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (badgeText != null) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.amber
                                            .withValues(alpha: 0.22),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: Colors.amber
                                              .withValues(alpha: 0.5),
                                          width: 0.8,
                                        ),
                                      ),
                                      child: Text(
                                        badgeText,
                                        style: const TextStyle(
                                          color: Color(0xFFFBBF24),
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (isSelected)
                              const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (index != items.length - 1)
                      Divider(
                        height: 1,
                        thickness: 0.8,
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  void _notifyPrivacyTagAdjustmentIfNeeded(String newPrivacy) {
    final text = captionController.text.trim();
    if (text.isEmpty) return;

    final mentionRegex = RegExp(r'@([a-zA-Z0-9_.]+)');
    final matches = mentionRegex.allMatches(text);
    if (matches.isEmpty) return;

    final isEn = Localizations.localeOf(context).languageCode == 'en';

    if (newPrivacy == 'private') {
      AppToast.show(
        context,
        isEn
            ? 'Private mode: tagged friends will appear as plain text.'
            : 'Khoảnh khắc riêng tư: thẻ bạn bè sẽ hiển thị dạng chữ thường.',
      );
    } else if (newPrivacy == 'close_friends') {
      AppToast.show(
        context,
        isEn
            ? 'Close friends mode: non-close friends will appear as plain text.'
            : 'Chế độ bạn thân: bạn bè không thuộc Bạn thân sẽ hiển thị chữ thường.',
      );
    }
  }

  Widget _typeSwitch() {
    final isExpense = !isContribution && type == 'expense';
    final activeColor = isContribution
        ? AppColors.income
        : (isExpense ? AppColors.expense : AppColors.income);

    if (widget.lockType) {
      return Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: const Color(0xFF14161F).withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(AppSizes.radiusPill),
          border: Border.all(
            color: activeColor.withValues(alpha: 0.35),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: activeColor.withValues(alpha: 0.15),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: activeColor,
              ),
              child: Icon(
                isContribution
                    ? Icons.arrow_downward_rounded
                    : (isExpense
                        ? Icons.arrow_outward_rounded
                        : Icons.arrow_downward_rounded),
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              isContribution
                  ? context.l10n.groupFundDeposit
                  : (isExpense ? context.l10n.expense : context.l10n.income),
              style: TextStyle(
                color: activeColor,
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.lock_rounded,
              color: activeColor.withValues(alpha: 0.7),
              size: 14,
            ),
          ],
        ),
      );
    }

    void switchType(String nextType) {
      if (type == nextType) return;
      HapticFeedback.selectionClick();

      final categories = nextType == 'expense'
          ? expenseCategoriesForAction()
          : incomeCategoriesForAction();

      setState(() {
        _receiptCategoryRevision++;
        _imageCategoryRequest++;
        type = nextType;
        _setCategory(
            _categoriesByType[type] ?? _toCanonicalCategory(categories.first));
        _isAiClassifying = _canClassifyCategory;
        categoryOpen = false;
      });

      _onAmountChanged(amountController.text);
      unawaited(_autoClassifyCategory());
    }

    void switchToExpense() => switchType('expense');
    void switchToIncome() => switchType('income');

    const switchWidth = 104.0;
    const switchHeight = 46.0;
    const thumbSize = 38.0;

    return Container(
      width: switchWidth,
      height: switchHeight,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF14161F).withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(AppSizes.radiusPill),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.10),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Animated sliding thumb with gradient and glow
          AnimatedAlign(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: isExpense ? Alignment.centerLeft : Alignment.centerRight,
            child: Container(
              width: thumbSize,
              height: thumbSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isExpense
                      ? [
                          const Color(0xFFFF4D4D),
                          const Color(0xFFE52E2E),
                        ]
                      : [
                          const Color(0xFF00E676),
                          const Color(0xFF00C853),
                        ],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.25),
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: (isExpense
                            ? const Color(0xFFFF3B30)
                            : const Color(0xFF00E676))
                        .withValues(alpha: 0.40),
                    blurRadius: 10,
                    spreadRadius: 0.5,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Center(
                child: Icon(
                  isExpense
                      ? Icons.arrow_outward_rounded
                      : Icons.arrow_downward_rounded,
                  color: Colors.white,
                  size: isExpense ? 19 : 20,
                ),
              ),
            ),
          ),

          // Interactive row with two click targets and inactive icon hints
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: switchToExpense,
                  child: Container(
                    color: Colors.transparent,
                    alignment: Alignment.center,
                    child: isExpense
                        ? const SizedBox.shrink()
                        : Icon(
                            Icons.arrow_outward_rounded,
                            size: 19,
                            color: Colors.white.withValues(alpha: 0.32),
                          ),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: switchToIncome,
                  child: Container(
                    color: Colors.transparent,
                    alignment: Alignment.center,
                    child: !isExpense
                        ? const SizedBox.shrink()
                        : Icon(
                            Icons.arrow_downward_rounded,
                            size: 20,
                            color: Colors.white.withValues(alpha: 0.32),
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

  Widget _bottomAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSizes.radiusPill),
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.05),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.10),
              ),
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
        const SizedBox(height: 7),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.65),
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // Exporting a square copy changes the saved file, not the displayed photo.
  bool get _showCapturedSource =>
      widget.prepareMedia != null &&
      widget.imageFile != null &&
      (_currentImageFile == widget.imageFile ||
          _currentImageFile == _preparedCapture);

  File? get _previewPhoto =>
      _showCapturedSource ? widget.imageFile : _currentImageFile;

  Widget _buildPreviewMedia(double previewSize, String currency) {
    final showCapturedSource = _showCapturedSource;
    final displayFile = _previewPhoto;
    final hasMedia = isVideo || isImage;
    final borderColor = hasMedia
        ? Colors.white.withValues(alpha: 0.12)
        : currentCategoryColor.withValues(alpha: 0.45);

    return Center(
      child: Container(
        width: previewSize,
        height: previewSize,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(56),
          border: Border.all(
            color: borderColor,
            width: hasMedia ? 1.5 : 2.0,
          ),
          boxShadow: [
            BoxShadow(
              color: hasMedia
                  ? Colors.black.withValues(alpha: 0.40)
                  : currentCategoryColor.withValues(alpha: 0.28),
              blurRadius: 30,
              spreadRadius: 2,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(54),
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: isVideo
                    ? _VideoPreviewLayer(
                        controller: _videoController,
                        isReady: _isVideoReady,
                        durationLabel: _formatDurationLabel(),
                        isFrontCamera: widget.isFrontCamera,
                      )
                    : widget.photobooth != null
                        ? CustomPaint(
                            painter: PhotoboothCanvasPainter(
                                widget.photobooth!.scene))
                        : displayFile != null
                            ? Transform.flip(
                                flipX: widget.mirrorPendingPhoto &&
                                    showCapturedSource,
                                child: Image(
                                  image:
                                      PreviewScreen.photoProvider(displayFile),
                                  fit: widget.scanReceipt
                                      ? BoxFit.contain
                                      : BoxFit.cover,
                                ))
                            : _CategoryFallbackPreview(
                                color: currentCategoryColor,
                                icon: currentCategoryIcon,
                                label: _localizedCategoryLabel(category),
                              ),
              ),

              if (hasMedia)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.24),
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.06),
                            Colors.black.withValues(alpha: 0.32),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

              // 1. Input Card overlay at bottom
              Positioned(
                left: 14,
                right: 14,
                bottom: 14,
                child: RepaintBoundary(
                  child: _InputOverlayCard(
                    accentColor: accentColor,
                    amountController: amountController,
                    captionController: captionController,
                    amountPrefix:
                        isContribution ? '+' : (type == 'expense' ? '-' : '+'),
                    currency: currency,
                    onTapAmount: _openCalculatorKeypad,
                    onTapCaption: _closeCalculatorKeypad,
                    onSuggestCaption: _onCaptionWandPressed,
                    suggestingCaption: _suggestingCaption,
                    onAmountChanged: _onAmountChanged,
                    onMaxDigitsExceeded: _showMaxDigitsWarning,
                    myUid: context.read<AuthController>().user?.uid ?? '',
                    privacy: privacy,
                    closeFriendUids: _selectedFriendUids.isNotEmpty
                        ? _selectedFriendUids.toList()
                        : _closeFriendUids,
                    groupMemberIds: _selectedGroupMemberIds,
                    groupRemainingBalance: (privacy == 'group' &&
                            type == 'expense' &&
                            !isContribution)
                        ? _currentGroupRemainingBalance
                        : null,
                  ),
                ),
              ),

              // 2. Floating Category Dropdown Pill & Floating Menu in Top-Center
              Positioned(
                top: 8,
                left: 12,
                right: 12,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      GestureDetector(
                        onTap: _isAiClassifying
                            ? null
                            : () {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  categoryOpen = !categoryOpen;
                                });
                              },
                        child: ClipRRect(
                          borderRadius:
                              BorderRadius.circular(AppSizes.radiusPill),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 15,
                                vertical: 8.5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF14161F)
                                    .withValues(alpha: 0.80),
                                borderRadius:
                                    BorderRadius.circular(AppSizes.radiusPill),
                                border: Border.all(
                                  color: Colors.white.withValues(
                                      alpha: categoryOpen ? 0.40 : 0.20),
                                  width: 1.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.25),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: PreviewCategoryScanSlot(
                                request: _imageCategoryRequest,
                                entries: [
                                  if (_isAiClassifying)
                                    for (final label in [
                                      ...categoryMeta.keys.where((label) =>
                                          label != 'Ăn uống' &&
                                          label != 'Quỹ nhóm'),
                                      'Ăn uống',
                                    ])
                                      (
                                        categoryMeta[label]!['icon']
                                            as IconData,
                                        _localizedCategoryLabel(label)
                                      ),
                                ],
                                selection: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        currentCategoryIcon,
                                        color: currentCategoryColor,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 8),
                                      ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxWidth: previewSize * 0.52,
                                        ),
                                        child: Text(
                                          _localizedCategoryLabel(category),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      AnimatedRotation(
                                        turns: categoryOpen ? 0.5 : 0.0,
                                        duration:
                                            const Duration(milliseconds: 180),
                                        curve: Curves.easeOut,
                                        child: const Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                      ),
                                    ]),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (categoryOpen) ...[
                        const SizedBox(height: 8),
                        _buildFloatingCategoryMenu(previewSize),
                      ],
                    ],
                  ),
                ),
              ),

              // 3. Floating Crop Icon Button in Top-Right Corner (Only active for gallery images, top layer of Stack)
              if (isImage &&
                  widget.isFromGallery &&
                  !categoryOpen &&
                  (_originalImageFile != null || _currentImageFile != null))
                Positioned(
                  top: 8,
                  right: 12,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _openCropEditor();
                    },
                    child: Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      child: ClipRRect(
                        borderRadius:
                            BorderRadius.circular(AppSizes.radiusPill),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFF14161F)
                                  .withValues(alpha: 0.85),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.25),
                                width: 1.0,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.crop_rotate_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleSubmitTap() async {
    if (_submitTapBusy || _isAiClassifying || !hasAmountInput) return;
    setState(() => _submitTapBusy = true);
    try {
      await _saveTransaction();
    } finally {
      if (mounted) setState(() => _submitTapBusy = false);
    }
  }

  Widget _buildSubmitButton({
    required bool controllerSaving,
  }) {
    final busy = controllerSaving || _submitTapBusy || _isAiClassifying;
    return ValueListenableBuilder<bool>(
      valueListenable: _hasAmountNotifier,
      builder: (context, hasAmount, _) {
        return GestureDetector(
          onTap: hasAmount && !busy ? () => _handleSubmitTap() : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 108,
            height: 108,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: hasAmount
                    ? submitColor.withValues(alpha: 0.45)
                    : Colors.white.withValues(alpha: 0.12),
                width: 2.2,
              ),
              boxShadow: hasAmount
                  ? [
                      BoxShadow(
                        color: submitColor.withValues(alpha: 0.35),
                        blurRadius: 18,
                        spreadRadius: 2,
                      ),
                    ]
                  : null,
            ),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: hasAmount
                      ? submitColor
                      : Colors.white.withValues(alpha: 0.16),
                ),
                child: Center(
                  child: busy
                      ? const SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        )
                      : const Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                          size: 42,
                        ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isSaving = context.watch<CaptureController>().isSaving;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isShort = screenHeight < 720;
    final isSmall = screenWidth < 370;

    // Like camera screen, square frame that fits full width or maxPreviewHeight
    final maxPreviewHeight = screenHeight - (isShort ? 250 : 285);
    final previewSize = screenWidth.clamp(220.0, maxPreviewHeight);
    final isEn = Localizations.localeOf(context).languageCode == 'en';
    final currency = context.watch<ProfileController>().currency;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;

    return PopScope(
      canPop: !_isKeypadOpen && !categoryOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (categoryOpen) {
          setState(() => categoryOpen = false);
        } else if (_isKeypadOpen) {
          setState(() => _isKeypadOpen = false);
        }
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: _captureBackground,
        body: SafeArea(
          child: Stack(
            children: [
              // 1. Scrollable body
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () {
                    FocusScope.of(context).unfocus();
                    if (_isKeypadOpen) {
                      setState(() => _isKeypadOpen = false);
                    }
                    if (categoryOpen) {
                      setState(() => categoryOpen = false);
                    }
                  },
                  child: SingleChildScrollView(
                    controller: _previewScrollController,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      0,
                      isShort ? 46 : 52,
                      0,
                      _isKeypadOpen ? 340 : 24,
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildPreviewMedia(previewSize, currency),
                          if (widget.scanReceipt)
                            ListenableBuilder(
                              listenable: _receiptScan,
                              builder: (context, _) => ReceiptScanFeedback(
                                requiresRestart: _receiptScan.requiresRestart,
                                phase: _receiptScan.phase,
                                result: _receiptScan.result,
                                onRetry: widget.receiptSnapshot == null
                                    ? _startReceiptScan
                                    : null,
                              ),
                            ),

                          SizedBox(height: isShort ? 10 : 14),

                          // 1. Dòng chuyển chi tiêu và thu nhập
                          Center(
                            child: _typeSwitch(),
                          ),

                          SizedBox(height: isShort ? 10 : 14),

                          // 2. Dòng chọn đối tượng (Riêng tư, Tất cả, Bạn thân, Nhóm, Bạn bè...)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: _CaptureAudienceSelectorRow(
                              selectedAudience: privacy,
                              selectedFriendUids: _selectedFriendUids,
                              selectedGroupId: _selectedGroupId,
                              friends: _friends,
                              closeFriendUids: _closeFriendUids,
                              userGroups: _userGroups,
                              onPrivateSelected: () {
                                setState(() {
                                  privacy = 'private';
                                  _selectedFriendUids.clear();
                                  _selectedGroupId = null;
                                  _selectedGroupName = null;
                                  _selectedGroupMemberIds = [];
                                  if (category == 'Quỹ nhóm' ||
                                      category == 'Group Fund') {
                                    _setCategory('Ăn uống');
                                  }
                                });
                                _notifyPrivacyTagAdjustmentIfNeeded('private');
                              },
                              onAllFriendsSelected: () {
                                setState(() {
                                  privacy = 'friends';
                                  _selectedFriendUids.clear();
                                  _selectedGroupId = null;
                                  _selectedGroupName = null;
                                  _selectedGroupMemberIds = [];
                                  if (category == 'Quỹ nhóm' ||
                                      category == 'Group Fund') {
                                    _setCategory('Ăn uống');
                                  }
                                });
                                _notifyPrivacyTagAdjustmentIfNeeded('friends');
                              },
                              onCloseFriendsSelected: () {
                                setState(() {
                                  privacy = 'close_friends';
                                  _selectedGroupId = null;
                                  _selectedGroupName = null;
                                  _selectedGroupMemberIds = [];
                                  _selectedFriendUids.clear();
                                  _selectedFriendUids.addAll(_closeFriendUids);
                                  if (category == 'Quỹ nhóm' ||
                                      category == 'Group Fund') {
                                    _setCategory('Ăn uống');
                                  }
                                });
                                _notifyPrivacyTagAdjustmentIfNeeded(
                                    'close_friends');
                              },
                              onGroupSelected: (group) {
                                final gId =
                                    (group['id'] ?? group['groupId'] ?? '')
                                        .toString();
                                final gName =
                                    (group['name'] ?? 'Nhóm').toString();
                                final gMembers =
                                    (group['memberIds'] as List<dynamic>?)
                                            ?.map((e) => e.toString())
                                            .toList() ??
                                        <String>[];
                                setState(() {
                                  privacy = 'group';
                                  _selectedGroupId = gId;
                                  _selectedGroupName = gName;
                                  _selectedGroupMemberIds = gMembers;
                                  _selectedFriendUids.clear();
                                });
                                _notifyPrivacyTagAdjustmentIfNeeded('group');
                              },
                              onFriendToggled: (friend) {
                                final fUid = (friend['uid'] ?? '').toString();
                                setState(() {
                                  _selectedGroupId = null;
                                  _selectedGroupName = null;
                                  _selectedGroupMemberIds = [];

                                  if (_selectedFriendUids.contains(fUid)) {
                                    _selectedFriendUids.remove(fUid);
                                    if (_selectedFriendUids.isEmpty) {
                                      privacy = 'friends';
                                    }
                                  } else {
                                    _selectedFriendUids.add(fUid);
                                    privacy = 'friends_custom';
                                  }

                                  if (category == 'Quỹ nhóm' ||
                                      category == 'Group Fund') {
                                    _setCategory('Ăn uống');
                                  }
                                });
                                _notifyPrivacyTagAdjustmentIfNeeded(privacy);
                              },
                              isDark: true,
                              isEnUI: isEn,
                            ),
                          ),

                          SizedBox(height: isShort ? 14 : 20),

                          // 3. Hàng nút hành động dưới cùng
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _bottomAction(
                                  icon: Icons.photo_camera_back_outlined,
                                  label: context.l10n.retake,
                                  onTap: () {
                                    if (Navigator.canPop(context)) {
                                      Navigator.pop(context);
                                    } else {
                                      Navigator.pushReplacement(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              AppTheme.photoTheme(context,
                                                  const CameraScreen()),
                                        ),
                                      );
                                    }
                                  },
                                ),
                                _buildSubmitButton(
                                  controllerSaving: isSaving,
                                ),
                                if (hasMedia)
                                  _bottomAction(
                                    icon: Icons.ios_share_rounded,
                                    label: context.l10n.share,
                                    onTap: _shareMoment,
                                  )
                                else
                                  const SizedBox(
                                    width: 58,
                                    height: 78,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 2. Floating Transparent Header
              Positioned(
                top: 8,
                left: isSmall ? 12 : 16,
                right: isSmall ? 12 : 16,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _CancelButton(
                      onTap: _closeCaptureFlow,
                    ),
                  ],
                ),
              ),

              // 3. Docked Calculator Keypad with smooth slide animation
              Positioned(
                left: 0,
                right: 0,
                bottom: -viewInsetsBottom,
                child: AnimatedSlide(
                  offset: _isKeypadOpen ? Offset.zero : const Offset(0, 1.1),
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  child: IgnorePointer(
                    ignoring: !_isKeypadOpen,
                    child: AmountCalculatorKeypadSheet(
                      key: const ValueKey('calc_keypad_docked'),
                      finalizeOnDispose: false,
                      initialAmount: amountController.text,
                      currency: currency,
                      amountPrefix: isContribution
                          ? '+'
                          : (type == 'expense' ? '-' : '+'),
                      accentColor: accentColor,
                      onAmountChanged: (val) {
                        amountController.text = val;
                        _onAmountChanged(val);
                      },
                      onConfirm: () {
                        setState(() => _isKeypadOpen = false);
                      },
                      onMaxDigitsExceeded: _showMaxDigitsWarning,
                    ),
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

class _CancelButton extends StatelessWidget {
  final VoidCallback onTap;

  const _CancelButton({
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSizes.radiusPill),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(AppSizes.radiusPill),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.12),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.close_rounded,
                  color: Colors.white,
                  size: 16,
                ),
                const SizedBox(width: 5),
                Text(
                  context.l10n.cancel,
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
    );
  }
}

class _CategoryFallbackBackgroundPainter extends CustomPainter {
  final Color accentColor;

  const _CategoryFallbackBackgroundPainter({required this.accentColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.38);
    final paintRing = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    paintRing.color = accentColor.withValues(alpha: 0.08);
    canvas.drawCircle(center, size.width * 0.28, paintRing);

    paintRing.color = accentColor.withValues(alpha: 0.04);
    canvas.drawCircle(center, size.width * 0.42, paintRing);
  }

  @override
  bool shouldRepaint(covariant _CategoryFallbackBackgroundPainter oldDelegate) {
    return oldDelegate.accentColor != accentColor;
  }
}

class _CategoryFallbackPreview extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String label;

  const _CategoryFallbackPreview({
    required this.color,
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0.0, -0.28),
          radius: 1.15,
          colors: [
            color.withValues(alpha: 0.38),
            color.withValues(alpha: 0.16),
            const Color(0xFF14161F),
            const Color(0xFF0D0E15),
          ],
          stops: const [0.0, 0.42, 0.82, 1.0],
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Background ambient decorative concentric rings
          Positioned.fill(
            child: CustomPaint(
              painter: _CategoryFallbackBackgroundPainter(
                accentColor: color,
              ),
            ),
          ),

          // Central Glassmorphism Card
          Padding(
            padding: const EdgeInsets.only(bottom: 60),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        color.withValues(alpha: 0.36),
                        color.withValues(alpha: 0.12),
                      ],
                    ),
                    border: Border.all(
                      color: color.withValues(alpha: 0.55),
                      width: 2.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.40),
                        blurRadius: 28,
                        spreadRadius: 4,
                      ),
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 16,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Icon(
                      icon,
                      color: Colors.white,
                      size: 46,
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                // Category Label
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    shadows: [
                      Shadow(
                        color: Colors.black54,
                        blurRadius: 10,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VideoPreviewLayer extends StatelessWidget {
  final VideoPlayerController? controller;
  final bool isReady;
  final String durationLabel;
  final bool isFrontCamera;

  const _VideoPreviewLayer({
    required this.controller,
    required this.isReady,
    required this.durationLabel,
    this.isFrontCamera = false,
  });

  @override
  Widget build(BuildContext context) {
    final videoController = controller;

    Widget? playerWidget;
    if (isReady && videoController != null) {
      playerWidget = FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: videoController.value.size.width,
          height: videoController.value.size.height,
          child: VideoPlayer(videoController),
        ),
      );

      if (isFrontCamera) {
        playerWidget = Transform.flip(
          flipX: true,
          child: playerWidget,
        );
      }
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        if (playerWidget != null)
          playerWidget
        else
          const Center(
            child: CircularProgressIndicator(
              color: Colors.white,
            ),
          ),
        Positioned(
          top: 14,
          left: 14,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(AppSizes.radiusPill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.videocam_rounded,
                  color: Colors.white,
                  size: 14,
                ),
                const SizedBox(width: 4),
                if (videoController != null)
                  ValueListenableBuilder<VideoPlayerValue>(
                    valueListenable: videoController,
                    builder: (context, val, _) {
                      final label =
                          val.isInitialized && val.duration > Duration.zero
                              ? _formatDuration(val.duration)
                              : durationLabel;
                      return Text(
                        label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      );
                    },
                  )
                else
                  Text(
                    durationLabel,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static String _formatDuration(Duration duration) {
    final totalSeconds = duration.inMilliseconds / 1000.0;
    if ((totalSeconds - totalSeconds.round()).abs() < 0.08) {
      return '${totalSeconds.round()}s';
    }
    return '${totalSeconds.toStringAsFixed(1)}s';
  }
}

class _InputOverlayCard extends StatefulWidget {
  final Color accentColor;
  final TextEditingController amountController;
  final TextEditingController captionController;
  final String amountPrefix;
  final String currency;
  final VoidCallback onTapAmount;
  final VoidCallback? onTapCaption;
  final VoidCallback onSuggestCaption;
  final bool suggestingCaption;
  final ValueChanged<String> onAmountChanged;
  final VoidCallback onMaxDigitsExceeded;
  final String myUid;
  final String privacy;
  final List<String> closeFriendUids;
  final List<String> groupMemberIds;
  final double? groupRemainingBalance;

  const _InputOverlayCard({
    required this.accentColor,
    required this.amountController,
    required this.captionController,
    required this.amountPrefix,
    required this.currency,
    required this.onTapAmount,
    this.onTapCaption,
    required this.onSuggestCaption,
    required this.suggestingCaption,
    required this.onAmountChanged,
    required this.onMaxDigitsExceeded,
    required this.myUid,
    this.privacy = 'friends',
    this.closeFriendUids = const [],
    this.groupMemberIds = const [],
    this.groupRemainingBalance,
  });

  @override
  State<_InputOverlayCard> createState() => _InputOverlayCardState();
}

class _InputOverlayCardState extends State<_InputOverlayCard> {
  String? _activeMentionQuery;

  @override
  void initState() {
    super.initState();
    widget.captionController.addListener(_checkMentionQuery);
    widget.amountController.addListener(_onAmountChangedInternal);
  }

  @override
  void dispose() {
    widget.captionController.removeListener(_checkMentionQuery);
    widget.amountController.removeListener(_onAmountChangedInternal);
    super.dispose();
  }

  void _onAmountChangedInternal() {
    if (mounted) {
      setState(() {});
    }
  }

  void _openCalculatorKeypad() {
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    widget.onTapAmount();
  }

  void _checkMentionQuery() {
    final text = widget.captionController.text;
    final selection = widget.captionController.selection;
    final cursor =
        selection.baseOffset >= 0 ? selection.baseOffset : text.length;

    if (cursor > text.length) {
      if (_activeMentionQuery != null) {
        setState(() => _activeMentionQuery = null);
      }
      return;
    }

    final prefix = text.substring(0, cursor);
    final lastAt = prefix.lastIndexOf('@');
    if (lastAt == -1) {
      if (_activeMentionQuery != null) {
        setState(() => _activeMentionQuery = null);
      }
      return;
    }

    final query = prefix.substring(lastAt + 1);
    if (query.contains(' ') || query.contains('\n')) {
      if (_activeMentionQuery != null) {
        setState(() => _activeMentionQuery = null);
      }
      return;
    }

    final normalized = query.toLowerCase();
    if (_activeMentionQuery != normalized) {
      setState(() {
        _activeMentionQuery = normalized;
      });
    }
  }

  void _selectMentionFriend(String username) {
    HapticFeedback.selectionClick();
    final text = widget.captionController.text;
    final selection = widget.captionController.selection;
    final cursor =
        selection.baseOffset >= 0 ? selection.baseOffset : text.length;
    final prefix = text.substring(0, cursor);
    final lastAt = prefix.lastIndexOf('@');
    if (lastAt == -1) return;

    final beforeAt = text.substring(0, lastAt);
    final afterCursor = text.substring(cursor);
    final cleanUsername = username.replaceAll('@', '').trim();
    final insertText = '@$cleanUsername ';
    final newText = '$beforeAt$insertText$afterCursor';

    widget.captionController.value = TextEditingValue(
      text: newText,
      selection:
          TextSelection.collapsed(offset: beforeAt.length + insertText.length),
    );

    setState(() {
      _activeMentionQuery = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final rawDigits = widget.currency == 'USD'
        ? widget.amountController.text.replaceAll(RegExp(r'[^0-9.]'), '')
        : widget.amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
    final integerDigits =
        widget.currency == 'USD' ? rawDigits.split('.').first : rawDigits;
    final isAtMaxDigits =
        integerDigits.length >= _PreviewScreenState.kMaxAmountDigits;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // FLOATING FRIEND MENTION SUGGESTIONS
        if (_activeMentionQuery != null && widget.myUid.isNotEmpty)
          _FriendMentionSuggestionsCard(
            myUid: widget.myUid,
            query: _activeMentionQuery!,
            onSelect: _selectMentionFriend,
            privacy: widget.privacy,
            closeFriendUids: widget.closeFriendUids,
            groupMemberIds: widget.groupMemberIds,
          ),

        if (_activeMentionQuery != null && widget.myUid.isNotEmpty)
          const SizedBox(height: 8),

        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            color: const Color(0x73000000),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isAtMaxDigits
                  ? [
                      const Color(0xFFFF3B30).withValues(alpha: 0.38),
                      const Color(0xFFFF3B30).withValues(alpha: 0.20),
                      Colors.black.withValues(alpha: 0.34),
                    ]
                  : [
                      widget.accentColor.withValues(alpha: 0.34),
                      widget.accentColor.withValues(alpha: 0.20),
                      Colors.black.withValues(alpha: 0.34),
                    ],
            ),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: isAtMaxDigits
                  ? const Color(0xFFFF3B30)
                  : widget.accentColor.withValues(alpha: 0.55),
              width: isAtMaxDigits ? 1.5 : 1.15,
            ),
            boxShadow: [
              BoxShadow(
                color: isAtMaxDigits
                    ? const Color(0x66FF3B30)
                    : Colors.black.withValues(alpha: 0.25),
                blurRadius: isAtMaxDigits ? 16 : 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: InkWell(
                  onTap: _openCalculatorKeypad,
                  borderRadius: BorderRadius.circular(18),
                  splashColor: widget.accentColor.withValues(alpha: 0.20),
                  highlightColor: widget.accentColor.withValues(alpha: 0.10),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            widget.amountPrefix,
                            style: TextStyle(
                              color: isAtMaxDigits
                                  ? const Color(0xFFFF5252)
                                  : widget.accentColor,
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            widget.amountController.text.isEmpty
                                ? AppCurrencyFormatter.formatInputHint(
                                    widget.currency)
                                : widget.amountController.text,
                            style: TextStyle(
                              color: widget.amountController.text.isEmpty
                                  ? Colors.white70
                                  : Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            AppCurrencyFormatter.symbol(widget.currency),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (widget.groupRemainingBalance != null) ...[
                const SizedBox(height: 6),
                Builder(
                  builder: (context) {
                    final rawAmount = widget.currency == 'USD'
                        ? widget.amountController.text
                            .replaceAll(RegExp(r'[^0-9.]'), '')
                        : widget.amountController.text
                            .replaceAll(RegExp(r'[^0-9]'), '');
                    final inputAmount = double.tryParse(rawAmount) ?? 0;
                    final enteredVnd = AppCurrencyFormatter.toVnd(
                      inputAmount: inputAmount,
                      currency: widget.currency,
                    );
                    final balance = widget.groupRemainingBalance!;
                    final isExceeded = enteredVnd > balance;
                    final formattedBalance = AppCurrencyFormatter.formatFromVnd(
                      amountVnd: balance,
                      currency: widget.currency,
                    );

                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isExceeded
                            ? const Color(0x40FF4B4B)
                            : Colors.black.withValues(alpha: 0.28),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isExceeded
                              ? const Color(0xFFFF5252).withValues(alpha: 0.8)
                              : Colors.white.withValues(alpha: 0.2),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isExceeded
                                ? Icons.warning_amber_rounded
                                : Icons.account_balance_wallet_outlined,
                            size: 13,
                            color: isExceeded
                                ? const Color(0xFFFF6B6B)
                                : Colors.white70,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              isExceeded
                                  ? context.l10n.groupExpenseExceedsBalance(
                                      formattedBalance)
                                  : '${context.l10n.groupFundRemaining}: $formattedBalance',
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isExceeded
                                    ? const Color(0xFFFF6B6B)
                                    : Colors.white.withValues(alpha: 0.85),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(AppSizes.radiusPill),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.30),
                    width: 1,
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      left: 14,
                      child: Icon(
                        Icons.edit_outlined,
                        color: Colors.white.withValues(alpha: 0.65),
                        size: 18,
                      ),
                    ),
                    TextField(
                      controller: widget.captionController,
                      onTap: widget.onTapCaption,
                      textAlign: TextAlign.center,
                      textAlignVertical: TextAlignVertical.center,
                      cursorColor: Colors.white,
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.done,
                      maxLines: 2,
                      minLines: 1,
                      onSubmitted: (_) {
                        FocusScope.of(context).unfocus();
                      },
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(
                          _PreviewScreenState.kMaxCaptionLength,
                        ),
                        FilteringTextInputFormatter.deny(
                          RegExp(r'[\n\r]'),
                        ),
                      ],
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: context.l10n.addDetails,
                        suffixIcon: IconButton(
                          icon: widget.suggestingCaption
                              ? SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                    semanticsLabel:
                                        Localizations.localeOf(context)
                                                    .languageCode ==
                                                'en'
                                            ? 'Suggesting a caption'
                                            : 'Đang gợi ý chú thích',
                                  ),
                                )
                              : const Icon(Icons.auto_fix_high_rounded,
                                  color: Colors.white),
                          tooltip: widget.suggestingCaption
                              ? null
                              : Localizations.localeOf(context).languageCode ==
                                      'en'
                                  ? 'Suggest a caption'
                                  : 'Gợi ý caption',
                          onPressed: widget.suggestingCaption
                              ? null
                              : widget.onSuggestCaption,
                        ),
                        hintStyle: TextStyle(
                          color: Colors.white.withValues(alpha: 0.50),
                          fontWeight: FontWeight.w600,
                          fontSize: 14.5,
                        ),
                        filled: false,
                        fillColor: Colors.transparent,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                        contentPadding: const EdgeInsets.fromLTRB(48, 8, 0, 8),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class PreviewCategoryScanSlot extends StatelessWidget {
  const PreviewCategoryScanSlot(
      {super.key,
      required this.request,
      required this.entries,
      required this.selection});
  final int request;
  final List<(IconData, String)> entries;
  final Widget selection;

  @override
  Widget build(BuildContext context) {
    return Stack(alignment: Alignment.center, children: [
      // The manual selector sets the pill dimensions, even during inference.
      Visibility(
          visible: entries.isEmpty,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: selection),
      if (entries.isNotEmpty)
        Positioned.fill(
            child: _CategoryScanIndicator(
                key: ValueKey(request), entries: entries)),
    ]);
  }
}

class _CategoryScanIndicator extends StatefulWidget {
  const _CategoryScanIndicator({super.key, required this.entries});
  final List<(IconData, String)> entries;

  @override
  State<_CategoryScanIndicator> createState() => _CategoryScanIndicatorState();
}

class _CategoryScanIndicatorState extends State<_CategoryScanIndicator> {
  int _index = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.entries.length <= 1) return;
    _timer = Timer.periodic(const Duration(milliseconds: 430), (_) {
      setState(() => _index = (_index + 1) % widget.entries.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (icon, label) = widget.entries[_index];
    return Semantics(
      label: context.l10n.aiAnalyzing,
      liveRegion: true,
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          key: ValueKey(label),
          tween: Tween(begin: 0.55, end: 1),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 120),
          builder: (_, opacity, child) =>
              Opacity(opacity: opacity, child: child),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 16, color: Colors.white70),
              const SizedBox(width: 8),
              Text(label,
                  maxLines: 1,
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.white70)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _FriendMentionSuggestionsCard extends StatelessWidget {
  final String myUid;
  final String query;
  final ValueChanged<String> onSelect;
  final String privacy;
  final List<String> closeFriendUids;
  final List<String> groupMemberIds;

  const _FriendMentionSuggestionsCard({
    required this.myUid,
    required this.query,
    required this.onSelect,
    this.privacy = 'friends',
    this.closeFriendUids = const [],
    this.groupMemberIds = const [],
  });

  @override
  Widget build(BuildContext context) {
    final userRepo = context.read<UserRepository>();

    return Container(
      constraints: const BoxConstraints(
        maxHeight: 165,
        maxWidth: 330,
      ),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xEB161922),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF00E5FF).withValues(alpha: 0.45),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.50),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
            child: Row(
              children: [
                const Icon(
                  Icons.alternate_email_rounded,
                  color: Color(0xFF00E5FF),
                  size: 14,
                ),
                const SizedBox(width: 5),
                Text(
                  context.l10n.tagFriends,
                  style: const TextStyle(
                    color: Color(0xFF00E5FF),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),

          Flexible(
            child: privacy == 'private'
                ? Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 14),
                    child: Center(
                      child: Text(
                        context.l10n.privateCannotTagFriends,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.65),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  )
                : StreamBuilder<List<Map<String, dynamic>>>(
                    stream: userRepo.streamFriends(myUid),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting &&
                          !snapshot.hasData) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFF00E5FF),
                              ),
                            ),
                          ),
                        );
                      }

                      final friends = snapshot.data ?? [];
                      final filtered = friends.where((f) {
                        // 1. Chế độ Riêng tư: Không gắn thẻ bạn bè
                        if (privacy == 'private') {
                          return false;
                        }

                        final friendUid = (f['uid'] ?? '').toString();

                        // 2. Chế độ Bạn thân: Chỉ cho phép gắn thẻ bạn bè trong danh sách CloseFriends
                        if (privacy == 'close_friends' &&
                            !closeFriendUids.contains(friendUid)) {
                          return false;
                        }

                        // 3. Chế độ Nhóm quỹ: Chỉ cho phép gắn thẻ giao thoa Members(Group) ∩ Friends(A)
                        if (privacy == 'group' &&
                            !groupMemberIds.contains(friendUid)) {
                          return false;
                        }

                        final name = (f['name'] ?? '').toString().toLowerCase();
                        final username =
                            (f['username'] ?? '').toString().toLowerCase();
                        if (query.isEmpty) return true;
                        return name.contains(query) || username.contains(query);
                      }).toList();

                      if (filtered.isEmpty) {
                        final isEn =
                            Localizations.localeOf(context).languageCode ==
                                'en';
                        final String emptyMessage;
                        if (privacy == 'private') {
                          emptyMessage = isEn
                              ? 'Private mode does not tag friends'
                              : 'Chế độ riêng tư không gắn thẻ bạn bè';
                        } else if (privacy == 'close_friends' &&
                            query.isEmpty) {
                          emptyMessage = context.l10n.closeFriendsTagOnly;
                        } else if (privacy == 'group' && query.isEmpty) {
                          emptyMessage = isEn
                              ? 'Only group members who are your friends can be tagged'
                              : 'Chỉ gắn thẻ thành viên nhóm là bạn bè';
                        } else {
                          emptyMessage = context.l10n.noMatchingFriends;
                        }

                        return Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 12),
                          child: Center(
                            child: Text(
                              emptyMessage,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.60),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        );
                      }

                      return ListView.separated(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => Divider(
                          height: 1,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                        itemBuilder: (context, index) {
                          final friend = filtered[index];
                          final name = (friend['name'] ?? '').toString().trim();
                          final username =
                              (friend['username'] ?? '').toString().trim();
                          final avatarUrl =
                              (friend['avatarUrl'] ?? '').toString();
                          final avatarFrame =
                              (friend['avatarFrame'] ?? 'plain').toString();
                          final displayName = name.isNotEmpty
                              ? name
                              : (username.isNotEmpty ? username : 'User');
                          final mentionHandle = username.isNotEmpty
                              ? username
                              : displayName.replaceAll(' ', '_');

                          return InkWell(
                            onTap: () => onSelect(mentionHandle),
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 6),
                              child: Row(
                                children: [
                                  AvatarWithFrame(
                                    accountId: (friend['uid'] ?? '').toString(),
                                    name: name,
                                    avatarUrl: avatarUrl,
                                    frameId: avatarFrame,
                                    size: 30,
                                  ),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          displayName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                        if (username.isNotEmpty)
                                          Text(
                                            '@$username',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: const Color(0xFF00E5FF)
                                                  .withValues(alpha: 0.85),
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    Icons.north_west_rounded,
                                    color: Color(0xFF00E5FF),
                                    size: 14,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Horizontal Audience & Privacy Selector Row for Capture & Preview Screens
class _CaptureAudienceSelectorRow extends StatelessWidget {
  final String selectedAudience;
  final Set<String> selectedFriendUids;
  final String? selectedGroupId;
  final List<Map<String, dynamic>> friends;
  final List<String> closeFriendUids;
  final List<Map<String, dynamic>> userGroups;
  final VoidCallback onPrivateSelected;
  final VoidCallback onAllFriendsSelected;
  final VoidCallback onCloseFriendsSelected;
  final ValueChanged<Map<String, dynamic>> onGroupSelected;
  final ValueChanged<Map<String, dynamic>> onFriendToggled;
  final bool isDark;
  final bool isEnUI;

  const _CaptureAudienceSelectorRow({
    required this.selectedAudience,
    required this.selectedFriendUids,
    required this.selectedGroupId,
    required this.friends,
    required this.closeFriendUids,
    required this.userGroups,
    required this.onPrivateSelected,
    required this.onAllFriendsSelected,
    required this.onCloseFriendsSelected,
    required this.onGroupSelected,
    required this.onFriendToggled,
    this.isDark = true,
    this.isEnUI = false,
  });

  Color _parseHexColor(String? hex) {
    if (hex == null || hex.isEmpty) return const Color(0xFF10B981);
    final cleaned = hex.replaceAll('#', '');
    if (cleaned.length == 6) {
      return Color(int.parse('FF$cleaned', radix: 16));
    }
    return const Color(0xFF10B981);
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = AppColors.primaryBlue;

    final isPrivateSelected = selectedAudience == 'private';
    final isAllSelected = selectedAudience == 'friends' &&
        selectedFriendUids.isEmpty &&
        selectedGroupId == null;
    final isCloseFriendsSelected = selectedAudience == 'close_friends';

    // Always display full friends list
    final displayedFriends = friends;

    return SizedBox(
      height: 66,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 2),
        children: [
          // 1. Riêng tư (Private)
          _buildItem(
            label: isEnUI ? 'Private' : 'Riêng tư',
            isSelected: isPrivateSelected,
            onTap: onPrivateSelected,
            child: Icon(
              Icons.lock_rounded,
              size: 19,
              color: isPrivateSelected ? Colors.white : const Color(0xFF8E95A5),
            ),
            primaryColor: primaryColor,
          ),

          // Divider phân cách Riêng tư với các nhóm/đối tượng chia sẻ
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Container(
                  width: 1.5,
                  height: 38,
                  margin: const EdgeInsets.only(top: 2),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.20),
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
              ],
            ),
          ),

          // 2. Tất cả (All Friends)
          _buildItem(
            label: isEnUI ? 'All' : 'Tất cả',
            isSelected: isAllSelected,
            onTap: onAllFriendsSelected,
            child: Icon(
              Icons.groups_rounded,
              size: 20,
              color: isAllSelected ? Colors.white : const Color(0xFF8E95A5),
            ),
            primaryColor: primaryColor,
          ),

          // 3. Bạn thân (Close Friends) - Only show if user has close friends!
          if (closeFriendUids.isNotEmpty) ...[
            const SizedBox(width: 10),
            _buildItem(
              label: isEnUI ? 'Close friends' : 'Bạn thân',
              isSelected: isCloseFriendsSelected,
              onTap: onCloseFriendsSelected,
              child: const Icon(
                Icons.star_rounded,
                size: 21,
                color: Color(0xFFFBBF24),
              ),
              primaryColor: primaryColor,
            ),
          ],

          // 4. Nhóm (Groups)
          for (final group in userGroups) ...[
            const SizedBox(width: 10),
            _buildGroupItem(
              group: group,
              isSelected: selectedAudience == 'group' &&
                  (group['id'] ?? group['groupId'] ?? '').toString() ==
                      selectedGroupId,
              onTap: () => onGroupSelected(group),
              primaryColor: primaryColor,
            ),
          ],

          // 5. Friends list (Multi-selectable)
          for (final friend in displayedFriends) ...[
            const SizedBox(width: 10),
            _buildFriendItem(
              friend: friend,
              isCloseFriend:
                  closeFriendUids.contains((friend['uid'] ?? '').toString()),
              isSelected:
                  selectedFriendUids.contains((friend['uid'] ?? '').toString()),
              onTap: () => onFriendToggled(friend),
              primaryColor: primaryColor,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildItem({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    required Widget child,
    required Color primaryColor,
  }) {
    const textSecondary = Colors.white60;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isSelected
                  ? primaryColor.withValues(alpha: 0.28)
                  : const Color(0xFF242732),
              border: Border.all(
                color: isSelected ? primaryColor : Colors.transparent,
                width: 2.2,
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: primaryColor.withValues(alpha: 0.40),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            alignment: Alignment.center,
            child: child,
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: 52,
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? Colors.white : textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupItem({
    required Map<String, dynamic> group,
    required bool isSelected,
    required VoidCallback onTap,
    required Color primaryColor,
  }) {
    final groupName = (group['name'] ?? 'Nhóm').toString();
    final groupColor = _parseHexColor(
        group['color'] as String? ?? group['colorHex'] as String?);
    const textSecondary = Colors.white60;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isSelected
                  ? groupColor.withValues(alpha: 0.35)
                  : groupColor.withValues(alpha: 0.16),
              border: Border.all(
                color: isSelected ? groupColor : Colors.transparent,
                width: 2.2,
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: groupColor.withValues(alpha: 0.45),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.groups_2_rounded,
              size: 20,
              color: groupColor,
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: 52,
            child: Text(
              groupName,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? Colors.white : textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFriendItem({
    required Map<String, dynamic> friend,
    required bool isCloseFriend,
    required bool isSelected,
    required VoidCallback onTap,
    required Color primaryColor,
  }) {
    final name = (friend['name'] ?? '').toString().trim();
    final username = (friend['username'] ?? '').toString().trim();
    final avatarUrl = (friend['avatarUrl'] ?? '').toString().trim();
    final displayName =
        name.isNotEmpty ? name : (username.isNotEmpty ? username : 'User');
    const textSecondary = Colors.white60;

    final accountId = (friend['uid'] ?? '').toString();

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 42,
                height: 42,
                padding: const EdgeInsets.all(1.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected ? primaryColor : Colors.transparent,
                    width: 2.2,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: primaryColor.withValues(alpha: 0.40),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: ClipOval(
                  child: avatarUrl.isNotEmpty
                      ? Image.network(
                          avatarUrl,
                          width: 36,
                          height: 36,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              _buildFallbackInitial(name, accountId),
                        )
                      : _buildFallbackInitial(name, accountId),
                ),
              ),

              // Close Friend Star Badge indicator
              if (isCloseFriend)
                Positioned(
                  left: -2,
                  top: -2,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFF59E0B),
                      border: Border.all(
                        color: const Color(0xFF15171C),
                        width: 1.4,
                      ),
                    ),
                    child: const Icon(
                      Icons.star_rounded,
                      size: 9,
                      color: Colors.white,
                    ),
                  ),
                ),

              // Multi-select Check Badge indicator
              if (isSelected)
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    width: 15,
                    height: 15,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: primaryColor,
                      border: Border.all(
                        color: const Color(0xFF15171C),
                        width: 1.5,
                      ),
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      size: 9,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: 52,
            child: Text(
              displayName,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? Colors.white : textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFallbackInitial(String name, String accountId) {
    return SizedBox(
      width: 36,
      height: 36,
      child: AvatarInitials(
        name,
        accountId: accountId,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
