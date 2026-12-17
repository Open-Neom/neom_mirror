import 'dart:typed_data';

import '../models/mirror_face_telemetry.dart';

/// Raw grayscale / luminance frame input for cross-platform face/motion tracking.
class MirrorLuminanceFrame {
  const MirrorLuminanceFrame({
    required this.timestamp,
    required this.width,
    required this.height,
    required this.bytes,
    this.stride,
  });

  final Duration timestamp;
  final int width;
  final int height;
  final Uint8List bytes;
  final int? stride;
}

/// Pluggable face, eye-tilt, and mouth-motion tracker.
///
/// Built-in default: [MirrorVisualMotionAnalyzer] (pure Dart, runs on Mobile,
/// Web, and Desktop with zero extra native SDK dependencies).
/// Host apps can inject ML Kit Face Mesh (iOS/Android) or MediaPipe
/// FaceLandmarker (Web) through this interface.
abstract interface class MirrorFaceTracker {
  String get trackerLabel;

  /// Analyzes a single video luminance frame and returns normalized telemetry.
  MirrorFaceTelemetry processFrame(MirrorLuminanceFrame frame);

  void reset();
}
