import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neom_core/app_config.dart';
import 'package:neom_core/app_properties.dart';
import 'package:neom_core/utils/enums/app_in_use.dart';
import 'package:neom_mirror/neom_mirror.dart';
import 'package:sint/sint.dart';

class _FakeAudioCapture implements MirrorAudioCapture {
  bool _active = false;

  @override
  bool get isActive => _active;

  @override
  int get sampleRate => 16000;

  @override
  Future<int> start(void Function(Uint8List monoPcm16) onMonoPcm16) async {
    _active = true;
    return 16000;
  }

  @override
  Future<void> stop() async {
    _active = false;
  }

  @override
  Future<void> dispose() async {
    _active = false;
  }
}

class _FakeCaptionProvider implements MirrorCaptionProvider {
  @override
  bool get isListening => false;

  @override
  bool get isSupported => false;

  @override
  Future<bool> initialize() async => false;

  @override
  Future<void> start({
    required String localeId,
    required void Function(String partialOrFinalText, {required bool isFinal})
        onResult,
  }) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

class _TestTranslations extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {
        'es_MX': MirrorEsTranslations.values,
        'en_US': MirrorEnTranslations.values,
      };
}

Uint8List _sinePcm16(double freqHz, double durationSec, {double amp = 0.2}) {
  const sr = 16000;
  final n = (sr * durationSec).round();
  final data = ByteData(n * 2);
  for (var i = 0; i < n; i++) {
    final s = (amp * math.sin(2.0 * math.pi * freqHz * i / sr) * 32767.0).round();
    data.setInt16(i * 2, s, Endian.little);
  }
  return data.buffer.asUint8List();
}

void main() {
  setUp(() {
    Sint.testMode = true;
  });

  tearDown(() {
    AppConfig.instance.appInUse = AppInUse.o;
    AppProperties.appProperties = <String, dynamic>{};
    Sint.reset();
  });

  Widget buildApp({required MirrorConfig config, required String tag}) {
    return SintMaterialApp(
      translations: _TestTranslations(),
      locale: const Locale('es', 'MX'),
      fallbackLocale: const Locale('en', 'US'),
      home: NeomMirrorPage(config: config, controllerTag: tag),
    );
  }

  testWidgets('renders wide Desktop/Web layout cleanly and updates telemetry',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    AppConfig.instance.appInUse = AppInUse.c;
    AppProperties.appProperties = {'appName': 'Cyberneom'};

    MirrorSessionSummary? capturedSummary;
    final config = MirrorConfig(
      enableCameraByDefault: false,
      audioCapture: _FakeAudioCapture(),
      captionProvider: _FakeCaptionProvider(),
      onSessionCompleted: (s) => capturedSummary = s,
    );

    await tester.pumpWidget(buildApp(config: config, tag: 'wide'));
    await tester.pumpAndSettle();

    expect(find.text('NEOM MIRROR'), findsOneWidget);
    expect(find.text('TONO VOCAL'), findsOneWidget);
    expect(find.text('NIVEL DE AUDIO'), findsOneWidget);
    expect(find.text('SEGUIMIENTO FACIAL'), findsOneWidget);
    expect(find.text('AUDIO DE VOZ'), findsOneWidget);

    final controller = Sint.find<NeomMirrorController>(tag: 'wide');
    await controller.startSession();
    await controller.ingestPcm16(_sinePcm16(220.0, 0.5));
    controller.ingestCaption(
      'en la práctica en la calma en la respiración en la voz',
      isFinal: true,
    );
    controller.ingestFaceTelemetry(
      const MirrorFaceTelemetry(
        timestamp: Duration(milliseconds: 500),
        hasFace: true,
        eyeTiltDeg: -3.0,
        mouthVelocityPxPerFrame: 0.4,
        mouthOpenRatio: 0.35,
      ),
    );
    await tester.pump();

    expect(find.textContaining('Hz'), findsWidgets);
    expect(find.textContaining('dBFS'), findsWidgets);
    expect(find.text('-3°'), findsOneWidget);
    expect(find.text('0.4 px/fr'), findsOneWidget);
    expect(find.textContaining('en la'), findsWidgets);

    await controller.stopSession();
    await tester.pump();

    expect(capturedSummary, isNotNull);
    expect(capturedSummary!.appInUse, AppInUse.c);
    expect(capturedSummary!.appName, 'CYBERNEOM');
    expect(capturedSummary!.topRepetitions.first.phrase, 'en la');
    expect(capturedSummary!.topRepetitions.first.count, 4);
  });

  testWidgets('renders compact Mobile layout (390x844) without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    AppConfig.instance.appInUse = AppInUse.g;
    final config = MirrorConfig(
      enableCameraByDefault: false,
      audioCapture: _FakeAudioCapture(),
      captionProvider: _FakeCaptionProvider(),
    );

    await tester.pumpWidget(buildApp(config: config, tag: 'mobile'));
    await tester.pumpAndSettle();

    final controller = Sint.find<NeomMirrorController>(tag: 'mobile');
    expect(controller.appProfile.appInUse, AppInUse.g);
    expect(controller.appProfile.appName, 'GIGMEOUT');
    expect(controller.appProfile.sessionLabel, 'VOCAL & STAGE CHECK');
    expect(find.text('NEOM MIRROR'), findsOneWidget);
    expect(find.text('AUDIO DE VOZ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('supports selecting observation marker and resuming live view',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final config = MirrorConfig(
      enableCameraByDefault: false,
      audioCapture: _FakeAudioCapture(),
      captionProvider: _FakeCaptionProvider(),
    );

    await tester.pumpWidget(buildApp(config: config, tag: 'freeze'));
    await tester.pumpAndSettle();

    final controller = Sint.find<NeomMirrorController>(tag: 'freeze');
    await controller.startSession();
    // Establish baseline 240 Hz then drop to 180 Hz to trigger pitch shift observation
    await controller.ingestPcm16(_sinePcm16(240.0, 1.0));
    await controller.ingestPcm16(_sinePcm16(180.0, 0.5));
    await tester.pump();

    expect(controller.observations, isNotEmpty);

    controller.selectObservation(0);
    await tester.pump();

    expect(find.textContaining('CUADRO CONGELADO'), findsOneWidget);
    expect(find.text('Volver a vivo'), findsOneWidget);

    await tester.tap(find.text('Volver a vivo'));
    await tester.pump();

    expect(controller.isInspectingMarker, isFalse);
    await controller.stopSession();
  });
}
