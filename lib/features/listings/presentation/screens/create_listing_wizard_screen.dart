import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:secondlife_app_seller/core/theme/app_colors.dart';
import 'package:secondlife_app_seller/features/credits/presentation/credit_providers.dart';
import '../create_listing_providers.dart';
import 'steps/step1_photos_init.dart';
import 'steps/step2_ai_chat.dart';
import 'steps/step3_accept_description.dart';
import 'steps/step4_ai_pricing.dart';
import 'steps/step5_review_submit.dart';

class CreateListingWizardScreen extends ConsumerWidget {
  const CreateListingWizardScreen({super.key});

  Future<void> _confirmAndExit(
    BuildContext context,
    WidgetRef ref,
    CreateListingState state,
  ) async {
    if (state.isLoading) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đang xử lý yêu cầu, vui lòng đợi hoàn tất...'),
        ),
      );
      return;
    }

    if (!state.hasUnsavedProgress) {
      ref.read(createListingNotifierProvider.notifier).reset();
      if (context.mounted) context.go('/dashboard?tab=1');
      return;
    }

    final isNewPostWithDraft = !state.isInitialDraft && state.postId != null;
    final choice = await showDialog<String>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.warning),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Rời khỏi trình đăng bán?',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Text(
          isNewPostWithDraft
              ? 'Bạn có muốn lưu bản nháp để tiếp tục sau, hay hủy bỏ và xóa bản nháp mới tạo?'
              : (state.postId != null
                    ? 'Các thay đổi chưa lưu sẽ được lưu vào bản nháp trước khi thoát.'
                    : 'Thông tin bạn vừa nhập ở Bước 1 sẽ không được lưu nếu rời khỏi lúc này.'),
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, 'stay'),
            child: const Text('Ở lại tiếp tục'),
          ),
          if (state.postId != null)
            OutlinedButton(
              onPressed: () => Navigator.pop(dialogCtx, 'save_exit'),
              child: const Text('Lưu nháp & Thoát'),
            ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(
              dialogCtx,
              isNewPostWithDraft ? 'delete_exit' : 'discard_exit',
            ),
            child: Text(isNewPostWithDraft ? 'Xóa nháp & Thoát' : 'Thoát'),
          ),
        ],
      ),
    );

    if (choice == null || choice == 'stay') return;
    final notifier = ref.read(createListingNotifierProvider.notifier);
    if (choice == 'save_exit') {
      await notifier.saveDraft();
      notifier.reset();
    } else if (choice == 'delete_exit') {
      await notifier.abandonAndDeleteNewDraft();
    } else {
      notifier.reset();
    }
    if (context.mounted) {
      context.go('/dashboard?tab=1');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(createListingNotifierProvider);

    return PopScope(
      canPop: state.isSubmitted || (!state.hasUnsavedProgress && state.step == 0),
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) {
          ref.read(createListingNotifierProvider.notifier).reset();
          return;
        }
        if (state.step > 0 && !state.isSubmitted) {
          if (state.step == 1 && state.postId != null) {
            await _confirmAndExit(context, ref, state);
          } else {
            ref
                .read(createListingNotifierProvider.notifier)
                .goToStep(state.step - 1);
          }
        } else if (!state.isSubmitted) {
          await _confirmAndExit(context, ref, state);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text(
            state.postId == null
                ? 'Đăng Bán Đồ Gia Dụng'
                : 'Chỉnh sửa tin đăng',
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            onPressed: () async {
              if (state.step > 1 && !state.isSubmitted) {
                ref
                    .read(createListingNotifierProvider.notifier)
                    .goToStep(state.step - 1);
              } else if (state.isSubmitted) {
                ref.read(createListingNotifierProvider.notifier).reset();
                if (!context.mounted) return;
                context.go('/dashboard?tab=1');
              } else {
                await _confirmAndExit(context, ref, state);
              }
            },
          ),
          actions: [
            if (!state.isSubmitted && state.postId == null)
              IconButton(
                icon: const Icon(Icons.refresh_rounded),
                tooltip: 'Làm mới từ đầu',
                onPressed: () {
                  ref.read(createListingNotifierProvider.notifier).reset();
                },
              ),
            if (!state.isSubmitted && state.postId != null)
              TextButton(
                onPressed: () => _confirmAndExit(context, ref, state),
                child: const Text(
                  'Hủy bỏ',
                  style: TextStyle(
                    color: AppColors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        body: Column(
          children: [
            if (!state.isSubmitted) ...[
              _buildCreditBar(context, ref),
              _buildStepperHeader(state.step),
            ],
            Expanded(child: _buildStepContent(state.step)),
          ],
        ),
      ),
    );
  }

  Widget _buildCreditBar(BuildContext context, WidgetRef ref) {
    final creditState = ref.watch(creditNotifierProvider);
    final b = creditState.balance;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.primaryLight.withValues(alpha: 0.35),
        border: const Border(
          bottom: BorderSide(color: AppColors.border, width: 0.5),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.stars_rounded, size: 16, color: AppColors.primary),
          const SizedBox(width: 6),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildCreditPill(
                    'Đăng bài',
                    b.postCredits,
                    AppColors.primary,
                  ),
                  const SizedBox(width: 6),
                  _buildCreditPill(
                    'Định giá',
                    b.valuationCredits,
                    Colors.amber.shade800,
                  ),
                  const SizedBox(width: 6),
                  _buildCreditPill(
                    'AI Chat',
                    b.chatCredits,
                    Colors.blue.shade700,
                  ),
                ],
              ),
            ),
          ),
          InkWell(
            onTap: () =>
                ref.read(creditNotifierProvider.notifier).fetchBalance(),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Icon(
                Icons.sync_rounded,
                size: 16,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 4),
          InkWell(
            onTap: () => context.push('/credits/buy'),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                '+ Nạp lượt',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCreditPill(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: ',
            style: const TextStyle(
              fontSize: 10,
              color: AppColors.textSecondary,
            ),
          ),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: count > 0 ? color : AppColors.error,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepperHeader(int currentStep) {
    final stepLabels = [
      'Sản phẩm',
      'Mô tả & Kiện',
      'Xác nhận',
      'Định giá',
      'Đăng bài',
    ];

    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: List.generate(stepLabels.length * 2 - 1, (index) {
          if (index.isOdd) {
            final stepIdx = index ~/ 2;
            final isPassed = currentStep > stepIdx;
            return Expanded(
              child: Container(
                height: 2,
                color: isPassed ? AppColors.primary : AppColors.divider,
              ),
            );
          }

          final stepIdx = index ~/ 2;
          final isCurrent = currentStep == stepIdx;
          final isCompleted = currentStep > stepIdx;

          return Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 24,
                  height: 24,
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
                      width: 1.5,
                    ),
                  ),
                  child: Center(
                    child: isCompleted
                        ? const Icon(Icons.check, size: 14, color: Colors.white)
                        : Text(
                            '${stepIdx + 1}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: isCurrent
                                  ? AppColors.primary
                                  : AppColors.textSecondary,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  stepLabels[stepIdx],
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                    color: isCurrent
                        ? AppColors.primary
                        : isCompleted
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _buildStepContent(int step) {
    switch (step) {
      case 0:
        return const Step1PhotosInit();
      case 1:
        return const Step2AiChat();
      case 2:
        return const Step3AcceptDescription();
      case 3:
        return const Step4AiPricing();
      case 4:
      default:
        return const Step5ReviewSubmit();
    }
  }
}
