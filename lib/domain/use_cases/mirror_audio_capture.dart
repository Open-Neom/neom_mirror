import 'dart:typed_data';

import '../../data/implementations/mirror_audio_capture_stub.dart'
    if (dart.library.js_interop) '../../data/implementations/mirror_audio_capture_web.dart'
    if (dart.library.io) '../../data/implementations/mirror_audio_capture_io.dart'
    as platform;

/// Cross-platform real-time mono PCM16 microphone stream capture.
///
/// - Web (WASM/JS): AudioWorklet mono PCM16 (`echoCancellation: false`).
/// - Mobile & Desktop (iOS, Android, macOS, Windows, Linux): `record` PCM16 stream.
/// - Never writes audio files to disk unless the host app explicitly opts in.
abstract interface class MirrorAudioCapture {
  bool get isActive;
  int get sampleRate;

  /// Starts streaming signed little-endian mono PCM16 frames and returns the
  /// actual hardware sample rate in Hz.
  Future<int> start(void Function(Uint8List monoPcm16) onMonoPcm16);

  Future<void> stop();
  Future<void> dispose();
}

MirrorAudioCapture createMirrorAudioCapture() =>
    platform.createMirrorAudioCapture();
