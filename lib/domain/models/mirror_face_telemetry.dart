import 'dart:ui';

/// Real-time facial & micro-motion telemetry normalized to a [referenceHeightPx]
/// frame (default 720 px) so velocities are comparable across cameras/devices.
class MirrorFaceTelemetry {
  const MirrorFaceTelemetry({
    required this.timestamp,
    this.hasFace = false,
    this.eyeTiltDeg = 0.0,
    this.mouthVelocityPxPerFrame = 0.0,
    this.mouthOpenRatio = 0.0,
    this.referenceHeightPx = 720,
    this.faceBox = const Rect.fromLTWH(0.32, 0.16, 0.36, 0.56),
    this.eyesBox = const Rect.fromLTWH(0.37, 0.28, 0.26, 0.12),
    this.mouthBox = const Rect.fromLTWH(0.41, 0.50, 0.18, 0.12),
    this.leftEyeNormalized = const Offset(0.44, 0.34),
    this.rightEyeNormalized = const Offset(0.56, 0.34),
    this.sourceLabel = 'local',
  });

  final Duration timestamp;

  /// Whether a face or active foreground subject is currently tracked.
  final bool hasFace;

  /// Inter-ocular line angle in degrees (negative = tilted left, positive = right).
  /// Includes head roll/turns.
  final double eyeTiltDeg;

  /// Mouth region motion magnitude in pixels per frame normalized to [referenceHeightPx].
  final double mouthVelocityPxPerFrame;

  /// Normalized mouth opening intensity [0.0, 1.0].
  final double mouthOpenRatio;

  /// Reference vertical resolution used to normalize pixel-per-frame motion.
  final int referenceHeightPx;

  /// Normalized [0..1] bounding rectangles in video coordinates.
  final Rect faceBox;
  final Rect eyesBox;
  final Rect mouthBox;

  /// Normalized [0..1] eye center coordinates for drawing the eye-line horizon.
  final Offset leftEyeNormalized;
  final Offset rightEyeNormalized;

  /// Label describing the active tracker backend (e.g. 'motion-roi', 'mediapipe-web', 'mlkit').
  final String sourceLabel;

  Map<String, dynamic> toJson() => {
    'tMs': timestamp.inMilliseconds,
    'hasFace': hasFace,
    'eyeTiltDeg': double.parse(eyeTiltDeg.toStringAsFixed(1)),
    'mouthPxPerFr': double.parse(mouthVelocityPxPerFrame.toStringAsFixed(2)),
    'mouthOpenRatio': double.parse(mouthOpenRatio.toStringAsFixed(3)),
    'referenceHeightPx': referenceHeightPx,
    'source': sourceLabel,
  };
}
