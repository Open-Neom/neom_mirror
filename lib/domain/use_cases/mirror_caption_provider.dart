/// Pluggable live speech-to-text provider for captions and repetition tracking.
///
/// Consuming apps may use the built-in [MirrorSpeechCaptionProvider]
/// (`speech_to_text` on Mobile/Web/macOS) or inject an offline ASR adapter
/// (e.g. `sherpa_onnx`).
abstract interface class MirrorCaptionProvider {
  bool get isListening;
  bool get isSupported;

  Future<bool> initialize();

  Future<void> start({
    required String localeId,
    required void Function(String partialOrFinalText, {required bool isFinal})
        onResult,
  });

  Future<void> stop();
  Future<void> dispose();
}
