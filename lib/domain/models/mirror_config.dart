import 'package:neom_core/utils/enums/app_in_use.dart';

import '../models/mirror_session_summary.dart';
import '../use_cases/mirror_audio_capture.dart';
import '../use_cases/mirror_caption_provider.dart';
import '../use_cases/mirror_face_tracker.dart';
import '../use_cases/mirror_prosody_observer.dart';

/// Optional configuration for embedding or routing to `NeomMirrorPage`.
///
/// Host branding is resolved automatically from `AppConfig.instance.appInUse`
/// and `AppProperties.getAppName()` so Open Neom apps (Cyberneom, Gigmeout,
/// EMXI, Itzli, etc.) can open `MirrorRoutes.mirror` with zero hardcoded names.
class MirrorConfig {
  const MirrorConfig({
    this.appInUse,
    this.sessionLabel,
    this.contextTag = 'ON-DEVICE TELEMETRY',
    this.quietThresholdDbfs = -40.0,
    this.enableCameraByDefault = true,
    this.enableCaptionsByDefault = true,
    this.localeId = 'es_MX',
    this.audioCapture,
    this.captionProvider,
    this.faceTracker,
    this.prosodyObserver,
    this.onSessionCompleted,
  });

  /// Optional explicit [AppInUse] override (e.g. multi-tenant preview or tests).
  /// When null, automatically resolves from `AppConfig.instance.appInUse`.
  final AppInUse? appInUse;

  /// Optional custom session label shown in the HUD header.
  /// When null, derived automatically from the active [AppInUse].
  final String? sessionLabel;

  /// Secondary descriptor shown in the HUD header.
  final String contextTag;

  /// Threshold below which audio is marked as a quiet interval (default -40 dBFS).
  final double quietThresholdDbfs;

  /// Whether to request camera preview when starting a session.
  final bool enableCameraByDefault;

  /// Whether to start live captions/STT when starting a session.
  final bool enableCaptionsByDefault;

  /// BCP-47 / platform locale hint for speech recognition.
  final String localeId;

  /// Optional custom audio capture adapter (useful for tests or clip replay).
  final MirrorAudioCapture? audioCapture;

  /// Optional custom caption/ASR provider (e.g. `sherpa_onnx`).
  final MirrorCaptionProvider? captionProvider;

  /// Optional custom face tracker (e.g. ML Kit Face Mesh or MediaPipe Web).
  final MirrorFaceTracker? faceTracker;

  /// Optional custom prosodic AI observer (e.g. SAIA / Gemini Live / fllama).
  final MirrorProsodyObserver? prosodyObserver;

  /// Called when the user stops a session with the full serializable summary.
  final void Function(MirrorSessionSummary summary)? onSessionCompleted;
}
