import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../orders/domain/order_models.dart';
import '../../../orders/presentation/order_providers.dart';
import '../../domain/post_models.dart';
import '../create_listing_providers.dart';
import '../seller_listings_providers.dart';

Future<void> showPreListingInspectionSheet(
  BuildContext context, {
  required String postId,
  required String postTitle,
  required double postPrice,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _PreListingInspectionSheet(
      postId: postId,
      postTitle: postTitle,
      postPrice: postPrice,
    ),
  );
}

class _PreListingInspectionSheet extends ConsumerStatefulWidget {
  final String postId;
  final String postTitle;
  final double postPrice;

  const _PreListingInspectionSheet({
    required this.postId,
    required this.postTitle,
    required this.postPrice,
  });

  @override
  ConsumerState<_PreListingInspectionSheet> createState() =>
      _PreListingInspectionSheetState();
}

class _PreListingInspectionSheetState
    extends ConsumerState<_PreListingInspectionSheet> {
  final _currency = NumberFormat.currency(locale: 'vi_VN', symbol: 'đ');

  String _orderType = 'AT_CENTER';

  bool _loadingQuote = false;
  PreListingQuoteModel? _quote;

  bool _consentZin = false;
  bool _submitting = false;
  String? _createdOrderId;
  bool _feePaid = false;
  bool _restarting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      final state = ref.read(orderListNotifierProvider);
      if (state.inspectionOrders.isEmpty && !state.isLoading) {
        ref.read(orderListNotifierProvider.notifier).loadOrders();
      }
    });
  }

  SellerInspectionOrderModel? _findRestartablePreListingOrder(
    List<SellerInspectionOrderModel> orders,
  ) {
    final matches = orders
        .where((o) => o.postId == widget.postId && o.isPreListing)
        .toList();
    if (matches.isEmpty) return null;
    matches.sort((a, b) {
      final at = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bt = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bt.compareTo(at);
    });
    final latest = matches.first;
    final st = latest.status.trim().toUpperCase();
    if (st == 'PAYMENT_EXPIRED' || st == 'CANCELLED' || st == 'CANCELED') {
      return latest;
    }
    return null;
  }

  void _resetForRestart() {
    setState(() {
      _restarting = true;
      _quote = null;
      _createdOrderId = null;
      _feePaid = false;
      _consentZin = false;
      _error = null;
    });
  }

  Future<void> _fetchQuote() async {
    setState(() {
      _loadingQuote = true;
      _error = null;
      _quote = null;
      _createdOrderId = null;
      _feePaid = false;
    });
    try {
      final quote = await ref
          .read(postRepositoryProvider)
          .getPreListingQuote(postId: widget.postId, orderType: _orderType);
      if (!mounted) return;
      setState(() {
        _quote = quote;
        _loadingQuote = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingQuote = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _confirmInspection() async {
    final quote = _quote;
    if (quote == null || quote.quoteId.isEmpty) return;
    if (quote.isExpired) {
      setState(() {
        _error =
            'Báo giá kiểm định đã hết hạn (hiệu lực 15 phút). Vui lòng bấm lấy báo giá mới.';
      });
      return;
    }
    if (!_consentZin) {
      setState(() {
        _error = 'Vui lòng tích cam kết thiết bị nguyên zin / đúng mô tả.';
      });
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(postRepositoryProvider)
          .confirmPreListingInspection(
            postId: widget.postId,
            quoteId: quote.quoteId,
            sellerConsentZin: true,
          );
      final orderId =
          res['inspectionOrderId']?.toString() ?? res['id']?.toString();
      await ref.read(orderListNotifierProvider.notifier).loadOrders();
      await ref.read(sellerListingsNotifierProvider.notifier).loadListings();
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _createdOrderId = orderId;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _payNow() async {
    final orderId = _createdOrderId;
    if (orderId == null || orderId.isEmpty) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    final ok = await ref
        .read(orderListNotifierProvider.notifier)
        .payInspectionFee(orderId, preListingQuoteId: _quote?.quoteId);
    if (!mounted) return;
    if (ok) {
      await ref.read(sellerListingsNotifierProvider.notifier).loadListings();
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _feePaid = true;
      });
    } else {
      final err = ref.read(orderListNotifierProvider).errorMessage;
      setState(() {
        _submitting = false;
        _error =
            err ??
            'Thanh toán phí kiểm định thất bại. Vui lòng kiểm tra số dư ví.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final inspectionOrders = ref.watch(
      orderListNotifierProvider.select((s) => s.inspectionOrders),
    );
    final restartableOrder = !_restarting && _createdOrderId == null
        ? _findRestartablePreListingOrder(inspectionOrders)
        : null;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.86,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.cyan.shade50,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.verified_user_outlined,
                        color: Colors.cyan.shade800,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Kiểm Định Trước Khi Đăng',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${widget.postTitle} • ${_currency.format(widget.postPrice)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.cyan.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.cyan.shade200),
                  ),
                  child: Text(
                    'Thiết bị giá trị cao cần được kỹ thuật viên SecondLife kiểm định đạt chuẩn trước khi hiển thị công khai trên sàn. Hãy chọn hình thức kiểm định, lấy báo giá và thanh toán trong vòng 12 giờ.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.cyan.shade900,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.errorLight,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.error.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.error,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                if (restartableOrder != null) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.warningLight,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.warning.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.info_outline_rounded,
                              color: Color(0xFFB45309),
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    restartableOrder.status
                                                .trim()
                                                .toUpperCase() ==
                                            'PAYMENT_EXPIRED'
                                        ? 'Đơn kiểm định trước đó đã hết hạn thanh toán'
                                        : 'Đơn kiểm định trước đó đã bị hủy',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF92400E),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Bạn có thể thực hiện lại quy trình kiểm định trước khi đăng bằng cách chọn lại hình thức, lấy báo giá mới và xác nhận đơn mới.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF78350F),
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: _resetForRestart,
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text(
                            'Thực hiện lại',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else if (_createdOrderId == null) ...[
                  const Text(
                    '1. Chọn hình thức kiểm định',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _typeChip(
                          value: 'AT_CENTER',
                          title: 'Tại Trung Tâm',
                          subtitle: 'Gửi máy tới trạm KĐ',
                          icon: Icons.storefront_outlined,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _typeChip(
                          value: 'AT_HOME',
                          title: 'Tại Nhà',
                          subtitle: 'Kỹ thuật viên đến tận nơi',
                          icon: Icons.home_repair_service_outlined,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  OutlinedButton.icon(
                    onPressed: _loadingQuote ? null : _fetchQuote,
                    icon: _loadingQuote
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.calculate_outlined, size: 18),
                    label: Text(
                      _quote == null
                          ? 'Lấy Báo Giá Kiểm Định'
                          : 'Cập Nhật Báo Giá',
                    ),
                  ),

                  if (_quote != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        children: [
                          if (_quote!.orderType == 'AT_CENTER') ...[
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _quote!.inspectionCenterName?.isNotEmpty == true
                                    ? 'Trung tâm theo báo giá: ${_quote!.inspectionCenterName}'
                                    : 'Trung tâm theo báo giá: Trung tâm kiểm định SecondLife',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                          _feeRow(
                            'Phí kiểm định cơ bản',
                            _quote!.baseInspectionFee,
                          ),
                          if (_quote!.orderType == 'AT_CENTER') ...[
                            _feeRow('Cước gửi tới trạm', _quote!.shippingFee),
                            _feeRow(
                              'Dự phòng cước hoàn trả',
                              _quote!.returnShippingReserveFee,
                            ),
                          ] else
                            _feeRow(
                              'Phí di chuyển kỹ thuật viên (2 chiều)',
                              _quote!.travelFee,
                            ),
                          const Divider(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Text(
                                  'Tổng phí cần thanh toán',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  _currency.format(_quote!.totalFee),
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_quote!.expiresAt != null) ...[
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Báo giá có hiệu lực đến: ${DateFormat('HH:mm dd/MM/yyyy').format(_quote!.expiresAt!.toLocal())}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _consentZin,
                      activeColor: AppColors.primary,
                      title: const Text(
                        'Tôi cam kết thiết bị nguyên zin / đúng tình trạng đã mô tả.',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onChanged: (v) =>
                          setState(() => _consentZin = v ?? false),
                    ),
                    const SizedBox(height: 8),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _submitting ? null : _confirmInspection,
                      icon: _submitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_circle_outline, size: 18),
                      label: const Text(
                        'Xác Nhận & Tạo Đơn Kiểm Định',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ] else ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.successLight,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.success.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.success,
                          size: 40,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _feePaid
                              ? 'Đã Thanh Toán Phí Kiểm Định!'
                              : 'Đã Tạo Đơn Kiểm Định Trước Khi Đăng!',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _feePaid
                              ? 'Đơn kiểm định #${_createdOrderId!.substring(0, _createdOrderId!.length.clamp(0, 8))} đã sẵn sàng. Bạn có thể theo dõi và đặt lịch hẹn tại mục Đơn Kiểm Định.'
                              : 'Vui lòng thanh toán phí ${_currency.format(_quote?.totalFee ?? 0)} trong hạn 12 giờ từ Ví SecondLife để hệ thống tiến hành kiểm định.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (!_feePaid)
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _submitting ? null : _payNow,
                      icon: _submitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.payment, size: 18),
                      label: Text(
                        'Thanh Toán Ngay (${_currency.format(_quote?.totalFee ?? 0)})',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      final router = GoRouter.of(context);
                      ref.read(createListingNotifierProvider.notifier).reset();
                      Navigator.pop(context);
                      router.push('/orders', extra: const {'mode': 1});
                    },
                    icon: const Icon(Icons.assignment_outlined, size: 18),
                    label: const Text('Đi Tới Mục Đơn Kiểm Định'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _typeChip({
    required String value,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final selected = _orderType == value;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() {
        _orderType = value;
        _quote = null;
        _error = null;
      }),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.08)
              : AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              size: 20,
              color: selected ? AppColors.primary : AppColors.textSecondary,
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: selected ? AppColors.primary : AppColors.textPrimary,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _feeRow(String label, double amount) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _currency.format(amount),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
