import '../../shared/models/student_model.dart';
import '../auth/auth_service.dart';
import '../network/api_client.dart';
import '../storage/storage_service.dart';
import 'guest_session_manager.dart';

/// Manages authenticated user sessions with full Supabase/backend persistence.
///
/// Always clears any active [GuestSessionManager] state when a real account
/// signs in so guest and authenticated data are strictly isolated.
class AuthenticatedSessionManager {
  AuthenticatedSessionManager._();

  static final AuthenticatedSessionManager instance =
      AuthenticatedSessionManager._();

  final AuthService _authService = AuthService();

  Future<bool> hasStoredSession() => StorageService.hasAuthToken();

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

  Future<void> clearAuthenticatedSession() async {
    await _authService.signOut();
    ApiClient().clearAuthToken();
    await StorageService.clearCachedStudent();
    await StorageService.clearAuthToken();
  }
}
