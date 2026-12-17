import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/media_repository.dart';
import '../data/onboarding_repository.dart';
import '../domain/seller_onboarding_model.dart';
import '../domain/seller_verification_model.dart';

final mediaRepositoryProvider = Provider<MediaRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return MediaRepository(client: client);
});

final onboardingRepositoryProvider = Provider<OnboardingRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return OnboardingRepository(client: client);
});

class OnboardingFlowState {
  final bool isLoading;
  final String? errorMessage;
  final String? progressMessage;
  final SellerOnboardingModel? onboarding;
  final SellerOnboardingEmailOtpModel? emailOtpInfo;
  final SellerVerificationModel? verification;
  final int step; // 0: Shop Info, 1: Email OTP, 2: eKYC Capture, 3: Status View

  const OnboardingFlowState({
    this.isLoading = false,
    this.errorMessage,
    this.progressMessage,
    this.onboarding,
    this.emailOtpInfo,
    this.verification,
    this.step = 0,
  });

  OnboardingFlowState copyWith({
    bool? isLoading,
    String? errorMessage,
    String? progressMessage,
    SellerOnboardingModel? onboarding,
    SellerOnboardingEmailOtpModel? emailOtpInfo,
    SellerVerificationModel? verification,
    bool clearOnboarding = false,
    bool clearVerification = false,
    int? step,
  }) {
    return OnboardingFlowState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      progressMessage: progressMessage,
      onboarding: clearOnboarding ? null : onboarding ?? this.onboarding,
      emailOtpInfo: emailOtpInfo ?? this.emailOtpInfo,
      verification: clearVerification
          ? null
          : verification ?? this.verification,
      step: step ?? this.step,
    );
  }
}

class OnboardingNotifier extends Notifier<OnboardingFlowState> {
  @override
  OnboardingFlowState build() {
    Future.microtask(() => loadState());
    return const OnboardingFlowState(isLoading: true);
  }

  OnboardingRepository get _repo => ref.read(onboardingRepositoryProvider);
  MediaRepository get _mediaRepo => ref.read(mediaRepositoryProvider);

  Future<void> loadState() async {
    state = state.copyWith(
      isLoading: true,
      errorMessage: null,
      progressMessage: 'Kiểm tra điều kiện xác thực...',
    );
    try {
      final onboarding = await _repo.getOnboardingInfo();
      final verification = await _repo.getMyVerification();

      int initialStep = 0;
      if (verification != null &&
          verification.status != VerificationStatus.unknown) {
        initialStep = 3; // View status
      } else if (onboarding.canStartEkyc && onboarding.emailVerified) {
        initialStep = 2; // eKYC step
      } else if (onboarding.nextStep == 'EMAIL_VERIFICATION') {
        initialStep = 1; // Email OTP step
      } else {
        initialStep = 0; // Shop information step
      }

      state = state.copyWith(
        isLoading: false,
        progressMessage: null,
        onboarding: onboarding,
        verification: verification,
        clearVerification: verification == null,
        step: initialStep,
      );
      if (verification?.status == VerificationStatus.approved &&
          ref.read(authNotifierProvider).user?.isSeller != true) {
        await ref.read(authNotifierProvider.notifier).refreshUserSilently();
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        progressMessage: null,
        errorMessage: e.toString(),
      );
    }
  }

  Future<bool> saveShopInfo({
    required String shopName,
    required String email,
    required String phone,
    required PickupAddressModel pickupAddress,
  }) async {
    state = state.copyWith(
      isLoading: true,
      errorMessage: null,
      progressMessage: 'Kiểm tra điều kiện xác thực...',
    );
    try {
      final updated = await _repo.updateShopInfo(
        shopName: shopName,
        email: email,
        phone: phone,
        pickupAddress: pickupAddress,
      );

      final nextStep = updated.canStartEkyc && updated.emailVerified ? 2 : 1;
      SellerOnboardingEmailOtpModel? emailOtpInfo;
      if (!updated.emailVerified) {
        emailOtpInfo = await _repo.sendShopEmailOtp();
      }
      state = state.copyWith(
        isLoading: false,
        onboarding: updated,
        emailOtpInfo: emailOtpInfo,
        step: nextStep,
      );
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> verifyShopOtp(String otp) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final success = await _repo.verifyShopEmailOtp(otp);
      if (success) {
        final updated = await _repo.getOnboardingInfo();
        if (!updated.emailVerified || !updated.canStartEkyc) {
          state = state.copyWith(
            isLoading: false,
            onboarding: updated,
            step: updated.nextStep == 'SHOP_INFORMATION' ? 0 : 1,
            errorMessage:
                'Backend chưa cho phép bắt đầu eKYC. Vui lòng kiểm tra lại thông tin onboarding.',
          );
          return false;
        }
        state = state.copyWith(
          isLoading: false,
          progressMessage: null,
          onboarding: updated,
          step: 2, // Proceed to eKYC
        );
        return true;
      }
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Mã xác thực không hợp lệ',
      );
      return false;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<SellerOnboardingEmailOtpModel> resendShopEmailOtp() async {
    final otpInfo = await _repo.sendShopEmailOtp();
    state = state.copyWith(emailOtpInfo: otpInfo, errorMessage: null);
    return otpInfo;
  }

  Future<bool> submitEkyc({
    required String documentNumber,
    required File frontImage,
    required File backImage,
    required File selfieImage,
  }) async {
    state = state.copyWith(
      isLoading: true,
      errorMessage: null,
      progressMessage: 'Kiểm tra điều kiện xác thực...',
    );
    final previousVerificationId = state.verification?.id;
    var requestSent = false;
    try {
      final onboarding = await _repo.getOnboardingInfo();
      if (!onboarding.emailVerified || !onboarding.canStartEkyc) {
        state = state.copyWith(
          isLoading: false,
          onboarding: onboarding,
          errorMessage:
              'Bạn cần hoàn tất xác nhận thông tin shop trước khi gửi eKYC.',
        );
        return false;
      }

      final current = await _repo.getMyVerification();
      if (current != null &&
          current.status != VerificationStatus.unknown &&
          current.status != VerificationStatus.rejected) {
        state = state.copyWith(
          isLoading: false,
          progressMessage: null,
          verification: current,
          step: 3,
        );
        return false;
      }

      state = state.copyWith(progressMessage: 'Đang tải ảnh CCCD mặt trước...');
      final frontUrl = await _mediaRepo.uploadImage(frontImage);
      state = state.copyWith(progressMessage: 'Đang tải ảnh CCCD mặt sau...');
      final backUrl = await _mediaRepo.uploadImage(backImage);
      state = state.copyWith(progressMessage: 'Đang tải ảnh chân dung...');
      final selfieUrl = await _mediaRepo.uploadImage(selfieImage);

      state = state.copyWith(progressMessage: 'Đang gửi yêu cầu xác thực...');
      requestSent = true;
      final result = await _repo.submitVerification(
        documentNumber: documentNumber,
        documentFrontUrl: frontUrl,
        documentBackUrl: backUrl,
        selfieUrl: selfieUrl,
      );

      // 3. Update state
      state = state.copyWith(
        isLoading: false,
        progressMessage: null,
        verification: result,
        step: 3, // Status View
      );

      await _removeTemporaryImages([frontImage, backImage, selfieImage]);

      // 4. When auto-approved, BE elevates role to SELLER and intentionally
      // bumps tokenVersion + revokes the old BUYER session. Do NOT call
      // refreshUserSilently() here or the revoked token will trigger 401 ->
      // onSessionExpired and kick the user off EkycStatusView before they see
      // the approval confirmation.
      if (result.status != VerificationStatus.approved) {
        await ref.read(authNotifierProvider.notifier).refreshUserSilently();
      }
      return true;
    } catch (e) {
      if (requestSent) {
        try {
          final latest = await _repo.getMyVerification();
          if (latest != null &&
              latest.id != previousVerificationId &&
              latest.status != VerificationStatus.rejected) {
            state = state.copyWith(
              isLoading: false,
              verification: latest,
              step: 3,
            );
            await _removeTemporaryImages([frontImage, backImage, selfieImage]);
            if (latest.status != VerificationStatus.approved) {
              await ref
                  .read(authNotifierProvider.notifier)
                  .refreshUserSilently();
            }
            return true;
          }
        } catch (_) {
          // Keep the selected images and surface the original network error.
        }
      }
      state = state.copyWith(
        isLoading: false,
        progressMessage: null,
        errorMessage: e.toString(),
      );
      return false;
    }
  }

  Future<bool> resubmitEkyc({
    required String verificationId,
    File? frontImage,
    File? backImage,
    File? selfieImage,
  }) async {
    state = state.copyWith(
      isLoading: true,
      errorMessage: null,
      progressMessage: 'Kiểm tra trạng thái hồ sơ...',
    );
    final previous = state.verification;
    var requestSent = false;
    try {
      final current = await _repo.getMyVerification();
      final canResubmit =
          current?.status == VerificationStatus.resubmitRequired;
      if (current == null || current.id != verificationId || !canResubmit) {
        state = state.copyWith(
          isLoading: false,
          progressMessage: null,
          verification: current,
          step: 3,
          errorMessage:
              'Hồ sơ không còn ở trạng thái có thể nộp lại. Vui lòng tải lại trạng thái.',
        );
        return false;
      }

      state = state.copyWith(progressMessage: 'Đang tải ảnh cần cập nhật...');
      final frontUrl = frontImage != null
          ? await _mediaRepo.uploadImage(frontImage)
          : current.documentFrontUrl;
      final backUrl = backImage != null
          ? await _mediaRepo.uploadImage(backImage)
          : current.documentBackUrl;
      final selfieUrl = selfieImage != null
          ? await _mediaRepo.uploadImage(selfieImage)
          : current.selfieUrl;
      if (frontUrl.isEmpty ||
          backUrl.isEmpty ||
          selfieUrl == null ||
          selfieUrl.isEmpty) {
        state = state.copyWith(
          isLoading: false,
          progressMessage: null,
          errorMessage: 'Hồ sơ chưa có đủ ba ảnh xác thực.',
        );
        return false;
      }

      state = state.copyWith(progressMessage: 'Đang gửi yêu cầu nộp lại...');
      requestSent = true;
      final result = await _repo.resubmitVerification(
        verificationId: verificationId,
        documentFrontUrl: frontUrl,
        documentBackUrl: backUrl,
        selfieUrl: selfieUrl,
      );

      state = state.copyWith(
        isLoading: false,
        progressMessage: null,
        verification: result,
        step: 3,
      );

      await _removeTemporaryImages([frontImage, backImage, selfieImage]);

      if (result.status != VerificationStatus.approved) {
        await ref.read(authNotifierProvider.notifier).refreshUserSilently();
      }
      return true;
    } catch (e) {
      if (requestSent) {
        try {
          final latest = await _repo.getMyVerification();
          if (latest != null &&
              latest.id == verificationId &&
              (latest.status != VerificationStatus.resubmitRequired ||
                  latest.resubmissionCount >
                      (previous?.resubmissionCount ?? 0))) {
            state = state.copyWith(
              isLoading: false,
              verification: latest,
              step: 3,
            );
            await _removeTemporaryImages([frontImage, backImage, selfieImage]);
            if (latest.status != VerificationStatus.approved) {
              await ref
                  .read(authNotifierProvider.notifier)
                  .refreshUserSilently();
            }
            return true;
          }
        } catch (_) {
          // Keep selected images available for a safe retry.
        }
      }
      state = state.copyWith(
        isLoading: false,
        progressMessage: null,
        errorMessage: e.toString(),
      );
      return false;
    }
  }

  Future<void> _removeTemporaryImages(Iterable<File?> images) async {
    for (final image in images) {
      if (image == null) continue;
      try {
        if (await image.exists()) await image.delete();
      } catch (_) {
        // Temporary-file cleanup should not change the verification result.
      }
    }
  }

  void goToStep(int step) {
    state = state.copyWith(step: step);
  }
}

final onboardingNotifierProvider =
    NotifierProvider<OnboardingNotifier, OnboardingFlowState>(
      OnboardingNotifier.new,
    );
