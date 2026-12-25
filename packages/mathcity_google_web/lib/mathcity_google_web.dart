import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:google_sign_in_web/google_sign_in_web.dart';

export 'package:google_sign_in_web/google_sign_in_web.dart' show GoogleSignInPlugin;

/// The upstream plugin constructor immediately downloads the GIS script.
/// Flutter selects this direct implementation instead of the transitive one.
class DeferredGoogleSignIn {
  static void registerWith(Registrar registrar) {}

  static GoogleSignInPlugin? _plugin;
  static void activate() {
    GoogleSignInPlatform.instance = _plugin ??= GoogleSignInPlugin();
  }
}
