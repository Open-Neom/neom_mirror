import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../domain/use_cases/mirror_caption_provider.dart';

/// Cross-platform live caption provider backed by `speech_to_text`
/// (iOS, Android, Web, macOS; gracefully disables itself on unsupported
/// desktop targets like Linux/Windows unless a custom ASR such as
/// `sherpa_onnx` is injected via `MirrorConfig.captionProvider`).
class MirrorSpeechCaptionProvider implements MirrorCaptionProvider {
  final SpeechToText _speech = SpeechToText();
  bool _initialized = false;
  bool _supported = false;

  @override
  bool get isListening => _speech.isListening;

  @override
  bool get isSupported => _supported;

  bool get _platformSupportsStt {
    if (kIsWeb) return true;
    return defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  @override
  Future<bool> initialize() async {
    if (_initialized) return _supported;
    _initialized = true;
    if (!_platformSupportsStt) {
      _supported = false;
      return false;
    }
    try {
      _supported = await _speech.initialize(
        onError: (_) {},
        onStatus: (_) {},
      );
    } catch (_) {
      _supported = false;
    }
    return _supported;
  }

  @override
  Future<void> start({
    required String localeId,
    required void Function(String partialOrFinalText, {required bool isFinal})
        onResult,
  }) async {
    final ready = await initialize();
    if (!ready) return;
    try {
      await _speech.listen(
        onResult: (result) {
          if (result.recognizedWords.trim().isNotEmpty) {
            onResult(result.recognizedWords, isFinal: result.finalResult);
          }
        },
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.dictation,
          partialResults: true,
          cancelOnError: false,
          localeId: localeId,
        ),
      );
    } catch (_) {
      // Never block audio/video telemetry if STT engine declines.
    }
  }

  @override
  Future<void> stop() async {
    if (!_supported) return;
    try {
      if (_speech.isListening) {
        await _speech.stop();
      }
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    await stop();
  }
}
