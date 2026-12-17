import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sint/sint.dart';

import '../../domain/models/mirror_observation.dart';
import '../../utils/constants/mirror_translation_constants.dart';
import '../mirror_theme.dart';
import '../neom_mirror_controller.dart';

/// Right-hand (or stacked mobile) telemetry console displaying:
/// 1. Timestamped observation card with marker navigation
/// 2. Voice Pitch (Hz, % vs median, session median) & Audio Level (dBFS + LEDs)
/// 3. Face Tracking (720 px reference) with dual Eyes & Mouth close-up HUDs
/// 4. Lexical Repetition counter + honest local-telemetry disclosure
class MirrorTelemetryPanel extends StatelessWidget {
  const MirrorTelemetryPanel({
    required this.controller,
    super.key,
  });

  final NeomMirrorController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: MirrorTheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: MirrorTheme.border),
      ),
      padding: const EdgeInsets.all(16),
      child: Obx(() {
        final obs = controller.displayedObservation;
        final observations = controller.observations;
        final selectedIdx = controller.selectedObservationIndex.value;
        final pitchHz = controller.displayedPitchHz;
        final pitchDelta = controller.displayedPitchDeltaPct;
        final medianHz = controller.displayedMedianPitchHz;
        final dbfs = controller.displayedDbfs;
        final face = controller.latestFace.value;
        final eyeTilt = controller.displayedEyeTiltDeg;
        final mouthVel = controller.displayedMouthVelocity;
        final reps = controller.repetitions;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // 1. Observation / Coaching Card
            _ObservationCard(
              observation: obs,
              totalCount: observations.length,
              currentPosition: obs == null
                  ? 0
                  : (selectedIdx ?? (observations.length - 1)) + 1,
              onPrev: observations.length > 1
                  ? controller.selectPreviousObservation
                  : null,
              onNext: observations.length > 1
                  ? controller.selectNextObservation
                  : null,
            ),
            const _PanelDivider(),

            // 2. Voice Pitch & Audio Level
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _VoicePitchReadout(
                    pitchHz: pitchHz,
                    deltaPct: pitchDelta,
                    medianHz: medianHz,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _AudioLevelReadout(
                    dbfs: dbfs,
                    quietThresholdDbfs: controller.config.quietThresholdDbfs,
                  ),
                ),
              ],
            ),
            const _PanelDivider(),

            // 3. Face Tracking (720 px reference)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    MirrorTranslationConstants.faceTracking.tr,
                    style: MirrorTheme.labelStyle(color: MirrorTheme.sage),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  MirrorTranslationConstants.reference720p.tr,
                  style: MirrorTheme.monoStyle(
                    size: 11,
                    color: MirrorTheme.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _EyesCloseUpTile(
                    eyeTiltDeg: eyeTilt,
                    active: face.hasFace || controller.isInspectingMarker,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MouthCloseUpTile(
                    mouthVelocityPxPerFr: mouthVel,
                    mouthOpenRatio: face.mouthOpenRatio,
                    active: face.hasFace || controller.isInspectingMarker,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              MirrorTranslationConstants.motionIncludesHeadTurns.tr,
              style: const TextStyle(
                color: MirrorTheme.textMuted,
                fontSize: 11,
              ),
            ),
            const _PanelDivider(),

            // 4. Lexical Repetition
            Row(
              children: [
                Text(
                  MirrorTranslationConstants.repetition.tr,
                  style: MirrorTheme.labelStyle(color: MirrorTheme.sage),
                ),
                const SizedBox(width: 8),
                Text(
                  '/',
                  style: MirrorTheme.labelStyle(color: MirrorTheme.textMuted),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    MirrorTranslationConstants.liveCaptions.tr,
                    style: MirrorTheme.labelStyle(
                      color: MirrorTheme.textSecondary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (reps.isEmpty)
              Text(
                MirrorTranslationConstants.noRepetitionsYet.tr,
                style: const TextStyle(
                  color: MirrorTheme.textMuted,
                  fontSize: 13,
                ),
              )
            else
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: reps.take(3).map((r) {
                  return RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: '"${r.phrase}" ',
                          style: const TextStyle(
                            color: MirrorTheme.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        TextSpan(
                          text: '× ${r.count}',
                          style: MirrorTheme.monoStyle(
                            color: MirrorTheme.cyan,
                            size: 14,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            const SizedBox(height: 14),

            // 5. Honest on-device telemetry notice
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: MirrorTheme.background.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: MirrorTheme.border.withValues(alpha: 0.7),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.info_outline_rounded,
                      size: 13,
                      color: MirrorTheme.textMuted,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      MirrorTranslationConstants.honestTelemetryNote.tr,
                      style: const TextStyle(
                        color: MirrorTheme.textMuted,
                        fontSize: 10.5,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _PanelDivider extends StatelessWidget {
  const _PanelDivider();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 12),
      child: Divider(height: 1, thickness: 1, color: MirrorTheme.border),
    );
  }
}

class _ObservationCard extends StatelessWidget {
  const _ObservationCard({
    required this.observation,
    required this.totalCount,
    required this.currentPosition,
    this.onPrev,
    this.onNext,
  });

  final MirrorObservation? observation;
  final int totalCount;
  final int currentPosition;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final accent = switch (observation?.kind) {
      MirrorObservationKind.quietInterval => MirrorTheme.amber,
      MirrorObservationKind.repetition => MirrorTheme.cyan,
      _ => MirrorTheme.sage,
    };

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: 3,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        observation == null
                            ? MirrorTranslationConstants.observation.tr
                            : '${observation!.badgeLabel} ${observation!.formattedIndex}  /  ${_formatClock(observation!.timestamp)}',
                        style: MirrorTheme.labelStyle(color: accent, size: 11),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (totalCount > 1) ...[
                      const Spacer(),
                      Text(
                        '$currentPosition/$totalCount',
                        style: MirrorTheme.monoStyle(
                          size: 10.5,
                          color: MirrorTheme.textMuted,
                        ),
                      ),
                      const SizedBox(width: 4),
                      _TinyNavButton(
                        icon: Icons.chevron_left_rounded,
                        onPressed: onPrev,
                      ),
                      _TinyNavButton(
                        icon: Icons.chevron_right_rounded,
                        onPressed: onNext,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  observation?.title ?? MirrorTranslationConstants.mirrorSubtitle.tr,
                  style: const TextStyle(
                    color: MirrorTheme.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  observation?.detail ??
                      MirrorTranslationConstants.awaitingObservations.tr,
                  style: const TextStyle(
                    color: MirrorTheme.textSecondary,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _formatClock(Duration d) {
    final mins = d.inMinutes.toString().padLeft(2, '0');
    final secs = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }
}

class _TinyNavButton extends StatelessWidget {
  const _TinyNavButton({required this.icon, this.onPressed});

  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Icon(
          icon,
          size: 16,
          color: onPressed != null
              ? MirrorTheme.textSecondary
              : MirrorTheme.textMuted,
        ),
      ),
    );
  }
}

class _VoicePitchReadout extends StatelessWidget {
  const _VoicePitchReadout({
    required this.pitchHz,
    required this.deltaPct,
    required this.medianHz,
  });

  final double? pitchHz;
  final double? deltaPct;
  final double? medianHz;

  @override
  Widget build(BuildContext context) {
    final deltaColor = deltaPct == null
        ? MirrorTheme.textMuted
        : deltaPct! <= -15.0
            ? MirrorTheme.amber
            : deltaPct! >= 15.0
                ? MirrorTheme.cyan
                : MirrorTheme.sage;

    final deltaLabel = deltaPct == null
        ? '— ${MirrorTranslationConstants.vsMedian.tr}'
        : '${deltaPct! >= 0 ? '+' : ''}${deltaPct!.round()}% ${MirrorTranslationConstants.vsMedian.tr}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          MirrorTranslationConstants.voicePitch.tr,
          style: MirrorTheme.labelStyle(color: MirrorTheme.cyanSoft),
        ),
        const SizedBox(height: 6),
        Text(
          pitchHz != null ? '${pitchHz!.round()} Hz' : '— Hz',
          style: MirrorTheme.metricStyle(size: 26),
        ),
        const SizedBox(height: 4),
        Text(
          deltaLabel,
          style: MirrorTheme.monoStyle(
            size: 12,
            color: deltaColor,
            weight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          medianHz != null
              ? '${MirrorTranslationConstants.clipMedian.tr} ${medianHz!.round()} Hz'
              : '${MirrorTranslationConstants.clipMedian.tr} — Hz',
          style: MirrorTheme.monoStyle(
            size: 11,
            color: MirrorTheme.textMuted,
          ),
        ),
      ],
    );
  }
}

class _AudioLevelReadout extends StatelessWidget {
  const _AudioLevelReadout({
    required this.dbfs,
    required this.quietThresholdDbfs,
  });

  final double dbfs;
  final double quietThresholdDbfs;

  @override
  Widget build(BuildContext context) {
    final isQuiet = dbfs < quietThresholdDbfs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          MirrorTranslationConstants.audioLevel.tr,
          style: MirrorTheme.labelStyle(color: MirrorTheme.cyanSoft),
        ),
        const SizedBox(height: 6),
        Text(
          '${dbfs.round()} dBFS',
          style: MirrorTheme.metricStyle(
            size: 26,
            color: isQuiet ? MirrorTheme.amber : MirrorTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        _MirrorLedMeter(dbfs: dbfs),
      ],
    );
  }
}

class _MirrorLedMeter extends StatelessWidget {
  const _MirrorLedMeter({required this.dbfs});

  final double dbfs;

  @override
  Widget build(BuildContext context) {
    const segments = 24;
    final norm = ((dbfs + 60.0) / 60.0).clamp(0.0, 1.0);
    final lit = (norm * segments).round();

    return SizedBox(
      height: 14,
      child: Row(
        children: List.generate(segments, (i) {
          final isLit = i < lit;
          final Color color;
          if (!isLit) {
            color = MirrorTheme.border.withValues(alpha: 0.7);
          } else if (i >= 20) {
            color = MirrorTheme.coral;
          } else if (i >= 16) {
            color = MirrorTheme.amber;
          } else {
            color = MirrorTheme.cyan;
          }
          return Expanded(
            child: Container(
              margin: EdgeInsets.only(right: i == segments - 1 ? 0 : 2),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _EyesCloseUpTile extends StatelessWidget {
  const _EyesCloseUpTile({
    required this.eyeTiltDeg,
    required this.active,
  });

  final double eyeTiltDeg;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final rounded = eyeTiltDeg.round();
    final tiltText = active
        ? '${rounded > 0 ? '+$rounded' : '$rounded'}°'
        : '—°';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 68,
          decoration: BoxDecoration(
            color: MirrorTheme.background,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: MirrorTheme.borderBright),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(
                painter: _EyesHorizonPainter(
                  eyeTiltDeg: eyeTiltDeg,
                  active: active,
                ),
              ),
              Positioned(
                top: 5,
                left: 7,
                child: Text(
                  MirrorTranslationConstants.eyesRegion.tr,
                  style: MirrorTheme.labelStyle(
                    color: MirrorTheme.textMuted,
                    size: 9,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                MirrorTranslationConstants.eyeTilt.tr,
                style: MirrorTheme.labelStyle(
                  color: MirrorTheme.sage,
                  size: 10,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              tiltText,
              style: MirrorTheme.monoStyle(
                size: 12.5,
                color: MirrorTheme.textPrimary,
                weight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _EyesHorizonPainter extends CustomPainter {
  const _EyesHorizonPainter({
    required this.eyeTiltDeg,
    required this.active,
  });

  final double eyeTiltDeg;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.56);
    // Dashed horizontal 0° reference line.
    final refPaint = Paint()
      ..color = MirrorTheme.borderBright.withValues(alpha: 0.7)
      ..strokeWidth = 1;
    for (double x = 10; x < size.width - 10; x += 8) {
      canvas.drawLine(
        Offset(x, center.dy),
        Offset(math.min(x + 4, size.width - 10), center.dy),
        refPaint,
      );
    }

    final rad = (active ? eyeTiltDeg : 0.0) * math.pi / 180.0;
    final halfSpan = size.width * 0.28;
    final left = Offset(
      center.dx - halfSpan * math.cos(rad),
      center.dy - halfSpan * math.sin(rad),
    );
    final right = Offset(
      center.dx + halfSpan * math.cos(rad),
      center.dy + halfSpan * math.sin(rad),
    );

    final color = active ? MirrorTheme.cyan : MirrorTheme.textMuted;
    canvas.drawLine(
      left,
      right,
      Paint()
        ..color = color
        ..strokeWidth = 1.6,
    );

    for (final pt in [left, right]) {
      canvas.drawOval(
        Rect.fromCenter(center: pt, width: 22, height: 11),
        Paint()
          ..color = color.withValues(alpha: 0.25)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1,
      );
      canvas.drawCircle(pt, 3.2, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _EyesHorizonPainter oldDelegate) =>
      oldDelegate.eyeTiltDeg != eyeTiltDeg || oldDelegate.active != active;
}

class _MouthCloseUpTile extends StatelessWidget {
  const _MouthCloseUpTile({
    required this.mouthVelocityPxPerFr,
    required this.mouthOpenRatio,
    required this.active,
  });

  final double mouthVelocityPxPerFr;
  final double mouthOpenRatio;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final velText = active
        ? '${mouthVelocityPxPerFr.toStringAsFixed(1)} px/fr'
        : '— px/fr';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 68,
          decoration: BoxDecoration(
            color: MirrorTheme.background,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: MirrorTheme.borderBright),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(
                painter: _MouthReticlePainter(
                  velocity: mouthVelocityPxPerFr,
                  openRatio: mouthOpenRatio,
                  active: active,
                ),
              ),
              Positioned(
                top: 5,
                left: 7,
                child: Text(
                  MirrorTranslationConstants.mouthRegion.tr,
                  style: MirrorTheme.labelStyle(
                    color: MirrorTheme.textMuted,
                    size: 9,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                MirrorTranslationConstants.mouthMotion.tr,
                style: MirrorTheme.labelStyle(
                  color: MirrorTheme.amber,
                  size: 10,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              velText,
              style: MirrorTheme.monoStyle(
                size: 12.5,
                color: MirrorTheme.textPrimary,
                weight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MouthReticlePainter extends CustomPainter {
  const _MouthReticlePainter({
    required this.velocity,
    required this.openRatio,
    required this.active,
  });

  final double velocity;
  final double openRatio;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.56);
    final color = active ? MirrorTheme.amber : MirrorTheme.textMuted;

    // Crosshair reference
    final crossPaint = Paint()
      ..color = MirrorTheme.borderBright.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(12, center.dy),
      Offset(size.width - 12, center.dy),
      crossPaint,
    );
    canvas.drawLine(
      Offset(center.dx, 14),
      Offset(center.dx, size.height - 10),
      crossPaint,
    );

    // Dynamic lip-aperture ellipse responding to mouth opening & motion flux.
    final mouthW = size.width * 0.44;
    final mouthH = active
        ? (6.0 + openRatio.clamp(0.0, 1.0) * 18.0 + (velocity * 2.0).clamp(0.0, 6.0))
        : 5.0;
    final rect = Rect.fromCenter(center: center, width: mouthW, height: mouthH);
    canvas.drawOval(
      rect,
      Paint()
        ..color = color.withValues(alpha: active ? 0.16 : 0.05)
        ..style = PaintingStyle.fill,
    );
    canvas.drawOval(
      rect,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(covariant _MouthReticlePainter oldDelegate) =>
      oldDelegate.velocity != velocity ||
      oldDelegate.openRatio != openRatio ||
      oldDelegate.active != active;
}
