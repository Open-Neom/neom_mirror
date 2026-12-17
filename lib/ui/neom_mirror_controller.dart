import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:sint/sint.dart';

import '../data/implementations/mirror_speech_caption_provider.dart';
import '../domain/models/mirror_audio_frame.dart';
import '../domain/models/mirror_config.dart';
import '../domain/models/mirror_face_telemetry.dart';
import '../domain/models/mirror_observation.dart';
import '../domain/models/mirror_repetition.dart';
import '../domain/models/mirror_session_summary.dart';
import '../domain/use_cases/mirror_audio_capture.dart';
import '../domain/use_cases/mirror_caption_provider.dart';
import '../domain/use_cases/mirror_face_tracker.dart';
import '../domain/use_cases/mirror_prosody_observer.dart';
import '../engine/local_prosody_observer.dart';
import '../engine/mirror_audio_analyzer.dart';
import '../engine/mirror_lexical_analyzer.dart';
import '../engine/mirror_visual_motion_analyzer.dart';
import '../utils/mirror_app_profile.dart';

/// SINT reactive controller orchestrating audio DSP, live captions, optional
/// camera/face tracking, prosodic observations, and timeline playback review.
class NeomMirrorController extends SintController {
  NeomMirrorController({MirrorConfig? config})
      : config = config ?? _resolveConfigFromArguments() {
    _audioAnalyzer = MirrorAudioAnalyzer(
      quietThresholdDbfs: this.config.quietThresholdDbfs,
    );
    _audioCapture = this.config.audioCapture ?? createMirrorAudioCapture();
    _captionProvider =
        this.config.captionProvider ?? MirrorSpeechCaptionProvider();
    _faceTracker = this.config.faceTracker ?? MirrorVisualMotionAnalyzer();
    _prosodyObserver = this.config.prosodyObserver ?? LocalProsodyObserver();
    appProfile = MirrorAppProfile.resolve(
      appInUseOverride: this.config.appInUse,
      sessionLabelOverride: this.config.sessionLabel,
      contextTagOverride: this.config.contextTag,
    );

    cameraEnabled.value = this.config.enableCameraByDefault;
    captionsEnabled.value = this.config.enableCaptionsByDefault;
  }

  static MirrorConfig _resolveConfigFromArguments() {
    final args = Sint.arguments;
    if (args is MirrorConfig) return args;
    return const MirrorConfig();
  }

  final MirrorConfig config;
  late final MirrorAppProfile appProfile;

  late final MirrorAudioAnalyzer _audioAnalyzer;
  final MirrorLexicalAnalyzer _lexicalAnalyzer = MirrorLexicalAnalyzer();
  late final MirrorAudioCapture _audioCapture;
  late final MirrorCaptionProvider _captionProvider;
  late final MirrorFaceTracker _faceTracker;
  late final MirrorProsodyObserver _prosodyObserver;

  CameraController? _cameraController;
  CameraController? get cameraController => _cameraController;

  // Reactive state for HUD widgets.
  final RxBool isRunning = false.obs;
  final RxBool isDemoMode = false.obs;
  final RxBool cameraEnabled = true.obs;
  final RxBool captionsEnabled = true.obs;
  final RxBool cameraReady = false.obs;
  final RxBool isFrontCamera = true.obs;
  final RxString cameraUnavailableReason = ''.obs;
  final RxString statusError = ''.obs;

  final Rx<MirrorAudioFrame?> latestAudio = Rx<MirrorAudioFrame?>(null);
  final Rx<MirrorFaceTelemetry> latestFace = Rx<MirrorFaceTelemetry>(
    const MirrorFaceTelemetry(timestamp: Duration.zero),
  );
  final RxList<MirrorAudioFrame> timeline = <MirrorAudioFrame>[].obs;
  final RxList<MirrorQuietInterval> quietIntervals =
      <MirrorQuietInterval>[].obs;
  final RxList<MirrorObservation> observations = <MirrorObservation>[].obs;
  final Rx<int?> selectedObservationIndex = Rx<int?>(null);
  final RxList<MirrorRepetition> repetitions = <MirrorRepetition>[].obs;
  final RxString latestCaption = ''.obs;
  final Rx<Duration> elapsed = Duration.zero.obs;
  final Rx<MirrorSessionSummary?> lastSummary = Rx<MirrorSessionSummary?>(null);

  DateTime? _sessionStartedAt;
  Future<void> _pcmQueue = Future<void>.value();
  bool _isStreamingCameraImages = false;
  DateTime _lastCameraFrameAt = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _demoTimer;
  int _demoTick = 0;
  double _demoPhase = 0.0;
  bool _disposed = false;

  /// Currently inspected observation card (or the most recent live one).
  MirrorObservation? get displayedObservation {
    if (observations.isEmpty) return null;
    final idx = selectedObservationIndex.value;
    if (idx != null && idx >= 0 && idx < observations.length) {
      return observations[idx];
    }
    return observations.last;
  }

  /// True when the user explicitly tapped a timeline marker to inspect it.
  bool get isInspectingMarker => selectedObservationIndex.value != null;

  /// Active acoustic telemetry shown in the numeric gauges (follows marker
  /// snapshot when frozen, or live audio stream otherwise).
  double? get displayedPitchHz =>
      isInspectingMarker ? displayedObservation?.pitchHz : latestAudio.value?.pitchHz;

  double? get displayedPitchDeltaPct => isInspectingMarker
      ? displayedObservation?.pitchDeltaPct
      : latestAudio.value?.pitchDeltaPct;

  double? get displayedMedianPitchHz =>
      latestAudio.value?.medianPitchHz ?? _audioAnalyzer.medianPitchHz;

  double get displayedDbfs =>
      (isInspectingMarker ? displayedObservation?.dbfs : latestAudio.value?.dbfs) ??
      -60.0;

  double get displayedEyeTiltDeg =>
      (isInspectingMarker
          ? displayedObservation?.eyeTiltDeg
          : latestFace.value.eyeTiltDeg) ??
      latestFace.value.eyeTiltDeg;

  double get displayedMouthVelocity =>
      (isInspectingMarker
          ? displayedObservation?.mouthVelocityPxPerFrame
          : latestFace.value.mouthVelocityPxPerFrame) ??
      latestFace.value.mouthVelocityPxPerFrame;

  /// Starts a live microphone (+ optional camera & live captions) session.
  Future<void> startSession() async {
    if (isRunning.value) return;
    _stopDemoTimer();
    isDemoMode.value = false;
    statusError.value = '';
    selectedObservationIndex.value = null;
    _sessionStartedAt = DateTime.now();

    if (cameraEnabled.value) {
      await _initCameraIfAvailable();
    }

    try {
      final sr = await _audioCapture.start(_onRawPcm16);
      _audioAnalyzer.configureSampleRate(sr);
      isRunning.value = true;
    } catch (e) {
      statusError.value = e.toString();
      isRunning.value = false;
      await _disposeCamera();
      return;
    }

    if (captionsEnabled.value) {
      await _startCaptionsIfSupported();
    }
  }

  /// Starts a deterministic synthetic signal stream that passes real PCM16
  /// audio, captions, and face telemetry through the actual DSP & observer
  /// engines. Works on Mobile, Web, and Desktop with zero permissions needed.
  Future<void> startDemo() async {
    if (isRunning.value) {
      await stopSession();
    }
    resetSession();
    isDemoMode.value = true;
    isRunning.value = true;
    statusError.value = '';
    cameraUnavailableReason.value = '';
    _sessionStartedAt = DateTime.now();
    _demoTick = 0;
    _demoPhase = 0.0;
    _audioAnalyzer.configureSampleRate(16000);

    // 1024 samples @ 16 kHz = 64 ms per tick (matches hopSamples).
    _demoTimer = Timer.periodic(const Duration(milliseconds: 64), (_) {
      if (_disposed || !isRunning.value || !isDemoMode.value) return;
      _runDemoStep();
    });
    _runDemoStep();
  }

  /// Stops the active session (live or demo), flushes pending quiet intervals,
  /// builds a [MirrorSessionSummary], and invokes [MirrorConfig.onSessionCompleted].
  Future<MirrorSessionSummary?> stopSession() async {
    final wasRunning = isRunning.value;
    _stopDemoTimer();
    isRunning.value = false;
    isDemoMode.value = false;

    try {
      await _audioCapture.stop();
    } catch (_) {}
    try {
      await _captionProvider.stop();
    } catch (_) {}
    await _disposeCamera();
    await _pcmQueue;

    if (!wasRunning && _audioAnalyzer.timeline.isEmpty) {
      return null;
    }

    _audioAnalyzer.flush();
    quietIntervals.assignAll(_audioAnalyzer.quietIntervals);

    final summary = buildSummary();
    lastSummary.value = summary;
    config.onSessionCompleted?.call(summary);
    return summary;
  }

  /// Clears all captured telemetry, captions, timeline data, and observations.
  void resetSession() {
    _stopDemoTimer();
    _audioAnalyzer.reset();
    _lexicalAnalyzer.reset();
    _faceTracker.reset();
    _prosodyObserver.reset();
    latestAudio.value = null;
    latestFace.value = const MirrorFaceTelemetry(timestamp: Duration.zero);
    timeline.clear();
    quietIntervals.clear();
    observations.clear();
    selectedObservationIndex.value = null;
    repetitions.clear();
    latestCaption.value = '';
    elapsed.value = Duration.zero;
    statusError.value = '';
  }

  Future<void> toggleCamera() async {
    cameraEnabled.value = !cameraEnabled.value;
    if (!isRunning.value || isDemoMode.value) return;
    if (cameraEnabled.value) {
      await _initCameraIfAvailable();
    } else {
      await _disposeCamera();
    }
  }

  Future<void> toggleCaptions() async {
    captionsEnabled.value = !captionsEnabled.value;
    if (!isRunning.value || isDemoMode.value) return;
    if (captionsEnabled.value) {
      await _startCaptionsIfSupported();
    } else {
      await _captionProvider.stop();
    }
  }

  /// Selects a timeline observation marker by index (`null` returns to live).
  void selectObservation(int? index) {
    if (index == null || observations.isEmpty) {
      selectedObservationIndex.value = null;
      return;
    }
    selectedObservationIndex.value = index.clamp(0, observations.length - 1);
  }

  void selectPreviousObservation() {
    if (observations.isEmpty) return;
    final current = selectedObservationIndex.value ?? (observations.length - 1);
    final next = (current - 1).clamp(0, observations.length - 1);
    selectedObservationIndex.value = next;
  }

  void selectNextObservation() {
    if (observations.isEmpty) return;
    final current = selectedObservationIndex.value ?? (observations.length - 1);
    final next = (current + 1).clamp(0, observations.length - 1);
    selectedObservationIndex.value = next;
  }

  /// Selects the observation marker closest to a tapped normalized timeline
  /// position `[0.0 .. 1.0]`.
  void selectNearestObservationAtRatio(double ratio) {
    if (observations.isEmpty) return;
    final totalMs = math.max(1, elapsed.value.inMilliseconds);
    final targetMs = (ratio.clamp(0.0, 1.0) * totalMs).round();
    var bestIdx = 0;
    var bestDist = (observations.first.timestamp.inMilliseconds - targetMs).abs();
    for (var i = 1; i < observations.length; i++) {
      final d = (observations[i].timestamp.inMilliseconds - targetMs).abs();
      if (d < bestDist) {
        bestDist = d;
        bestIdx = i;
      }
    }
    selectedObservationIndex.value = bestIdx;
  }

  /// Public entrypoint for feeding raw mono PCM16 bytes (used by live mic,
  /// demo synthesizer, audio-file replay, and unit/widget tests).
  Future<void> ingestPcm16(Uint8List chunk) {
    _pcmQueue = _pcmQueue.then((_) => _processPcm16Chunk(chunk));
    return _pcmQueue;
  }

  /// Public entrypoint for feeding live or replayed caption segments.
  void ingestCaption(String text, {required bool isFinal}) {
    _lexicalAnalyzer.updateCaption(text, isFinal: isFinal);
    latestCaption.value = _lexicalAnalyzer.latestCaption;
    repetitions.assignAll(_lexicalAnalyzer.computeTopRepetitions());
  }

  /// Public entrypoint for feeding a grayscale luminance frame into the active
  /// [MirrorFaceTracker].
  void ingestLuminanceFrame(MirrorLuminanceFrame frame) {
    final telemetry = _faceTracker.processFrame(frame);
    latestFace.value = telemetry;
  }

  /// Public entrypoint for injecting precomputed face telemetry (e.g. from an
  /// external MediaPipe / ML Kit stream or test).
  void ingestFaceTelemetry(MirrorFaceTelemetry telemetry) {
    latestFace.value = telemetry;
  }

  MirrorSessionSummary buildSummary() => MirrorSessionSummary(
        startedAt: _sessionStartedAt ?? DateTime.now(),
        duration: elapsed.value,
        appInUse: appProfile.appInUse,
        appName: appProfile.appName,
        sessionLabel: appProfile.sessionLabel,
        medianPitchHz: _audioAnalyzer.medianPitchHz,
        minPitchHz: _audioAnalyzer.minPitchHz,
        maxPitchHz: _audioAnalyzer.maxPitchHz,
        averageDbfs: _audioAnalyzer.averageDbfs,
        quietRatio: _audioAnalyzer.quietRatio,
        quietIntervals: List<MirrorQuietInterval>.from(quietIntervals),
        observations: List<MirrorObservation>.from(observations),
        topRepetitions: List<MirrorRepetition>.from(repetitions),
        transcript: _lexicalAnalyzer.fullTranscript,
      );

  void _onRawPcm16(Uint8List chunk) {
    if (_disposed || !isRunning.value) return;
    unawaited(ingestPcm16(chunk));
  }

  Future<void> _processPcm16Chunk(Uint8List chunk) async {
    if (_disposed) return;
    final frames = await _audioAnalyzer.pushPcm16(chunk);
    if (_disposed || frames.isEmpty) return;

    for (final frame in frames) {
      latestAudio.value = frame;
      elapsed.value = frame.timestamp;

      final obs = _prosodyObserver.evaluate(
        audio: frame,
        face: latestFace.value,
        repetitions: repetitions,
        latestCaption: latestCaption.value,
        nextIndex: observations.length + 1,
      );
      if (obs != null) {
        observations.add(obs);
      }
    }

    timeline.assignAll(_audioAnalyzer.timeline);
    quietIntervals.assignAll(_audioAnalyzer.quietIntervals);
  }

  Future<void> _startCaptionsIfSupported() async {
    try {
      await _captionProvider.start(
        localeId: config.localeId,
        onResult: (text, {required isFinal}) {
          if (_disposed || !isRunning.value) return;
          ingestCaption(text, isFinal: isFinal);
        },
      );
    } catch (_) {
      // Captions are optional; audio telemetry keeps running uninterrupted.
    }
  }

  Future<void> _initCameraIfAvailable() async {
    cameraUnavailableReason.value = '';
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        cameraReady.value = false;
        cameraUnavailableReason.value = 'no-camera';
        return;
      }
      final preferred = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      isFrontCamera.value = preferred.lensDirection == CameraLensDirection.front;

      final controller = CameraController(
        preferred,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (_disposed) {
        await controller.dispose();
        return;
      }
      _cameraController = controller;
      cameraReady.value = true;

      // Mobile supports zero-copy live camera image streams for face tracking.
      if (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.android)) {
        try {
          _isStreamingCameraImages = true;
          await controller.startImageStream(_onCameraImage);
        } catch (_) {
          _isStreamingCameraImages = false;
        }
      }
    } catch (_) {
      cameraReady.value = false;
      cameraUnavailableReason.value = 'unsupported';
    }
  }

  void _onCameraImage(CameraImage image) {
    if (_disposed || !isRunning.value) return;
    final now = DateTime.now();
    // Throttle visual analysis to ~11 fps to keep UI smooth at 60 fps.
    if (now.difference(_lastCameraFrameAt).inMilliseconds < 90) return;
    _lastCameraFrameAt = now;
    if (image.planes.isEmpty) return;

    final plane = image.planes.first;
    final width = image.width;
    final height = image.height;
    if (width <= 0 || height <= 0) return;

    if (image.format.group == ImageFormatGroup.bgra8888) {
      // Downsample BGRA8888 (iOS) by 4x to fast grayscale luminance buffer.
      const step = 4;
      final outW = math.max(1, width ~/ step);
      final outH = math.max(1, height ~/ step);
      final luma = Uint8List(outW * outH);
      final bytes = plane.bytes;
      final rowStride = plane.bytesPerRow;
      for (var y = 0; y < outH; y++) {
        final srcRow = (y * step) * rowStride;
        for (var x = 0; x < outW; x++) {
          final i = srcRow + (x * step) * 4;
          if (i + 2 < bytes.length) {
            final b = bytes[i];
            final g = bytes[i + 1];
            final r = bytes[i + 2];
            luma[y * outW + x] = ((77 * r + 150 * g + 29 * b) >> 8);
          }
        }
      }
      ingestLuminanceFrame(
        MirrorLuminanceFrame(
          timestamp: elapsed.value,
          width: outW,
          height: outH,
          bytes: luma,
        ),
      );
      return;
    }

    // YUV420 / NV21 (Android): plane 0 is directly the Y luminance channel.
    ingestLuminanceFrame(
      MirrorLuminanceFrame(
        timestamp: elapsed.value,
        width: width,
        height: height,
        bytes: plane.bytes,
        stride: plane.bytesPerRow,
      ),
    );
  }

  Future<void> _disposeCamera() async {
    final controller = _cameraController;
    _cameraController = null;
    cameraReady.value = false;
    if (controller == null) return;
    try {
      if (_isStreamingCameraImages) {
        _isStreamingCameraImages = false;
        await controller.stopImageStream();
      }
    } catch (_) {}
    try {
      await controller.dispose();
    } catch (_) {}
  }

  void _stopDemoTimer() {
    _demoTimer?.cancel();
    _demoTimer = null;
  }

  void _runDemoStep() {
    const sr = 16000;
    const hop = 1024;
    final tSec = (_demoTick * hop) / sr;
    final cycleSec = tSec % 20.0;

    // Scripted realistic vocal & presence cadence (20 s repeating cycle).
    double freqHz;
    double amplitude;
    double eyeTilt;
    double mouthVel;
    double mouthOpen;

    if (cycleSec < 4.2) {
      freqHz = 238.0 + 4.0 * math.sin(cycleSec * 2.1);
      amplitude = 0.085;
      eyeTilt = -0.8 + 0.5 * math.sin(cycleSec * 1.4);
      mouthVel = 0.28 + 0.14 * math.sin(cycleSec * 5.0).abs();
      mouthOpen = 0.36;
    } else if (cycleSec < 5.9) {
      // Quiet breath pause (< -40 dBFS)
      freqHz = 0.0;
      amplitude = 0.0022;
      eyeTilt = -1.2;
      mouthVel = 0.04;
      mouthOpen = 0.06;
    } else if (cycleSec < 9.8) {
      // Notable vocal pitch dip (~ -24% vs 238 Hz median)
      freqHz = 180.0 + 3.0 * math.sin(cycleSec * 2.5);
      amplitude = 0.068;
      eyeTilt = -3.1 + 0.4 * math.sin(cycleSec * 1.8);
      mouthVel = 0.34 + 0.18 * math.sin(cycleSec * 6.0).abs();
      mouthOpen = 0.42;
    } else if (cycleSec < 13.4) {
      // Steady projection with lexical repetition
      freqHz = 248.0 + 6.0 * math.sin(cycleSec * 1.9);
      amplitude = 0.095;
      eyeTilt = 1.4;
      mouthVel = 0.41 + 0.2 * math.sin(cycleSec * 5.5).abs();
      mouthOpen = 0.48;
    } else if (cycleSec < 15.1) {
      // Second calm pause (< -40 dBFS)
      freqHz = 0.0;
      amplitude = 0.0018;
      eyeTilt = -0.6;
      mouthVel = 0.03;
      mouthOpen = 0.05;
    } else {
      // Slight head turn / eye-line tilt (-5.6°) while resuming voice
      freqHz = 224.0 + 5.0 * math.sin(cycleSec * 1.7);
      amplitude = 0.075;
      eyeTilt = -5.6 + 0.3 * math.sin(cycleSec * 1.5);
      mouthVel = 0.29 + 0.12 * math.sin(cycleSec * 4.8).abs();
      mouthOpen = 0.34;
    }

    // Emit periodic scripted captions matching the vocal cadence.
    if (_demoTick == 8) {
      ingestCaption('respiramos con calma en la práctica vocal', isFinal: true);
    } else if (_demoTick == 96) {
      ingestCaption('ajustando el tono en la frase principal', isFinal: true);
    } else if (_demoTick == 156) {
      ingestCaption('mantenemos el pulso en la pausa y en la voz',
          isFinal: true);
    } else if (_demoTick == 238) {
      ingestCaption('observando postura y presencia sin tensión',
          isFinal: true);
    }

    // Update simulated 720p-normalized face telemetry.
    final tiltRad = eyeTilt * math.pi / 180.0;
    const eyeHalfSpan = 0.06;
    const eyeCenter = Offset(0.50, 0.34);
    final leftEye = Offset(
      eyeCenter.dx - eyeHalfSpan * math.cos(tiltRad),
      eyeCenter.dy - eyeHalfSpan * math.sin(tiltRad),
    );
    final rightEye = Offset(
      eyeCenter.dx + eyeHalfSpan * math.cos(tiltRad),
      eyeCenter.dy + eyeHalfSpan * math.sin(tiltRad),
    );

    ingestFaceTelemetry(
      MirrorFaceTelemetry(
        timestamp: Duration(milliseconds: (tSec * 1000).round()),
        hasFace: true,
        eyeTiltDeg: eyeTilt,
        mouthVelocityPxPerFrame: mouthVel,
        mouthOpenRatio: mouthOpen,
        referenceHeightPx: 720,
        leftEyeNormalized: leftEye,
        rightEyeNormalized: rightEye,
        sourceLabel: 'demo-720p',
      ),
    );

    // Synthesize real PCM16 voice-like waveform (F0 + 2nd harmonic) and push it
    // through the exact same MirrorAudioAnalyzer used for live microphone input.
    final bytes = ByteData(hop * 2);
    for (var i = 0; i < hop; i++) {
      var sample = 0.0;
      if (freqHz > 0) {
        _demoPhase += (2.0 * math.pi * freqHz) / sr;
        if (_demoPhase > 2.0 * math.pi) _demoPhase -= 2.0 * math.pi;
        sample = amplitude *
            (0.82 * math.sin(_demoPhase) + 0.18 * math.sin(2.0 * _demoPhase));
      } else {
        // Gentle room noise floor below -40 dBFS.
        sample = amplitude * math.sin((_demoTick * hop + i) * 0.17);
      }
      final pcm = (sample.clamp(-1.0, 1.0) * 32767.0).round();
      bytes.setInt16(i * 2, pcm, Endian.little);
    }

    _demoTick++;
    unawaited(ingestPcm16(bytes.buffer.asUint8List()));
  }

  @override
  void onClose() {
    _disposed = true;
    _stopDemoTimer();
    unawaited(_audioCapture.dispose());
    unawaited(_captionProvider.dispose());
    unawaited(_disposeCamera());
    super.onClose();
  }
}
