import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pitch_detector_dart/pitch_detector.dart';

import '../domain/models/mirror_audio_frame.dart';

/// Decodes signed, little-endian mono PCM16 bytes into normalized `[-1.0, 1.0]`
/// samples. Throws [FormatException] on odd byte lengths.
Float64List decodeMirrorMonoPcm16(Uint8List pcm) {
  if (pcm.length.isOdd) {
    throw const FormatException('PCM16 requires complete two-byte samples.');
  }
  final bytes = ByteData.sublistView(pcm);
  return Float64List.fromList([
    for (var offset = 0; offset < pcm.length; offset += 2)
      bytes.getInt16(offset, Endian.little) / 32768.0,
  ]);
}

/// Real-time vocal acoustic telemetry engine (pure Dart — runs on Mobile, Web,
/// and Desktop).
///
/// Measures:
/// - Instantaneous fundamental frequency (`F0` in Hz, human speech/vocal band)
/// - Running session median `F0` and `% vs median`
/// - RMS audio level in `dBFS` (`[-60, 0]`)
/// - Quiet intervals (`< quietThresholdDbfs`, default `-40 dBFS`)
class MirrorAudioAnalyzer {
  MirrorAudioAnalyzer({
    this.sampleRate = 16000,
    this.quietThresholdDbfs = -40.0,
    this.minQuietInterval = const Duration(milliseconds: 350),
    this.minVoiceHz = 70.0,
    this.maxVoiceHz = 600.0,
    this.windowSamples = 2048,
    this.hopSamples = 1024,
    this.maxTimelineFrames = 3600,
  }) {
    _configureFilters(sampleRate);
  }

  int sampleRate;
  final double quietThresholdDbfs;
  final Duration minQuietInterval;
  final double minVoiceHz;
  final double maxVoiceHz;
  final int windowSamples;
  final int hopSamples;
  final int maxTimelineFrames;

  late _MirrorVoiceBandpass _bandpass;
  late PitchDetector _detector;

  final List<double> _rawRing = [];
  final List<double> _filteredRing = [];
  final List<double> _voicedPitches = [];
  final List<MirrorAudioFrame> _timeline = [];
  final List<MirrorQuietInterval> _quietIntervals = [];

  int _totalSamplesProcessed = 0;
  int? _trailingByte;
  double? _lastPitchHz;
  double? _minPitchHz;
  double? _maxPitchHz;
  double _dbfsSum = 0.0;
  int _quietFrameCount = 0;
  Duration? _activeQuietStart;
  double _activeQuietMinDbfs = 0.0;

  List<MirrorAudioFrame> get timeline => List.unmodifiable(_timeline);
  List<MirrorQuietInterval> get quietIntervals =>
      List.unmodifiable(_quietIntervals);
  double? get medianPitchHz =>
      _voicedPitches.isEmpty ? null : _median(_voicedPitches);
  double? get minPitchHz => _minPitchHz;
  double? get maxPitchHz => _maxPitchHz;
  double? get lastPitchHz => _lastPitchHz;
  double get averageDbfs =>
      _timeline.isEmpty ? -60.0 : _dbfsSum / _timeline.length;
  double get quietRatio =>
      _timeline.isEmpty ? 0.0 : _quietFrameCount / _timeline.length;
  Duration get elapsed => Duration(
        milliseconds:
            sampleRate > 0 ? (_totalSamplesProcessed * 1000 ~/ sampleRate) : 0,
      );

  /// Updates the hardware sample rate when the microphone starts.
  void configureSampleRate(int newSampleRate) {
    if (newSampleRate <= 0) return;
    if (newSampleRate == sampleRate) return;
    sampleRate = newSampleRate;
    _configureFilters(sampleRate);
  }

  void _configureFilters(int fs) {
    _bandpass = _MirrorVoiceBandpass(
      sampleRateHz: fs.toDouble(),
      lowCutHz: minVoiceHz,
      highCutHz: 3600.0,
    );
    _detector = PitchDetector(
      audioSampleRate: fs.toDouble(),
      bufferSize: windowSamples,
    );
  }

  void reset() {
    _rawRing.clear();
    _filteredRing.clear();
    _voicedPitches.clear();
    _timeline.clear();
    _quietIntervals.clear();
    _totalSamplesProcessed = 0;
    _trailingByte = null;
    _lastPitchHz = null;
    _minPitchHz = null;
    _maxPitchHz = null;
    _dbfsSum = 0.0;
    _quietFrameCount = 0;
    _activeQuietStart = null;
    _activeQuietMinDbfs = 0.0;
    _configureFilters(sampleRate);
  }

  /// Processes a raw signed little-endian mono PCM16 chunk and returns all
  /// newly emitted [MirrorAudioFrame] snapshots (0, 1, or more depending on
  /// chunk size vs [hopSamples]).
  Future<List<MirrorAudioFrame>> pushPcm16(Uint8List chunk) async {
    if (chunk.isEmpty) return const [];
    Uint8List aligned = chunk;
    if (_trailingByte != null) {
      final combined = Uint8List(chunk.length + 1);
      combined[0] = _trailingByte!;
      combined.setRange(1, combined.length, chunk);
      _trailingByte = null;
      aligned = combined;
    }
    if (aligned.length.isOdd) {
      _trailingByte = aligned.last;
      aligned = Uint8List.sublistView(aligned, 0, aligned.length - 1);
    }
    if (aligned.isEmpty) return const [];
    final samples = decodeMirrorMonoPcm16(aligned);
    return pushFloatSamples(samples);
  }

  /// Processes normalized float mono samples in `[-1.0, 1.0]`.
  Future<List<MirrorAudioFrame>> pushFloatSamples(List<double> samples) async {
    final emitted = <MirrorAudioFrame>[];
    for (final s in samples) {
      final clamped = s.isFinite ? s.clamp(-1.0, 1.0) : 0.0;
      _rawRing.add(clamped);
      _filteredRing.add(_bandpass.process(clamped));
      _totalSamplesProcessed++;

      if (_rawRing.length >= windowSamples) {
        final frame = await _analyzeWindow();
        emitted.add(frame);
        _rawRing.removeRange(0, hopSamples);
        _filteredRing.removeRange(0, hopSamples);
      }
    }
    return emitted;
  }

  /// Closes any open quiet interval at session end.
  void flush() {
    if (_activeQuietStart != null) {
      final end = elapsed;
      if (end - _activeQuietStart! >= minQuietInterval) {
        _quietIntervals.add(
          MirrorQuietInterval(
            start: _activeQuietStart!,
            end: end,
            minDbfs: _activeQuietMinDbfs,
          ),
        );
      }
      _activeQuietStart = null;
    }
  }

  Future<MirrorAudioFrame> _analyzeWindow() async {
    final ts = elapsed;
    var sumSq = 0.0;
    for (var i = 0; i < windowSamples; i++) {
      final v = _rawRing[i];
      sumSq += v * v;
    }
    final rms = math.sqrt(sumSq / windowSamples);
    final dbfs = rms <= 1e-6
        ? -60.0
        : (20.0 * math.log(rms) / math.ln10).clamp(-60.0, 0.0);
    final isQuiet = dbfs < quietThresholdDbfs;

    if (isQuiet) {
      _quietFrameCount++;
      if (_activeQuietStart == null) {
        _activeQuietStart = ts;
        _activeQuietMinDbfs = dbfs;
      } else if (dbfs < _activeQuietMinDbfs) {
        _activeQuietMinDbfs = dbfs;
      }
    } else if (_activeQuietStart != null) {
      if (ts - _activeQuietStart! >= minQuietInterval) {
        _quietIntervals.add(
          MirrorQuietInterval(
            start: _activeQuietStart!,
            end: ts,
            minDbfs: _activeQuietMinDbfs,
          ),
        );
      }
      _activeQuietStart = null;
    }

    double? pitchHz;
    var isVoiced = false;
    if (!isQuiet) {
      final window = _filteredRing.sublist(0, windowSamples);
      final result = await _detector.getPitchFromFloatBuffer(window);
      if (result.pitched &&
          result.probability >= 0.72 &&
          result.pitch >= minVoiceHz &&
          result.pitch <= maxVoiceHz) {
        pitchHz = result.pitch;
        isVoiced = true;
        _lastPitchHz = pitchHz;
        _voicedPitches.add(pitchHz);
        if (_voicedPitches.length > 2000) {
          _voicedPitches.removeAt(0);
        }
        _minPitchHz = _minPitchHz == null
            ? pitchHz
            : math.min(_minPitchHz!, pitchHz);
        _maxPitchHz = _maxPitchHz == null
            ? pitchHz
            : math.max(_maxPitchHz!, pitchHz);
      }
    }

    final median = medianPitchHz;
    final deltaPct = (pitchHz != null && median != null && median > 0)
        ? ((pitchHz - median) / median) * 100.0
        : null;

    final frame = MirrorAudioFrame(
      timestamp: ts,
      dbfs: dbfs,
      rms: rms,
      isQuiet: isQuiet,
      isVoiced: isVoiced,
      pitchHz: pitchHz,
      medianPitchHz: median,
      pitchDeltaPct: deltaPct,
    );

    _timeline.add(frame);
    _dbfsSum += dbfs;
    if (_timeline.length > maxTimelineFrames) {
      final removed = _timeline.removeAt(0);
      _dbfsSum -= removed.dbfs;
      if (removed.isQuiet && _quietFrameCount > 0) {
        _quietFrameCount--;
      }
    }
    return frame;
  }

  static double _median(List<double> values) {
    final sorted = [...values]..sort();
    final mid = sorted.length ~/ 2;
    return sorted.length.isOdd
        ? sorted[mid]
        : (sorted[mid - 1] + sorted[mid]) / 2.0;
  }
}

class _MirrorBiquad {
  _MirrorBiquad(this._b0, this._b1, this._b2, this._a1, this._a2);

  factory _MirrorBiquad.butterworthHighPass(double fs, double fc) {
    final safeFs = math.max(4000.0, fs);
    final safeFc = fc.clamp(20.0, safeFs * 0.44);
    final w0 = 2.0 * math.pi * safeFc / safeFs;
    final c = math.cos(w0);
    final s = math.sin(w0);
    final alpha = s / (2.0 * 0.7071067811865476);
    final a0 = 1.0 + alpha;
    return _MirrorBiquad(
      ((1.0 + c) * 0.5) / a0,
      -(1.0 + c) / a0,
      ((1.0 + c) * 0.5) / a0,
      (-2.0 * c) / a0,
      (1.0 - alpha) / a0,
    );
  }

  factory _MirrorBiquad.butterworthLowPass(double fs, double fc) {
    final safeFs = math.max(4000.0, fs);
    final safeFc = fc.clamp(200.0, safeFs * 0.44);
    final w0 = 2.0 * math.pi * safeFc / safeFs;
    final c = math.cos(w0);
    final s = math.sin(w0);
    final alpha = s / (2.0 * 0.7071067811865476);
    final a0 = 1.0 + alpha;
    return _MirrorBiquad(
      ((1.0 - c) * 0.5) / a0,
      (1.0 - c) / a0,
      ((1.0 - c) * 0.5) / a0,
      (-2.0 * c) / a0,
      (1.0 - alpha) / a0,
    );
  }

  final double _b0, _b1, _b2, _a1, _a2;
  double _z1 = 0.0;
  double _z2 = 0.0;

  double process(double x) {
    final y = _b0 * x + _z1;
    _z1 = _b1 * x - _a1 * y + _z2;
    _z2 = _b2 * x - _a2 * y;
    return y;
  }
}

class _MirrorVoiceBandpass {
  _MirrorVoiceBandpass({
    required double sampleRateHz,
    double lowCutHz = 70.0,
    double highCutHz = 3600.0,
  })  : _hp1 = _MirrorBiquad.butterworthHighPass(sampleRateHz, lowCutHz),
        _hp2 = _MirrorBiquad.butterworthHighPass(sampleRateHz, lowCutHz),
        _lp1 = _MirrorBiquad.butterworthLowPass(sampleRateHz, highCutHz),
        _lp2 = _MirrorBiquad.butterworthLowPass(sampleRateHz, highCutHz);

  final _MirrorBiquad _hp1, _hp2, _lp1, _lp2;

  double process(double x) {
    var y = _hp1.process(x);
    y = _hp2.process(y);
    y = _lp1.process(y);
    y = _lp2.process(y);
    return y.clamp(-1.0, 1.0);
  }
}
