import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:mathcity_google_web/mathcity_google_web.dart' as web_plugin;

export 'google_sign_in_button_stub.dart' show GoogleSignInButton;

/// Only mount GIS and accept its account events after a successful age check.
/// Closing the modal also disarms late events from a cancelled OAuth flow.
Future<GoogleSignInAccount?> pickGoogleAccount(
  BuildContext context,
  GoogleSignIn google,
) async {
  final plugin = GoogleSignInPlatform.instance;
  if (plugin is! web_plugin.GoogleSignInPlugin || !context.mounted) {
    return null;
  }
  StreamSubscription<GoogleSignInAccount?>? subscription;
  try {
    return await showDialog<GoogleSignInAccount>(
      context: context,
      builder: (dialog) {
        subscription ??= google.onCurrentUserChanged.listen((account) {
          if (account != null && dialog.mounted &&
              ModalRoute.of(dialog)?.isCurrent == true) {
            Navigator.pop(dialog, account);
          }
        });
        return AlertDialog(
          title: const Text('Google orqali kirish'),
          content: SizedBox(
            width: 300,
            height: 52,
            child: plugin.renderButton(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Bekor qilish'),
            ),
          ],
        );
      },
    );
  } finally {
    await subscription?.cancel();
  }
}
