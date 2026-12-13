import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:video_thumbnail/video_thumbnail.dart';
import '../../data/models/transaction_model.dart';
import '../../features/auth/controllers/auth_controller.dart';
import '../../features/budget/controllers/budget_controller.dart';
import '../../features/feed/controllers/feed_controller.dart';
import '../../features/profile/controllers/profile_controller.dart';
import '../routes/app_routes.dart';
import '../routes/route_names.dart';
import 'app_widget_service.dart';

enum PostPublishStatus {
  idle,
  uploading,
  success,
  error,
}

class PostPublishingService extends ChangeNotifier {
  static final PostPublishingService instance = PostPublishingService._();
  PostPublishingService._();

  PostPublishStatus _status = PostPublishStatus.idle;
  PostPublishStatus get status => _status;

  File? _mediaFile;
  File? get mediaFile => _mediaFile;

  File? _thumbnailFile;
  File? get thumbnailFile => _thumbnailFile;

  bool _isVideo = false;
  bool get isVideo => _isVideo;

  String? _category;
  String? get category => _category;

  int? _categoryIconCodePoint;
  int? get categoryIconCodePoint => _categoryIconCodePoint;

  String? _categoryColorHex;
  String? get categoryColorHex => _categoryColorHex;

  bool _isFinalizing = false;
  bool get isFinalizing => _isFinalizing;

  String? _postId;
  String? get postId => _postId;

  TransactionModel? _createdTransaction;
  TransactionModel? get createdTransaction => _createdTransaction;
  TransactionModel? _uploadingTransaction;
  TransactionModel? get uploadingTransaction {
    final draft = isUploading ? _uploadingTransaction : null;
    final thumbnail = _thumbnailFile;
    return draft != null && draft.isVideo && thumbnail != null
        ? draft.copyWith(thumbnailUrl: thumbnail.path)
        : draft;
  }

  Object? _activeUpload;

  bool get showInFeed =>
      _currentTabIndex == 2 &&
      _uploadingTransaction != null &&
      (isUploading || isSuccess);

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  Timer? _dismissTimer;

  bool _isNavbarCollapsed = false;
  bool get isNavbarCollapsed => _isNavbarCollapsed;
  final bannerDockProgress = ValueNotifier<double>(0);

  int _currentTabIndex = 0;
  int get currentTabIndex => _currentTabIndex;

  bool get hasRightFab => _currentTabIndex == 0;

  void setNavbarCollapsed(bool collapsed) {
    if (_isNavbarCollapsed != collapsed) {
      _isNavbarCollapsed = collapsed;
      notifyListeners();
    }
  }

  void updateNavState(
      {required bool isCollapsed, required int currentTabIndex}) {
    if (!isCollapsed) bannerDockProgress.value = 0;
    bool changed = false;
    if (_isNavbarCollapsed != isCollapsed) {
      _isNavbarCollapsed = isCollapsed;
      changed = true;
    }
    if (_currentTabIndex != currentTabIndex) {
      _currentTabIndex = currentTabIndex;
      changed = true;
    }
    if (changed) {
      notifyListeners();
    }
  }

  bool get isVisible => _status != PostPublishStatus.idle;
  bool get isUploading => _status == PostPublishStatus.uploading;
  bool get isSuccess => _status == PostPublishStatus.success;
  bool get isError => _status == PostPublishStatus.error;

  void publishPost({
    required Future<TransactionModel?> Function() uploadTask,
    required TransactionModel draft,
    File? mediaFile,
    File? thumbnailFile,
    bool isVideo = false,
    String? category,
    int? categoryIconCodePoint,
    String? categoryColorHex,
  }) {
    final upload = Object();
    _activeUpload = upload;
    _dismissTimer?.cancel();
    _uploadingTransaction = draft;
    _mediaFile = mediaFile;
    _thumbnailFile = thumbnailFile;
    _isVideo = isVideo;
    _category = category;
    _categoryIconCodePoint = categoryIconCodePoint;
    _categoryColorHex = categoryColorHex;
    _postId = null;
    _createdTransaction = null;
    _errorMessage = null;
    _isFinalizing = false;
    _status = PostPublishStatus.uploading;
    notifyListeners();

    // After 2.8s of uploading, transition to finalizing state ("Đang đăng..." single line)
    Timer(const Duration(milliseconds: 2800), () {
      if (identical(_activeUpload, upload) && isUploading && !_isFinalizing) {
        _isFinalizing = true;
        notifyListeners();
      }
    });

    if (_isVideo && _thumbnailFile == null && _mediaFile != null) {
      unawaited(_generateVideoThumbnail(_mediaFile!, upload));
    }

    unawaited(() async {
      try {
        final tx = await uploadTask();
        if (tx != null) {
          // Silently refresh feed and user profile in background without reloading Home
          final navContext = AppRoutes.navigatorKey.currentContext;
          if (navContext != null && navContext.mounted) {
            final uid = navContext.read<AuthController>().user?.uid;
            if (uid == tx.userId) {
              final feed = navContext.read<FeedController>();
              feed.removeDeletedTransaction(draft.id);
              feed.addNewTransaction(tx);
              unawaited(navContext.read<FeedController>().refresh());
              navContext.read<BudgetController>().load(tx.userId);
              navContext.read<ProfileController>().refreshUser(tx.userId);
            }
          }

          // Trigger home widget update after uploading moment/transaction
          unawaited(AppWidgetService.instance.updateWidgets(
            transactions: [tx, ...AppWidgetService.instance.cachedTransactions],
            feedTransactions: [
              tx,
              ...AppWidgetService.instance.cachedFeedTransactions
            ],
          ));

          if (identical(_activeUpload, upload)) {
            _createdTransaction = tx;
            _postId = tx.id;
            _status = PostPublishStatus.success;
            notifyListeners();
            _startAutoDismissTimer(const Duration(seconds: 5));
          }
        } else {
          if (!identical(_activeUpload, upload)) return;
          _status = PostPublishStatus.error;
          _errorMessage = 'Đăng bài thất bại';
          notifyListeners();
          final navContext = AppRoutes.navigatorKey.currentContext;
          if (navContext != null && navContext.mounted) {
            final uid = navContext.read<AuthController>().user?.uid;
            if (uid == draft.userId) {
              unawaited(navContext.read<FeedController>().refresh());
            }
          }
          _startAutoDismissTimer(const Duration(seconds: 4));
        }
      } catch (e) {
        debugPrint('PostPublishingService publishPost error: $e');
        if (!identical(_activeUpload, upload)) return;
        _status = PostPublishStatus.error;
        _errorMessage = 'Đăng bài thất bại';
        notifyListeners();
        final navContext = AppRoutes.navigatorKey.currentContext;
        if (navContext != null && navContext.mounted) {
          final uid = navContext.read<AuthController>().user?.uid;
          if (uid == draft.userId) {
            unawaited(navContext.read<FeedController>().refresh());
          }
        }
        _startAutoDismissTimer(const Duration(seconds: 4));
      }
    }());
  }

  void _startAutoDismissTimer(Duration duration) {
    _dismissTimer?.cancel();
    _dismissTimer = Timer(duration, () {
      dismiss();
    });
  }

  void viewPost({String? targetId}) {
    final effectiveId = targetId ?? _postId;
    final createdTx = _createdTransaction;
    dismiss();

    if (effectiveId != null && effectiveId.isNotEmpty) {
      final navContext = AppRoutes.navigatorKey.currentContext;
      if (navContext != null) {
        final myUid = navContext.read<AuthController>().user?.uid;
        if (createdTx != null) {
          navContext.read<FeedController>().addNewTransaction(createdTx);
        }
        navContext.read<FeedController>().setTargetPostId(effectiveId);
        if (myUid != null) {
          unawaited(navContext.read<FeedController>().load(myUid));
        }
      }

      if (MainShell.mainShellKey.currentState != null) {
        final nav = AppRoutes.navigatorKey.currentState;
        nav?.popUntil((route) => route.isFirst);
        MainShell.switchTab(2);
      } else {
        AppRoutes.navigatorKey.currentState?.pushNamedAndRemoveUntil(
          RouteNames.mainShell,
          (route) => false,
          arguments: {
            'initialIndex': 2,
            'targetPostId': effectiveId,
          },
        );
      }
    }
  }

  Future<void> _generateVideoThumbnail(File videoFile, Object upload) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final thumbPath = await VideoThumbnail.thumbnailFile(
        video: videoFile.path,
        thumbnailPath: tempDir.path,
        imageFormat: ImageFormat.JPEG,
        timeMs: 300,
        maxWidth: 240,
        maxHeight: 240,
        quality: 80,
      );
      if (identical(_activeUpload, upload) &&
          thumbPath != null &&
          thumbPath.isNotEmpty) {
        _thumbnailFile = File(thumbPath);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('PostPublishingService _generateVideoThumbnail error: $e');
    }
  }

  void dismiss() {
    _dismissTimer?.cancel();
    _activeUpload = null;
    _uploadingTransaction = null;
    _status = PostPublishStatus.idle;
    _mediaFile = null;
    _thumbnailFile = null;
    _isVideo = false;
    _category = null;
    _categoryIconCodePoint = null;
    _categoryColorHex = null;
    _isFinalizing = false;
    _postId = null;
    _createdTransaction = null;
    _errorMessage = null;
    notifyListeners();
  }
}
