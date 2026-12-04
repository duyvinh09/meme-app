import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/captured_media_preparation.dart';
import 'package:image_picker/image_picker.dart';

import 'package:provider/provider.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/localization_extension.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/services/location_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/camera_theme.dart';
import '../../home/controllers/home_controller.dart';
import '../../profile/controllers/profile_controller.dart';
import '../controllers/capture_controller.dart';
import '../controllers/photobooth_controller.dart';
import '../models/camera_capture_mode.dart';
import '../services/receipt_scan_service.dart';
import '../services/android_video_preparation.dart';
import '../controllers/receipt_scan_controller.dart';
import '../models/receipt_scan_result.dart';
import '../widgets/receipt_scanning_overlay.dart';
import '../services/receipt_frame_crop.dart';
import '../widgets/camera_mode_selector.dart';
import '../models/photobooth_frame.dart';
import '../models/photobooth_preview_capture.dart';
import '../widgets/photobooth_button.dart';
import '../widgets/photobooth_frame_picker.dart';
import 'preview_screen.dart';
import 'square_crop_screen.dart';

/// Subtle Rule-of-Thirds composition grid overlay
class CameraGridPainter extends CustomPainter {
  const CameraGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..strokeWidth = 0.9;

    final w = size.width;
    final h = size.height;

    // Vertical lines (1/3 and 2/3)
    canvas.drawLine(Offset(w / 3, 0), Offset(w / 3, h), paint);
    canvas.drawLine(Offset(2 * w / 3, 0), Offset(2 * w / 3, h), paint);

    // Horizontal lines (1/3 and 2/3)
    canvas.drawLine(Offset(0, h / 3), Offset(w, h / 3), paint);
    canvas.drawLine(Offset(0, 2 * h / 3), Offset(w, 2 * h / 3), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class RoundedRectProgressPainter extends CustomPainter {
  final double progress; // 0.0 to 1.0
  final double strokeWidth;
  final Color strokeColor;
  final double outerRadius;

  RoundedRectProgressPainter({
    required this.progress,
    required this.strokeWidth,
    required this.strokeColor,
    required this.outerRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;

    final paint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final halfStroke = strokeWidth / 2;
    final rect = Rect.fromLTWH(
      halfStroke,
      halfStroke,
      size.width - strokeWidth,
      size.height - strokeWidth,
    );
    final innerR = (outerRadius - halfStroke).clamp(0.0, rect.shortestSide / 2);

    final fullPath = Path();
    // Start at top center: (x = size.width / 2, y = halfStroke)
    final topCenter = Offset(rect.center.dx, rect.top);
    fullPath.moveTo(topCenter.dx, topCenter.dy);

    // Top edge (to top-right)
    fullPath.lineTo(rect.right - innerR, rect.top);
    fullPath.arcToPoint(
      Offset(rect.right, rect.top + innerR),
      radius: Radius.circular(innerR),
      clockwise: true,
    );
    // Right edge (to bottom-right)
    fullPath.lineTo(rect.right, rect.bottom - innerR);
    fullPath.arcToPoint(
      Offset(rect.right - innerR, rect.bottom),
      radius: Radius.circular(innerR),
      clockwise: true,
    );
    // Bottom edge (to bottom-left)
    fullPath.lineTo(rect.left + innerR, rect.bottom);
    fullPath.arcToPoint(
      Offset(rect.left, rect.bottom - innerR),
      radius: Radius.circular(innerR),
      clockwise: true,
    );
    // Left edge (to top-left)
    fullPath.lineTo(rect.left, rect.top + innerR);
    fullPath.arcToPoint(
      Offset(rect.left + innerR, rect.top),
      radius: Radius.circular(innerR),
      clockwise: true,
    );
    // Back to top center
    fullPath.lineTo(topCenter.dx, topCenter.dy);

    final pathMetrics = fullPath.computeMetrics().toList();
    if (pathMetrics.isEmpty) return;

    final totalLength =
        pathMetrics.fold<double>(0.0, (sum, m) => sum + m.length);
    final targetLength = totalLength * progress.clamp(0.0, 1.0);

    double currentLength = 0.0;
    final extractedPath = Path();

    for (final metric in pathMetrics) {
      if (currentLength + metric.length <= targetLength) {
        extractedPath.addPath(
          metric.extractPath(0, metric.length),
          Offset.zero,
        );
        currentLength += metric.length;
      } else {
        final remaining = targetLength - currentLength;
        extractedPath.addPath(
          metric.extractPath(0, remaining),
          Offset.zero,
        );
        break;
      }
    }

    canvas.drawPath(extractedPath, paint);
  }

  @override
  bool shouldRepaint(covariant RoundedRectProgressPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.strokeColor != strokeColor ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.outerRadius != outerRadius;
  }
}

class CameraWarmup {
  bool _cancelled = false;
  CameraController? _ready;
  CameraException? _permissionError;

  CameraWarmup() {
    unawaited(_CameraScreenState._serializeHardware(() async {
      if (_cancelled) return;
      final cameras = _CameraScreenState._cachedCameras ??
          await availableCameras().timeout(const Duration(seconds: 4));
      if (_cancelled || cameras.isEmpty) return;
      _CameraScreenState._cachedCameras = cameras;
      final controller = CameraController(cameras.first, ResolutionPreset.high,
          enableAudio: true);
      try {
        await controller.initialize();
        if (!_cancelled) {
          _ready = controller;
          return;
        }
      } on CameraException catch (error) {
        if (error.code.startsWith('CameraAccess') ||
            error.code.startsWith('AudioAccess')) {
          _permissionError = error;
        } else {
          rethrow;
        }
      } finally {
        if (_ready != controller) await controller.dispose();
      }
    }));
  }

  Future<CameraController?> _take(CameraDescription camera) async {
    final permissionError = _permissionError;
    _permissionError = null;
    if (!_cancelled && permissionError != null) throw permissionError;
    final controller = _ready;
    _ready = null;
    if (controller == null) return null;
    if (_cancelled ||
        controller.description != camera ||
        !controller.value.isInitialized ||
        controller.value.hasError ||
        controller.value.isPreviewPaused) {
      await controller.dispose();
      return null;
    }
    return controller;
  }

  Future<void> release() {
    _cancelled = true;
    return _CameraScreenState._serializeHardware(() async {
      final controller = _ready;
      _ready = null;
      await controller?.dispose();
    });
  }
}

class CameraScreen extends StatefulWidget {
  final String? initialType;
  final String? initialPrivacy;
  final String? initialGroupId;
  final String? initialGroupName;
  final List<String>? initialGroupMemberIds;
  final bool lockType;
  final bool lockPrivacy;
  final bool isGroupContribution;

  final CameraWarmup? warmup;

  const CameraScreen({
    this.warmup,
    super.key,
    this.initialType,
    this.initialPrivacy,
    this.initialGroupId,
    this.initialGroupName,
    this.initialGroupMemberIds,
    this.lockType = false,
    this.lockPrivacy = false,
    this.isGroupContribution = false,
  });

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver, RouteAware {
  static List<CameraDescription>? _cachedCameras;
  static Future<void>? _hardwareQueue;

  static Future<void> _serializeHardware(Future<void> Function() action) {
    final next = (_hardwareQueue ?? Future<void>.value()).then((_) => action());
    final handled = next.catchError((Object error, StackTrace stack) {
      debugPrint('Camera lifecycle operation failed: $error');
    });
    _hardwareQueue = handled;
    unawaited(handled.then((_) {
      if (identical(_hardwareQueue, handled)) _hardwareQueue = null;
    }));
    return handled;
  }

  PageRoute<dynamic>? _cameraRoute;
  bool _routeVisible = false;
  bool _appActive = true;
  bool _externalPicker = false;
  int _cameraGeneration = 0;
  bool get _cameraWanted =>
      mounted &&
      !_isDisposed &&
      !_isClosing &&
      _routeVisible &&
      _appActive &&
      !_externalPicker;

  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  int _cameraIndex = 0;

  ResolutionPreset _currentResolutionPreset = ResolutionPreset.high;

  CameraCaptureMode _captureMode = CameraCaptureMode.photo;

  bool _isCameraReady = false;
  bool _isInitializingCamera = false;
  bool _isPermissionDenied = false;
  bool _hasNoCamera = false;
  bool _isFlashOn = false;
  bool _flashAvailable = false;
  bool _changingFlash = false;
  bool _isCapturing = false;
  final _photobooth = PhotoboothController();
  final _billScan = ReceiptScanController();
  File? _receiptFrame;
  bool _billScanning = false;

  bool _isRecordingVideo = false;
  Future<void>? _startingVideo;
  CameraController? _preparedController;
  Future<void>? _videoPreparation;
  Future<void>? _videoModeChange;
  CameraPreview? _livePreview;
  bool _isStoppingVideo = false;

  Timer? _recordTimer;

  DateTime? _recordStartedAt;

  final _recordProgress = ValueNotifier<double>(0);
  Timer? _holdTimer;
  int? _videoPointer;
  Future<XFile>? _nativeStop;

  double _zoomLevel = 1.0;
  double _maxZoom = 2.0;
  double _minZoom = 1.0;
  double _baseZoom = 1.0;

  bool _showGrid = false;
  double _cameraFlipTurns = 0.0;

  static const Duration _maxRecordDuration = Duration(milliseconds: 5000);
  static const Color _cameraPreviewFallback = Color(0xFF1C1C1F);

  bool _isDisposed = false;
  bool _isClosing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_cameraWanted) {
        unawaited(context.read<CaptureController>().prepareLocation());
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute && !identical(route, _cameraRoute)) {
      AppRoutes.routeObserver.unsubscribe(this);
      _cameraRoute = route;
      AppRoutes.routeObserver.subscribe(this, route);
      _routeVisible = route.isCurrent;
      _appActive = WidgetsBinding.instance.lifecycleState == null ||
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
      if (_cameraWanted) unawaited(_setupCamera());
    }
  }

  @override
  void didPushNext() {
    _routeVisible = false;
    _releaseCamera();
  }

  @override
  void didPopNext() {
    _routeVisible = true;
    if (_cameraWanted) unawaited(_setupCamera());
  }

  @override
  void didPop() {
    _routeVisible = false;
    _releaseCamera();
  }

  Future<void> _releaseCamera() {
    unawaited(widget.warmup?.release());
    _holdTimer?.cancel();
    _videoPointer = null;
    final pendingStart = _startingVideo;
    final pendingStop = _nativeStop;
    _nativeStop = null;
    _cameraGeneration++;
    _recordTimer?.cancel();
    if (mounted && !_isDisposed) {
      setState(() {
        _isCameraReady = false;
        _isRecordingVideo = false;
        _startingVideo = null;
        _isStoppingVideo = false;
        _recordStartedAt = null;
        _recordProgress.value = 0;
      });
    }
    return _serializeHardware(() async {
      try {
        await pendingStart;
        await pendingStop;
      } finally {
        await _disposeCameraController();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted || _isDisposed) return;

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _appActive = false;
      _releaseCamera();
      return;
    }

    if (state == AppLifecycleState.resumed) {
      _appActive = true;
      if (!_cameraWanted) return;
      unawaited(_setupCamera(isBackgroundRetry: true));

      final capture = context.read<CaptureController>();
      if (capture.selectedLocation == null && !capture.isLoadingLocation) {
        unawaited(capture.prepareLocation());
      }
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _billScan.dispose();
    _photobooth.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _recordTimer?.cancel();
    AppRoutes.routeObserver.unsubscribe(this);
    _releaseCamera();
    _recordProgress.dispose();
    super.dispose();
  }

  Future<void> _closeCaptureFlow() async {
    if (_isCapturing || _isRecordingVideo || _isStoppingVideo) return;

    _isClosing = true;
    await _releaseCamera();

    if (!mounted) return;

    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.of(context).pushNamedAndRemoveUntil(
        RouteNames.mainShell,
        (route) => false,
      );
    }
  }

  Future<void> _openAppSettings() async {
    try {
      await LocationService.openAppSettings();
    } catch (e) {
      debugPrint('Error opening app settings: $e');
    }
  }

  Future<void> _setupCamera(
      {bool isBackgroundRetry = false, bool showSpinner = false}) {
    return _serializeHardware(() async {
      if (!_cameraWanted) return;
      await _setupCameraNow(
          isBackgroundRetry: isBackgroundRetry, showSpinner: showSpinner);
    });
  }

  Future<void> _setupCameraNow(
      {bool isBackgroundRetry = false, bool showSpinner = false}) async {
    if (_isDisposed || !mounted) return;
    if (_controller != null &&
        _controller!.value.isInitialized &&
        _isCameraReady) {
      return;
    }
    if (_isInitializingCamera) return;

    if (!isBackgroundRetry && !_isPermissionDenied && showSpinner) {
      if (mounted && !_isDisposed) {
        setState(() {
          _isInitializingCamera = true;
          _hasNoCamera = false;
        });
      }
    } else {
      _isInitializingCamera = true;
    }

    try {
      if (_cachedCameras == null || _cachedCameras!.isEmpty) {
        _cachedCameras = await availableCameras().timeout(
          const Duration(seconds: 4),
          onTimeout: () => <CameraDescription>[],
        );
      }
      _cameras = _cachedCameras ?? [];
      if (_isDisposed || !mounted) return;

      if (_cameras.isEmpty) {
        if (mounted && !_isDisposed) {
          setState(() {
            _isCameraReady = false;
            _isPermissionDenied = false;
            _hasNoCamera = true;
            _isInitializingCamera = false;
          });
        }
        return;
      }

      if (_cameraIndex >= _cameras.length) {
        _cameraIndex = 0;
      }

      _hasNoCamera = false;
      await _initController(_cameras[_cameraIndex],
          isBackgroundRetry: isBackgroundRetry);
    } on CameraException catch (e) {
      debugPrint('Camera setup CameraException: ${e.code} - ${e.description}');
      if (mounted && !_isDisposed) {
        setState(() {
          _isCameraReady = false;
          _isPermissionDenied = true;
          _isInitializingCamera = false;
        });
      }
    } catch (e) {
      debugPrint('Camera setup error: $e');

      if (mounted && !_isDisposed) {
        setState(() {
          _isCameraReady = false;
          _isPermissionDenied = true;
          _isInitializingCamera = false;
        });
      }
    } finally {
      if (mounted && !_isDisposed) {
        setState(() {
          _isInitializingCamera = false;
        });
      }
    }
  }

  Future<void> _initController(CameraDescription camera,
      {bool isBackgroundRetry = false}) async {
    final generation = _cameraGeneration;
    bool stillWanted() => _cameraWanted && generation == _cameraGeneration;
    final oldController = _controller;
    _controller = null;

    if (oldController != null) {
      try {
        await oldController.dispose();
      } catch (e) {
        debugPrint('Error disposing old controller: $e');
      }
    }

    if (!stillWanted()) return;

    // Only update UI when coming from a "ready" state (e.g. camera switch).
    // On first open _isCameraReady is already false, so this setState would
    // trigger a rebuild where _isInitializingCamera=true → shows spinner.
    if (mounted && !isBackgroundRetry && !_isDisposed && _isCameraReady) {
      setState(() {
        _isCameraReady = false;
      });
    }

    CameraController? controller = await widget.warmup?._take(camera);
    if (!stillWanted()) {
      await controller?.dispose();
      return;
    }
    try {
      controller ??= CameraController(
        camera,
        _currentResolutionPreset,
        enableAudio: true,
      );
      if (!controller.value.isInitialized) await controller.initialize();
    } catch (e) {
      await controller?.dispose();
      controller = null;
      if (!stillWanted()) return;
      try {
        controller = CameraController(
          camera,
          ResolutionPreset.medium,
          enableAudio: true,
        );
        await controller.initialize();
        _currentResolutionPreset = ResolutionPreset.medium;
      } catch (e2) {
        await controller?.dispose();
        controller = null;
        debugPrint('Camera init error: $e2');
      }
    }

    if (!stillWanted()) {
      await controller?.dispose();
      return;
    }

    if (controller == null) {
      if (mounted && !_isDisposed) {
        setState(() {
          _isCameraReady = false;
          _isPermissionDenied = true;
          _isInitializingCamera = false;
        });
      }
      return;
    }

    setState(() {
      _controller = controller;
      _livePreview = CameraPreview(controller!, key: ObjectKey(controller));
    });

    try {
      _minZoom = await controller.getMinZoomLevel();
      _maxZoom = await controller.getMaxZoomLevel();
    } catch (_) {
      _minZoom = 1.0;
      _maxZoom = 4.0;
    }

    if (_minZoom < 1.0) _minZoom = 1.0;
    if (_maxZoom > 4.0) _maxZoom = 4.0;

    _zoomLevel = _zoomLevel.clamp(_minZoom, _maxZoom);
    _baseZoom = _zoomLevel;
    var flashAvailable =
        controller.description.lensDirection != CameraLensDirection.front;
    if (Platform.isAndroid) {
      try {
        flashAvailable =
            await const MethodChannel('com.duyvinh09.memeapp/camera')
                    .invokeMethod<bool>(
                        'hasFlash', controller.description.name) ??
                false;
      } on PlatformException {
        flashAvailable = false;
      } on MissingPluginException {
        flashAvailable = false;
      }
    }
    _isFlashOn = false;

    try {
      await controller.setZoomLevel(_zoomLevel);
    } catch (_) {}

    try {
      await controller.setFlashMode(FlashMode.off);
      if (identical(controller, _controller)) _isFlashOn = false;
    } catch (_) {}

    if (!stillWanted()) {
      if (identical(_controller, controller)) _controller = null;
      await controller.dispose();
      return;
    }
    if (mounted && !_isDisposed) {
      unawaited(_prepareVideo(controller));
      if (_captureMode == CameraCaptureMode.video) _queueVideoMode(true);
      setState(() {
        _isCameraReady = true;
        _flashAvailable = flashAvailable;
        _isPermissionDenied = false;
        _isInitializingCamera = false;
      });
    }
  }

  Future<void> _toggleFlash() async {
    final ctrl = _controller;
    if (ctrl == null ||
        !ctrl.value.isInitialized ||
        !_isCameraReady ||
        !_flashAvailable ||
        _changingFlash ||
        _isCapturing ||
        _startingVideo != null ||
        _isStoppingVideo) {
      return;
    }
    _changingFlash = true;
    final mode = _isFlashOn ? FlashMode.off : FlashMode.torch;
    try {
      await ctrl.setFlashMode(mode);
      if (mounted && identical(ctrl, _controller)) {
        HapticFeedback.selectionClick();
        setState(() => _isFlashOn = ctrl.value.flashMode == FlashMode.torch);
      }
    } on CameraException {
      if (mounted && identical(ctrl, _controller)) {
        setState(() => _isFlashOn = ctrl.value.flashMode == FlashMode.torch);
      }
    } finally {
      _changingFlash = false;
    }
  }

  Future<void> _toggleZoom() async {
    if (!_isCameraReady ||
        _controller == null ||
        !_controller!.value.isInitialized ||
        _isStoppingVideo) {
      return;
    }

    try {
      HapticFeedback.selectionClick();
      final current = _zoomLevel;

      if (current < 1.5) {
        _zoomLevel = 2.0;
      } else if (current < 2.5) {
        _zoomLevel = 3.0;
      } else if (current < 3.5) {
        _zoomLevel = 4.0;
      } else {
        _zoomLevel = 1.0;
      }

      _zoomLevel = _zoomLevel.clamp(_minZoom, _maxZoom);
      _baseZoom = _zoomLevel;

      await _controller!.setZoomLevel(_zoomLevel);

      if (mounted) {
        setState(() {});
      }
    } catch (e) {
      debugPrint('Zoom error: $e');
    }
  }

  void _handleScaleStart(ScaleStartDetails details) {
    if (_isStoppingVideo) return;

    _baseZoom = _zoomLevel;
  }

  Future<void> _handleScaleUpdate(ScaleUpdateDetails details) async {
    if (_controller == null ||
        !_controller!.value.isInitialized ||
        _isStoppingVideo) {
      return;
    }

    if (details.pointerCount > 1) {
      try {
        final newZoom = (_baseZoom * details.scale).clamp(_minZoom, _maxZoom);

        if ((newZoom - _zoomLevel).abs() < 0.02) return;

        _zoomLevel = newZoom;

        await _controller!.setZoomLevel(_zoomLevel);

        if (mounted) {
          setState(() {});
        }
      } catch (e) {
        debugPrint('Pinch zoom error: $e');
      }
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 ||
        _isCapturing ||
        _startingVideo != null ||
        _isRecordingVideo ||
        _isStoppingVideo ||
        _isInitializingCamera) {
      return;
    }

    HapticFeedback.lightImpact();
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;

    setState(() {
      _cameraFlipTurns += 0.5;
      _isCameraReady = false;
      _isInitializingCamera = true;
      _isPermissionDenied = false;
    });

    await _serializeHardware(() async {
      if (_cameraWanted) await _initController(_cameras[_cameraIndex]);
    });
  }

  bool get _isFrontCamera {
    if (_cameras.isEmpty || _cameraIndex >= _cameras.length) return false;
    return _cameras[_cameraIndex].lensDirection == CameraLensDirection.front;
  }

  Future<void> _disposeCameraController() async {
    final controller = _controller;
    _controller = null;
    _preparedController = null;
    _videoPreparation = null;
    _videoModeChange = null;
    _livePreview = null;

    // Don't flash loading UI when we're closing the screen
    if (mounted && !_isClosing) {
      setState(() {
        _isCameraReady = false;
        _isInitializingCamera = false;
        _isFlashOn = false;
      });
    }

    if (controller != null) {
      try {
        if (controller.value.isRecordingVideo) {
          await controller.stopVideoRecording();
        }
      } catch (error) {
        debugPrint('Stop camera recording during release: $error');
      }
      try {
        await controller.dispose();
      } catch (e) {
        debugPrint('Error disposing camera controller: $e');
      }
    }
  }

  Widget _buildPreviewScreen({
    File? imageFile,
    Future<File> Function(File)? prepareMedia,
    bool mirrorPendingPhoto = false,
    File? originalImageFile,
    SquareCropState? initialCropState,
    bool isFromGallery = false,
    File? videoFile,
    required String mediaType,
    int? durationMs,
    bool isFrontCamera = false,
    PhotoboothPreviewCapture? photobooth,
    bool scanReceipt = false,
    ReceiptScanSnapshot? receiptSnapshot,
  }) {
    return PreviewScreen(
      prepareMedia: prepareMedia,
      mirrorPendingPhoto: mirrorPendingPhoto,
      photobooth: photobooth,
      scanReceipt: scanReceipt,
      receiptSnapshot: receiptSnapshot,
      imageFile: imageFile,
      originalImageFile: originalImageFile,
      initialCropState: initialCropState,
      isFromGallery: isFromGallery,
      videoFile: videoFile,
      mediaType: mediaType,
      durationMs: durationMs,
      initialType: scanReceipt ? 'expense' : widget.initialType,
      initialPrivacy: widget.initialPrivacy,
      initialGroupId: widget.initialGroupId,
      initialGroupName: widget.initialGroupName,
      initialGroupMemberIds: widget.initialGroupMemberIds,
      lockType: widget.lockType,
      lockPrivacy: widget.lockPrivacy,
      isGroupContribution: widget.isGroupContribution,
      isFrontCamera: isFrontCamera,
    );
  }

  void _handlePreviewResult(dynamic result) {
    if (!mounted || _isDisposed) return;

    if (result == true || result == 'close') {
      _isClosing = true;
      _releaseCamera();
      if (Navigator.canPop(context)) {
        Navigator.pop(context, result);
      } else {
        Navigator.of(context).pushNamedAndRemoveUntil(
          RouteNames.mainShell,
          (route) => false,
        );
      }
      return;
    }

    final isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? false;
    if (!isCurrentRoute) return;

    if (_cameraWanted) unawaited(_setupCamera(showSpinner: false));
  }

  Future<void> _navigateToPreview(Widget previewScreen,
      {bool immediately = false}) async {
    if (!_cameraWanted) return;
    final route = immediately
        ? PageRouteBuilder<dynamic>(
            transitionDuration: Duration.zero,
            reverseTransitionDuration: Duration.zero,
            pageBuilder: (context, animation, secondaryAnimation) =>
                AppTheme.photoTheme(context, previewScreen),
          )
        : MaterialPageRoute<dynamic>(
            builder: (context) => AppTheme.photoTheme(context, previewScreen));
    final navigation = Navigator.push(context, route);
    final result = await navigation;
    _handlePreviewResult(result);
  }

  Future<void> _pickFromGallery() async {
    if (!_captureMode.allowsGallery) return;
    if (_isCapturing || _isRecordingVideo || _isStoppingVideo) return;

    _externalPicker = true;
    await _releaseCamera();
    if (!mounted || _isDisposed) return;

    try {
      final picker = ImagePicker();

      final file = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 98,
      );

      if (file == null || !mounted || _isDisposed) return;

      final originalFile = File(file.path);

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (cropContext) => SquareCropScreen(
            imageFile: originalFile,
            onConfirmNavigate: (innerContext, croppedFile, state) async {
              final result = await Navigator.pushReplacement(
                innerContext,
                MaterialPageRoute(
                  builder: (context) => AppTheme.photoTheme(
                      context,
                      _buildPreviewScreen(
                        imageFile: croppedFile,
                        originalImageFile: originalFile,
                        initialCropState: state,
                        isFromGallery: true,
                        videoFile: null,
                        mediaType: 'image',
                        durationMs: null,
                      )),
                ),
              );
              _handlePreviewResult(result);
            },
          ),
        ),
      );
    } catch (e) {
      debugPrint('Gallery pick error: $e');
    } finally {
      _externalPicker = false;
      if (_cameraWanted) unawaited(_setupCamera(showSpinner: false));
    }
  }

  Future<void> _openPhotoboothPicker() async {
    if (_isCapturing ||
        _isRecordingVideo ||
        _isStoppingVideo ||
        _photobooth.busy) {
      return;
    }
    final result = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      constraints: BoxConstraints.tightFor(
          height: MediaQuery.sizeOf(context).height *
              PhotoboothFramePicker.heightFraction),
      builder: (_) => PhotoboothFramePicker(selected: _photobooth.frame),
    );
    if (!mounted || _isDisposed) return;
    if (result is PhotoboothFrame) {
      _photobooth.select(result);
      setState(() => _captureMode = CameraCaptureMode.photo);
    } else if (result == false) {
      _photobooth.select(null);
      setState(() {});
    }
  }

  Future<void> _capturePhoto() async {
    if (_controller == null ||
        !_controller!.value.isInitialized ||
        _isCapturing ||
        _isRecordingVideo ||
        _isStoppingVideo) {
      return;
    }

    final isBill = _captureMode == CameraCaptureMode.bill;
    final photoboothFrame = isBill ? null : _photobooth.frame;
    final photoboothSession = _photobooth.sessionId;
    try {
      HapticFeedback.selectionClick();
      setState(() {
        _isCapturing = true;
      });

      final isFront = _isFrontCamera;
      final controller = _controller!;
      final pending = _videoModeChange;
      if (pending != null) await pending;
      if (!_cameraWanted || !identical(controller, _controller)) return;
      final file = await controller.takePicture();

      if (!_cameraWanted || !identical(controller, _controller)) return;
      if (isBill) {
        final minimumScanDisplay =
            Future<void>.delayed(const Duration(milliseconds: 600));
        final receiptPhoto = File(file.path);
        setState(() {
          _billScanning = true;
          _receiptFrame = receiptPhoto;
        });
        final square = await cropReceiptFrame(receiptPhoto);
        if (!mounted || _isDisposed) return;
        await _billScan.scan(square);
        if (!mounted || _isDisposed) return;
        await minimumScanDisplay;
        if (!mounted || _isDisposed) return;
        final snapshot = _billScan.snapshot;
        setState(() {
          _billScanning = false;
          _receiptFrame = null;
        });
        await _navigateToPreview(
            _buildPreviewScreen(
                imageFile: square,
                mediaType: 'image',
                scanReceipt: true,
                receiptSnapshot: snapshot),
            immediately: true);
        return;
      }
      final frame = photoboothFrame;
      if (frame != null && photoboothSession != _photobooth.sessionId) return;

      if (frame != null) {
        Future<void>? navigation;
        PhotoboothPreviewCapture? capture;
        late final Future<File?> exportedFile;
        exportedFile = _photobooth.addPhoto(
          File(file.path),
          mirrored: isFront,
          onReady: (scene) {
            if (!mounted || _isDisposed) return;
            capture =
                PhotoboothPreviewCapture(scene: scene, file: exportedFile);
            navigation = _navigateToPreview(
              _buildPreviewScreen(mediaType: 'image', photobooth: capture),
              immediately: true,
            );
          },
        );
        try {
          try {
            await exportedFile;
          } catch (error, stack) {
            if (navigation == null) rethrow;
            // Preview observes the same future and reports export errors there.
            debugPrint('Photobooth export failed: $error\n$stack');
          }
          if (navigation != null) await navigation;
        } finally {
          capture?.dispose();
        }
        return;
      }

      final photo = File(file.path);
      // Keep the live view visible until the display-sized frame is ready.
      if (!mounted) return;
      await precacheImage(PreviewScreen.photoProvider(photo), context);
      if (!_cameraWanted || !identical(controller, _controller)) return;
      await _navigateToPreview(
        _buildPreviewScreen(
          imageFile: photo,
          mirrorPendingPhoto: isFront,
          prepareMedia: (source) =>
              prepareCapturedPhoto(source, isFrontCamera: isFront),
          videoFile: null,
          mediaType: 'image',
          durationMs: null,
        ),
        immediately: true,
      );
    } catch (e) {
      debugPrint('Capture error: $e');
      if (mounted && !_isDisposed && _photobooth.frame != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.photoboothCaptureError)),
        );
      } else if (mounted && !_isDisposed && isBill) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.receiptCameraError)),
        );
      }
    } finally {
      if (mounted && !_isDisposed && _photobooth.complete) {
        _photobooth.select(_photobooth.frame);
      }
      if (mounted) {
        setState(() {
          _isCapturing = false;
          _billScanning = false;
          _receiptFrame = null;
        });
      }
    }
  }

  Future<void> _startVideoRecording() async {
    final controller = _controller;
    final generation = _cameraGeneration;
    bool isCurrent() =>
        mounted &&
        !_isDisposed &&
        generation == _cameraGeneration &&
        identical(_controller, controller);
    if (controller == null ||
        !controller.value.isInitialized ||
        controller.value.isRecordingVideo ||
        _isCapturing ||
        _isStoppingVideo) {
      return;
    }

    final trace = developer.TimelineTask()..start('Camera.startVideoRecording');
    try {
      HapticFeedback.heavyImpact();
      await _videoPreparation;
      await _videoModeChange;
      if (!isCurrent() || _videoPointer == null) return;

      await controller.startVideoRecording(enablePersistentRecording: false);
      if (!isCurrent()) return;

      _recordStartedAt = DateTime.now();

      setState(() {
        _isRecordingVideo = true;
        _recordProgress.value = 0.0;
      });

      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(
        const Duration(milliseconds: 30),
        (_) {
          if (!_isRecordingVideo || _recordStartedAt == null) return;

          final elapsed = DateTime.now().difference(_recordStartedAt!);
          final progress =
              elapsed.inMilliseconds / _maxRecordDuration.inMilliseconds;

          if (!mounted) return;

          _recordProgress.value = progress.clamp(0.0, 1.0);

          if (elapsed >= _maxRecordDuration) {
            _stopVideoRecording();
          }
        },
      );
    } catch (e) {
      debugPrint('Start video error: $e');

      if (!isCurrent()) return;
      if (controller.value.isInitialized) {
        try {
          await controller.setFlashMode(FlashMode.off);
          if (identical(controller, _controller)) _isFlashOn = false;
        } catch (_) {}
      }

      if (isCurrent()) {
        setState(() {
          _isRecordingVideo = false;
          _isStoppingVideo = false;
          _recordStartedAt = null;
          _recordProgress.value = 0.0;
        });
      }
    } finally {
      trace.finish();
    }
  }

  Future<void> _stopVideoRecording({bool discard = false}) async {
    final controller = _controller;
    final generation = _cameraGeneration;
    bool current() =>
        mounted && !_isDisposed && generation == _cameraGeneration;
    if (controller == null ||
        !controller.value.isInitialized ||
        !controller.value.isRecordingVideo ||
        _isStoppingVideo) {
      return;
    }

    final startedAt = _recordStartedAt;

    try {
      _isStoppingVideo = true;
      _recordTimer?.cancel();

      final isFront = _isFrontCamera;
      final file = await (_nativeStop = controller.stopVideoRecording());
      if (!current() || discard) {
        final unused = File(file.path);
        if (await unused.exists()) await unused.delete();
        return;
      }
      if (controller.value.flashMode != FlashMode.off) {
        try {
          await controller.setFlashMode(FlashMode.off);
          if (current()) _isFlashOn = false;
        } catch (_) {}
      }

      final durationMs = startedAt == null
          ? null
          : DateTime.now().difference(startedAt).inMilliseconds;

      if (!current()) return;

      setState(() {
        _isRecordingVideo = false;
        _isStoppingVideo = false;
        _recordStartedAt = null;
        _recordProgress.value = 0.0;
      });

      await _navigateToPreview(
        _buildPreviewScreen(
          imageFile: null,
          videoFile: File(file.path),
          prepareMedia: prepareCapturedVideo,
          mediaType: 'video',
          durationMs: durationMs,
          isFrontCamera: isFront,
        ),
      );
    } catch (e) {
      debugPrint('Stop video error: $e');
    } finally {
      if (current()) {
        _nativeStop = null;
        // CameraX unbinds video capture when it finalizes a clip.
        if (_cameraWanted && _captureMode == CameraCaptureMode.video) {
          _queueVideoMode(true);
        }
        setState(() {
          _isRecordingVideo = false;
          _isStoppingVideo = false;
          _recordStartedAt = null;
          _recordProgress.value = 0.0;
        });
      }
    }
  }

  void _onVideoDown(PointerDownEvent event) {
    if (_videoPointer != null ||
        _startingVideo != null ||
        _isRecordingVideo ||
        _isStoppingVideo ||
        !_isCameraReady) {
      return;
    }
    _videoPointer = event.pointer;
    _holdTimer = Timer(const Duration(milliseconds: 150), () {
      if (_videoPointer == event.pointer && _cameraWanted) _beginVideoHold();
    });
  }

  void _beginVideoHold() {
    final start = _startVideoRecording();
    setState(() {
      _startingVideo = start;
    });
    unawaited(start.whenComplete(() {
      if (mounted && identical(_startingVideo, start)) {
        setState(() => _startingVideo = null);
      }
    }));
  }

  Future<void> _endVideoHold(PointerEvent event, {bool discard = false}) async {
    if (_videoPointer != event.pointer) return;
    _videoPointer = null;
    _holdTimer?.cancel();
    final generation = _cameraGeneration;
    await _startingVideo;
    if (generation == _cameraGeneration && _isRecordingVideo) {
      await _stopVideoRecording(discard: discard);
    }
  }

  Future<void> _skipToPreview() async {
    if (_isCapturing ||
        _startingVideo != null ||
        _isRecordingVideo ||
        _isStoppingVideo) {
      return;
    }

    HapticFeedback.lightImpact();
    await _navigateToPreview(
      _buildPreviewScreen(
        imageFile: null,
        videoFile: null,
        mediaType: 'none',
        durationMs: null,
      ),
    );
  }

  String get _zoomText {
    if ((_zoomLevel - _zoomLevel.roundToDouble()).abs() < 0.05) {
      return '${_zoomLevel.toStringAsFixed(0)}x';
    }

    return '${_zoomLevel.toStringAsFixed(1)}x';
  }

  Widget _circleGlassButton({
    required Widget child,
    required VoidCallback? onTap,
    double size = 58,
    bool square = false,
    Color? bgColor,
    Color? borderColor,
    bool showBorder = true,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(
        square ? AppSizes.radiusMedium : AppSizes.radiusPill,
      ),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: square ? BoxShape.rectangle : BoxShape.circle,
          borderRadius:
              square ? BorderRadius.circular(AppSizes.radiusMedium) : null,
          color: bgColor ?? Colors.white.withValues(alpha: 0.06),
          border: showBorder
              ? Border.all(
                  color: borderColor ?? Colors.white.withValues(alpha: 0.12),
                  width: 1.2,
                )
              : null,
        ),
        child: Center(
          child: child,
        ),
      ),
    );
  }

  Widget _buildSquareCameraPreview(double previewSize, CameraThemeData theme) {
    if (!_cameraWanted ||
        _controller == null ||
        !_controller!.value.isInitialized) {
      if (_isPermissionDenied || _hasNoCamera) {
        final message = _hasNoCamera
            ? context.l10n.noCameraAvailable
            : context.l10n.cameraPermissionRequired;

        return Container(
          width: previewSize,
          height: previewSize,
          decoration: BoxDecoration(
            color: _cameraPreviewFallback,
            borderRadius: BorderRadius.circular(56),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 72,
                  height: 72,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: const Color(0xFF48484A),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.camera_alt_rounded,
                            color: Colors.white,
                            size: 34,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF3B30),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _cameraPreviewFallback,
                              width: 2.5,
                            ),
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.priority_high_rounded,
                              color: Colors.white,
                              size: 15,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                if (!_hasNoCamera) ...[
                  const SizedBox(height: 16),
                  InkWell(
                    onTap: _openAppSettings,
                    borderRadius: BorderRadius.circular(AppSizes.radiusPill),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF333336),
                        borderRadius:
                            BorderRadius.circular(AppSizes.radiusPill),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.12),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            context.l10n.openSettings,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.arrow_outward_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      }

      return Container(
        width: previewSize,
        height: previewSize,
        decoration: BoxDecoration(
          color: _cameraPreviewFallback,
          borderRadius: BorderRadius.circular(56),
        ),
        child: Center(
          child: CircularProgressIndicator(color: theme.shutterAccent),
        ),
      );
    }

    final controller = _controller!;
    final preview = controller.value.previewSize;

    if (preview == null || preview.isEmpty) {
      return Container(
        width: previewSize,
        height: previewSize,
        decoration: BoxDecoration(
          color: _cameraPreviewFallback,
          borderRadius: BorderRadius.circular(56),
        ),
        child: Center(
            child: CircularProgressIndicator(color: theme.shutterAccent)),
      );
    }

    final hasGradientFrame = theme.frameGradient != null;
    const double frameBorderRadius = 56.0;

    return Stack(
      children: [
        Container(
          width: previewSize,
          height: previewSize,
          padding:
              hasGradientFrame ? const EdgeInsets.all(2.5) : EdgeInsets.zero,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(frameBorderRadius),
            gradient: hasGradientFrame ? theme.frameGradient : null,
            border: hasGradientFrame
                ? null
                : Border.all(
                    color: theme.frameBorderColor.withValues(alpha: 0.65),
                    width: 2.5,
                  ),
            boxShadow: [
              BoxShadow(
                color: theme.frameBorderColor.withValues(alpha: 0.28),
                blurRadius: 22,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(frameBorderRadius - 2.5),
                child: GestureDetector(
                  onScaleStart: _handleScaleStart,
                  onScaleUpdate: _handleScaleUpdate,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const ColoredBox(color: _cameraPreviewFallback),
                      if (!_isCameraReady)
                        Center(
                            child: CircularProgressIndicator(
                                color: theme.shutterAccent)),
                      ClipRect(
                        child: FittedBox(
                          fit: BoxFit.cover,
                          child: SizedBox(
                            width: preview.height,
                            height: preview.width,
                            child: _livePreview,
                          ),
                        ),
                      ),

                      // Grid overlay (Rule of Thirds)
                      if (_showGrid)
                        const Positioned.fill(
                          child: CustomPaint(
                            painter: CameraGridPainter(),
                          ),
                        ),

                      Positioned(
                        left: 12,
                        top: 12,
                        child: _circleGlassButton(
                          onTap: _isCameraReady && _flashAvailable
                              ? _toggleFlash
                              : null,
                          size: 44,
                          showBorder: false,
                          bgColor: Colors.transparent,
                          child: Icon(
                            _isFlashOn
                                ? Icons.flash_on_rounded
                                : Icons.flash_off_rounded,
                            color: !_flashAvailable
                                ? Colors.white38
                                : _isFlashOn
                                    ? const Color(0xFFFFD600)
                                    : Colors.white.withValues(alpha: 0.85),
                            size: 22,
                          ),
                        ),
                      ),

                      Positioned(
                        right: 12,
                        top: 12,
                        child: _circleGlassButton(
                          onTap: _toggleZoom,
                          size: 44,
                          showBorder: false,
                          bgColor: Colors.transparent,
                          child: Text(
                            _zoomText,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),

                      if (_captureMode.allowsPhotobooth)
                        PositionedDirectional(
                          end: 22,
                          bottom: 22,
                          child: PhotoboothButton(
                            controller: _photobooth,
                            size: previewSize < 300 ? 64 : 72,
                            onClear: _photobooth.clear,
                            onPressed: _isCapturing
                                ? null
                                : () async {
                                    await _openPhotoboothPicker();
                                  },
                          ),
                        ),

                      ListenableBuilder(
                        listenable: _photobooth,
                        builder: (context, _) => _photobooth.frame != null
                            ? const SizedBox.shrink()
                            : Positioned(
                                left: 0,
                                right: 0,
                                bottom: 16,
                                child: Center(child: _buildModeSwitcher(theme)),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Progress CustomPaint is OUTSIDE the padded container so it renders
        // at the full previewSize × previewSize canvas and outerRadius=56 aligns
        // exactly with the outer frame border.
        if (_isRecordingVideo)
          Positioned.fill(
            child: ValueListenableBuilder<double>(
              valueListenable: _recordProgress,
              builder: (_, progress, __) => CustomPaint(
                  painter: RoundedRectProgressPainter(
                progress: progress,
                strokeWidth: 4.5,
                strokeColor: theme.shutterAccent,
                outerRadius: frameBorderRadius,
              )),
            ),
          ),
        if (_billScanning && _receiptFrame != null)
          Positioned.fill(
              child: Padding(
                  padding: hasGradientFrame
                      ? const EdgeInsets.all(2.5)
                      : EdgeInsets.zero,
                  child: ClipRRect(
                      borderRadius:
                          BorderRadius.circular(frameBorderRadius - 2.5),
                      child: ReceiptScanningOverlay(
                          image: ResizeImage(FileImage(_receiptFrame!),
                              width: 1000),
                          accent: theme.shutterAccent)))),
      ],
    );
  }

  Widget _buildModeSwitcher(CameraThemeData theme) => CameraModeSelector(
        mode: _captureMode,
        accent: theme.shutterAccent,
        border: theme.glassButtonBorder,
        enabled: !_isCapturing &&
            _startingVideo == null &&
            !_isRecordingVideo &&
            !_isStoppingVideo,
        allowBill: ReceiptScanService.isSupported &&
            !widget.isGroupContribution &&
            !(widget.lockType && widget.initialType == 'income'),
        onChanged: _setCaptureMode,
      );

  void _setCaptureMode(CameraCaptureMode mode) {
    if (_isCapturing ||
        _startingVideo != null ||
        _isRecordingVideo ||
        _isStoppingVideo ||
        mode == _captureMode) {
      return;
    }
    HapticFeedback.selectionClick();
    if (!mode.allowsPhotobooth) _photobooth.clear();
    _holdTimer?.cancel();
    _videoPointer = null;
    final wasVideo = _captureMode == CameraCaptureMode.video;
    setState(() => _captureMode = mode);
    if (wasVideo || mode == CameraCaptureMode.video) {
      _queueVideoMode(mode == CameraCaptureMode.video);
    }
    if (mode == CameraCaptureMode.video) {
      final controller = _controller;
      if (controller != null && controller.value.isInitialized) {
        unawaited(_prepareVideo(controller));
      }
    }
  }

  void _queueVideoMode(bool video) {
    final controller = _controller;
    if (!Platform.isAndroid || controller == null) return;
    final generation = _cameraGeneration;
    _videoModeChange = _serializeHardware(() async {
      if (!_cameraWanted ||
          generation != _cameraGeneration ||
          !identical(controller, _controller) ||
          video != (_captureMode == CameraCaptureMode.video)) {
        return;
      }
      await configureAndroidVideoMode(video);
    });
  }

  Future<void> _prepareVideo(CameraController controller) {
    if (identical(_preparedController, controller) &&
        _videoPreparation != null) {
      return _videoPreparation!;
    }
    _preparedController = controller;
    return _videoPreparation = controller.prepareForVideoRecording().catchError(
      (Object error) {
        if (identical(_preparedController, controller)) {
          _videoPreparation = null;
        }
        debugPrint('Camera video preparation failed: ${error.runtimeType}');
      },
    );
  }

  Widget _buildShutterButton(CameraThemeData theme) {
    final isEnabled = _isCameraReady && !_isCapturing && !_isStoppingVideo;
    final isBusy = _isStoppingVideo;
    final pressed = _isCapturing || _isRecordingVideo || _startingVideo != null;

    final button = AnimatedOpacity(
      duration: const Duration(milliseconds: 160),
      opacity: _isStoppingVideo
          ? 0.7
          : _isCameraReady
              ? 1.0
              : 0.55,
      child: SizedBox(
        width: 94,
        height: 94,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (isBusy)
              SizedBox(
                width: 94,
                height: 94,
                child: CircularProgressIndicator(
                  strokeWidth: 4.5,
                  valueColor:
                      AlwaysStoppedAnimation<Color>(theme.shutterAccent),
                  backgroundColor: theme.shutterAccent.withValues(alpha: 0.2),
                ),
              )
            else
              Container(
                width: 94,
                height: 94,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _isCameraReady
                        ? theme.shutterAccent.withValues(alpha: 0.4)
                        : const Color(0xFF3A4D43).withValues(alpha: 0.4),
                    width: 5,
                  ),
                ),
              ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              curve: Curves.easeOut,
              width: pressed ? 66 : 74,
              height: pressed ? 66 : 74,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _isCameraReady ? Colors.white : const Color(0xFF7A8882),
                border: Border.all(
                  color:
                      _isCameraReady ? Colors.white : const Color(0xFF5A6661),
                  width: 4,
                ),
                boxShadow: [
                  if (_isCapturing || _isRecordingVideo)
                    BoxShadow(
                      color: theme.shutterAccent.withValues(alpha: 0.45),
                      blurRadius: 20,
                      spreadRadius: 2,
                    ),
                ],
              ),
              child: Center(
                child: _isStoppingVideo
                    ? const SizedBox(
                        width: 26,
                        height: 26,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: Colors.black87,
                        ),
                      )
                    : const SizedBox(),
              ),
            ),
          ],
        ),
      ),
    );
    if (_captureMode == CameraCaptureMode.video) {
      return Listener(
        key: const ValueKey('camera-shutter'),
        behavior: HitTestBehavior.opaque,
        onPointerDown: isEnabled ? _onVideoDown : null,
        onPointerUp: (event) => _endVideoHold(event),
        onPointerCancel: (event) => _endVideoHold(event, discard: true),
        child: button,
      );
    }
    return GestureDetector(
      key: const ValueKey('camera-shutter'),
      behavior: HitTestBehavior.opaque,
      onTap: isEnabled ? _capturePhoto : null,
      child: button,
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final screenWidth = screenSize.width;
    final screenHeight = screenSize.height;

    final isShort = screenHeight < 720;
    final isSmall = screenWidth < 370;

    final currentStreak =
        context.watch<HomeController>().profile?.currentStreak ??
            context.watch<ProfileController>().user?.currentStreak ??
            0;
    final cameraThemeId = context.watch<ProfileController>().cameraTheme;
    final effectiveThemeId =
        (currentStreak >= 3) ? cameraThemeId : 'classic_dark';
    final theme = CameraThemes.fromId(effectiveThemeId);

    final sideButtonSize = isSmall ? 64.0 : 72.0;
    final sideIconSize = isSmall ? 32.0 : 36.0;

    return Scaffold(
      backgroundColor: theme.backgroundColor,
      body: Container(
        decoration: BoxDecoration(
          color: theme.backgroundColor,
          gradient: theme.backgroundGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                    isSmall ? 12 : 16, 8, isSmall ? 12 : 16, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    InkWell(
                      onTap: _closeCaptureFlow,
                      borderRadius: BorderRadius.circular(AppSizes.radiusPill),
                      child: Container(
                        padding: EdgeInsets.all(isSmall ? 10 : 12),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: theme.surfaceColor.withValues(alpha: 0.7),
                          border: Border.all(
                            color: theme.glassButtonBorder,
                          ),
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                          size: isSmall ? 20 : 24,
                        ),
                      ),
                    ),

                    // Grid toggle button
                    InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _showGrid = !_showGrid;
                        });
                      },
                      borderRadius: BorderRadius.circular(AppSizes.radiusPill),
                      child: Container(
                        padding: EdgeInsets.all(isSmall ? 10 : 12),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _showGrid
                              ? theme.shutterAccent.withValues(alpha: 0.25)
                              : theme.surfaceColor.withValues(alpha: 0.7),
                          border: Border.all(
                            color: _showGrid
                                ? theme.shutterAccent.withValues(alpha: 0.6)
                                : theme.glassButtonBorder,
                          ),
                        ),
                        child: Icon(
                          _showGrid
                              ? Icons.grid_on_rounded
                              : Icons.grid_off_rounded,
                          color: _showGrid ? theme.shutterAccent : Colors.white,
                          size: isSmall ? 20 : 24,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                          child: LayoutBuilder(
                              builder: (context, constraints) =>
                                  _buildSquareCameraPreview(
                                      constraints.biggest.shortestSide,
                                      theme))),
                      SizedBox(height: isShort ? 16 : 24),
                      Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: isSmall ? 22 : 36),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            if (!_captureMode.allowsGallery)
                              SizedBox.square(dimension: sideButtonSize)
                            else
                              _circleGlassButton(
                                onTap: _pickFromGallery,
                                square: true,
                                size: sideButtonSize,
                                showBorder: false,
                                bgColor: Colors.transparent,
                                child: Icon(
                                  CupertinoIcons.photo_on_rectangle,
                                  color: Colors.white,
                                  size: sideIconSize,
                                ),
                              ),
                            _buildShutterButton(theme),
                            Opacity(
                              opacity: (_isCameraReady && _cameras.length >= 2)
                                  ? 1.0
                                  : 0.35,
                              child: _circleGlassButton(
                                onTap: (_isCameraReady && _cameras.length >= 2)
                                    ? _switchCamera
                                    : () {},
                                size: sideButtonSize,
                                showBorder: false,
                                bgColor: Colors.transparent,
                                child: AnimatedRotation(
                                  turns: _cameraFlipTurns,
                                  duration: const Duration(milliseconds: 350),
                                  curve: Curves.easeInOutCubic,
                                  child: Icon(
                                    CupertinoIcons.arrow_2_circlepath,
                                    color: Colors.white,
                                    size: sideIconSize + 2,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      IndexedStack(
                          index: _captureMode == CameraCaptureMode.bill ? 0 : 1,
                          alignment: Alignment.center,
                          children: [
                            Padding(
                                padding: const EdgeInsetsDirectional.fromSTEB(
                                    24, 16, 24, 0),
                                child: Text(context.l10n.receiptBillHint,
                                    textAlign: TextAlign.center,
                                    style: AppTextStyles.bodySecondary(context)
                                        .copyWith(color: Colors.white70))),
                            Padding(
                              padding: const EdgeInsets.only(top: 16),
                              child: TextButton(
                                onPressed: _skipToPreview,
                                child: Text(
                                  context.l10n.skipPhoto,
                                  style: AppTextStyles.bodySecondary(context)
                                      .copyWith(
                                    color: Colors.white70,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ]),
                    ],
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
