import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../domain/models/mirror_face_telemetry.dart';
import '../domain/use_cases/mirror_face_tracker.dart';

/// Pure-Dart cross-platform face-region micro-motion & eye-line estimator.
///
/// Works identically on **Mobile, Web, and Desktop** on raw grayscale / Y-plane
/// camera buffers without requiring platform-specific native ML binaries.
/// Also exposes [fromLandmarks] so ML Kit Face Mesh (mobile) or MediaPipe
/// FaceLandmarker (web) adapters compute exact angles and 720p-normalized
/// mouth velocity using the same math.
class MirrorVisualMotionAnalyzer implements MirrorFaceTracker {
  MirrorVisualMotionAnalyzer({
    this.referenceHeightPx = 720,
    this.faceBox = const Rect.fromLTWH(0.32, 0.16, 0.36, 0.56),
    this.eyesBox = const Rect.fromLTWH(0.37, 0.28, 0.26, 0.12),
    this.mouthBox = const Rect.fromLTWH(0.41, 0.50, 0.18, 0.12),
  });

  final int referenceHeightPx;
  final Rect faceBox;
  final Rect eyesBox;
  final Rect mouthBox;

  Uint8List? _prevMouthPatch;
  int _prevPatchW = 0;
  int _prevPatchH = 0;
  double _emaEyeTiltDeg = 0.0;
  double _emaMouthVel = 0.0;
  double _emaMouthOpen = 0.0;

  @override
  String get trackerLabel => 'motion-roi-720p';

  /// Utility for landmark-based trackers (ML Kit / MediaPipe) to produce
  /// standardized [MirrorFaceTelemetry] normalized to [referenceHeightPx].
  static MirrorFaceTelemetry fromLandmarks({
    required Duration timestamp,
    required Offset leftEyeNormalized,
    required Offset rightEyeNormalized,
    required Offset mouthCenterNormalized,
    required Offset? previousMouthCenterNormalized,
    required double mouthOpenRatio,
    Rect? faceBox,
    int referenceHeightPx = 720,
    String sourceLabel = 'landmarks',
  }) {
    final dx = rightEyeNormalized.dx - leftEyeNormalized.dx;
    final dy = rightEyeNormalized.dy - leftEyeNormalized.dy;
    final eyeTiltDeg = dx.abs() < 1e-6
        ? 0.0
        : (math.atan2(dy, dx) * 180.0 / math.pi).clamp(-45.0, 45.0);

    var mouthPxPerFrame = 0.0;
    if (previousMouthCenterNormalized != null) {
      final mdx = (mouthCenterNormalized.dx - previousMouthCenterNormalized.dx) *
          referenceHeightPx;
      final mdy = (mouthCenterNormalized.dy - previousMouthCenterNormalized.dy) *
          referenceHeightPx;
      mouthPxPerFrame = math.sqrt(mdx * mdx + mdy * mdy);
    }

    final eyeMidX = (leftEyeNormalized.dx + rightEyeNormalized.dx) * 0.5;
    final eyeMidY = (leftEyeNormalized.dy + rightEyeNormalized.dy) * 0.5;
    final eyeSpan = math.max(0.14, dx.abs() * 2.0);
    final eyesRect = Rect.fromCenter(
      center: Offset(eyeMidX, eyeMidY),
      width: eyeSpan.clamp(0.14, 0.45),
      height: (eyeSpan * 0.42).clamp(0.08, 0.22),
    );
    final mouthRect = Rect.fromCenter(
      center: mouthCenterNormalized,
      width: (eyeSpan * 0.72).clamp(0.12, 0.34),
      height: (eyeSpan * 0.45).clamp(0.08, 0.22),
    );

    return MirrorFaceTelemetry(
      timestamp: timestamp,
      hasFace: true,
      eyeTiltDeg: eyeTiltDeg,
      mouthVelocityPxPerFrame: mouthPxPerFrame,
      mouthOpenRatio: mouthOpenRatio.clamp(0.0, 1.0),
      referenceHeightPx: referenceHeightPx,
      faceBox: faceBox ??
          Rect.fromCenter(
            center: Offset(eyeMidX, (eyeMidY + mouthCenterNormalized.dy) * 0.5),
            width: (eyeSpan * 1.45).clamp(0.24, 0.7),
            height: (eyeSpan * 2.1).clamp(0.35, 0.85),
          ),
      eyesBox: eyesRect,
      mouthBox: mouthRect,
      leftEyeNormalized: leftEyeNormalized,
      rightEyeNormalized: rightEyeNormalized,
      sourceLabel: sourceLabel,
    );
  }

  @override
  MirrorFaceTelemetry processFrame(MirrorLuminanceFrame frame) {
    if (frame.width <= 4 || frame.height <= 4 || frame.bytes.isEmpty) {
      return MirrorFaceTelemetry(
        timestamp: frame.timestamp,
        hasFace: false,
        referenceHeightPx: referenceHeightPx,
        sourceLabel: trackerLabel,
      );
    }

    final stride = frame.stride ?? frame.width;
    int lumaAt(int x, int y) {
      final cx = x.clamp(0, frame.width - 1);
      final cy = y.clamp(0, frame.height - 1);
      final idx = cy * stride + cx;
      if (idx < 0 || idx >= frame.bytes.length) return 0;
      return frame.bytes[idx];
    }

    // Check foreground contrast inside face ROI so a covered/blank lens is
    // reported honestly as `hasFace: false`.
    final fx0 = (faceBox.left * frame.width).round();
    final fy0 = (faceBox.top * frame.height).round();
    final fx1 = (faceBox.right * frame.width).round();
    final fy1 = (faceBox.bottom * frame.height).round();
    final stepX = math.max(1, (fx1 - fx0) ~/ 16);
    final stepY = math.max(1, (fy1 - fy0) ~/ 16);
    var sum = 0.0;
    var sumSq = 0.0;
    var count = 0;
    for (var y = fy0; y < fy1; y += stepY) {
      for (var x = fx0; x < fx1; x += stepX) {
        final v = lumaAt(x, y).toDouble();
        sum += v;
        sumSq += v * v;
        count++;
      }
    }
    final mean = count > 0 ? sum / count : 0.0;
    final variance = count > 0 ? math.max(0.0, (sumSq / count) - mean * mean) : 0.0;
    final hasFace = variance >= 36.0; // stdDev >= 6 luma levels

    // Estimate eye-line tilt from vertical centroid of darkest features (pupils/brows)
    // in left vs right halves of the eyes ROI.
    final ex0 = (eyesBox.left * frame.width).round();
    final ey0 = (eyesBox.top * frame.height).round();
    final ex1 = (eyesBox.right * frame.width).round();
    final ey1 = (eyesBox.bottom * frame.height).round();
    final exMid = (ex0 + ex1) ~/ 2;
    final eyeStep = math.max(1, (ey1 - ey0) ~/ 12);

    double darkCentroidY(int xStart, int xEnd) {
      var weightedY = 0.0;
      var weightSum = 0.0;
      for (var y = ey0; y < ey1; y += eyeStep) {
        for (var x = xStart; x < xEnd; x += eyeStep) {
          final darkWeight = math.max(0.0, 255.0 - lumaAt(x, y));
          final w = darkWeight * darkWeight;
          weightedY += y * w;
          weightSum += w;
        }
      }
      return weightSum > 0 ? weightedY / weightSum : (ey0 + ey1) * 0.5;
    }

    final leftY = darkCentroidY(ex0, exMid);
    final rightY = darkCentroidY(exMid, ex1);
    final interEyeDx = math.max(1.0, (ex1 - ex0) * 0.5);
    final rawTiltDeg = hasFace
        ? (math.atan2(rightY - leftY, interEyeDx) * 180.0 / math.pi)
            .clamp(-25.0, 25.0)
        : 0.0;
    _emaEyeTiltDeg = _emaEyeTiltDeg * 0.72 + rawTiltDeg * 0.28;

    // Sample downscaled mouth ROI patch (24×16) to compute temporal flux
    // normalized to 720 px reference height.
    const patchW = 24;
    const patchH = 16;
    final currentPatch = Uint8List(patchW * patchH);
    final mx0 = mouthBox.left * frame.width;
    final my0 = mouthBox.top * frame.height;
    final mw = math.max(1.0, mouthBox.width * frame.width);
    final mh = math.max(1.0, mouthBox.height * frame.height);

    var darkMouthPixels = 0;
    for (var py = 0; py < patchH; py++) {
      final sy = (my0 + (py / patchH) * mh).round();
      for (var px = 0; px < patchW; px++) {
        final sx = (mx0 + (px / patchW) * mw).round();
        final v = lumaAt(sx, sy);
        currentPatch[py * patchW + px] = v;
        if (v < mean * 0.62) darkMouthPixels++;
      }
    }

    var mouthPxPerFr = 0.0;
    if (hasFace &&
        _prevMouthPatch != null &&
        _prevPatchW == patchW &&
        _prevPatchH == patchH) {
      var absDiffSum = 0.0;
      for (var i = 0; i < currentPatch.length; i++) {
        absDiffSum += (currentPatch[i] - _prevMouthPatch![i]).abs();
      }
      final meanDiff = absDiffSum / currentPatch.length; // [0..255]
      // Convert luminance change inside ROI to normalized px/frame @ 720p.
      final scaleFactor = referenceHeightPx / math.max(1.0, frame.height.toDouble());
      final roiHeightRef = mh * scaleFactor;
      mouthPxPerFr = ((meanDiff / 255.0) * roiHeightRef * 0.14).clamp(0.0, 12.0);
    }
    _prevMouthPatch = currentPatch;
    _prevPatchW = patchW;
    _prevPatchH = patchH;

    final rawMouthOpen =
        hasFace ? (darkMouthPixels / currentPatch.length).clamp(0.0, 1.0) : 0.0;
    _emaMouthVel = _emaMouthVel * 0.6 + mouthPxPerFr * 0.4;
    _emaMouthOpen = _emaMouthOpen * 0.65 + rawMouthOpen * 0.35;

    final leftEyeNorm = Offset(
      (ex0 + (exMid - ex0) * 0.5) / frame.width,
      (leftY / frame.height).clamp(eyesBox.top, eyesBox.bottom),
    );
    final rightEyeNorm = Offset(
      (exMid + (ex1 - exMid) * 0.5) / frame.width,
      (rightY / frame.height).clamp(eyesBox.top, eyesBox.bottom),
    );

    return MirrorFaceTelemetry(
      timestamp: frame.timestamp,
      hasFace: hasFace,
      eyeTiltDeg: _emaEyeTiltDeg,
      mouthVelocityPxPerFrame: _emaMouthVel,
      mouthOpenRatio: _emaMouthOpen,
      referenceHeightPx: referenceHeightPx,
      faceBox: faceBox,
      eyesBox: eyesBox,
      mouthBox: mouthBox,
      leftEyeNormalized: leftEyeNorm,
      rightEyeNormalized: rightEyeNorm,
      sourceLabel: trackerLabel,
    );
  }

  @override
  void reset() {
    _prevMouthPatch = null;
    _prevPatchW = 0;
    _prevPatchH = 0;
    _emaEyeTiltDeg = 0.0;
    _emaMouthVel = 0.0;
    _emaMouthOpen = 0.0;
  }
}
