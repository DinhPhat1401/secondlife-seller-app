import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:secondlife_app_seller/core/theme/app_colors.dart';
import 'package:secondlife_app_seller/features/credits/presentation/credit_providers.dart';
import 'package:secondlife_app_seller/shared/widgets/sl_button.dart';
import 'package:secondlife_app_seller/features/listings/presentation/create_listing_providers.dart';
import 'package:secondlife_app_seller/features/listings/presentation/seller_listings_providers.dart';
import 'package:secondlife_app_seller/features/listings/presentation/widgets/pre_listing_inspection_sheet.dart';

class Step5ReviewSubmit extends ConsumerWidget {
  const Step5ReviewSubmit({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(createListingNotifierProvider);
    final creditState = ref.watch(creditNotifierProvider);
    final currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: 'đ');
    final hasListingCredits = creditState.balance.postCredits > 0;
    final submitRes = state.submitResponse;
    final needsPreListing = submitRes?.needsPreListingInspection == true;
    final isPendingReview = submitRes?.isPendingReview == true;

    if (state.isSubmitted) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: needsPreListing
                      ? Colors.cyan.shade50
                      : (isPendingReview
                            ? Colors.amber.shade50
                            : AppColors.successLight),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  needsPreListing
                      ? Icons.verified_user_outlined
                      : (isPendingReview
                            ? Icons.hourglass_top_rounded
                            : Icons.check_circle_rounded),
                  color: needsPreListing
                      ? Colors.cyan.shade700
                      : (isPendingReview
                            ? Colors.amber.shade800
                            : AppColors.success),
                  size: 64,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                needsPreListing
                    ? 'Chờ Kiểm Định Hàng Giá Trị Cao'
                    : (isPendingReview
                          ? 'Tin Đăng Đang Chờ Duyệt'
                          : 'Đăng Bán Thành Công!'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                needsPreListing
                    ? (submitRes?.message ??
                          'Sản phẩm "${state.title}" có giá trị lớn hơn ${currencyFormat.format(submitRes?.inspectionThreshold ?? state.highValueThreshold)} nên cần kiểm định trước khi hiển thị công khai. Credit đăng tin chỉ bị trừ sau khi kiểm định ĐẠT.')
                    : (isPendingReview
                          ? (submitRes?.message ??
                                'Bài đăng "${state.title}" đang được kiểm duyệt viên xem xét (chưa trừ lượt đăng tin).')
                          : 'Bài đăng "${state.title}" đã được duyệt và hiển thị công khai trên sàn đồ cũ SecondLife.'),
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 28),
              if (needsPreListing && state.postId != null) ...[
                SlButton(
                  text: 'Bắt Đầu Kiểm Định Trước Khi Đăng',
                  icon: const Icon(
                    Icons.verified_outlined,
                    color: Colors.white,
                    size: 20,
                  ),
                  onPressed: () {
                    showPreListingInspectionSheet(
                      context,
                      postId: state.postId!,
                      postTitle: state.title,
                      postPrice: state.userPriceVnd,
                    );
                  },
                ),
                const SizedBox(height: 12),
              ],
              SlButton(
                text: 'Về Trang Quản Lý Tin Đăng',
                type: needsPreListing
                    ? SlButtonType.outline
                    : SlButtonType.primary,
                icon: Icon(
                  Icons.dashboard_outlined,
                  color: needsPreListing ? AppColors.primary : Colors.white,
                  size: 20,
                ),
                onPressed: () async {
                  ref.read(createListingNotifierProvider.notifier).reset();
                  await ref
                      .read(sellerListingsNotifierProvider.notifier)
                      .loadListings();
                  if (context.mounted) {
                    context.go('/dashboard?tab=1');
                  }
                },
              ),
              const SizedBox(height: 12),
              SlButton(
                text: 'Đăng Thêm Thiết Bị Khác',
                type: SlButtonType.outline,
                icon: const Icon(
                  Icons.add_photo_alternate_outlined,
                  color: AppColors.primary,
                  size: 20,
                ),
                onPressed: () {
                  ref.read(createListingNotifierProvider.notifier).reset();
                  ref.read(createListingNotifierProvider.notifier).goToStep(0);
                },
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Photos Preview strip
          if (state.photos.isNotEmpty || state.existingPhotoUrls.isNotEmpty)
            SizedBox(
              height: 120,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: state.photos.length + state.existingPhotoUrls.length,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: index < state.photos.length
                        ? Image.file(
                            state.photos[index],
                            width: 120,
                            height: 120,
                            fit: BoxFit.cover,
                          )
                        : Image.network(
                            state.existingPhotoUrls[index -
                                state.photos.length],
                            width: 120,
                            height: 120,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const SizedBox(
                              width: 120,
                              child: Icon(Icons.broken_image_outlined),
                            ),
                          ),
                  );
                },
              ),
            ),
          const SizedBox(height: 16),

          // Main Info Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) => Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: constraints.maxWidth,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            state.condition.label,
                            softWrap: true,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: constraints.maxWidth,
                        ),
                        child: Text(
                          currencyFormat.format(state.userPriceVnd),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  state.title.isNotEmpty ? state.title : 'Chưa có tiêu đề',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Thương hiệu: ${state.brand.isNotEmpty ? state.brand : "Chưa rõ"} • Model: ${state.model.isNotEmpty ? state.model : "Chưa rõ"}${state.purchaseYear > 0 ? " • Mua năm: ${state.purchaseYear}" : ""}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const Divider(height: 24),

                const Text(
                  'Mô tả sản phẩm:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 6),
                state.description.isNotEmpty
                    ? MarkdownBody(
                        data: state.description,
                        selectable: true,
                        softLineBreak: true,
                        styleSheet:
                            MarkdownStyleSheet.fromTheme(
                              Theme.of(context),
                            ).copyWith(
                              p: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                                height: 1.45,
                              ),
                              strong: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                              pPadding: const EdgeInsets.only(bottom: 6),
                              listBullet: const TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                      )
                    : const Text(
                        'Chưa có mô tả',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                const Divider(height: 24),

                const Text(
                  'Thông số kiện hàng vận chuyển Lalamove:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 6),
                Text(
                  'Khối lượng: ${(state.shippingPackage.weightGrams / 1000).toStringAsFixed(2)} kg (${state.shippingPackage.weightGrams}g)\n'
                  'Kích thước (D x R x C): ${state.shippingPackage.lengthCm} x ${state.shippingPackage.widthCm} x ${state.shippingPackage.heightCm} cm\n'
                  'Tháo rời khi vận chuyển: ${state.canDisassemble ? "Có (Tháo rời được)" : "Không (Nguyên khối)"}'
                  '${state.suggestedVehicle != null ? "\nPhương tiện Lalamove phù hợp: ${state.suggestedVehicle!.serviceTypeLabel}" : ""}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Rejected submission feedback banner (Web FE parity)
          if (submitRes != null && submitRes.isRejected) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.errorLight,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.cancel_outlined,
                        color: AppColors.error,
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Bài đăng chưa đạt duyệt tự động (Bị từ chối)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    submitRes.reviewReason ??
                        submitRes.message ??
                        'Vui lòng kiểm tra lại tiêu đề, mô tả hoặc giá bán rồi gửi duyệt lại.',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textPrimary,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () {
                          final reasonLower =
                              (submitRes.reviewReason ?? submitRes.message ?? '')
                                  .toLowerCase();
                          final targetStep = reasonLower.contains('giá') ||
                                  reasonLower.contains('price')
                              ? 3
                              : 1;
                          ref
                              .read(createListingNotifierProvider.notifier)
                              .clearSubmitResultForEdit(targetStep: targetStep);
                        },
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Sửa lại thông tin'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Listing Credit Warning / Status
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: hasListingCredits
                  ? AppColors.surface
                  : AppColors.warningLight,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: hasListingCredits ? AppColors.border : AppColors.warning,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  hasListingCredits
                      ? Icons.post_add_rounded
                      : Icons.warning_amber_rounded,
                  color: hasListingCredits
                      ? AppColors.primary
                      : AppColors.warning,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Số dư: ${creditState.balance.postCredits} lượt đăng tin',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        hasListingCredits
                            ? 'Đăng bài sẽ sử dụng 1 lượt đăng tin từ tài khoản của bạn.'
                            : 'Bạn đã hết lượt đăng bài. Vui lòng nạp thêm để xuất bản bài đăng.',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!hasListingCredits)
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.warning,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => context.push('/credits/buy'),
                    child: const Text(
                      'Nạp ngay',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          if (!state.highValuePolicyLoaded) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.amber.shade200),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, color: Colors.amber),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      state.highValuePolicyLoadFailed
                          ? 'Chưa tải được chính sách ngưỡng kiểm định.'
                          : 'Đang tải chính sách ngưỡng kiểm định…',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  TextButton(
                    onPressed: () => ref
                        .read(createListingNotifierProvider.notifier)
                        .loadHighValuePolicy(),
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          if (state.isHighValueListing) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.cyan.shade50,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.cyan.shade200),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.verified_outlined,
                    size: 20,
                    color: Colors.cyan.shade800,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Sản phẩm giá trị cao (giá lớn hơn ${currencyFormat.format(state.highValueThreshold)}): Sau khi gửi, bài sẽ ở trạng thái Chờ kiểm định trước khi đăng. Chưa trừ credit đăng tin cho đến khi kiểm định đạt.',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.cyan.shade900,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Final Submit Button
          SlButton(
            text: !state.highValuePolicyLoaded
                ? 'Tải Lại Chính Sách Kiểm Định Trước Khi Gửi'
                : (!hasListingCredits && !state.isHighValueListing)
                ? 'Hết Lượt Đăng (Bấm Nạp Thêm)'
                : state.isHighValueListing
                ? 'Gửi & Chuyển Sang Kiểm Định Trước Khi Đăng'
                : 'Xác Nhận Đăng Bán Ngay (-1 Credit)',
            icon: Icon(
              !state.highValuePolicyLoaded
                  ? Icons.refresh_rounded
                  : state.isHighValueListing
                  ? Icons.verified_user_outlined
                  : Icons.rocket_launch_rounded,
              color: Colors.white,
              size: 20,
            ),
            isLoading: state.isLoading,
            onPressed: !state.highValuePolicyLoaded
                ? () {
                    ref
                        .read(createListingNotifierProvider.notifier)
                        .loadHighValuePolicy();
                  }
                : (hasListingCredits || state.isHighValueListing)
                ? () async {
                    final success = await ref
                        .read(createListingNotifierProvider.notifier)
                        .submitPost();
                    if (!success && context.mounted) {
                      final latestState = ref.read(
                        createListingNotifierProvider,
                      );
                      // If REJECTED response returned cleanly, the inline banner shows full details.
                      if (latestState.submitResponse?.isRejected == true) {
                        return;
                      }
                      final err =
                          latestState.errorMessage ?? 'Lỗi khi đăng bài';
                      final lower = err.toLowerCase();
                      if (latestState.submitResponse?.isInsufficientCredit ==
                              true ||
                          lower.contains('insufficient_credit') ||
                          lower.contains('không đủ lượt') ||
                          lower.contains('hết lượt')) {
                        showDialog(
                          context: context,
                          builder: (dialogCtx) => AlertDialog(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            title: const Row(
                              children: [
                                Icon(
                                  Icons.stars_rounded,
                                  color: AppColors.error,
                                  size: 28,
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Không đủ credit đăng bài',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            content: const Text(
                              'Số dư lượt Đăng Bài của bạn không đủ để xuất bản bài đăng này. Vui lòng nạp thêm lượt đăng bài.',
                              style: TextStyle(fontSize: 13),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(dialogCtx),
                                child: const Text(
                                  'Để sau',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                onPressed: () {
                                  Navigator.pop(dialogCtx);
                                  context.push('/credits/buy');
                                },
                                child: const Text(
                                  'Nạp Lượt Đăng Bài',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(err),
                            backgroundColor: AppColors.error,
                          ),
                        );
                      }
                    }
                  }
                : () {
                    context.push('/credits/buy');
                  },
          ),
        ],
      ),
    );
  }
}
