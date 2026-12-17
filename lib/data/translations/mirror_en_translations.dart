import '../../utils/constants/mirror_translation_constants.dart';

class MirrorEnTranslations {
  MirrorEnTranslations._();

  static const Map<String, String> values = {
    MirrorTranslationConstants.mirrorTitle: 'NEOM MIRROR',
    MirrorTranslationConstants.mirrorSubtitle: 'Vocal & Presence Telemetry Mirror',
    MirrorTranslationConstants.startSession: 'Start session',
    MirrorTranslationConstants.stopSession: 'Stop',
    MirrorTranslationConstants.resetSession: 'Reset',
    MirrorTranslationConstants.demoReplay: 'Demo signal',
    MirrorTranslationConstants.voicePitch: 'VOICE PITCH',
    MirrorTranslationConstants.vsMedian: 'vs median',
    MirrorTranslationConstants.clipMedian: 'Session median',
    MirrorTranslationConstants.audioLevel: 'AUDIO LEVEL',
    MirrorTranslationConstants.faceTracking: 'FACE TRACKING',
    MirrorTranslationConstants.reference720p: '720 px reference',
    MirrorTranslationConstants.eyeTilt: 'EYE TILT',
    MirrorTranslationConstants.mouthMotion: 'MOUTH',
    MirrorTranslationConstants.motionIncludesHeadTurns:
        'Motion includes head turns.',
    MirrorTranslationConstants.repetition: 'REPETITION',
    MirrorTranslationConstants.liveCaptions: 'LIVE CAPTIONS',
    MirrorTranslationConstants.noRepetitionsYet: 'No repeated phrases yet',
    MirrorTranslationConstants.speechAudio: 'SPEECH AUDIO',
    MirrorTranslationConstants.quietIntervals: 'QUIET INTERVALS',
    MirrorTranslationConstants.belowThreshold: 'BELOW -40 dBFS',
    MirrorTranslationConstants.observation: 'OBSERVATION',
    MirrorTranslationConstants.freezeFrame: 'FREEZE FRAME',
    MirrorTranslationConstants.closeUp: 'CLOSE-UP',
    MirrorTranslationConstants.cameraOn: 'Camera on',
    MirrorTranslationConstants.cameraOff: 'Audio only',
    MirrorTranslationConstants.captionsOn: 'Captions ON',
    MirrorTranslationConstants.captionsOff: 'Captions OFF',
    MirrorTranslationConstants.awaitingVoice:
        'Speak or vocalize into the microphone to calibrate your session median…',
    MirrorTranslationConstants.awaitingObservations:
        'Measured pitch shifts, quiet pauses, repetitions, and tilt notes appear here as you speak.',
    MirrorTranslationConstants.honestTelemetryNote:
        'On-device acoustic and visual telemetry for vocal practice and presence. Not a medical assessment or lie detection tool.',
    MirrorTranslationConstants.cameraUnavailable:
        'Camera unavailable on this device — running in vocal telemetry mode.',
    MirrorTranslationConstants.audioOnlyMode: 'VOCAL TELEMETRY MODE',
    MirrorTranslationConstants.resumeLive: 'Back to live',
    MirrorTranslationConstants.eyesRegion: 'EYES',
    MirrorTranslationConstants.mouthRegion: 'MOUTH',
  };
}
