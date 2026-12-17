import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:neom_mirror/neom_mirror.dart';

Uint8List _synthesizeSinePcm16({
  required double freqHz,
  required int sampleRate,
  required double durationSec,
  double amplitude = 0.25,
}) {
  final sampleCount = (sampleRate * durationSec).round();
  final data = ByteData(sampleCount * 2);
  for (var i = 0; i < sampleCount; i++) {
    final v = amplitude * math.sin(2.0 * math.pi * freqHz * i / sampleRate);
    final s = (v.clamp(-1.0, 1.0) * 32767.0).round();
    data.setInt16(i * 2, s, Endian.little);
  }
  return data.buffer.asUint8List();
}

void main() {
  group('MirrorAudioAnalyzer', () {
    test('detects 220 Hz fundamental frequency and accurate dBFS level', () async {
      final analyzer = MirrorAudioAnalyzer(sampleRate: 16000);
      final pcm = _synthesizeSinePcm16(
        freqHz: 220.0,
        sampleRate: 16000,
        durationSec: 0.6,
        amplitude: 0.2,
      );

      final frames = await analyzer.pushPcm16(pcm);
      expect(frames, isNotEmpty);

      final voiced = frames.where((f) => f.isVoiced && f.pitchHz != null).toList();
      expect(voiced, isNotEmpty);
      expect(voiced.last.pitchHz!, closeTo(220.0, 6.0));
      // RMS of sine wave with amplitude 0.2 is 0.2 / sqrt(2) ~= 0.1414 => -16.99 dBFS
      expect(voiced.last.dbfs, closeTo(-17.0, 1.0));
      expect(voiced.last.isQuiet, isFalse);
      expect(analyzer.medianPitchHz, closeTo(220.0, 6.0));
    });

    test('computes negative pitch delta vs running session median', () async {
      final analyzer = MirrorAudioAnalyzer(sampleRate: 16000);

      // Establish ~240 Hz median baseline (1.2 s)
      await analyzer.pushPcm16(
        _synthesizeSinePcm16(
          freqHz: 240.0,
          sampleRate: 16000,
          durationSec: 1.2,
          amplitude: 0.2,
        ),
      );

      // Drop voice pitch to 180 Hz (-25% vs 240 Hz median)
      final dipFrames = await analyzer.pushPcm16(
        _synthesizeSinePcm16(
          freqHz: 180.0,
          sampleRate: 16000,
          durationSec: 0.4,
          amplitude: 0.18,
        ),
      );

      final voicedDip = dipFrames.where((f) => f.isVoiced && f.pitchDeltaPct != null);
      expect(voicedDip, isNotEmpty);
      expect(voicedDip.last.pitchHz!, closeTo(180.0, 6.0));
      expect(voicedDip.last.pitchDeltaPct!, lessThan(-18.0));
    });

    test('captures contiguous quiet intervals below -40 dBFS', () async {
      final analyzer = MirrorAudioAnalyzer(
        sampleRate: 16000,
        quietThresholdDbfs: -40.0,
        minQuietInterval: const Duration(milliseconds: 300),
      );

      // Voiced segment
      await analyzer.pushPcm16(
        _synthesizeSinePcm16(
          freqHz: 200.0,
          sampleRate: 16000,
          durationSec: 0.4,
          amplitude: 0.2,
        ),
      );

      // 0.7 s quiet pause (~ -56 dBFS)
      await analyzer.pushPcm16(
        _synthesizeSinePcm16(
          freqHz: 200.0,
          sampleRate: 16000,
          durationSec: 0.7,
          amplitude: 0.002,
        ),
      );

      // Resume speech so quiet interval closes
      await analyzer.pushPcm16(
        _synthesizeSinePcm16(
          freqHz: 200.0,
          sampleRate: 16000,
          durationSec: 0.4,
          amplitude: 0.2,
        ),
      );

      expect(analyzer.quietIntervals, hasLength(1));
      expect(
        analyzer.quietIntervals.first.duration.inMilliseconds,
        greaterThanOrEqualTo(300),
      );
      expect(analyzer.quietIntervals.first.minDbfs, lessThan(-40.0));
    });

    test('handles odd-byte PCM16 chunks seamlessly across boundaries', () async {
      final analyzer = MirrorAudioAnalyzer(sampleRate: 16000);
      final pcm = _synthesizeSinePcm16(
        freqHz: 220.0,
        sampleRate: 16000,
        durationSec: 0.3,
        amplitude: 0.2,
      );

      final partA = pcm.sublist(0, 5001); // odd byte length
      final partB = pcm.sublist(5001);
      final framesA = await analyzer.pushPcm16(partA);
      final framesB = await analyzer.pushPcm16(partB);

      expect(framesA.length + framesB.length, greaterThan(0));
    });
  });
}
