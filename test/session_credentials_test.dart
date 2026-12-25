import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/storage/storage_service.dart';
import 'package:mathcity_ai/core/supabase/supabase_client_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const storage = SecureSupabaseLocalStorage();
  const secure = FlutterSecureStorage();
  const legacy = {
    'auth_token': 'example-access',
    'refresh_token': 'example-refresh',
    'supabase_auth_session_v1': 'example-session',
  };

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('native app and SDK sessions never mirror secrets in preferences',
      () async {
    await StorageService.saveAuthToken('new-access');
    await StorageService.saveRefreshToken('new-refresh');
    await storage.persistSession('new-session');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys().map(prefs.get).whereType<String>(), isEmpty);
    expect(await StorageService.getAuthToken(), 'new-access');
    expect(await StorageService.getRefreshToken(), 'new-refresh');
    expect(await storage.accessToken(), 'new-session');
    await StorageService.clear();
    expect(await secure.readAll(), isEmpty);
    expect(await storage.hasAccessToken(), isFalse);
  });

  test('migrates pre-upgrade plaintext and duplicate native credentials',
      () async {
    SharedPreferences.setMockInitialValues({...legacy});
    FlutterSecureStorage.setMockInitialValues({'auth_token': 'example-access'});
    await storage.initialize();
    final prefs = await SharedPreferences.getInstance();
    for (final entry in legacy.entries) {
      expect(prefs.containsKey(entry.key), isFalse);
      expect(await secure.read(key: entry.key), entry.value);
    }
    expect(await StorageService.getRefreshToken(), 'example-refresh');
    expect(await storage.accessToken(), 'example-session');
  });

  test('conflicting legacy copies and orphaned vault entries fail closed',
      () async {
    SharedPreferences.setMockInitialValues({'auth_token': 'older-access'});
    FlutterSecureStorage.setMockInitialValues({...legacy});
    await storage.initialize();
    expect(await StorageService.getAuthToken(), isNull);
    expect(await storage.hasAccessToken(), isFalse);
    expect(await StorageService.getRefreshToken(), isNull);
  });

  test('logout wins over pending rotation and stale copies on disk', () async {
    await Future.wait([
      StorageService.saveAuthToken('rotated'),
      StorageService.saveRefreshToken('rotated-refresh'),
      storage.persistSession('rotated-session'),
      StorageService.clearAuthToken(),
      storage.removePersistedSession(),
    ]);
    expect(await secure.readAll(), isEmpty);
    final prefs = await SharedPreferences.getInstance();
    for (final entry in legacy.entries) {
      await prefs.setString(entry.key, entry.value);
      await secure.write(key: entry.key, value: entry.value);
    }
    await storage.initialize();
    expect(await StorageService.getAuthToken(), isNull);
    expect(await StorageService.getRefreshToken(), isNull);
    expect(await storage.hasAccessToken(), isFalse);
    expect(prefs.getKeys().map(prefs.get).whereType<String>(), isEmpty);
  });
}
