import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:secondlife_app_seller/core/theme/app_colors.dart';
import 'package:secondlife_app_seller/features/onboarding/presentation/onboarding_providers.dart';
import 'package:secondlife_app_seller/shared/widgets/sl_button.dart';

class EmailVerifyStep extends ConsumerStatefulWidget {
  const EmailVerifyStep({super.key});

  @override
  ConsumerState<EmailVerifyStep> createState() => _EmailVerifyStepState();
}

class _EmailVerifyStepState extends ConsumerState<EmailVerifyStep> {
  final _otpController = TextEditingController();
  int _countdown = 0;
  Timer? _timer;
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    final resendAt = ref
        .read(onboardingNotifierProvider)
        .emailOtpInfo
        ?.resendAvailableAt;
    _startCountdown(resendAt);
  }

  void _startCountdown(DateTime? resendAt) {
    _timer?.cancel();
    if (resendAt == null) {
      setState(() => _countdown = 0);
      return;
    }
    void updateRemaining() {
      if (!mounted) return;
      final remaining = resendAt.difference(DateTime.now()).inSeconds;
      setState(() => _countdown = remaining > 0 ? remaining : 0);
      if (remaining <= 0) _timer?.cancel();
    }

    updateRemaining();
    if (_countdown > 0) {
      _timer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => updateRemaining(),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _handleVerify() async {
    final otp = _otpController.text.trim();
    if (otp.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập đủ 6 chữ số OTP'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final success = await ref
        .read(onboardingNotifierProvider.notifier)
        .verifyShopOtp(otp);
    if (!success && mounted) {
      final err = ref.read(onboardingNotifierProvider).errorMessage;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err ?? 'Mã xác thực không hợp lệ'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _handleResend() async {
    if (_countdown > 0 || _isSending) return;
    setState(() => _isSending = true);
    try {
      final otpInfo = await ref
          .read(onboardingNotifierProvider.notifier)
          .resendShopEmailOtp();
      _startCountdown(otpInfo.resendAvailableAt);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã gửi mã xác thực mới vào email shop.'),
            backgroundColor: AppColors.info,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  String? _formatExpiry(DateTime? expiry) {
    if (expiry == null) return null;
    final local = expiry.toUtc().add(const Duration(hours: 7));
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    return '$hour:$minute, $day/$month/${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(onboardingNotifierProvider);
    final email = state.onboarding?.email ?? '';
    final expiryLabel = _formatExpiry(state.emailOtpInfo?.expiresAt);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(22, 26, 22, 24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFEDE5E1)),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF24263E).withValues(alpha: 0.05),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(
                      Icons.mark_email_read_outlined,
                      size: 30,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Xác nhận email cửa hàng',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF24263E),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Nhập mã 6 số đã gửi đến email để tiếp tục xác thực người bán.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAF8F7),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFEDE5E1)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.alternate_email_rounded,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF24263E),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _otpController,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  maxLength: 6,
                  onSubmitted: (_) => _handleVerify(),
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 12,
                    color: Color(0xFF24263E),
                  ),
                  decoration: InputDecoration(
                    labelText: 'Mã xác nhận 6 số',
                    hintText: '123456',
                    counterText: '',
                    prefixIcon: const Icon(
                      Icons.password_rounded,
                      color: AppColors.primary,
                    ),
                    filled: true,
                    fillColor: const Color(0xFFFCFBFA),
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: 18,
                      horizontal: 14,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: Color(0xFFE7DED9)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 1.7,
                      ),
                    ),
                  ),
                ),
                if (expiryLabel != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        size: 14,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'Mã có hiệu lực đến $expiryLabel (giờ Việt Nam)',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 20),
                SlButton(
                  text: 'Xác nhận email & tiếp tục eKYC',
                  isLoading: state.isLoading,
                  onPressed: _handleVerify,
                  icon: const Icon(Icons.verified_user_outlined, size: 18),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _countdown == 0 && !_isSending
                      ? _handleResend
                      : null,
                  icon: _isSending
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded, size: 17),
                  label: Text(
                    _isSending
                        ? 'Đang gửi mã mới...'
                        : _countdown > 0
                        ? 'Gửi lại mã sau ${_countdown}s'
                        : 'Gửi lại mã xác thực',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: Color(0xFFE8D6CF)),
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAF8F7),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: 17,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          'Không chia sẻ mã xác nhận với bất kỳ ai. Nếu bạn không yêu cầu mã này, hãy bỏ qua email.',
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.45,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: TextButton.icon(
              icon: const Icon(Icons.arrow_back_rounded, size: 16),
              label: const Text('Quay lại sửa thông tin shop'),
              onPressed: () =>
                  ref.read(onboardingNotifierProvider.notifier).goToStep(0),
            ),
          ),
        ],
      ),
    );
  }
}
