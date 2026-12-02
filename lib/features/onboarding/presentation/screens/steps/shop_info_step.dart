import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:secondlife_app_seller/core/network/error_handler.dart';
import 'package:secondlife_app_seller/core/theme/app_colors.dart';
import 'package:secondlife_app_seller/features/auth/presentation/auth_providers.dart';
import 'package:secondlife_app_seller/features/onboarding/domain/seller_onboarding_model.dart';
import 'package:secondlife_app_seller/features/onboarding/presentation/onboarding_providers.dart';
import 'package:secondlife_app_seller/features/onboarding/presentation/screens/address_map_picker_screen.dart';
import 'package:secondlife_app_seller/features/policy/data/policy_repository.dart';
import 'package:secondlife_app_seller/features/policy/domain/policy_models.dart';
import 'package:secondlife_app_seller/features/policy/presentation/terms_of_service_screen.dart';
import 'package:secondlife_app_seller/shared/widgets/sl_button.dart';
import 'package:secondlife_app_seller/shared/widgets/sl_text_field.dart';

class ShopInfoStep extends ConsumerStatefulWidget {
  const ShopInfoStep({super.key});

  @override
  ConsumerState<ShopInfoStep> createState() => _ShopInfoStepState();
}

class _ShopInfoStepState extends ConsumerState<ShopInfoStep> {
  final _formKey = GlobalKey<FormState>();
  final _shopNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _contactNameController = TextEditingController();

  double? _latitude;
  double? _longitude;
  String? _address;

  bool _loadingSellerTerms = true;
  PolicyVersionModel? _sellerTerms;
  bool _alreadyAcceptedSellerTerms = false;
  bool _acceptedSellerTerms = false; // Never auto-checked; always false by default.
  bool _showSellerTermsError = false;
  String? _sellerTermsLoadError;
  bool _submittingConsent = false;

  @override
  void initState() {
    super.initState();
    final onboarding = ref.read(onboardingNotifierProvider).onboarding;
    final user = ref.read(authNotifierProvider).user;

    _shopNameController.text = onboarding?.shopName ?? '';
    _emailController.text = onboarding?.email ?? user?.email ?? '';
    _phoneController.text = onboarding?.phone ?? user?.phone ?? '';
    _contactNameController.text =
        onboarding?.pickupAddress?.name ?? user?.fullName ?? '';

    final pickupAddress = onboarding?.pickupAddress;
    if (pickupAddress != null) {
      _latitude = pickupAddress.latitude;
      _longitude = pickupAddress.longitude;
      _address = pickupAddress.address;
    }

    _loadSellerTermsPolicy();
  }

  @override
  void dispose() {
    _shopNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _contactNameController.dispose();
    super.dispose();
  }

  Future<void> _loadSellerTermsPolicy({bool forceRefresh = false}) async {
    if (mounted) {
      setState(() {
        _loadingSellerTerms = true;
        _sellerTermsLoadError = null;
      });
    }

    final policyRepo = ref.read(policyRepositoryProvider);
    try {
      final sellerTerms = await policyRepo.getCurrentPolicy(
        type: 'SELLER_TERMS',
        audience: 'SELLER',
        forceRefresh: forceRefresh,
      );

      var alreadyAccepted = false;
      try {
        final status = await policyRepo.getAcceptanceStatus(
          type: 'SELLER_TERMS',
          audience: 'SELLER',
        );
        alreadyAccepted = status.acceptedCurrentVersion;
      } catch (_) {
        alreadyAccepted = false;
      }

      if (!mounted) return;
      setState(() {
        _sellerTerms = sellerTerms;
        _alreadyAcceptedSellerTerms = alreadyAccepted;
        _acceptedSellerTerms = false;
        _showSellerTermsError = false;
        _sellerTermsLoadError = null;
        _loadingSellerTerms = false;
      });
    } on AppException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 404) {
        // Admin has not published a separate SELLER_TERMS yet: gracefully fall
        // back to verifying pending TERMS_OF_SERVICE without inventing fake text.
        setState(() {
          _sellerTerms = null;
          _alreadyAcceptedSellerTerms = false;
          _acceptedSellerTerms = false;
          _showSellerTermsError = false;
          _sellerTermsLoadError = null;
          _loadingSellerTerms = false;
        });
        ref.read(policyConsentNotifierProvider.notifier).checkPendingConsent();
      } else {
        setState(() {
          _sellerTerms = null;
          _loadingSellerTerms = false;
          _sellerTermsLoadError = e.message;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sellerTerms = null;
        _loadingSellerTerms = false;
        _sellerTermsLoadError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  void _openSellerTerms(PolicyVersionModel sellerTerms) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TermsOfServiceScreen(
          initialPolicy: sellerTerms,
          policyType: sellerTerms.policyType,
          audience: sellerTerms.audience,
        ),
      ),
    );
  }

  Future<void> _pickLocationOnMap() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => AddressMapPickerScreen(
          initialLat: _latitude,
          initialLng: _longitude,
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _latitude = result['latitude'] as double;
        _longitude = result['longitude'] as double;
        _address = result['address'] as String;
      });
    }
  }

  Future<void> _handleSave() async {
    final formValid = _formKey.currentState!.validate();
    final needsSellerTermsConsent =
        _sellerTerms != null && !_alreadyAcceptedSellerTerms;

    if (needsSellerTermsConsent && !_acceptedSellerTerms) {
      setState(() => _showSellerTermsError = true);
    }

    if (!formValid) return;

    if (_loadingSellerTerms) return;

    if (_sellerTermsLoadError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Không thể xác minh Điều khoản Người bán. Vui lòng thử tải lại trước khi tiếp tục.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (needsSellerTermsConsent && !_acceptedSellerTerms) {
      return;
    }

    if (_latitude == null || _longitude == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng chọn vị trí kho lấy hàng trên bản đồ'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (needsSellerTermsConsent) {
      setState(() => _submittingConsent = true);
      try {
        await ref.read(policyRepositoryProvider).acceptPolicy(
          policyVersionId: _sellerTerms!.id,
          source: 'MOBILE_SELLER',
          context: 'SELLER_ONBOARDING',
        );
        if (!mounted) return;
        setState(() {
          _alreadyAcceptedSellerTerms = true;
          _submittingConsent = false;
        });
      } on AppException catch (e) {
        if (!mounted) return;
        setState(() {
          _submittingConsent = false;
          if (e.statusCode == 409) {
            _acceptedSellerTerms = false;
          }
        });
        if (e.statusCode == 409) {
          await _loadSellerTermsPolicy(forceRefresh: true);
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e.statusCode == 409
                  ? 'Điều khoản Người bán vừa được cập nhật. Vui lòng đọc và xác nhận lại.'
                  : e.message,
            ),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      } catch (e) {
        if (!mounted) return;
        setState(() => _submittingConsent = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }
    }

    final pickup = PickupAddressModel(
      name: _contactNameController.text.trim(),
      phone: _phoneController.text.trim(),
      address: _address,
      latitude: _latitude!,
      longitude: _longitude!,
    );

    final success = await ref
        .read(onboardingNotifierProvider.notifier)
        .saveShopInfo(
          shopName: _shopNameController.text.trim(),
          email: _emailController.text.trim(),
          phone: _phoneController.text.trim(),
          pickupAddress: pickup,
        );

    if (!success && mounted) {
      final err = ref.read(onboardingNotifierProvider).errorMessage;
      if (err != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Widget _buildSellerTermsSection() {
    if (_loadingSellerTerms) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Đang kiểm tra Điều khoản dành cho Người bán...',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            ),
          ],
        ),
      );
    }

    if (_sellerTermsLoadError != null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.errorLight,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.wifi_off_rounded,
                  size: 18,
                  color: AppColors.error,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _sellerTermsLoadError!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => _loadSellerTermsPolicy(forceRefresh: true),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Tải lại điều khoản'),
              ),
            ),
          ],
        ),
      );
    }

    final sellerTerms = _sellerTerms;
    if (sellerTerms == null) {
      return const SizedBox.shrink();
    }

    if (_alreadyAcceptedSellerTerms) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.successLight,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.success.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.verified_rounded,
              color: AppColors.success,
              size: 18,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Đã đồng ý ${sellerTerms.title} (Phiên bản ${sellerTerms.version})',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            TextButton(
              onPressed: () => _openSellerTerms(sellerTerms),
              child: const Text('Xem'),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _showSellerTermsError && !_acceptedSellerTerms
              ? AppColors.error
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.gavel_rounded,
                size: 18,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Điều khoản dành cho Người bán',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'v${sellerTerms.version}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          PolicyConsentCheckbox(
            value: _acceptedSellerTerms,
            onChanged: (value) => setState(() {
              _acceptedSellerTerms = value;
              if (value) _showSellerTermsError = false;
            }),
            onOpenPolicy: () => _openSellerTerms(sellerTerms),
            prefixText: 'Tôi xác nhận đã đọc, hiểu và đồng ý với ',
            linkText: sellerTerms.title,
            suffixText:
                ' (Phiên bản ${sellerTerms.version}) khi đăng ký trở thành Người bán.',
            errorText: _showSellerTermsError && !_acceptedSellerTerms
                ? 'Bạn cần xác nhận đồng ý với Điều khoản dành cho Người bán trước khi tiếp tục.'
                : null,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(onboardingNotifierProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Bước 1: Thông tin Cửa hàng',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Cung cấp tên shop và vị trí kho để tài xế Lalamove tới nhận kiện hàng.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 20),

            // Shop Name
            SlTextField(
              label: 'Tên Cửa hàng / Shop',
              hint: 'Ví dụ: Shop Gia Dụng Nhật Bãi',
              controller: _shopNameController,
              prefixIcon: const Icon(
                Icons.storefront_outlined,
                color: AppColors.textMuted,
              ),
              validator: (v) {
                final trimmed = v?.trim() ?? '';
                if (trimmed.isEmpty) {
                  return 'Vui lòng nhập tên shop';
                }
                if (trimmed.length < 5) {
                  return 'Tên shop phải có ít nhất 5 ký tự';
                }
                if (trimmed.length > 30) {
                  return 'Tên shop tối đa 30 ký tự';
                }
                if (!RegExp(r'^[\p{L}\p{N}\s]+$', unicode: true).hasMatch(trimmed)) {
                  return 'Tên shop không được chứa ký tự đặc biệt';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Contact Person
            SlTextField(
              label: 'Người liên hệ giao hàng',
              hint: 'Nguyễn Văn A',
              controller: _contactNameController,
              prefixIcon: const Icon(
                Icons.person_outline_rounded,
                color: AppColors.textMuted,
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Vui lòng nhập người liên hệ';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Phone
            SlTextField(
              label: 'Số điện thoại lấy hàng',
              hint: '0912345678',
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              prefixIcon: const Icon(
                Icons.phone_outlined,
                color: AppColors.textMuted,
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Vui lòng nhập số điện thoại';
                }
                if (v.trim().length < 9) return 'Số điện thoại không hợp lệ';
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Email Shop
            SlTextField(
              label: 'Email thông báo đơn hàng',
              hint: 'shop@example.com',
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              prefixIcon: const Icon(
                Icons.email_outlined,
                color: AppColors.textMuted,
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Vui lòng nhập email';
                if (!v.contains('@')) return 'Email không hợp lệ';
                return null;
              },
            ),
            const SizedBox(height: 20),

            // Pickup Location Map Selector
            const Text(
              'Vị trí kho lấy hàng (GPS)',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            InkWell(
              onTap: _pickLocationOnMap,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _latitude != null
                        ? AppColors.primary
                        : AppColors.border,
                    width: _latitude != null ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.map_outlined,
                        color: AppColors.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _latitude != null
                                ? 'Đã chọn vị trí trên bản đồ'
                                : 'Chạm để chọn điểm lấy hàng',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _address ??
                                'Hệ thống dùng tọa độ GPS để tính phí ship Lalamove chuẩn xác',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: AppColors.textMuted),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Dedicated Seller Terms Onboarding Consent (when active SELLER_TERMS exists)
            _buildSellerTermsSection(),
            const SizedBox(height: 24),

            // Submit Button
            SlButton(
              text: 'Lưu & Tiếp tục xác thực',
              isLoading: state.isLoading || _submittingConsent,
              onPressed: _handleSave,
            ),
          ],
        ),
      ),
    );
  }
}
