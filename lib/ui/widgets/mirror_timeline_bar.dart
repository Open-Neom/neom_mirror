import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sint/sint.dart';

import '../../domain/models/mirror_audio_frame.dart';
import '../../domain/models/mirror_observation.dart';
import '../../utils/constants/mirror_translation_constants.dart';
import '../mirror_theme.dart';
import '../neom_mirror_controller.dart';

/// Full-width bottom **SPEECH AUDIO** waveform timeline highlighting
/// `< -40 dBFS` quiet intervals in amber and numbered observation markers
/// (`01`, `02`, `03`...) that users can tap to inspect.
class MirrorTimelineBar extends StatelessWidget {
  const MirrorTimelineBar({
    required this.controller,
    this.height = 112,
    super.key,
  });

  final NeomMirrorController controller;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: MirrorTheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: MirrorTheme.border),
      ),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Obx(() {
        final frames = controller.timeline.toList();
        final quiet = controller.quietIntervals.toList();
        final observations = controller.observations.toList();
        final selectedIdx = controller.selectedObservationIndex.value;
        final totalDuration = controller.elapsed.value;
        final activeDuration = selectedIdx != null &&
                selectedIdx >= 0 &&
                selectedIdx < observations.length
            ? observations[selectedIdx].timestamp
            : totalDuration;

        return Column(
          children: [
            Row(
              children: [
                Text(
                  MirrorTranslationConstants.speechAudio.tr,
                  style: MirrorTheme.labelStyle(
                    color: MirrorTheme.textPrimary,
                    size: 10.5,
                  ),
                ),
                const SizedBox(width: 14),
                Flexible(
                  child: Text(
                    '${MirrorTranslationConstants.quietIntervals.tr}  /  ${MirrorTranslationConstants.belowThreshold.tr}',
                    style: MirrorTheme.labelStyle(
                      color: MirrorTheme.amber,
                      size: 10,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${(activeDuration.inMilliseconds / 1000.0).toStringAsFixed(2)} / ${(totalDuration.inMilliseconds / 1000.0).toStringAsFixed(2)} s',
                  style: MirrorTheme.monoStyle(
                    size: 11,
                    color: MirrorTheme.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (details) {
                      if (constraints.maxWidth <= 0) return;
                      final ratio = details.localPosition.dx / constraints.maxWidth;
                      controller.selectNearestObservationAtRatio(ratio);
                    },
                    child: CustomPaint(
                      size: Size(constraints.maxWidth, constraints.maxHeight),
                      painter: _MirrorWaveformTimelinePainter(
                        frames: frames,
                        quietIntervals: quiet,
                        observations: observations,
                        selectedObservationIndex: selectedIdx,
                        totalDuration: totalDuration,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _MirrorWaveformTimelinePainter extends CustomPainter {
  const _MirrorWaveformTimelinePainter({
    required this.frames,
    required this.quietIntervals,
    required this.observations,
    required this.selectedObservationIndex,
    required this.totalDuration,
  });

  final List<MirrorAudioFrame> frames;
  final List<MirrorQuietInterval> quietIntervals;
  final List<MirrorObservation> observations;
  final int? selectedObservationIndex;
  final Duration totalDuration;

  @override
  void paint(Canvas canvas, Size size) {
    const markerHeaderH = 16.0;
    final waveTop = markerHeaderH;
    final waveH = math.max(12.0, size.height - markerHeaderH);
    final midY = waveTop + waveH * 0.5;

    // Baseline track
    canvas.drawLine(
      Offset(0, midY),
      Offset(size.width, midY),
      Paint()
        ..color = MirrorTheme.borderBright.withValues(alpha: 0.6)
        ..strokeWidth = 1,
    );

    final totalMs = math.max(1, totalDuration.inMilliseconds);

    // 1. Quiet interval amber highlight bands (< -40 dBFS)
    final quietPaint = Paint()..color = MirrorTheme.amberSoft;
    for (final q in quietIntervals) {
      final x0 = (q.start.inMilliseconds / totalMs).clamp(0.0, 1.0) * size.width;
      final x1 = (q.end.inMilliseconds / totalMs).clamp(0.0, 1.0) * size.width;
      final width = math.max(3.0, x1 - x0);
      canvas.drawRect(
        Rect.fromLTWH(x0, waveTop, width, waveH),
        quietPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(x0, size.height - 2.5, width, 2.5),
        Paint()..color = MirrorTheme.amber,
      );
    }

    // 2. Symmetric speech waveform bars
    if (frames.isNotEmpty) {
      final targetBars = math.min(frames.length, (size.width / 3.2).floor().clamp(1, 320));
      final stride = frames.length / targetBars;
      final barStep = size.width / targetBars;

      for (var i = 0; i < targetBars; i++) {
        final idx = (i * stride).floor().clamp(0, frames.length - 1);
        final frame = frames[idx];
        final norm = ((frame.dbfs + 60.0) / 60.0).clamp(0.04, 1.0);
        final halfBar = norm * (waveH * 0.46);
        final x = i * barStep + barStep * 0.5;
        canvas.drawLine(
          Offset(x, midY - halfBar),
          Offset(x, midY + halfBar),
          Paint()
            ..color = frame.isQuiet
                ? MirrorTheme.amber.withValues(alpha: 0.85)
                : MirrorTheme.cyan.withValues(alpha: 0.82)
            ..strokeWidth = math.max(1.4, barStep * 0.52)
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    // 3. Numbered observation markers (`01`, `02`, `03`...)
    for (var i = 0; i < observations.length; i++) {
      final obs = observations[i];
      final x = (obs.timestamp.inMilliseconds / totalMs)
              .clamp(0.02, 0.98) *
          size.width;
      final isSelected = selectedObservationIndex == i;
      final markerColor = isSelected ? MirrorTheme.amber : MirrorTheme.sage;

      canvas.drawLine(
        Offset(x, waveTop),
        Offset(x, size.height),
        Paint()
          ..color = markerColor.withValues(alpha: isSelected ? 0.95 : 0.7)
          ..strokeWidth = isSelected ? 1.8 : 1.1,
      );

      final tp = TextPainter(
        text: TextSpan(
          text: obs.formattedIndex,
          style: MirrorTheme.monoStyle(
            size: 10,
            color: markerColor,
            weight: isSelected ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final labelX = (x - tp.width * 0.5)
          .clamp(0.0, math.max(0.0, size.width - tp.width))
          .toDouble();
      tp.paint(canvas, Offset(labelX, 0));
    }
  }

  @override
  bool shouldRepaint(covariant _MirrorWaveformTimelinePainter oldDelegate) =>
      oldDelegate.frames.length != frames.length ||
      oldDelegate.quietIntervals.length != quietIntervals.length ||
      oldDelegate.observations.length != observations.length ||
      oldDelegate.selectedObservationIndex != selectedObservationIndex ||
      oldDelegate.totalDuration != totalDuration;
}
