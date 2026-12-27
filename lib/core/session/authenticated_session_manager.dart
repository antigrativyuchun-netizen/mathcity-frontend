import '../../shared/models/student_model.dart';
import '../auth/auth_service.dart';
import '../network/api_client.dart';
import '../storage/storage_service.dart';
import 'guest_session_manager.dart';
import '../supabase/supabase_client_service.dart';
import '../widgets/neutral_age_check_dialog.dart';

/// Manages authenticated user sessions with full Supabase/backend persistence.
///
/// Always clears any active [GuestSessionManager] state when a real account
/// signs in so guest and authenticated data are strictly isolated.
class AuthenticatedSessionManager {
  AuthenticatedSessionManager._();

  static final AuthenticatedSessionManager instance =
      AuthenticatedSessionManager._();

  final AuthService _authService = AuthService();

  Future<bool> hasStoredSession() async =>
      AccountAccess.eligible && await StorageService.hasAuthToken();

  Future<void> startAccountServices({
    required bool profileCompleted,
    bool directOAuth = false,
  }) async {
    if (directOAuth) {
      AccountAccess.markDirectAuthenticated(profileCompleted: profileCompleted);
    } else {
      AccountAccess.authenticated(profileCompleted: profileCompleted);
    }
    if (!AccountAccess.signedIn || AccountAccess.profilePending) return;
    try {
      await SupabaseClientService.initializeIfConfigured();
      await SupabaseClientService.authorizeRealtime(ApiClient().authToken);
    } catch (_) {
      // Realtime is optional. Edge continues to verify all account requests.
    }
  }

  Future<void> activateAuthenticatedStudent(
    StudentModel student, {
    String? token,
    String? refreshToken,
  }) async {
    if (student.isGuest) return;
    GuestSessionManager.instance.endSession();
    ApiClient.setGuestMode(false);
    if (token != null && token.isNotEmpty) {
      ApiClient().setAuthToken(token);
      await StorageService.saveAuthToken(token);
    }
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await StorageService.saveRefreshToken(refreshToken);
    }
    await StorageService.saveCachedStudent(student.toJson());
    await startAccountServices(profileCompleted: student.profileCompleted);
  }

  Future<void> persistStudentSnapshot(StudentModel student) async {
    if (student.isGuest) return;
    await StorageService.saveCachedStudent(student.toJson());
  }

  Future<StudentModel?> loadValidCachedStudent() async {
    final cachedJson = await StorageService.getCachedStudent();
    if (cachedJson == null) return null;
    try {
      final student = StudentModel.fromJson(cachedJson);
      if (student.isGuest || student.id == 'local_guest') {
        await StorageService.clearCachedStudent();
        return null;
      }
      return student;
    } catch (_) {
      return null;
    }
  }

  Future<AuthResult> restoreSession() => _authService.restoreSession();

  Future<void> clearAuthenticatedSession() => _authService.signOut();
}
