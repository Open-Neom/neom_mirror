import 'package:neom_core/app_config.dart';
import 'package:neom_core/app_properties.dart';
import 'package:neom_core/utils/enums/app_in_use.dart';

/// Automatically derives host app branding and default telemetry context from
/// `neom_core`'s active [AppInUse] and [AppProperties], avoiding hardcoded app
/// names in every host application.
class MirrorAppProfile {
  const MirrorAppProfile({
    required this.appInUse,
    required this.appName,
    required this.sessionLabel,
    required this.contextTag,
  });

  final AppInUse appInUse;
  final String appName;
  final String sessionLabel;
  final String contextTag;

  static MirrorAppProfile resolve({
    AppInUse? appInUseOverride,
    String? sessionLabelOverride,
    String? contextTagOverride,
  }) {
    final activeApp = appInUseOverride ?? _safeActiveAppInUse();
    final matchesHost = appInUseOverride == null ||
        appInUseOverride == _safeActiveAppInUse();

    final resolvedName = _resolveAppName(activeApp, preferHostProps: matchesHost);
    final resolvedSession =
        (sessionLabelOverride != null && sessionLabelOverride.trim().isNotEmpty)
            ? sessionLabelOverride.trim()
            : defaultSessionLabelFor(activeApp);
    final resolvedContext =
        (contextTagOverride != null && contextTagOverride.trim().isNotEmpty)
            ? contextTagOverride.trim()
            : 'ON-DEVICE TELEMETRY';

    return MirrorAppProfile(
      appInUse: activeApp,
      appName: resolvedName,
      sessionLabel: resolvedSession,
      contextTag: resolvedContext,
    );
  }

  static AppInUse _safeActiveAppInUse() {
    try {
      return AppConfig.instance.appInUse;
    } catch (_) {
      return AppInUse.o;
    }
  }

  static String _resolveAppName(
    AppInUse app, {
    required bool preferHostProps,
  }) {
    if (preferHostProps) {
      try {
        final fromProps = AppProperties.getAppName().trim();
        if (fromProps.isNotEmpty) return fromProps.toUpperCase();
      } catch (_) {}
    }
    try {
      final fromSources = AppProperties.getAppSourceName(app).trim();
      if (fromSources.length > 1) return fromSources.toUpperCase();
    } catch (_) {}

    return switch (app) {
      AppInUse.c => 'CYBERNEOM',
      AppInUse.g => 'GIGMEOUT',
      AppInUse.e => 'EMXI',
      AppInUse.i => 'ITZLI',
      AppInUse.b => 'BLUP',
      AppInUse.a => 'ADMINEOM',
      AppInUse.o => 'OPEN NEOM',
      _ => app.name.toUpperCase(),
    };
  }

  static String defaultSessionLabelFor(AppInUse app) => switch (app) {
        AppInUse.g => 'VOCAL & STAGE CHECK',
        AppInUse.e => 'LECTURA EN VOZ ALTA',
        AppInUse.i => 'PRESENCIA & VOZ',
        _ => 'VOCAL & PRESENCE',
      };
}
