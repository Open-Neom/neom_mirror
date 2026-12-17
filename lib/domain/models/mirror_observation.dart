import 'dart:typed_data';

/// Kind of observable acoustic, lexical, or visual event marked on the timeline.
enum MirrorObservationKind {
  pitchShift,
  quietInterval,
  repetition,
  eyeTilt,
  mouthMotion,
  aiNote,
}

/// Numbered observation card anchored to a concrete timestamp on the timeline.
class MirrorObservation {
  const MirrorObservation({
    required this.index,
    required this.timestamp,
    required this.kind,
    required this.badgeLabel,
    required this.title,
    required this.detail,
    this.pitchHz,
    this.pitchDeltaPct,
    this.dbfs,
    this.eyeTiltDeg,
    this.mouthVelocityPxPerFrame,
    this.freezeFramePng,
  });

  /// 1-based marker number rendered on the timeline (`01`, `02`, `03`...).
  final int index;

  /// Timestamp where the event occurred.
  final Duration timestamp;

  /// Structured event category.
  final MirrorObservationKind kind;

  /// Short uppercase section label (e.g. `PITCH SHIFT`, `QUIET PAUSE`, `OBSERVATION`).
  final String badgeLabel;

  /// Human-readable headline.
  final String title;

  /// Honest descriptive explanation grounded in measured audio/visual metrics.
  final String detail;

  final double? pitchHz;
  final double? pitchDeltaPct;
  final double? dbfs;
  final double? eyeTiltDeg;
  final double? mouthVelocityPxPerFrame;

  /// Optional captured freeze-frame snapshot for visual close-up review.
  final Uint8List? freezeFramePng;

  String get formattedIndex => index.toString().padLeft(2, '0');

  Map<String, dynamic> toJson() => {
    'index': index,
    'tMs': timestamp.inMilliseconds,
    'kind': kind.name,
    'badge': badgeLabel,
    'title': title,
    'detail': detail,
    if (pitchHz != null) 'pitchHz': double.parse(pitchHz!.toStringAsFixed(1)),
    if (pitchDeltaPct != null)
      'pitchDeltaPct': double.parse(pitchDeltaPct!.toStringAsFixed(1)),
    if (dbfs != null) 'dbfs': double.parse(dbfs!.toStringAsFixed(1)),
    if (eyeTiltDeg != null)
      'eyeTiltDeg': double.parse(eyeTiltDeg!.toStringAsFixed(1)),
    if (mouthVelocityPxPerFrame != null)
      'mouthPxPerFr': double.parse(mouthVelocityPxPerFrame!.toStringAsFixed(2)),
  };
}
