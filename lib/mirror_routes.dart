import 'package:sint/sint.dart';

import 'ui/neom_mirror_page.dart';

/// SINT routes exposed by `neom_mirror` for plug-and-play registration in any
/// Open Neom host app (Cyberneom, Gigmeout, EMXI, Itzli, etc.).
class MirrorRoutes {
  MirrorRoutes._();

  static const String mirror = '/mirror';

  static final List<SintPage<dynamic>> routes = [
    SintPage(
      name: mirror,
      page: () => const NeomMirrorPage(),
      transition: Transition.fadeIn,
    ),
  ];
}
