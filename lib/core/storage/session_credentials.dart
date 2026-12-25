import 'package:flutter/foundation.dart';
import '../config/app_config.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Serializes migration, token rotation and logout for both session clients.
/// On native platforms preferences hold only a per-install presence flag.
/// An orphaned Keychain entry (e.g. following reinstall) cannot sign a user in.
enum SessionCredential {
  access('auth_token'),
  refresh('refresh_token'),
  supabase('supabase_auth_session_v1');

  const SessionCredential(this._name);

  final String _name;
  String get _key => '${AppConfig.storageScope}$_name';
  String get _present => 'native_session_v1_$_key';
  static const _vault = FlutterSecureStorage();
  static Future<void>? _pending;

  static Future<T> _serialize<T>(Future<T> Function() operation) {
    final result = (_pending ?? Future<void>.value()).then((_) => operation());
    // The caller receives write failures. Keep subsequent logout operations
    // runnable even when a secure-storage provider becomes unavailable.
    final tail = result.then<void>((_) => null, onError: (Object error) {
      debugPrint('[Session] Storage operation failed: ${error.runtimeType}');
    });
    _pending = tail;
    tail.whenComplete(() {
      if (identical(_pending, tail)) _pending = null;
    });
    return result;
  }

  static Future<void> migrateLegacySessions() async {
    if (kIsWeb) return;
    final prefs = await SharedPreferences.getInstance();
    for (final credential in values) {
      if (prefs.containsKey(credential._key)) await credential.read();
    }
  }

  Future<String?> read() => _serialize(() async {
        final prefs = await SharedPreferences.getInstance();
        final legacy = prefs.getString(_key);
        if (kIsWeb) return legacy;
        final present = prefs.getBool(_present);
        if (present == null && legacy == null) return null;
        try {
          if (present != null) {
            if (legacy != null) await prefs.remove(_key);
            return present ? await _vault.read(key: _key) : null;
          }
          // Old releases mirrored native credentials in preferences. Never
          // choose between two conflicting identities on upgrade.
          final secure = await _vault.read(key: _key);
          if (legacy == null ||
              legacy.trim().isEmpty ||
              (secure != null && secure != legacy)) {
            await _invalidate(prefs);
            await _vault.delete(key: _key);
            return null;
          }
          await _saveNative(prefs, legacy);
          return legacy;
        } catch (error) {
          if (legacy != null) await _invalidate(prefs);
          debugPrint('[Session] Credentials unavailable: ${error.runtimeType}');
          return null;
        }
      });

  Future<void> _invalidate(SharedPreferences prefs) async {
    if (!await prefs.setBool(_present, false)) {
      throw StateError('Could not invalidate stored session');
    }
    if (prefs.containsKey(_key) && !await prefs.remove(_key)) {
      throw StateError('Could not remove legacy session');
    }
  }

  Future<void> _saveNative(SharedPreferences prefs, String value) async {
    await _invalidate(prefs);
    await _vault.write(key: _key, value: value);
    if (!await prefs.setBool(_present, true)) {
      await _vault.delete(key: _key);
      throw StateError('Could not persist session state');
    }
  }

  Future<void> save(String value) => _serialize(() async {
        final prefs = await SharedPreferences.getInstance();
        if (kIsWeb) {
          if (!await prefs.setString(_key, value)) {
            throw StateError('Could not persist browser session');
          }
        } else {
          await _saveNative(prefs, value);
        }
      });

  Future<void> remove() => _serialize(() async {
        final prefs = await SharedPreferences.getInstance();
        if (kIsWeb) {
          await prefs.remove(_key);
          return;
        }
        await _invalidate(prefs);
        try {
          await _vault.delete(key: _key);
        } catch (error) {
          // The disabled flag prevents later use even if deletion failed.
          debugPrint('[Session] Vault deletion failed: ${error.runtimeType}');
        }
      });
}
