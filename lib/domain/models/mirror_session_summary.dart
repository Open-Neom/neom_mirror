import 'package:neom_core/utils/enums/app_in_use.dart';

import 'mirror_audio_frame.dart';
import 'mirror_observation.dart';
import 'mirror_repetition.dart';

/// Complete, serializable summary of a `neom_mirror` session.
///
/// Consuming apps (Cyberneom, Gigmeout, EMXI, etc.) can persist this snapshot,
/// compare before/after sessions, or pass [toJson] to SAIA / Gemini / fllama
/// for prosodic coaching without uploading raw video.
class MirrorSessionSummary {
  const MirrorSessionSummary({
    required this.startedAt,
    required this.duration,
    required this.appInUse,
    required this.appName,
    required this.sessionLabel,
    required this.medianPitchHz,
    required this.minPitchHz,
    required this.maxPitchHz,
    required this.averageDbfs,
    required this.quietRatio,
    required this.quietIntervals,
    required this.observations,
    required this.topRepetitions,
    required this.transcript,
  });

  final DateTime startedAt;
  final Duration duration;
  final AppInUse appInUse;
  final String appName;
  final String sessionLabel;
  final double? medianPitchHz;
  final double? minPitchHz;
  final double? maxPitchHz;
  final double averageDbfs;
  final double quietRatio;
  final List<MirrorQuietInterval> quietIntervals;
  final List<MirrorObservation> observations;
  final List<MirrorRepetition> topRepetitions;
  final String transcript;

  Map<String, dynamic> toJson() => {
        'startedAt': startedAt.toIso8601String(),
        'durationMs': duration.inMilliseconds,
        'appInUse': appInUse.name,
        'appName': appName,
        'sessionLabel': sessionLabel,
        if (medianPitchHz != null)
          'medianPitchHz': double.parse(medianPitchHz!.toStringAsFixed(1)),
        if (minPitchHz != null)
          'minPitchHz': double.parse(minPitchHz!.toStringAsFixed(1)),
        if (maxPitchHz != null)
          'maxPitchHz': double.parse(maxPitchHz!.toStringAsFixed(1)),
        'averageDbfs': double.parse(averageDbfs.toStringAsFixed(1)),
        'quietRatio': double.parse(quietRatio.toStringAsFixed(3)),
        'quietIntervals': quietIntervals.map((q) => q.toJson()).toList(),
        'observations': observations.map((o) => o.toJson()).toList(),
        'topRepetitions': topRepetitions.map((r) => r.toJson()).toList(),
        'transcript': transcript,
      };
}
