import 'package:flutter/material.dart';
import 'package:sint/sint.dart';

import '../domain/models/mirror_config.dart';
import '../utils/constants/mirror_translation_constants.dart';
import 'mirror_theme.dart';
import 'neom_mirror_controller.dart';
import 'widgets/mirror_telemetry_panel.dart';
import 'widgets/mirror_timeline_bar.dart';
import 'widgets/mirror_video_stage.dart';

/// Responsive multi-platform Vocal & Presence Telemetry Mirror page.
///
/// - **Desktop / Web (`>= 860 px`)**: Broadcast split console — Video/Vocal
///   stage on the left (62%), Telemetry HUD on the right (38%), and full-width
///   Speech Audio waveform timeline at the bottom.
/// - **Mobile (`< 860 px`)**: Smooth scrollable vertical stack preserving every
///   live gauge, waveform marker, and caption readout without horizontal cramp.
class NeomMirrorPage extends StatefulWidget {
  const NeomMirrorPage({
    this.config,
    this.controllerTag,
    super.key,
  });

  final MirrorConfig? config;
  final String? controllerTag;

  @override
  State<NeomMirrorPage> createState() => _NeomMirrorPageState();
}

class _NeomMirrorPageState extends State<NeomMirrorPage> {
  late final NeomMirrorController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    final tag = widget.controllerTag;
    if (Sint.isRegistered<NeomMirrorController>(tag: tag)) {
      _controller = Sint.find<NeomMirrorController>(tag: tag);
      _ownsController = false;
    } else {
      _controller = Sint.put<NeomMirrorController>(
        NeomMirrorController(config: widget.config),
        tag: tag,
      );
      _ownsController = true;
    }
  }

  @override
  void dispose() {
    if (_ownsController &&
        Sint.isRegistered<NeomMirrorController>(tag: widget.controllerTag)) {
      Sint.delete<NeomMirrorController>(tag: widget.controllerTag);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: MirrorTheme.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              _MirrorHeaderBar(
                controller: _controller,
                showBack: canPop,
              ),
              const SizedBox(height: 10),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 860;
                    if (isWide) {
                      return Column(
                        children: [
                          Expanded(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  flex: 62,
                                  child: MirrorVideoStage(
                                    controller: _controller,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  flex: 38,
                                  child: SingleChildScrollView(
                                    child: MirrorTelemetryPanel(
                                      controller: _controller,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          MirrorTimelineBar(controller: _controller),
                        ],
                      );
                    }

                    // Mobile / compact responsive layout
                    return SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: 290,
                            child: MirrorVideoStage(controller: _controller),
                          ),
                          const SizedBox(height: 10),
                          MirrorTimelineBar(
                            controller: _controller,
                            height: 104,
                          ),
                          const SizedBox(height: 10),
                          MirrorTelemetryPanel(controller: _controller),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MirrorHeaderBar extends StatelessWidget {
  const _MirrorHeaderBar({
    required this.controller,
    required this.showBack,
  });

  final NeomMirrorController controller;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final profile = controller.appProfile;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: MirrorTheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: MirrorTheme.border),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 740;
          return Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              // Left brand title + tags
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showBack) ...[
                    IconButton(
                      onPressed: () => Sint.back(),
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 16,
                        color: MirrorTheme.textSecondary,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      padding: EdgeInsets.zero,
                    ),
                    const SizedBox(width: 4),
                  ],
                  const Icon(
                    Icons.graphic_eq_rounded,
                    color: MirrorTheme.sage,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    MirrorTranslationConstants.mirrorTitle.tr,
                    style: const TextStyle(
                      color: MirrorTheme.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                    ),
                  ),
                  if (!isCompact) ...[
                    const SizedBox(width: 12),
                    Text(
                      '${profile.appName}  /  ${profile.sessionLabel}  /  ${profile.contextTag}',
                      style: MirrorTheme.labelStyle(
                        color: MirrorTheme.amber,
                        size: 10.5,
                      ),
                    ),
                  ],
                ],
              ),

              // Right session controls
              Obx(() {
                final running = controller.isRunning.value;
                final demo = controller.isDemoMode.value;
                final camOn = controller.cameraEnabled.value;
                final capOn = controller.captionsEnabled.value;

                return Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ElevatedButton.icon(
                      onPressed: running
                          ? () => controller.stopSession()
                          : () => controller.startSession(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            running ? MirrorTheme.coral : MirrorTheme.cyan,
                        foregroundColor: MirrorTheme.background,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      icon: Icon(
                        running ? Icons.stop_rounded : Icons.mic_rounded,
                        size: 16,
                      ),
                      label: Text(
                        running
                            ? MirrorTranslationConstants.stopSession.tr
                            : MirrorTranslationConstants.startSession.tr,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: demo
                          ? () => controller.stopSession()
                          : () => controller.startDemo(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: demo
                            ? MirrorTheme.amber
                            : MirrorTheme.textSecondary,
                        side: BorderSide(
                          color:
                              demo ? MirrorTheme.amber : MirrorTheme.borderBright,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      icon: const Icon(Icons.auto_graph_rounded, size: 15),
                      label: Text(
                        MirrorTranslationConstants.demoReplay.tr,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    _HeaderToggleIcon(
                      icon: camOn
                          ? Icons.videocam_rounded
                          : Icons.videocam_off_rounded,
                      active: camOn,
                      tooltip: camOn
                          ? MirrorTranslationConstants.cameraOn.tr
                          : MirrorTranslationConstants.cameraOff.tr,
                      onPressed: () => controller.toggleCamera(),
                    ),
                    _HeaderToggleIcon(
                      icon: capOn
                          ? Icons.closed_caption_rounded
                          : Icons.closed_caption_disabled_rounded,
                      active: capOn,
                      tooltip: capOn
                          ? MirrorTranslationConstants.captionsOn.tr
                          : MirrorTranslationConstants.captionsOff.tr,
                      onPressed: () => controller.toggleCaptions(),
                    ),
                    _HeaderToggleIcon(
                      icon: Icons.refresh_rounded,
                      active: false,
                      tooltip: MirrorTranslationConstants.resetSession.tr,
                      onPressed: () => controller.resetSession(),
                    ),
                  ],
                );
              }),
            ],
          );
        },
      ),
    );
  }
}

class _HeaderToggleIcon extends StatelessWidget {
  const _HeaderToggleIcon({
    required this.icon,
    required this.active,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final bool active;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: active
                ? MirrorTheme.cyan.withValues(alpha: 0.14)
                : MirrorTheme.surfaceElevated,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: active
                  ? MirrorTheme.cyan.withValues(alpha: 0.55)
                  : MirrorTheme.border,
            ),
          ),
          child: Icon(
            icon,
            size: 16,
            color: active ? MirrorTheme.cyan : MirrorTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}
