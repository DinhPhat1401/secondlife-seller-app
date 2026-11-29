import 'package:dio/dio.dart';
import '../../../core/network/error_handler.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../domain/user_model.dart';
import 'google_auth_service.dart';

class AuthRepository {
  final ApiClient client;
  final SecureStorageService storage;
  final GoogleAuthService _googleAuthService;

  AuthRepository({
    required this.client,
    required this.storage,
    GoogleAuthService? googleAuthService,
  }) : _googleAuthService = googleAuthService ?? GoogleAuthService();

  Future<UserModel> login({
    required String email,
    required String password,
    required bool acceptTerms,
    required String acceptedPolicyVersionId,
  }) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.login,
      data: {
        'email': email.trim().toLowerCase(),
        'password': password,
        'acceptTerms': acceptTerms,
        'acceptedPolicyVersionId': acceptedPolicyVersionId,
        'acceptanceSource': 'MOBILE_SELLER',
      },
    );

    final data = response.data;
    if (data == null) {
      throw Exception('Không nhận được dữ liệu xác thực từ máy chủ');
    }

    final accessToken = data['accessToken'] as String?;
    final refreshToken = data['refreshToken'] as String?;

    if (accessToken == null) {
      throw Exception('Thiếu access token trong phản hồi');
    }

    await storage.saveTokens(
      accessToken: accessToken,
      refreshToken: refreshToken,
    );

    final user = UserModel.fromJson(data);
    await storage.saveUser(user.toJson());

    return user;
  }

  Future<UserModel> loginWithGoogle({
    required String idToken,
    required bool acceptTerms,
    required String acceptedPolicyVersionId,
  }) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.googleLogin,
      data: {
        'idToken': idToken,
        'acceptTerms': acceptTerms,
        'acceptedPolicyVersionId': acceptedPolicyVersionId,
        'acceptanceSource': 'MOBILE_SELLER',
      },
    );

    final data = response.data;
    if (data == null) {
      throw Exception('Không nhận được dữ liệu xác thực từ máy chủ');
    }

    final accessToken = data['accessToken'] as String?;
    final refreshToken = data['refreshToken'] as String?;

    if (accessToken == null) {
      throw Exception('Thiếu access token trong phản hồi');
    }

    await storage.saveTokens(
      accessToken: accessToken,
      refreshToken: refreshToken,
    );

    final user = UserModel.fromJson(data);
    await storage.saveUser(user.toJson());

    return user;
  }

  Future<UserModel> register({
    required String email,
    required String password,
    required String fullName,
    String? phone,
    String? gender,
    required bool acceptTerms,
    required String acceptedPolicyVersionId,
  }) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.register,
      data: {
        'email': email.trim().toLowerCase(),
        'password': password,
        'fullName': fullName.trim(),
        if (phone != null && phone.isNotEmpty) 'phone': phone.trim(),
        if (gender != null && gender.isNotEmpty) 'gender': gender,
        'acceptTerms': acceptTerms,
        'acceptedPolicyVersionId': acceptedPolicyVersionId,
        'acceptanceSource': 'MOBILE_SELLER',
      },
    );

    final data = response.data;
    if (data == null) {
      throw Exception('Đăng ký không thành công');
    }

    final accessToken = data['accessToken'] as String?;
    final refreshToken = data['refreshToken'] as String?;

    if (accessToken != null) {
      await storage.saveTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
      );
    }

    final user = UserModel.fromJson(data);
    await storage.saveUser(user.toJson());

    return user;
  }

  Future<void> sendEmailVerification(String email) async {
    await client.post(
      ApiEndpoints.sendEmailVerification,
      data: {'email': email.trim().toLowerCase()},
    );
  }

  Future<void> confirmEmailVerification({
    required String email,
    required String otp,
  }) async {
    await client.post(
      ApiEndpoints.confirmEmailVerification,
      data: {'email': email.trim().toLowerCase(), 'otp': otp.trim()},
    );
  }

  Future<void> requestPasswordReset(String email) async {
    await client.post(
      ApiEndpoints.forgotPassword,
      data: {'email': email.trim().toLowerCase()},
    );
  }

  Future<void> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
    required String confirmPassword,
  }) async {
    await client.post(
      ApiEndpoints.resetPassword,
      data: {
        'email': email.trim().toLowerCase(),
        'otp': otp.trim(),
        'newPassword': newPassword,
        'confirmPassword': confirmPassword,
      },
    );
  }

  Future<UserModel?> getCurrentUser() async {
    var token = await storage.getAccessToken();
    if (token == null || token.isEmpty) {
      final refreshToken = await storage.getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) return null;
      try {
        token = await client.refreshAccessToken();
      } on DioException catch (e) {
        final code = e.response?.statusCode;
        final temporaryFailure =
            code == null || code == 408 || code == 429 || code >= 500;
        if (temporaryFailure && await storage.getRefreshToken() != null) {
          final cachedUser = await storage.getUser();
          if (cachedUser != null) {
            final restored = UserModel.fromJson(cachedUser);
            if (restored.id.isNotEmpty || restored.email.isNotEmpty) {
              return restored;
            }
          }
        }
        throw AppException.fromDio(e);
      }
      if (token == null || token.isEmpty) return null;
    }

    try {
      final response = await client.get<Map<String, dynamic>>(
        ApiEndpoints.userMe,
      );
      if (response.data != null) {
        final user = UserModel.fromJson(response.data!);
        if (user.id.isNotEmpty || user.email.isNotEmpty) {
          await storage.saveUser(user.toJson());
          return user;
        }
      }
    } on AppException catch (error) {
      final code = error.statusCode;
      final temporaryFailure =
          code == null || code == 408 || code == 429 || code >= 500;
      // Recheck storage: a rejected refresh may already have cleared auth.
      if (temporaryFailure &&
          (await storage.getAccessToken() != null ||
              await storage.getRefreshToken() != null)) {
        final cachedUser = await storage.getUser();
        if (cachedUser != null) {
          final restored = UserModel.fromJson(cachedUser);
          if (restored.id.isNotEmpty || restored.email.isNotEmpty) {
            return restored;
          }
        }
      }
      rethrow;
    }
    return null;
  }

  Future<void> logout() async {
    try {
      final refreshToken = await storage.getRefreshToken();
      if (refreshToken != null) {
        await client.post(
          ApiEndpoints.logout,
          data: {'refreshToken': refreshToken},
        );
      }
    } catch (_) {
      // Ignore network errors on logout
    } finally {
      await storage.clearAuth();
      try {
        await _googleAuthService.signOut();
      } catch (_) {
        // Ignore Google sign-out errors
      }
    }
  }
}
