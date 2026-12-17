import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:secondlife_app_seller/core/theme/app_colors.dart';
import 'package:secondlife_app_seller/features/auth/presentation/auth_providers.dart';
import 'package:secondlife_app_seller/features/onboarding/domain/seller_verification_model.dart';
import 'package:secondlife_app_seller/features/onboarding/presentation/onboarding_providers.dart';
import 'package:secondlife_app_seller/features/onboarding/presentation/screens/steps/ekyc_camera_step.dart';
import 'package:secondlife_app_seller/features/onboarding/presentation/screens/steps/ekyc_status_view.dart';
import 'package:secondlife_app_seller/features/onboarding/presentation/screens/steps/email_verify_step.dart';
import 'package:secondlife_app_seller/features/onboarding/presentation/screens/steps/shop_info_step.dart';
import 'package:secondlife_app_seller/features/policy/data/policy_repository.dart';
import 'package:secondlife_app_seller/features/policy/presentation/policy_reacceptance_dialog.dart';

class SellerOnboardingWizardScreen extends ConsumerStatefulWidget {
  const SellerOnboardingWizardScreen({super.key});

  @override
  ConsumerState<SellerOnboardingWizardScreen> createState() =>
      _SellerOnboardingWizardScreenState();
}

class _SellerOnboardingWizardScreenState
    extends ConsumerState<SellerOnboardingWizardScreen>
    with WidgetsBindingObserver {
  StreamSubscription<void>? _policyRequiredSub;
  bool _policyDialogOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _policyRequiredSub = ref
        .read(apiClientProvider)
        .onPolicyAcceptanceRequired
        .listen((_) => _checkPendingPolicies(force: true));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _checkPendingPolicies();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _policyRequiredSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _checkPendingPolicies();
    }
  }

  Future<void> _checkPendingPolicies({bool force = false}) async {
    if (!mounted) return;
    final auth = ref.read(authNotifierProvider);
    if (!auth.isAuthenticated) return;
    final verificationStatus =
        ref.read(onboardingNotifierProvider).verification?.status;
    if (verificationStatus == VerificationStatus.approved && !auth.isSeller) {
      return;
    }
    await ref
        .read(policyConsentNotifierProvider.notifier)
        .checkPendingConsent(force: force);
    if (!mounted) return;
    final consentState = ref.read(policyConsentNotifierProvider);
    if (consentState.requiresBlockingModal && !_policyDialogOpen) {
      _openPolicyReacceptanceDialog();
    }
  }

  Future<void> _openPolicyReacceptanceDialog() async {
    if (_policyDialogOpen || !mounted) return;
    _policyDialogOpen = true;
    try {
      await PolicyReacceptanceDialog.show(context);
    } finally {
      _policyDialogOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final consentState = ref.watch(policyConsentNotifierProvider);
    if (consentState.requiresBlockingModal && !_policyDialogOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_policyDialogOpen) {
          _openPolicyReacceptanceDialog();
        }
      });
    }

    final state = ref.watch(onboardingNotifierProvider);

    return PopScope(
      canPop: state.step == 0 || state.step == 3,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && state.step > 0 && state.step < 3) {
          // Go back one step
          ref
              .read(onboardingNotifierProvider.notifier)
              .goToStep(state.step - 1);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Định danh Người bán'),
          automaticallyImplyLeading: false,
          leading: state.step > 0 && state.step < 3
              ? IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded),
                  onPressed: () {
                    ref
                        .read(onboardingNotifierProvider.notifier)
                        .goToStep(state.step - 1);
                  },
                )
              : null,
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Tải lại',
              onPressed: () {
                ref.read(onboardingNotifierProvider.notifier).loadState();
                _checkPendingPolicies(force: true);
              },
            ),
            IconButton(
              icon: const Icon(Icons.logout_rounded),
              tooltip: 'Đăng xuất',
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Đăng xuất tài khoản?'),
                    content: const Text(
                      'Bạn có thể đăng nhập lại sau để tiếp tục hoàn tất hồ sơ định danh Người bán.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Hủy'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.error,
                        ),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Đăng xuất'),
                      ),
                    ],
                  ),
                );
                if (confirmed == true && mounted) {
                  await ref.read(authNotifierProvider.notifier).logout();
                }
              },
            ),
          ],
        ),
        body: state.isLoading && state.onboarding == null
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text(
                      'Đang tải thông tin hồ sơ...',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              )
            : Column(
                children: [
                  _buildStepperHeader(context, state.step),
                  Expanded(child: _buildCurrentStepView(state)),
                ],
              ),
      ),
    );
  }

  Widget _buildStepperHeader(BuildContext context, int currentStep) {
    final steps = [
      {'title': 'Thông tin', 'subtitle': 'Kho hàng'},
      {'title': 'Xác thực', 'subtitle': 'Email'},
      {'title': 'eKYC', 'subtitle': 'CCCD & Mặt'},
      {'title': 'Trạng thái', 'subtitle': 'Xét duyệt'},
    ];

    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: List.generate(steps.length * 2 - 1, (index) {
          if (index.isOdd) {
            // Connector line
            final stepIndex = index ~/ 2;
            final isPassed = currentStep > stepIndex;
            return Expanded(
              child: Container(
                height: 2,
                color: isPassed ? AppColors.primary : AppColors.border,
              ),
            );
          }

          final stepIndex = index ~/ 2;
          final isCurrent = currentStep == stepIndex;
          final isCompleted = currentStep > stepIndex;
          final step = steps[stepIndex];

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isCompleted
                      ? AppColors.primary
                      : isCurrent
                      ? AppColors.primaryLight
                      : AppColors.divider,
                  border: Border.all(
                    color: (isCompleted || isCurrent)
                        ? AppColors.primary
                        : AppColors.border,
                    width: 2,
                  ),
                ),
                child: Center(
                  child: isCompleted
                      ? const Icon(Icons.check, size: 16, color: Colors.white)
                      : Text(
                          '${stepIndex + 1}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isCurrent
                                ? AppColors.primary
                                : AppColors.textSecondary,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                step['title']!,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                  color: isCurrent
                      ? AppColors.primary
                      : isCompleted
                      ? AppColors.textPrimary
                      : AppColors.textSecondary,
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildCurrentStepView(OnboardingFlowState state) {
    switch (state.step) {
      case 0:
        return const ShopInfoStep();
      case 1:
        return const EmailVerifyStep();
      case 2:
        return EkycCameraStep(
          isResubmit:
              state.verification?.status == VerificationStatus.resubmitRequired,
          verificationId: state.verification?.id,
        );
      case 3:
      default:
        return const EkycStatusView();
    }
  }
}
