import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/error_handler.dart';

class GoogleSignInOutcome {
  final String? idToken;
  final bool isCancelled;

  const GoogleSignInOutcome._({
    required this.idToken,
    required this.isCancelled,
  });

  const GoogleSignInOutcome.success(String idToken)
    : this._(idToken: idToken, isCancelled: false);

  const GoogleSignInOutcome.cancelled()
    : this._(idToken: null, isCancelled: true);
}

class GoogleAuthService {
  static Future<void>? _initFuture;

  Future<void> _ensureInitialized() {
    _initFuture ??= _initialize().catchError((Object error, StackTrace stack) {
      _initFuture = null;
      Error.throwWithStackTrace(error, stack);
    });
    return _initFuture!;
  }

  Future<void> _initialize() async {
    final isIos = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    final clientId = isIos && AppConfig.googleIosClientId.isNotEmpty
        ? AppConfig.googleIosClientId
        : null;

    await GoogleSignIn.instance.initialize(
      clientId: clientId,
      serverClientId: AppConfig.googleServerClientId,
    );
  }

  Future<GoogleSignInOutcome> signInAndGetIdToken() async {
    try {
      await _ensureInitialized();

      final GoogleSignInAccount account = await GoogleSignIn.instance
          .authenticate(scopeHint: const ['email', 'profile']);

      final String? idToken = account.authentication.idToken;
      if (idToken == null || idToken.trim().isEmpty) {
        throw AppException(
          message:
              'Không nhận được mã xác thực từ Google. Vui lòng thử lại sau.',
        );
      }

      return GoogleSignInOutcome.success(idToken);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        if (_isConfigurationErrorMaskedAsCanceled(e.description)) {
          throw AppException(
            message:
                'Xác thực Google thất bại ([16] Account reauth failed). Vui lòng kiểm tra cấu hình Android OAuth Client ID (Package Name + SHA-1) trên Google Cloud Console.',
          );
        }
        return const GoogleSignInOutcome.cancelled();
      }
      throw AppException(message: _mapExceptionMessage(e));
    } on AppException {
      rethrow;
    } catch (_) {
      throw AppException(
        message: 'Không thể đăng nhập bằng Google. Vui lòng thử lại.',
      );
    }
  }

  Future<void> signOut() async {
    try {
      await _ensureInitialized();
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Ignore sign-out errors when SDK is unavailable or user was not signed in with Google
    }
  }

  bool _isConfigurationErrorMaskedAsCanceled(String? description) {
    if (description == null || description.trim().isEmpty) return false;
    final lower = description.toLowerCase();
    return lower.contains('reauth failed') ||
        lower.contains('[16]') ||
        lower.contains('28444') ||
        lower.contains('developer') ||
        lower.contains('configuration') ||
        lower.contains('sha-1');
  }

  String _mapExceptionMessage(GoogleSignInException e) {
    switch (e.code) {
      case GoogleSignInExceptionCode.interrupted:
        return 'Quá trình đăng nhập Google bị gián đoạn. Vui lòng thử lại.';
      case GoogleSignInExceptionCode.clientConfigurationError:
        return 'Cấu hình đăng nhập Google chưa hợp lệ trên thiết bị này.';
      case GoogleSignInExceptionCode.providerConfigurationError:
        return 'Dịch vụ Google trên thiết bị chưa sẵn sàng. Vui lòng kiểm tra Google Play Services.';
      case GoogleSignInExceptionCode.uiUnavailable:
        return 'Không thể hiển thị màn hình chọn tài khoản Google lúc này.';
      case GoogleSignInExceptionCode.userMismatch:
        return 'Tài khoản Google không khớp với phiên hiện tại. Vui lòng thử lại.';
      default:
        return 'Đăng nhập bằng Google thất bại. Vui lòng thử lại.';
    }
  }
}
