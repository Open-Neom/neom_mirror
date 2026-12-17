/// Immutable snapshot of vocal acoustic telemetry at a specific timestamp.
class MirrorAudioFrame {
  const MirrorAudioFrame({
    required this.timestamp,
    required this.dbfs,
    required this.rms,
    required this.isQuiet,
    required this.isVoiced,
    this.pitchHz,
    this.medianPitchHz,
    this.pitchDeltaPct,
  });

  /// Elapsed time from session start.
  final Duration timestamp;

  /// Audio level in decibels relative to full scale ([-60.0, 0.0]).
  final double dbfs;

  /// Linear root-mean-square amplitude in [0.0, 1.0].
  final double rms;

  /// True when [dbfs] is below the configured quiet threshold (default -40 dBFS).
  final bool isQuiet;

  /// True when a stable human-voice fundamental frequency was detected.
  final bool isVoiced;

  /// Instantaneous fundamental frequency F0 in Hz (70–600 Hz speech/vocal range).
  final double? pitchHz;

  /// Running median F0 across all voiced frames in the current session/clip.
  final double? medianPitchHz;

  /// Percentage deviation of [pitchHz] relative to [medianPitchHz], e.g. -25.0.
  final double? pitchDeltaPct;

  Map<String, dynamic> toJson() => {
    'tMs': timestamp.inMilliseconds,
    'dbfs': double.parse(dbfs.toStringAsFixed(1)),
    'rms': double.parse(rms.toStringAsFixed(4)),
    'isQuiet': isQuiet,
    'isVoiced': isVoiced,
    if (pitchHz != null) 'pitchHz': double.parse(pitchHz!.toStringAsFixed(1)),
    if (medianPitchHz != null)
      'medianPitchHz': double.parse(medianPitchHz!.toStringAsFixed(1)),
    if (pitchDeltaPct != null)
      'pitchDeltaPct': double.parse(pitchDeltaPct!.toStringAsFixed(1)),
  };
}

/// Contiguous quiet interval where speech audio stays below threshold (e.g. -40 dBFS).
class MirrorQuietInterval {
  const MirrorQuietInterval({
    required this.start,
    required this.end,
    required this.minDbfs,
  });

  final Duration start;
  final Duration end;
  final double minDbfs;

  Duration get duration => end - start;

  Map<String, dynamic> toJson() => {
    'startMs': start.inMilliseconds,
    'endMs': end.inMilliseconds,
    'durationMs': duration.inMilliseconds,
    'minDbfs': double.parse(minDbfs.toStringAsFixed(1)),
  };
}
