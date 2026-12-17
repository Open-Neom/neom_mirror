# neom_mirror

Standalone, multi-platform (**Mobile iOS/Android**, **Web WASM/JS**, and **Desktop macOS/Windows/Linux**) **Vocal & Presence Telemetry Mirror** module for the Open Neom ecosystem (`Cyberneom`, `Gigmeout`, `EMXI`, `Itzli`, etc.).

> **Scientific honesty:** `neom_mirror` measures objective acoustic, lexical, and visual motion signals strictly on-device for vocal coaching, breath/pause awareness, and communication self-review. It does **not** claim to detect lies, read hidden intent, or diagnose medical/psychological conditions.

## Features

- **Voice Pitch (`F0`) & Session Median**: 4th-order Butterworth bandpass (`70–3600 Hz`) + YIN fundamental frequency estimator (`pitch_detector_dart`), live `% vs median` delta, and running session median.
- **Audio Level (`dBFS`) & Quiet Intervals**: RMS level (`[-60, 0] dBFS`), 24-segment LED meter, and automatic detection of contiguous quiet intervals (`< -40 dBFS`, configurable) highlighted in amber on the bottom **SPEECH AUDIO** waveform timeline.
- **Live Captions & Repetition Tracker**: Built-in `MirrorSpeechCaptionProvider` (`speech_to_text`, graceful fallback on unsupported desktop OSes) with pluggable `MirrorCaptionProvider` interface (e.g. `sherpa_onnx`), detecting repeated bigrams and words (`"in the" × 4`).
- **Face & Micro-Motion Telemetry (`720 px reference`)**: Pure-Dart `MirrorVisualMotionAnalyzer` estimating inter-ocular tilt (`°`, explicitly noting `"Motion includes head turns"`) and mouth region velocity (`px/fr`), plus `MirrorVisualMotionAnalyzer.fromLandmarks(...)` and pluggable `MirrorFaceTracker` for ML Kit / MediaPipe adapters.
- **Prosodic Observations & Timeline Markers**: Offline deterministic `LocalProsodyObserver` emitting numbered markers (`01`, `02`, `03`...) with tap-to-inspect freeze view, plus pluggable `MirrorProsodyObserver` for optional SAIA / Gemini / `fllama` coaching.
- **Automatic host branding via `AppInUse`**: Resolves the active host app name and default session context automatically from `neom_core`'s `AppConfig.instance.appInUse` and `AppProperties.getAppName()` — zero hardcoded labels needed across apps.

## Integration in Any Open Neom App

1. Add `neom_mirror` to `pubspec.yaml` (and `pubspec_overrides.yaml` for local dev).
2. Register routes in `app_routes.dart`:
   ```dart
   ...MirrorRoutes.routes,
   ```
3. Spread translations in `app_{es,en,fr,de}_translations.dart`:
   ```dart
   ...MirrorEsTranslations.values,
   ```
4. Navigate directly — `AppInUse` and `AppProperties` are picked up automatically:
   ```dart
   Sint.toNamed(MirrorRoutes.mirror);
   ```
   Or embed `const NeomMirrorPage()` directly inside any tab or workspace panel (pass an optional `MirrorConfig` only if you want custom adapters or an `onSessionCompleted` callback).
