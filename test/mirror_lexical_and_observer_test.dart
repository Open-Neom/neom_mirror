import 'package:flutter_test/flutter_test.dart';
import 'package:neom_mirror/neom_mirror.dart';

void main() {
  group('MirrorLexicalAnalyzer', () {
    test('detects repeated bigrams sorted by frequency', () {
      final lexical = MirrorLexicalAnalyzer();
      lexical.updateCaption(
        'in the project we saw in the budget and in the report in the senate',
        isFinal: true,
      );

      final reps = lexical.computeTopRepetitions();
      expect(reps, isNotEmpty);
      expect(reps.first.phrase, 'in the');
      expect(reps.first.count, 4);
    });

    test('supports Spanish accented characters and resets cleanly', () {
      final lexical = MirrorLexicalAnalyzer();
      lexical.updateCaption('en la sesión de respiración en la pausa en la voz',
          isFinal: true);

      final reps = lexical.computeTopRepetitions();
      expect(reps.first.phrase, 'en la');
      expect(reps.first.count, 3);

      lexical.reset();
      expect(lexical.fullTranscript, isEmpty);
      expect(lexical.computeTopRepetitions(), isEmpty);
    });
  });

  group('LocalProsodyObserver', () {
    test('emits pitch shift observation and respects cooldown', () {
      final observer = LocalProsodyObserver(
        pitchDeltaThresholdPct: 18.0,
        cooldown: const Duration(seconds: 4),
      );
      const face = MirrorFaceTelemetry(timestamp: Duration(seconds: 5));

      final obs1 = observer.evaluate(
        audio: const MirrorAudioFrame(
          timestamp: Duration(seconds: 5),
          dbfs: -24.0,
          rms: 0.06,
          isQuiet: false,
          isVoiced: true,
          pitchHz: 180.0,
          medianPitchHz: 240.0,
          pitchDeltaPct: -25.0,
        ),
        face: face,
        repetitions: const [],
        latestCaption: 'testing voice drop',
        nextIndex: 1,
      );

      expect(obs1, isNotNull);
      expect(obs1!.kind, MirrorObservationKind.pitchShift);
      expect(obs1.formattedIndex, '01');

      // Within 4 s cooldown -> must suppress duplicate spam
      final obsSuppressed = observer.evaluate(
        audio: const MirrorAudioFrame(
          timestamp: Duration(seconds: 7),
          dbfs: -24.0,
          rms: 0.06,
          isQuiet: false,
          isVoiced: true,
          pitchHz: 175.0,
          medianPitchHz: 240.0,
          pitchDeltaPct: -27.0,
        ),
        face: face,
        repetitions: const [],
        latestCaption: 'testing voice drop',
        nextIndex: 2,
      );
      expect(obsSuppressed, isNull);
    });

    test('emits sustained quiet interval and repetition observations', () {
      final observer = LocalProsodyObserver(
        quietPauseTrigger: const Duration(milliseconds: 1000),
        cooldown: const Duration(seconds: 2),
      );
      const face = MirrorFaceTelemetry(timestamp: Duration.zero);

      // Active speech first
      observer.evaluate(
        audio: const MirrorAudioFrame(
          timestamp: Duration(seconds: 1),
          dbfs: -20.0,
          rms: 0.1,
          isQuiet: false,
          isVoiced: true,
          pitchHz: 210.0,
          medianPitchHz: 210.0,
          pitchDeltaPct: 0.0,
        ),
        face: face,
        repetitions: const [],
        latestCaption: '',
        nextIndex: 1,
      );

      // Start quiet pause at t=2s
      observer.evaluate(
        audio: const MirrorAudioFrame(
          timestamp: Duration(seconds: 2),
          dbfs: -52.0,
          rms: 0.002,
          isQuiet: true,
          isVoiced: false,
        ),
        face: face,
        repetitions: const [],
        latestCaption: '',
        nextIndex: 1,
      );

      // Still quiet at t=3.2s -> triggers quiet interval observation
      final quietObs = observer.evaluate(
        audio: const MirrorAudioFrame(
          timestamp: Duration(milliseconds: 3200),
          dbfs: -50.0,
          rms: 0.003,
          isQuiet: true,
          isVoiced: false,
        ),
        face: face,
        repetitions: const [],
        latestCaption: '',
        nextIndex: 1,
      );

      expect(quietObs, isNotNull);
      expect(quietObs!.kind, MirrorObservationKind.quietInterval);

      // After cooldown, triggers repetition observation
      final repObs = observer.evaluate(
        audio: const MirrorAudioFrame(
          timestamp: Duration(seconds: 6),
          dbfs: -22.0,
          rms: 0.08,
          isQuiet: false,
          isVoiced: true,
          pitchHz: 212.0,
          medianPitchHz: 210.0,
          pitchDeltaPct: 1.0,
        ),
        face: face,
        repetitions: const [MirrorRepetition(phrase: 'in the', count: 4)],
        latestCaption: 'in the session',
        nextIndex: 2,
      );

      expect(repObs, isNotNull);
      expect(repObs!.kind, MirrorObservationKind.repetition);
      expect(repObs.title, '"in the" × 4');
    });
  });

  group('Scientific honesty guardrails', () {
    test('translations never claim lie detection, polygraph, or clinical diagnosis',
        () {
      final allMaps = [
        MirrorEsTranslations.values,
        MirrorEnTranslations.values,
        MirrorFrTranslations.values,
        MirrorDeTranslations.values,
      ];
      final forbiddenClaims = RegExp(
        r'\b(lie detector|polygraph|deception score|truthfulness score|detector de mentiras|pol[íi]grafo|lügendetektor|d[ée]tecteur de mensonges)\b',
        caseSensitive: false,
      );

      for (final map in allMaps) {
        // Every locale must contain the explicit honest telemetry disclaimer
        // and head-turn caveat.
        expect(
          map[MirrorTranslationConstants.honestTelemetryNote],
          isNotNull,
        );
        expect(
          map[MirrorTranslationConstants.motionIncludesHeadTurns],
          isNotNull,
        );
        for (final entry in map.entries) {
          if (entry.key == MirrorTranslationConstants.honestTelemetryNote) {
            continue;
          }
          expect(
            forbiddenClaims.hasMatch(entry.value),
            isFalse,
            reason:
                'Forbidden pseudoscientific claim in ${entry.key}: ${entry.value}',
          );
        }
      }
    });
  });
}
