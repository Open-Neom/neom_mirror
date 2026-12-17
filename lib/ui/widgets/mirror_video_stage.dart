import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:sint/sint.dart';

import '../../domain/models/mirror_audio_frame.dart';
import '../../domain/models/mirror_face_telemetry.dart';
import '../../utils/constants/mirror_translation_constants.dart';
import '../mirror_theme.dart';
import '../neom_mirror_controller.dart';

/// Main broadcast viewport: renders either the live camera feed or the
/// vocal-only telemetry canvas, overlays face/eye/mouth tracking brackets,
/// shows freeze-frame inspection status, and displays the bottom caption bar.
class MirrorVideoStage extends StatelessWidget {
  const MirrorVideoStage({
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
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Expanded(
            child: Obx(() {
              final face = controller.latestFace.value;
              final audio = controller.latestAudio.value;
              final timeline = controller.timeline.toList();
              final cameraReady = controller.cameraReady.value;
              final isRunning = controller.isRunning.value;
              final isDemo = controller.isDemoMode.value;
              final inspecting = controller.isInspectingMarker;
              final obs = controller.displayedObservation;
              final camController = controller.cameraController;
              final unavailableReason = controller.cameraUnavailableReason.value;

              return Stack(
                fit: StackFit.expand,
                children: [
                  // 1. Live camera preview OR vocal acoustic canvas.
                  if (cameraReady && camController != null)
                    _CameraViewport(
                      cameraController: camController,
                      mirrorHorizontally: controller.isFrontCamera.value,
                    )
                  else
                    _VocalStageCanvas(
                      timeline: timeline,
                      latestAudio: audio,
                      face: face,
                      isRunning: isRunning,
                      isDemo: isDemo,
                      unavailableReason: unavailableReason,
                    ),

                  // 2. Translucent face/eye/mouth targeting brackets & eye-line.
                  if (face.hasFace && (cameraReady || isDemo))
                    IgnorePointer(
                      child: CustomPaint(
                        painter: _MirrorFaceHudPainter(face: face),
                      ),
                    ),

                  // 3. Top-left telemetry strip (LIVE / DEMO / FREEZE FRAME).
                  Positioned(
                    top: 12,
                    left: 12,
                    right: 12,
                    child: Row(
                      children: [
                        _StatusBadge(
                          isRunning: isRunning,
                          isDemo: isDemo,
                          isInspecting: inspecting,
                          elapsed: inspecting && obs != null
                              ? obs.timestamp
                              : controller.elapsed.value,
                        ),
                        const SizedBox(width: 8),
                        if (face.hasFace)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: MirrorTheme.background.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: MirrorTheme.border),
                            ),
                            child: Text(
                              face.sourceLabel.toUpperCase(),
                              style: MirrorTheme.monoStyle(
                                size: 10,
                                color: MirrorTheme.textSecondary,
                              ),
                            ),
                          ),
                        const Spacer(),
                        if (inspecting)
                          TextButton.icon(
                            onPressed: () => controller.selectObservation(null),
                            style: TextButton.styleFrom(
                              backgroundColor:
                                  MirrorTheme.amber.withValues(alpha: 0.2),
                              foregroundColor: MirrorTheme.amber,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(5),
                                side: BorderSide(
                                  color: MirrorTheme.amber.withValues(alpha: 0.6),
                                ),
                              ),
                            ),
                            icon: const Icon(Icons.play_arrow_rounded, size: 14),
                            label: Text(
                              MirrorTranslationConstants.resumeLive.tr,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            }),
          ),

          // 4. Bottom live captions strip.
          Obx(() {
            final caption = controller.latestCaption.value;
            final captionsOn = controller.captionsEnabled.value;
            return Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: Color(0xFF071318),
                border: Border(
                  top: BorderSide(color: MirrorTheme.border),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(
                        MirrorTranslationConstants.liveCaptions.tr,
                        style: MirrorTheme.labelStyle(
                          color: MirrorTheme.sage,
                          size: 10,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '/',
                        style: MirrorTheme.labelStyle(
                          color: MirrorTheme.textMuted,
                          size: 10,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        captionsOn
                            ? controller.config.localeId.toUpperCase()
                            : MirrorTranslationConstants.captionsOff.tr
                                .toUpperCase(),
                        style: MirrorTheme.labelStyle(
                          color: MirrorTheme.textMuted,
                          size: 10,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    caption.isNotEmpty
                        ? caption
                        : MirrorTranslationConstants.awaitingVoice.tr,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: caption.isNotEmpty
                          ? MirrorTheme.textPrimary
                          : MirrorTheme.textMuted,
                      fontSize: 17,
                      fontWeight:
                          caption.isNotEmpty ? FontWeight.w600 : FontWeight.w400,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _CameraViewport extends StatelessWidget {
  const _CameraViewport({
    required this.cameraController,
    required this.mirrorHorizontally,
  });

  final CameraController cameraController;
  final bool mirrorHorizontally;

  @override
  Widget build(BuildContext context) {
    Widget preview = CameraPreview(cameraController);
    if (mirrorHorizontally) {
      preview = Transform(
        alignment: Alignment.center,
        transform: Matrix4.diagonal3Values(-1.0, 1.0, 1.0),
        child: preview,
      );
    }
    return FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(
        width: cameraController.value.previewSize?.height ?? 640,
        height: cameraController.value.previewSize?.width ?? 480,
        child: preview,
      ),
    );
  }
}

class _VocalStageCanvas extends StatelessWidget {
  const _VocalStageCanvas({
    required this.timeline,
    required this.latestAudio,
    required this.face,
    required this.isRunning,
    required this.isDemo,
    required this.unavailableReason,
  });

  final List<MirrorAudioFrame> timeline;
  final MirrorAudioFrame? latestAudio;
  final MirrorFaceTelemetry face;
  final bool isRunning;
  final bool isDemo;
  final String unavailableReason;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(
          painter: _VocalOscilloscopePainter(
            timeline: timeline,
            latestAudio: latestAudio,
            isDemo: isDemo,
          ),
        ),
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!isDemo) ...[
                  Icon(
                    isRunning
                        ? Icons.graphic_eq_rounded
                        : Icons.mic_none_rounded,
                    color: isRunning
                        ? MirrorTheme.cyan
                        : MirrorTheme.textMuted,
                    size: 40,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    MirrorTranslationConstants.audioOnlyMode.tr,
                    style: MirrorTheme.labelStyle(
                      color: MirrorTheme.cyanSoft,
                      size: 11,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  if (unavailableReason.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      MirrorTranslationConstants.cameraUnavailable.tr,
                      style: const TextStyle(
                        color: MirrorTheme.textSecondary,
                        fontSize: 12,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _VocalOscilloscopePainter extends CustomPainter {
  const _VocalOscilloscopePainter({
    required this.timeline,
    required this.latestAudio,
    required this.isDemo,
  });

  final List<MirrorAudioFrame> timeline;
  final MirrorAudioFrame? latestAudio;
  final bool isDemo;

  @override
  void paint(Canvas canvas, Size size) {
    // Subtle studio grid.
    final gridPaint = Paint()
      ..color = MirrorTheme.border.withValues(alpha: 0.45)
      ..strokeWidth = 1;
    const cols = 10;
    const rows = 6;
    for (var i = 1; i < cols; i++) {
      final x = (size.width / cols) * i;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var j = 1; j < rows; j++) {
      final y = (size.height / rows) * j;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Center horizon line.
    final midY = size.height * 0.5;
    canvas.drawLine(
      Offset(0, midY),
      Offset(size.width, midY),
      Paint()
        ..color = MirrorTheme.borderBright.withValues(alpha: 0.65)
        ..strokeWidth = 1,
    );

    if (isDemo) {
      // Subtle geometric reference head silhouette behind tracking HUD in demo.
      final headRect = Rect.fromCenter(
        center: Offset(size.width * 0.5, size.height * 0.43),
        width: size.width * 0.24,
        height: size.height * 0.48,
      );
      canvas.drawOval(
        headRect,
        Paint()
          ..color = MirrorTheme.cyan.withValues(alpha: 0.08)
          ..style = PaintingStyle.fill,
      );
      canvas.drawOval(
        headRect,
        Paint()
          ..color = MirrorTheme.cyanSoft.withValues(alpha: 0.3)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }

    if (timeline.isEmpty) return;

    // Render recent acoustic envelope + pitch contour across the stage.
    final recent = timeline.length > 120
        ? timeline.sublist(timeline.length - 120)
        : timeline;
    final dx = size.width / math.max(1, recent.length - 1);

    final ampPath = Path();
    final pitchPath = Path();
    var pitchStarted = false;

    for (var i = 0; i < recent.length; i++) {
      final f = recent[i];
      final x = i * dx;
      final normLevel = ((f.dbfs + 60.0) / 60.0).clamp(0.0, 1.0);
      final waveH = normLevel * size.height * 0.36;
      final barColor = f.isQuiet
          ? MirrorTheme.amber.withValues(alpha: 0.35)
          : MirrorTheme.cyan.withValues(alpha: 0.45);
      canvas.drawLine(
        Offset(x, midY - waveH),
        Offset(x, midY + waveH),
        Paint()
          ..color = barColor
          ..strokeWidth = math.max(1.5, dx * 0.55)
          ..strokeCap = StrokeCap.round,
      );

      final ampY = midY - waveH;
      if (i == 0) {
        ampPath.moveTo(x, ampY);
      } else {
        ampPath.lineTo(x, ampY);
      }

      if (f.pitchHz != null) {
        final normPitch = ((f.pitchHz! - 70.0) / 380.0).clamp(0.0, 1.0);
        final py = size.height * (0.82 - normPitch * 0.64);
        if (!pitchStarted) {
          pitchPath.moveTo(x, py);
          pitchStarted = true;
        } else {
          pitchPath.lineTo(x, py);
        }
      } else {
        pitchStarted = false;
      }
    }

    canvas.drawPath(
      ampPath,
      Paint()
        ..color = MirrorTheme.cyan.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    if (pitchStarted) {
      canvas.drawPath(
        pitchPath,
        Paint()
          ..color = MirrorTheme.sage.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _VocalOscilloscopePainter oldDelegate) =>
      oldDelegate.timeline.length != timeline.length ||
      oldDelegate.latestAudio != latestAudio ||
      oldDelegate.isDemo != isDemo;
}

class _MirrorFaceHudPainter extends CustomPainter {
  const _MirrorFaceHudPainter({required this.face});

  final MirrorFaceTelemetry face;

  @override
  void paint(Canvas canvas, Size size) {
    Rect denorm(Rect r) => Rect.fromLTWH(
          r.left * size.width,
          r.top * size.height,
          r.width * size.width,
          r.height * size.height,
        );

    final eyesRect = denorm(face.eyesBox);
    final mouthRect = denorm(face.mouthBox);

    _drawCornerBrackets(
      canvas,
      eyesRect.inflate(6),
      color: MirrorTheme.cyan.withValues(alpha: 0.8),
      armLength: 12,
    );
    _drawCornerBrackets(
      canvas,
      mouthRect.inflate(5),
      color: MirrorTheme.amber.withValues(alpha: 0.82),
      armLength: 10,
    );

    // Inter-ocular horizon line + pupil anchor markers.
    final leftEye = Offset(
      face.leftEyeNormalized.dx * size.width,
      face.leftEyeNormalized.dy * size.height,
    );
    final rightEye = Offset(
      face.rightEyeNormalized.dx * size.width,
      face.rightEyeNormalized.dy * size.height,
    );

    canvas.drawLine(
      leftEye,
      rightEye,
      Paint()
        ..color = MirrorTheme.cyan.withValues(alpha: 0.85)
        ..strokeWidth = 1.5,
    );
    for (final pt in [leftEye, rightEye]) {
      canvas.drawCircle(
        pt,
        3.5,
        Paint()..color = MirrorTheme.cyan,
      );
      canvas.drawCircle(
        pt,
        7.5,
        Paint()
          ..color = MirrorTheme.cyan.withValues(alpha: 0.25)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
  }

  void _drawCornerBrackets(
    Canvas canvas,
    Rect r, {
    required Color color,
    required double armLength,
  }) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;

    // Top-left
    canvas.drawLine(r.topLeft, r.topLeft + Offset(armLength, 0), p);
    canvas.drawLine(r.topLeft, r.topLeft + Offset(0, armLength), p);
    // Top-right
    canvas.drawLine(r.topRight, r.topRight + Offset(-armLength, 0), p);
    canvas.drawLine(r.topRight, r.topRight + Offset(0, armLength), p);
    // Bottom-left
    canvas.drawLine(r.bottomLeft, r.bottomLeft + Offset(armLength, 0), p);
    canvas.drawLine(r.bottomLeft, r.bottomLeft + Offset(0, -armLength), p);
    // Bottom-right
    canvas.drawLine(r.bottomRight, r.bottomRight + Offset(-armLength, 0), p);
    canvas.drawLine(r.bottomRight, r.bottomRight + Offset(0, -armLength), p);
  }

  @override
  bool shouldRepaint(covariant _MirrorFaceHudPainter oldDelegate) =>
      oldDelegate.face != face;
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.isRunning,
    required this.isDemo,
    required this.isInspecting,
    required this.elapsed,
  });

  final bool isRunning;
  final bool isDemo;
  final bool isInspecting;
  final Duration elapsed;

  @override
  Widget build(BuildContext context) {
    final Color dotColor;
    final String label;
    if (isInspecting) {
      dotColor = MirrorTheme.amber;
      label = MirrorTranslationConstants.freezeFrame.tr;
    } else if (isDemo) {
      dotColor = MirrorTheme.cyan;
      label = 'DEMO SIGNAL';
    } else if (isRunning) {
      dotColor = MirrorTheme.sage;
      label = 'LIVE';
    } else {
      dotColor = MirrorTheme.textMuted;
      label = 'STANDBY';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: MirrorTheme.background.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: isInspecting
              ? MirrorTheme.amber.withValues(alpha: 0.7)
              : MirrorTheme.borderBright,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            '$label  /  ${_formatClock(elapsed)}',
            style: MirrorTheme.monoStyle(
              size: 11,
              color: MirrorTheme.textPrimary,
              weight: FontWeight.w600,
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
