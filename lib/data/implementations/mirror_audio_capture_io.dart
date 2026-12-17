import 'dart:async';
import 'dart:typed_data';

import 'package:record/record.dart';

import '../../domain/use_cases/mirror_audio_capture.dart';

MirrorAudioCapture createMirrorAudioCapture() => _IoMirrorAudioCapture();

/// Native Mobile (iOS, Android) and Desktop (macOS, Windows, Linux) mono PCM16
/// microphone streaming backed by `package:record`.
class _IoMirrorAudioCapture implements MirrorAudioCapture {
  static const int _targetSampleRate = 16000;

  final AudioRecorder _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _sub;
  bool _active = false;
  int _sampleRate = 0;

  @override
  bool get isActive => _active;

  @override
  int get sampleRate => _sampleRate;

  @override
  Future<int> start(void Function(Uint8List monoPcm16) onMonoPcm16) async {
    if (_active) return _sampleRate;
    final hasPerm = await _recorder.hasPermission();
    if (!hasPerm) {
      throw StateError('Microphone permission denied.');
    }

    final stream = await _recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: _targetSampleRate,
        numChannels: 1,
        autoGain: false,
        echoCancel: false,
        noiseSuppress: false,
      ),
    );
    _active = true;
    _sampleRate = _targetSampleRate;
    _sub = stream.listen(
      (Uint8List chunk) {
        if (_active && chunk.isNotEmpty) {
          onMonoPcm16(chunk);
        }
      },
      onError: (_) {},
      cancelOnError: false,
    );
    return _sampleRate;
  }

  @override
  Future<void> stop() async {
    _active = false;
    await _sub?.cancel();
    _sub = null;
    try {
      if (await _recorder.isRecording()) {
        await _recorder.stop();
      }
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    await stop();
    try {
      await _recorder.dispose();
    } catch (_) {}
  }
}
