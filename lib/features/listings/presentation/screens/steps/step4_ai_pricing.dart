import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:secondlife_app_seller/core/theme/app_colors.dart';
import 'package:secondlife_app_seller/features/credits/presentation/credit_providers.dart';
import 'package:secondlife_app_seller/features/listings/presentation/widgets/vnd_currency_formatter.dart';
import 'package:secondlife_app_seller/shared/widgets/sl_button.dart';
import 'package:secondlife_app_seller/shared/widgets/sl_text_field.dart';
import 'package:secondlife_app_seller/features/listings/presentation/create_listing_providers.dart';

class Step4AiPricing extends ConsumerStatefulWidget {
  const Step4AiPricing({super.key});

  @override
  ConsumerState<Step4AiPricing> createState() => _Step4AiPricingState();
}

class _Step4AiPricingState extends ConsumerState<Step4AiPricing> {
  final _priceController = TextEditingController();
  final _currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: 'đ');
  bool _showHistory = false;

  @override
  void initState() {
    super.initState();
    final state = ref.read(createListingNotifierProvider);
    if (state.userPriceVnd > 0) {
      _priceController.text = formatVndInput(state.userPriceVnd);
    }
    Future.microtask(
      () => ref
          .read(createListingNotifierProvider.notifier)
          .loadValuationHistory(),
    );
  }

  @override
  void dispose() {
    _priceController.dispose();
    super.dispose();
  }

  void _applyPrice(double price) {
    setState(() {
      _priceController.text = formatVndInput(price);
    });
    ref.read(createListingNotifierProvider.notifier).setUserPrice(price);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(createListingNotifierProvider);
    final creditState = ref.watch(creditNotifierProvider);
    final est = state.priceEstimation;
    final hasValuationCredits = creditState.balance.valuationCredits > 0;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Credits status banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: hasValuationCredits
                  ? AppColors.infoLight
                  : AppColors.warningLight,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: hasValuationCredits ? AppColors.info : AppColors.warning,
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  hasValuationCredits
                      ? Icons.auto_awesome
                      : Icons.warning_amber_rounded,
                  color: hasValuationCredits
                      ? AppColors.info
                      : AppColors.warning,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Số dư: ${creditState.balance.valuationCredits} lượt định giá AI',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        hasValuationCredits
                            ? 'Mỗi lần chạy thuật toán định giá sẽ sử dụng 1 Valuation Credit.'
                            : 'Bạn đã hết lượt định giá AI. Vui lòng nạp thêm để tiếp tục.',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!hasValuationCredits)
                  TextButton(
                    onPressed: () => context.push('/credits/buy'),
                    child: const Text(
                      'Mua thêm',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Run AI Estimation Button
          SlButton(
            text: est == null
                ? 'Chạy Định Giá AI Thị Trường (-1 Credit)'
                : 'Định Giá Lại (-1 Credit)',
            icon: const Icon(
              Icons.psychology_outlined,
              color: Colors.white,
              size: 20,
            ),
            isLoading: state.isLoading,
            onPressed: hasValuationCredits
                ? () async {
                    final ok = await ref
                        .read(createListingNotifierProvider.notifier)
                        .estimatePrice();
                    if (!context.mounted) return;
                    if (ok) {
                      final updatedEst = ref
                          .read(createListingNotifierProvider)
                          .priceEstimation;
                      if (updatedEst != null && updatedEst.estimatedPrice > 0) {
                        _applyPrice(updatedEst.estimatedPrice);
                      }
                    } else {
                      final err =
                          ref.read(createListingNotifierProvider).errorMessage ??
                          'Định giá AI thất bại. Vui lòng thử lại.';
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(err),
                          backgroundColor: AppColors.error,
                        ),
                      );
                    }
                  }
                : null,
          ),
          if (state.errorMessage != null && state.errorMessage!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.errorLight,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 18,
                    color: AppColors.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      state.errorMessage!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (state.valuationHistory.isNotEmpty) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => setState(() => _showHistory = !_showHistory),
                icon: Icon(
                  _showHistory ? Icons.expand_less : Icons.history_rounded,
                  size: 18,
                ),
                label: Text(
                  'Lịch sử định giá (${state.valuationHistory.length})',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
            if (_showHistory)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: state.valuationHistory.take(5).map((item) {
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        _currencyFormat.format(item.estimatedPrice),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: AppColors.primary,
                        ),
                      ),
                      subtitle: Text(
                        'Khoảng: ${_currencyFormat.format(item.priceMin)} - ${_currencyFormat.format(item.priceMax)}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: TextButton(
                        onPressed: () => _applyPrice(item.estimatedPrice),
                        child: const Text('Dùng giá'),
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
          const SizedBox(height: 16),

          // AI Estimation Results Card
          if (est != null) ...[
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.3),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.06),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      const Text(
                        'Kết Quả Định Giá AI',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.successLight,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Độ tin cậy ${(est.confidence * 100).round()}%',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.success,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),

                  // Recommended Price
                  Center(
                    child: Column(
                      children: [
                        const Text(
                          'Giá khuyến nghị thanh lý nhanh',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _currencyFormat.format(est.estimatedPrice),
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Min-Max Range
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const Text(
                              'Khoảng giá thấp',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _currencyFormat.format(est.priceMin),
                              textAlign: TextAlign.center,
                              softWrap: true,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.arrow_forward,
                        size: 16,
                        color: AppColors.textMuted,
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const Text(
                              'Khoảng giá cao',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _currencyFormat.format(est.priceMax),
                              textAlign: TextAlign.center,
                              softWrap: true,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  if (est.reasoning.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Phân tích: ${est.reasoning}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),
                  Center(
                    child: TextButton.icon(
                      icon: const Icon(Icons.check, size: 16),
                      label: const Text('Áp dụng mức giá khuyến nghị này'),
                      onPressed: () => _applyPrice(est.estimatedPrice),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],

          SlTextField(
            label: 'Giá Bán Mong Muốn Của Bạn (VNĐ) *',
            hint: 'VD: 850.000',
            controller: _priceController,
            keyboardType: TextInputType.number,
            inputFormatters: const [VndCurrencyInputFormatter()],
            onChanged: (val) {
              final parsed = parseVndDigits(val);
              ref
                  .read(createListingNotifierProvider.notifier)
                  .setUserPrice(parsed);
            },
          ),
          const SizedBox(height: 6),
          const Text(
            'Mức giá hợp lệ từ 1.000đ đến 1.000.000.000đ (1 tỷ VNĐ).',
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),

          if (!state.highValuePolicyLoaded)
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
                          ? 'Chưa tải được chính sách ngưỡng kiểm định từ máy chủ.'
                          : 'Đang tải chính sách ngưỡng kiểm định từ máy chủ…',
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
          if (!state.highValuePolicyLoaded) const SizedBox(height: 12),

          // High-value threshold notice (fetched from /api/v1/inspection/high-value-policy)
          if (state.isHighValueListing)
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sản phẩm giá trị cao (giá lớn hơn ${_currencyFormat.format(state.highValueThreshold)}):',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: Colors.cyan.shade900,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Bài đăng sẽ tự động chuyển sang quy trình Kiểm định chất lượng của Kỹ thuật viên (PENDING_INSPECTION) trước khi hiển thị công khai trên Sàn. Chưa trừ credit Đăng tin cho tới khi kiểm định đạt chuẩn.',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.cyan.shade900,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 24),

          // Next Step Button (to Step 5)
          SlButton(
            text: 'Tiếp Tục: Sang Bước 5 (Xem Lại & Gửi Đăng Bài)',
            icon: const Icon(
              Icons.arrow_forward_rounded,
              color: Colors.white,
              size: 20,
            ),
            onPressed: state.highValuePolicyLoaded
                ? () {
                    final price = parseVndDigits(_priceController.text);
                    if (price < CreateListingState.minSellingPriceVnd) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Vui lòng nhập giá bán tối thiểu 1.000đ.',
                          ),
                          backgroundColor: AppColors.error,
                        ),
                      );
                      return;
                    }
                    if (price > CreateListingState.maxSellingPriceVnd) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Giá bán không được vượt quá 1.000.000.000đ (1 tỷ VNĐ).',
                          ),
                          backgroundColor: AppColors.error,
                        ),
                      );
                      return;
                    }
                    ref
                        .read(createListingNotifierProvider.notifier)
                        .setUserPrice(price);
                    ref
                        .read(createListingNotifierProvider.notifier)
                        .goToStep(4);
                  }
                : null,
          ),
        ],
      ),
    );
  }
}
