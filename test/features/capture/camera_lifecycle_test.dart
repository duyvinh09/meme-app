import 'dart:async';
import 'package:camera/camera.dart' show CameraPreview;

// Test the native API already supplied by camera, without another dependency.
// ignore: depend_on_referenced_packages
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:meme_app/core/routes/app_routes.dart';
import 'package:meme_app/features/capture/controllers/capture_controller.dart';
import 'package:meme_app/features/capture/screens/camera_screen.dart';
import 'package:meme_app/features/capture/models/camera_capture_mode.dart';
import 'package:meme_app/features/capture/widgets/camera_mode_selector.dart';
import 'package:meme_app/features/home/controllers/home_controller.dart';
import 'package:meme_app/features/profile/controllers/profile_controller.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';

class FakeCapture extends ChangeNotifier implements CaptureController {
  @override
  Future<void> prepareLocation() async {}
  @override
  bool get isLoadingLocation => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class FakeHome extends ChangeNotifier implements HomeController {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class FakeProfile extends ChangeNotifier implements ProfileController {
  @override
  String get cameraTheme => 'classic_dark';
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class FakeCamera extends CameraPlatform {
  bool acceptsFlash = true;
  final flashModes = <FlashMode>[];
  int created = 0;
  int preparations = 0;
  int videoStarts = 0;
  int videoStops = 0;
  Completer<XFile>? videoStopGate;
  Completer<void>? videoStartGate;
  final disposed = <int>[];
  Completer<void>? initializationGate;
  final initialized = StreamController<CameraInitializedEvent>.broadcast();
  final errors = StreamController<CameraErrorEvent>.broadcast();
  @override
  Future<List<CameraDescription>> availableCameras() async => [
        const CameraDescription(
            name: 'back',
            lensDirection: CameraLensDirection.back,
            sensorOrientation: 90),
      ];
  @override
  Future<int> createCameraWithSettings(
          CameraDescription camera, MediaSettings settings) async =>
      ++created;
  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() =>
      const Stream.empty();
  @override
  Stream<CameraErrorEvent> onCameraError(int cameraId) =>
      errors.stream.where((event) => event.cameraId == cameraId);
  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int cameraId) =>
      initialized.stream.where((event) => event.cameraId == cameraId);
  @override
  Future<void> initializeCamera(int cameraId,
      {ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown}) async {
    if (initializationGate != null) await initializationGate!.future;
    initialized.add(CameraInitializedEvent(
        cameraId, 480, 640, ExposureMode.auto, true, FocusMode.auto, true));
  }

  @override
  Future<double> getMinZoomLevel(int cameraId) async => 1;
  @override
  Future<double> getMaxZoomLevel(int cameraId) async => 4;
  @override
  Future<void> setZoomLevel(int cameraId, double zoom) async {}
  @override
  Future<void> setFlashMode(int cameraId, FlashMode mode) async {
    flashModes.add(mode);
    if (!acceptsFlash && mode != FlashMode.off) {
      throw CameraException('setFlashModeFailed', 'Unavailable');
    }
  }

  @override
  Future<void> prepareForVideoRecording() async {
    preparations++;
  }

  @override
  Future<void> startVideoCapturing(VideoCaptureOptions options) async {
    videoStarts++;
    await videoStartGate?.future;
  }

  @override
  Future<XFile> stopVideoRecording(int cameraId) async {
    videoStops++;
    return videoStopGate?.future ?? Future.value(XFile('recording.mp4'));
  }

  @override
  Future<void> dispose(int cameraId) async {
    disposed.add(cameraId);
    errors.add(CameraErrorEvent(cameraId, 'disposed'));
  }

  @override
  Widget buildPreview(int cameraId) => const ColoredBox(color: Colors.black);
}

void main() {
  late CameraPlatform original;
  late FakeCamera camera;
  final navigator = GlobalKey<NavigatorState>();
  setUp(() {
    original = CameraPlatform.instance;
    camera = FakeCamera();
    CameraPlatform.instance = camera;
  });
  tearDown(() async {
    CameraPlatform.instance = original;
    await camera.initialized.close();
    await camera.errors.close();
  });
  Future<void> mount(WidgetTester tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<CaptureController>(
              create: (_) => FakeCapture()),
          ChangeNotifierProvider<HomeController>(create: (_) => FakeHome()),
          ChangeNotifierProvider<ProfileController>(
              create: (_) => FakeProfile()),
        ],
        child: MaterialApp(
            navigatorKey: navigator,
            navigatorObservers: [AppRoutes.routeObserver],
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: Text('Home')))));
  }

  Future<void> flush(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('Menu warmup transfers the pending camera and releases on exit',
      (tester) async {
    await mount(tester);
    expect(camera.created, 0);
    camera.initializationGate = Completer<void>();
    final warmup = CameraWarmup();
    await tester.pump();
    expect(camera.created, 1);
    unawaited(navigator.currentState!.push(MaterialPageRoute<void>(
      builder: (_) => CameraScreen(warmup: warmup),
    )));
    await tester.pump();
    camera.initializationGate!.complete();
    await flush(tester);
    expect(find.byType(CameraPreview), findsOneWidget);
    expect(camera.created, 1);
    navigator.currentState!.pop();
    await flush(tester);
    expect(camera.disposed, [1]);
    final unused = CameraWarmup();
    await flush(tester);
    await unused.release();
    expect(camera.disposed, [1, 2]);
  });

  testWidgets('Closing the menu during warmup releases the camera',
      (tester) async {
    await mount(tester);
    camera.initializationGate = Completer<void>();
    final warmup = CameraWarmup();
    await tester.pump();
    expect(camera.created, 1);
    final released = warmup.release();
    camera.initializationGate!.complete();
    await flush(tester);
    await released;
    expect(camera.disposed, [1]);
    expect(find.byType(CameraPreview), findsNothing);
  });

  testWidgets('Photo flash reflects the mode accepted by the camera',
      (tester) async {
    await mount(tester);
    unawaited(navigator.currentState!
        .push(MaterialPageRoute<void>(builder: (_) => const CameraScreen())));
    await flush(tester);
    await tester.tap(find.byIcon(Icons.flash_off_rounded));
    await tester.pump();
    expect(camera.flashModes.last, FlashMode.torch);
    final shutter = find.byKey(const ValueKey('camera-shutter'));
    for (final size in [const Size(320, 568), const Size(430, 932)]) {
      tester.view.physicalSize = size;
      await tester.pump();
      final selector = find.byType(CameraModeSelector);
      final preview = find.byType(CameraPreview);
      final cameraBounds = tester.getRect(preview);
      final shutterBounds = tester.getRect(shutter);
      tester
          .widget<CameraModeSelector>(selector)
          .onChanged(CameraCaptureMode.bill);
      await tester.pump();
      expect(tester.getRect(preview), cameraBounds);
      expect(tester.getRect(shutter), shutterBounds);
      expect(find.byIcon(Icons.flash_on_rounded), findsOneWidget);
      expect(camera.flashModes.last, FlashMode.torch);
      tester
          .widget<CameraModeSelector>(selector)
          .onChanged(CameraCaptureMode.photo);
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.byIcon(Icons.flash_on_rounded));
    await tester.pump();
    expect(camera.flashModes.last, FlashMode.off);
    camera.acceptsFlash = false;
    await tester.tap(find.byIcon(Icons.flash_off_rounded));
    await tester.pump();
    expect(find.byIcon(Icons.flash_off_rounded), findsOneWidget);
    navigator.currentState!.pop();
    await flush(tester);
  });

  testWidgets('Video reuses preparation and clears the busy state at start',
      (tester) async {
    await mount(tester);
    unawaited(navigator.currentState!
        .push(MaterialPageRoute<void>(builder: (_) => const CameraScreen())));
    await flush(tester);
    await tester.tap(find.bySemanticsLabel('Video'));
    await tester.pump();
    expect(camera.preparations, 1);
    camera.videoStartGate = Completer<void>();
    final preview = tester.widget<CameraPreview>(find.byType(CameraPreview));
    final shutter = find.byKey(const ValueKey('camera-shutter'));
    final hold = await tester.startGesture(tester.getCenter(shutter));
    await tester.pump(const Duration(milliseconds: 150));
    expect(camera.videoStarts, 1);
    expect(camera.preparations, 1);
    expect(tester.widget<CameraPreview>(find.byType(CameraPreview)),
        same(preview));
    expect(
        find.descendant(
            of: shutter, matching: find.byType(CircularProgressIndicator)),
        findsNothing);
    camera.videoStopGate = Completer<XFile>();
    await hold.up(timeStamp: const Duration(milliseconds: 250));
    expect(camera.videoStops, 0);
    camera.videoStartGate!.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(camera.videoStops, 1);
    expect(find.bySemanticsLabel('Preparing to record'), findsNothing);
    navigator.currentState!.pop();
    camera.videoStopGate!.complete(XFile('recording.mp4'));
    await flush(tester);
    expect(camera.created, 1);
    expect(tester.takeException(), isNull);
  }, semanticsEnabled: true);

  for (final cancel in [true, false]) {
    testWidgets(
        '${cancel ? "Cancelling a hold" : "A quick tap"} leaves no clip and stays on camera',
        (tester) async {
      await mount(tester);
      unawaited(navigator.currentState!
          .push(MaterialPageRoute<void>(builder: (_) => const CameraScreen())));
      await flush(tester);
      await tester.tap(find.bySemanticsLabel('Video'));
      await tester.pump();
      final hold = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey('camera-shutter'))));
      await tester.pump(Duration(milliseconds: cancel ? 180 : 80));
      expect(camera.videoStarts, cancel ? 1 : 0);
      await tester.runAsync(() async {
        if (cancel) {
          await hold.cancel();
        } else {
          await hold.up(timeStamp: const Duration(milliseconds: 80));
        }
        await Future<void>.delayed(const Duration(milliseconds: 10));
      });
      await flush(tester);
      expect(camera.videoStops, cancel ? 1 : 0);
      expect(find.byType(CameraPreview), findsOneWidget);
      navigator.currentState!.pop();
      await flush(tester);
    });
  }

  testWidgets('Camera opens only on capture, releases on preview and home',
      (tester) async {
    await mount(tester);
    expect(camera.created, 0);
    unawaited(navigator.currentState!
        .push(MaterialPageRoute<void>(builder: (_) => const CameraScreen())));
    await flush(tester);
    expect(camera.created, 1);
    unawaited(navigator.currentState!.push(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Preview')))));
    await flush(tester);
    expect(camera.disposed, [1]);
    navigator.currentState!.pop();
    await flush(tester);
    expect(camera.created, 2);
    navigator.currentState!.pop();
    await flush(tester);
    expect(camera.disposed, [1, 2]);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await flush(tester);
  });
  testWidgets('Pending initialization is disposed when capture is closed',
      (tester) async {
    camera.initializationGate = Completer<void>();
    await mount(tester);
    unawaited(navigator.currentState!
        .push(MaterialPageRoute<void>(builder: (_) => const CameraScreen())));
    await tester.pump();
    await tester.pump();
    expect(camera.created, 1);
    expect(find.byType(CircularProgressIndicator), findsWidgets);
    navigator.currentState!.pop();
    await flush(tester);
    camera.initializationGate!.complete();
    await flush(tester);
    expect(camera.disposed, [1]);
    expect(camera.created, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await flush(tester);
  });
  testWidgets('Background releases camera and resume only reopens on capture',
      (tester) async {
    await mount(tester);
    unawaited(navigator.currentState!
        .push(MaterialPageRoute<void>(builder: (_) => const CameraScreen())));
    await flush(tester);
    expect(camera.created, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await flush(tester);
    expect(camera.disposed, [1]);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await flush(tester);
    expect(camera.created, 2);
    unawaited(navigator.currentState!.push(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Preview')))));
    await flush(tester);
    expect(camera.disposed, [1, 2]);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await flush(tester);
    expect(camera.created, 2);
    navigator.currentState!.pop();
    await flush(tester);
    expect(camera.created, 3);
    await tester.pumpWidget(const SizedBox());
    await flush(tester);
    expect(camera.disposed, [1, 2, 3]);
    expect(tester.takeException(), isNull);
  });
}
