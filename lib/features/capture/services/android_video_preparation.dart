import 'package:camera_android_camerax/camera_android_camerax.dart';
import 'package:camera_platform_interface/camera_platform_interface.dart';

/// CameraX 0.7.2 leaves prepareForVideoRecording empty and normally switches
/// use cases inside startVideoCapturing. Bind the same use case at mode entry
/// so the native preview session has time to settle before the shutter press.
Future<void> configureAndroidVideoMode(bool video) async {
  final backend = CameraPlatform.instance;
  if (backend is! AndroidCameraCameraX) return;
  // These handles belong to the controller's existing CameraX session.
  // ignore: invalid_use_of_visible_for_testing_member
  final provider = backend.processCameraProvider;
  // ignore: invalid_use_of_visible_for_testing_member
  final capture = backend.videoCapture;
  // ignore: invalid_use_of_visible_for_testing_member
  final analysis = backend.imageAnalysis;
  // ignore: invalid_use_of_visible_for_testing_member
  final selector = backend.cameraSelector;
  if (provider == null || capture == null || selector == null) return;
  if (video) {
    if (analysis != null && await provider.isBound(analysis)) {
      await provider.unbind([analysis]);
    }
    if (!await provider.isBound(capture)) {
      await provider.bindToLifecycle(selector, [capture]);
    }
  } else if (await provider.isBound(capture)) {
    await provider.unbind([capture]);
  }
}
