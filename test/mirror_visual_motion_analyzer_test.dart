import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:neom_mirror/neom_mirror.dart';

Uint8List _makeSyntheticFaceLuma({
  required int width,
  required int height,
  required int mouthLuma,
}) {
  final buf = Uint8List(width * height);
  // Fill bright textured face region with dark eyes + variable mouth luminance
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final nx = x / width;
      final ny = y / height;
      var v = 180;
      if (nx >= 0.32 && nx <= 0.68 && ny >= 0.16 && ny <= 0.72) {
        v = ((x + y) % 2 == 0) ? 195 : 165;
      }
      // Left eye dark patch slightly higher than right eye
      if (nx >= 0.40 && nx <= 0.46 && ny >= 0.30 && ny <= 0.34) {
        v = 20;
      }
      if (nx >= 0.54 && nx <= 0.60 && ny >= 0.34 && ny <= 0.38) {
        v = 20;
      }
      // Mouth region
      if (nx >= 0.42 && nx <= 0.58 && ny >= 0.52 && ny <= 0.60) {
        v = mouthLuma;
      }
      buf[y * width + x] = v;
    }
  }
  return buf;
}

void main() {
  group('MirrorVisualMotionAnalyzer', () {
    test('reports hasFace=false on uniform covered-lens frame', () {
      final analyzer = MirrorVisualMotionAnalyzer();
      final flat = Uint8List(160 * 120)..fillRange(0, 160 * 120, 128);
      final res = analyzer.processFrame(
        MirrorLuminanceFrame(
          timestamp: const Duration(milliseconds: 100),
          width: 160,
          height: 120,
          bytes: flat,
        ),
      );
      expect(res.hasFace, isFalse);
      expect(res.mouthVelocityPxPerFrame, 0.0);
    });

    test('measures eye tilt and mouth motion on changing luminance frames', () {
      final analyzer = MirrorVisualMotionAnalyzer(referenceHeightPx: 720);
      final frame1 = MirrorLuminanceFrame(
        timestamp: const Duration(milliseconds: 100),
        width: 160,
        height: 120,
        bytes: _makeSyntheticFaceLuma(width: 160, height: 120, mouthLuma: 190),
      );
      final frame2 = MirrorLuminanceFrame(
        timestamp: const Duration(milliseconds: 200),
        width: 160,
        height: 120,
        bytes: _makeSyntheticFaceLuma(width: 160, height: 120, mouthLuma: 30),
      );

      final res1 = analyzer.processFrame(frame1);
      final res2 = analyzer.processFrame(frame2);

      expect(res1.hasFace, isTrue);
      expect(res2.hasFace, isTrue);
      expect(res2.eyeTiltDeg, greaterThan(0.5));
      expect(res2.mouthVelocityPxPerFrame, greaterThan(0.2));
      expect(res2.mouthOpenRatio, greaterThan(res1.mouthOpenRatio));
      expect(res2.referenceHeightPx, 720);
    });

    test('fromLandmarks computes exact 720p-normalized velocity and eye angle', () {
      final telemetry = MirrorVisualMotionAnalyzer.fromLandmarks(
        timestamp: const Duration(seconds: 3),
        leftEyeNormalized: const Offset(0.45, 0.35),
        rightEyeNormalized: const Offset(0.55, 0.35),
        mouthCenterNormalized: const Offset(0.50, 0.56),
        previousMouthCenterNormalized: const Offset(0.50, 0.55),
        mouthOpenRatio: 0.45,
        referenceHeightPx: 720,
        sourceLabel: 'mlkit-test',
      );

      expect(telemetry.hasFace, isTrue);
      expect(telemetry.eyeTiltDeg, closeTo(0.0, 0.01));
      // 0.01 * 720 px = 7.2 px/fr
      expect(telemetry.mouthVelocityPxPerFrame, closeTo(7.2, 0.05));
      expect(telemetry.sourceLabel, 'mlkit-test');
    });
  });
}
