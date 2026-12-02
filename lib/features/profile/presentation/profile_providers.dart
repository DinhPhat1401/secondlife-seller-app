import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/error_handler.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/profile_repository.dart';
import '../domain/profile_models.dart';

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return ProfileRepository(client: client);
});

class ProfileState {
  final SellerProfileModel? profile;
  final SellerPickupAddressModel? pickupAddress;
  final PickupAddressStatusModel? pickupAddressStatus;
  final bool isLoading;
  final bool isSaving;
  final String? errorMessage;
  final String? successMessage;

  const ProfileState({
    this.profile,
    this.pickupAddress,
    this.pickupAddressStatus,
    this.isLoading = false,
    this.isSaving = false,
    this.errorMessage,
    this.successMessage,
  });

  bool get isPickupAddressLocked => pickupAddressStatus?.updatable == false;

  String? get pickupLockReason {
    if (!isPickupAddressLocked) return null;
    final reason = pickupAddressStatus?.reason?.trim();
    if (reason != null && reason.isNotEmpty) return reason;
    return 'Địa chỉ kho lấy hàng đang tạm khóa do có tin đăng hoặc đơn hàng đang hoạt động.';
  }

  ProfileState copyWith({
    SellerProfileModel? profile,
    SellerPickupAddressModel? pickupAddress,
    PickupAddressStatusModel? pickupAddressStatus,
    bool? isLoading,
    bool? isSaving,
    String? errorMessage,
    String? successMessage,
  }) {
    return ProfileState(
      profile: profile ?? this.profile,
      pickupAddress: pickupAddress ?? this.pickupAddress,
      pickupAddressStatus: pickupAddressStatus ?? this.pickupAddressStatus,
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      errorMessage: errorMessage,
      successMessage: successMessage,
    );
  }
}

class ProfileNotifier extends Notifier<ProfileState> {
  @override
  ProfileState build() {
    final userId = ref.watch(authNotifierProvider.select((s) => s.user?.id));
    if (userId != null && userId.isNotEmpty) {
      Future.microtask(() => loadProfile());
      return const ProfileState(isLoading: true);
    }
    return const ProfileState();
  }

  ProfileRepository get _repository => ref.read(profileRepositoryProvider);

  Future<void> loadProfile() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final res = await _repository.getProfile();
      SellerPickupAddressModel? pickupAddress;
      PickupAddressStatusModel? pickupStatus;
      try {
        pickupAddress = await _repository.getPickupAddress();
      } catch (_) {
        // The profile remains usable if the optional pickup-address request fails.
      }
      try {
        pickupStatus = await _repository.getPickupAddressStatus();
      } catch (_) {
        // Optional lock status check.
      }
      state = state.copyWith(
        profile: res,
        pickupAddress: pickupAddress,
        pickupAddressStatus: pickupStatus,
        isLoading: false,
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Không thể tải thông tin hồ sơ người bán.',
      );
    }
  }

  Future<bool> updateProfile(UpdateProfileRequestModel req) async {
    state = state.copyWith(isSaving: true, errorMessage: null, successMessage: null);
    try {
      final updated = await _repository.updateProfile(req);
      state = state.copyWith(
        profile: updated,
        isSaving: false,
        successMessage: 'Đã cập nhật thông tin cửa hàng thành công!',
      );
      return true;
    } on AppException catch (e) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: e.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: 'Cập nhật thất bại. Vui lòng kiểm tra lại kết nối.',
      );
      return false;
    }
  }

  Future<bool> uploadAndSaveAvatar(File file) async {
    final current = state.profile;
    if (current == null) {
      state = state.copyWith(
        errorMessage: 'Chưa tải được hồ sơ người bán.',
      );
      return false;
    }
    state = state.copyWith(isSaving: true, errorMessage: null, successMessage: null);
    try {
      final avatarUrl = await _repository.uploadAvatar(file);
      if (avatarUrl == null || avatarUrl.trim().isEmpty) {
        state = state.copyWith(
          isSaving: false,
          errorMessage: 'Không nhận được đường dẫn ảnh đại diện.',
        );
        return false;
      }
      final updated = await _repository.updateProfile(
        UpdateProfileRequestModel(
          fullName: current.fullName,
          phone: current.phone,
          avatarUrl: avatarUrl.trim(),
        ),
      );
      state = state.copyWith(
        profile: updated,
        isSaving: false,
        successMessage: 'Đã cập nhật ảnh đại diện thành công!',
      );
      return true;
    } on AppException catch (e) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: e.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: 'Tải ảnh đại diện thất bại. Vui lòng thử lại.',
      );
      return false;
    }
  }

  Future<bool> updatePickupAddress({
    required double lat,
    required double lng,
  }) async {
    state = state.copyWith(isSaving: true, errorMessage: null, successMessage: null);
    try {
      final profile = state.profile;
      if (profile == null || profile.phone.trim().isEmpty) {
        throw StateError('Thiếu thông tin tên hoặc số điện thoại cửa hàng');
      }
      final pickupAddress = await _repository.updatePickupAddress(
        name: profile.fullName,
        phone: profile.phone,
        lat: lat,
        lng: lng,
      );
      PickupAddressStatusModel? pickupStatus = state.pickupAddressStatus;
      try {
        pickupStatus = await _repository.getPickupAddressStatus();
      } catch (_) {}
      state = state.copyWith(
        pickupAddress: pickupAddress,
        pickupAddressStatus: pickupStatus,
        isSaving: false,
        successMessage: 'Đã cập nhật kho lấy hàng Lalamove thành công!',
      );
      return true;
    } on AppException catch (e) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: e.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: 'Không thể cập nhật địa chỉ kho.',
      );
      return false;
    }
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    state = state.copyWith(isSaving: true, errorMessage: null, successMessage: null);
    try {
      final success = await _repository.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      if (success) {
        state = state.copyWith(
          isSaving: false,
          successMessage: 'Đổi mật khẩu thành công! Các phiên đăng nhập cũ đã được thu hồi an toàn.',
        );
        return true;
      }
      state = state.copyWith(
        isSaving: false,
        errorMessage: 'Mật khẩu hiện tại không chính xác.',
      );
      return false;
    } on AppException catch (e) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: e.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: 'Đổi mật khẩu thất bại. Vui lòng thử lại.',
      );
      return false;
    }
  }
}

final profileNotifierProvider = NotifierProvider<ProfileNotifier, ProfileState>(
  ProfileNotifier.new,
);
