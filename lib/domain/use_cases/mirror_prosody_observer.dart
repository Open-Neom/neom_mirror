import '../models/mirror_audio_frame.dart';
import '../models/mirror_face_telemetry.dart';
import '../models/mirror_observation.dart';
import '../models/mirror_repetition.dart';

/// Pluggable observer that turns measured vocal, lexical, and visual signals
/// into concise, timestamped [MirrorObservation] cards.
///
/// Built-in default: [LocalProsodyObserver] (100% offline, deterministic,
/// non-pseudoscientific). Host apps can plug in SAIA / Gemini Live / Gemini
/// Multimodal or `fllama` via this interface.
abstract interface class MirrorProsodyObserver {
  /// Evaluates the latest telemetry frame and optionally emits a new
  /// [MirrorObservation] (or null if no notable change occurred).
  MirrorObservation? evaluate({
    required MirrorAudioFrame audio,
    required MirrorFaceTelemetry face,
    required List<MirrorRepetition> repetitions,
    required String latestCaption,
    required int nextIndex,
  });

  void reset();
}
