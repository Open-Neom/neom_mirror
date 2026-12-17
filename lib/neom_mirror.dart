library;

// Routes
export 'mirror_routes.dart';

// Domain models
export 'domain/models/mirror_audio_frame.dart';
export 'domain/models/mirror_config.dart';
export 'domain/models/mirror_face_telemetry.dart';
export 'domain/models/mirror_observation.dart';
export 'domain/models/mirror_repetition.dart';
export 'domain/models/mirror_session_summary.dart';

// Pluggable domain interfaces
export 'domain/use_cases/mirror_audio_capture.dart';
export 'domain/use_cases/mirror_caption_provider.dart';
export 'domain/use_cases/mirror_face_tracker.dart';
export 'domain/use_cases/mirror_prosody_observer.dart';

// Pure-Dart engines
export 'engine/local_prosody_observer.dart';
export 'engine/mirror_audio_analyzer.dart';
export 'engine/mirror_lexical_analyzer.dart';
export 'engine/mirror_visual_motion_analyzer.dart';

// Default platform adapters
export 'data/implementations/mirror_speech_caption_provider.dart';

// Translations
export 'data/translations/mirror_de_translations.dart';
export 'data/translations/mirror_en_translations.dart';
export 'data/translations/mirror_es_translations.dart';
export 'data/translations/mirror_fr_translations.dart';
export 'utils/constants/mirror_translation_constants.dart';
export 'utils/mirror_app_profile.dart';

// UI
export 'ui/mirror_theme.dart';
export 'ui/neom_mirror_controller.dart';
export 'ui/neom_mirror_page.dart';
export 'ui/widgets/mirror_telemetry_panel.dart';
export 'ui/widgets/mirror_timeline_bar.dart';
export 'ui/widgets/mirror_video_stage.dart';
