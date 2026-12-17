import 'dart:typed_data';

import '../../domain/use_cases/mirror_audio_capture.dart';

MirrorAudioCapture createMirrorAudioCapture() => _StubMirrorAudioCapture();

class _StubMirrorAudioCapture implements MirrorAudioCapture {
  @override
  bool get isActive => false;

  @override
  int get sampleRate => 0;

  @override
  Future<int> start(void Function(Uint8List monoPcm16) onMonoPcm16) {
    return Future<int>.error(
      UnsupportedError(
        'Microphone streaming is not available on this platform.',
      ),
    );
  }

  @override
  Future<void> stop() => Future<void>.value();

  @override
  Future<void> dispose() => Future<void>.value();
}
