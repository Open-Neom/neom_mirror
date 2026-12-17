import '../domain/models/mirror_audio_frame.dart';
import '../domain/models/mirror_face_telemetry.dart';
import '../domain/models/mirror_observation.dart';
import '../domain/models/mirror_repetition.dart';
import '../domain/use_cases/mirror_prosody_observer.dart';

/// Deterministic, 100% offline prosodic & visual telemetry observer.
///
/// Emits scientifically honest, non-speculative observation cards grounded
/// strictly in measured signals (pitch delta vs session median, sustained quiet
/// intervals below threshold, repeated phrases, and eye-line tilt shifts).
class LocalProsodyObserver implements MirrorProsodyObserver {
  LocalProsodyObserver({
    this.pitchDeltaThresholdPct = 18.0,
    this.eyeTiltThresholdDeg = 5.0,
    this.quietPauseTrigger = const Duration(milliseconds: 1200),
    this.cooldown = const Duration(seconds: 4),
  });

  final double pitchDeltaThresholdPct;
  final double eyeTiltThresholdDeg;
  final Duration quietPauseTrigger;
  final Duration cooldown;

  Duration _lastEmissionAt = const Duration(seconds: -10);
  Duration? _quietStartedAt;
  bool _hadSpeechBeforeQuiet = false;
  final Map<String, int> _reportedRepetitions = {};

  @override
  MirrorObservation? evaluate({
    required MirrorAudioFrame audio,
    required MirrorFaceTelemetry face,
    required List<MirrorRepetition> repetitions,
    required String latestCaption,
    required int nextIndex,
  }) {
    if (!audio.isQuiet) {
      _hadSpeechBeforeQuiet = true;
      _quietStartedAt = null;
    } else if (_hadSpeechBeforeQuiet) {
      _quietStartedAt ??= audio.timestamp;
    }

    final inCooldown = (audio.timestamp - _lastEmissionAt) < cooldown;
    if (inCooldown) return null;

    // 1. Notable vocal pitch shift vs session median.
    final delta = audio.pitchDeltaPct;
    if (audio.isVoiced &&
        audio.pitchHz != null &&
        audio.medianPitchHz != null &&
        delta != null &&
        delta.abs() >= pitchDeltaThresholdPct) {
      _lastEmissionAt = audio.timestamp;
      final sign = delta >= 0 ? '+' : '';
      final direction = delta >= 0 ? 'rose' : 'dropped';
      return MirrorObservation(
        index: nextIndex,
        timestamp: audio.timestamp,
        kind: MirrorObservationKind.pitchShift,
        badgeLabel: 'PITCH SHIFT',
        title: 'Voice pitch $direction $sign${delta.round()}% vs median',
        detail:
            'Measured ${audio.pitchHz!.round()} Hz against session median '
            '${audio.medianPitchHz!.round()} Hz (${audio.dbfs.round()} dBFS).',
        pitchHz: audio.pitchHz,
        pitchDeltaPct: delta,
        dbfs: audio.dbfs,
        eyeTiltDeg: face.hasFace ? face.eyeTiltDeg : null,
        mouthVelocityPxPerFrame:
            face.hasFace ? face.mouthVelocityPxPerFrame : null,
      );
    }

    // 2. Sustained quiet interval following speech.
    if (_quietStartedAt != null &&
        (audio.timestamp - _quietStartedAt!) >= quietPauseTrigger) {
      final pauseMs = (audio.timestamp - _quietStartedAt!).inMilliseconds;
      _quietStartedAt = null;
      _hadSpeechBeforeQuiet = false;
      _lastEmissionAt = audio.timestamp;
      return MirrorObservation(
        index: nextIndex,
        timestamp: audio.timestamp,
        kind: MirrorObservationKind.quietInterval,
        badgeLabel: 'QUIET INTERVAL',
        title: 'Vocal pause (${(pauseMs / 1000.0).toStringAsFixed(1)} s)',
        detail:
            'Audio stayed below quiet threshold (${audio.dbfs.round()} dBFS). '
            'Useful for tracking breath pacing and speaking cadence.',
        dbfs: audio.dbfs,
        eyeTiltDeg: face.hasFace ? face.eyeTiltDeg : null,
        mouthVelocityPxPerFrame:
            face.hasFace ? face.mouthVelocityPxPerFrame : null,
      );
    }

    // 3. New lexical repetition milestone (count >= 3).
    for (final rep in repetitions) {
      final prev = _reportedRepetitions[rep.phrase] ?? 0;
      if (rep.count >= 3 && rep.count > prev) {
        _reportedRepetitions[rep.phrase] = rep.count;
        _lastEmissionAt = audio.timestamp;
        return MirrorObservation(
          index: nextIndex,
          timestamp: audio.timestamp,
          kind: MirrorObservationKind.repetition,
          badgeLabel: 'REPETITION',
          title: '"${rep.phrase}" × ${rep.count}',
          detail: latestCaption.isNotEmpty
              ? 'Repeated phrase detected in live captions: "$latestCaption".'
              : 'Repeated phrasing tracked across session captions.',
          pitchHz: audio.pitchHz,
          pitchDeltaPct: delta,
          dbfs: audio.dbfs,
        );
      }
    }

    // 4. Notable eye-line tilt shift (explicitly noting head turns).
    if (face.hasFace && face.eyeTiltDeg.abs() >= eyeTiltThresholdDeg) {
      _lastEmissionAt = audio.timestamp;
      final rounded = face.eyeTiltDeg.round();
      return MirrorObservation(
        index: nextIndex,
        timestamp: audio.timestamp,
        kind: MirrorObservationKind.eyeTilt,
        badgeLabel: 'OBSERVATION',
        title: 'Eye-line tilt ${rounded > 0 ? '+$rounded' : '$rounded'}°',
        detail:
            'Estimated from inter-ocular alignment (${face.referenceHeightPx} px '
            'reference). Motion includes head turns and posture shifts.',
        pitchHz: audio.pitchHz,
        pitchDeltaPct: delta,
        dbfs: audio.dbfs,
        eyeTiltDeg: face.eyeTiltDeg,
        mouthVelocityPxPerFrame: face.mouthVelocityPxPerFrame,
      );
    }

    return null;
  }

  @override
  void reset() {
    _lastEmissionAt = const Duration(seconds: -10);
    _quietStartedAt = null;
    _hadSpeechBeforeQuiet = false;
    _reportedRepetitions.clear();
  }
}
