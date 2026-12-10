import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:secondlife_app_seller/core/theme/app_colors.dart';
import 'package:secondlife_app_seller/features/auth/presentation/auth_providers.dart';
import 'package:secondlife_app_seller/features/onboarding/presentation/onboarding_providers.dart';
import 'package:secondlife_app_seller/features/shipments/data/shipment_repository.dart';
import 'package:secondlife_app_seller/features/shipments/domain/shipment_models.dart';
import 'package:secondlife_app_seller/features/shipments/presentation/widgets/tamper_seal_lookup_sheet.dart';
import 'package:secondlife_app_seller/shared/widgets/sl_badge.dart';
import 'package:secondlife_app_seller/shared/widgets/sl_qr_code.dart';
import 'package:secondlife_app_seller/shared/widgets/inspection_deadline_countdown.dart';
import '../../domain/order_models.dart';
import '../order_providers.dart';
import '../widgets/digital_inspection_certificate_sheet.dart';
import '../widgets/seller_inspection_return_fee_card.dart';

const List<({String label, String code})> kSellerInspectionStatusFilters = [
  (label: 'Tất cả', code: 'ALL'),
  (label: 'Chờ duyệt', code: 'WAITING_APPROVAL'),
  (label: 'Chờ thanh toán', code: 'WAITING_PAYMENT'),
  (label: 'Chờ hẹn / Trung tâm kiểm định', code: 'PENDING_DISPATCH_SCHEDULE'),
  (label: 'Đang kiểm định', code: 'IN_PROGRESS'),
  (label: 'Đạt', code: 'PASSED'),
  (label: 'Không đạt', code: 'FAILED'),
];

List<SellerInspectionOrderModel> filterSellerInspectionOrders(
  List<SellerInspectionOrderModel> orders, {
  required String statusGroup,
  required String query,
}) {
  final q = query.trim().toLowerCase();
  return orders.where((order) {
    final s = order.status.trim().toUpperCase();
    final matchesStatus = switch (statusGroup) {
      'ALL' => true,
      'WAITING_APPROVAL' =>
        s == 'WAITING_SELLER_APPROVAL' || s == 'WAITING_BUYER_APPROVAL',
      'WAITING_PAYMENT' =>
        s == 'WAITING_FEE_PAYMENT' || s == 'PENDING_FINAL_PAYMENT',
      'PENDING_DISPATCH_SCHEDULE' =>
        s == 'CONFIRMED_PENDING_DISPATCH' ||
            s == 'DISPATCHED' ||
            s == 'SCHEDULED' ||
            s == 'RECEIVED_AT_CENTER' ||
            s == 'AT_CENTER_RECEIVED' ||
            s == 'AWAITING_INSPECTION' ||
            s == 'WAITING_INSPECTION' ||
            s == 'WAITING_INSPECTOR',
      'IN_PROGRESS' => s == 'IN_PROGRESS' || s == 'INSPECTING',
      'PASSED' =>
        s == 'PASSED' ||
            s == 'COMPLETED' ||
            s == 'PAID_PENDING_DELIVERY' ||
            s == 'DELIVERING_TO_BUYER' ||
            s == 'FINAL_PAYMENT_PAID',
      'FAILED' =>
        s == 'FAILED' ||
            s == 'REJECTED' ||
            s == 'CANCELLED' ||
            s == 'CANCELED' ||
            s == 'EXPIRED' ||
            s == 'PAYMENT_EXPIRED',
      _ => true,
    };
    if (!matchesStatus) return false;
    if (q.isEmpty) return true;
    return order.postTitle.toLowerCase().contains(q) ||
        order.buyerName.toLowerCase().contains(q) ||
        order.id.toLowerCase().contains(q) ||
        (order.inspectionCenterName?.toLowerCase().contains(q) ?? false);
  }).toList();
}

List<({String id, String title, String? note})> parseFailedChecklistItems(
  String? checklistResultJson,
) {
  final raw = checklistResultJson?.trim();
  if (raw == null || raw.isEmpty) return const [];
  try {
    final decoded = jsonDecode(raw);
    List<dynamic> rawItems = const [];
    if (decoded is List) {
      rawItems = decoded;
    } else if (decoded is Map) {
      final candidate = decoded['items'] ?? decoded['checklistResults'];
      if (candidate is List) rawItems = candidate;
    }
    final failed = <({String id, String title, String? note})>[];
    for (final entry in rawItems) {
      if (entry is! Map) continue;
      final passed = entry['isPassed'] ?? entry['passed'];
      if (passed != false) continue;
      final id =
          (entry['itemId'] ?? entry['checklistItemId'] ?? entry['id'] ?? '')
              .toString()
              .trim();
      final title =
          (entry['title'] ??
                  entry['itemTitle'] ??
                  entry['name'] ??
                  'Hạng mục không đạt')
              .toString()
              .trim();
      final note = (entry['note'] ?? entry['inspectorNote'] ?? '')
          .toString()
          .trim();
      if (id.isNotEmpty) {
        failed.add((id: id, title: title, note: note.isEmpty ? null : note));
      }
    }
    return failed;
  } catch (_) {
    return const [];
  }
}

bool isSameAppointmentMinute(DateTime a, DateTime b) {
  final la = a.toLocal();
  final lb = b.toLocal();
  return la.year == lb.year &&
      la.month == lb.month &&
      la.day == lb.day &&
      la.hour == lb.hour &&
      la.minute == lb.minute;
}

String? validateSellerRescheduleSlot({
  required DateTime proposedAt,
  required String? appointmentStatus,
  DateTime? counterScheduledAt,
  DateTime? previousScheduledAt,
}) {
  final isCountered =
      appointmentStatus?.trim().toUpperCase() == 'COUNTERED_BY_CENTER';
  if (isCountered &&
      counterScheduledAt != null &&
      isSameAppointmentMinute(proposedAt, counterScheduledAt)) {
    return 'Thời gian bạn chọn trùng với lịch Trung tâm vừa đề xuất. Vui lòng chọn khung giờ khác hoặc bấm Đồng ý lịch này.';
  }
  if (previousScheduledAt != null &&
      isSameAppointmentMinute(proposedAt, previousScheduledAt)) {
    return 'Lịch hẹn mới phải khác thời gian bạn đã đề xuất trước đó.';
  }
  return null;
}

String? validateInspectionRejectReason(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return 'Vui lòng nhập lý do từ chối (từ 10 đến 100 ký tự).';
  }
  if (trimmed.length < 10) {
    return 'Lý do từ chối cần tối thiểu 10 ký tự (hiện tại ${trimmed.length}/100).';
  }
  if (trimmed.length > 100) {
    return 'Lý do từ chối không được vượt quá 100 ký tự (hiện tại ${trimmed.length}/100).';
  }
  return null;
}

bool isInspectionOrderFailed(SellerInspectionOrderModel order) {
  final st = order.status.trim().toUpperCase();
  final cs = (order.customerStatus ?? '').trim().toUpperCase();
  return st == 'FAILED' ||
      st == 'REJECTED' ||
      cs == 'FAILED' ||
      cs == 'INSPECTION_FAILED';
}

bool isInspectionOrderPassed(SellerInspectionOrderModel order) {
  if (isInspectionOrderFailed(order)) return false;
  final st = order.status.trim().toUpperCase();
  return st == 'PASSED' ||
      st == 'COMPLETED' ||
      st == 'PAID_PENDING_DELIVERY' ||
      st == 'DELIVERING_TO_BUYER' ||
      st == 'FINAL_PAYMENT_PAID';
}

bool shouldHideInspectionFeeBreakdown(SellerInspectionOrderModel order) {
  final st = order.status.trim().toUpperCase();
  return st == 'CANCELLED' || st == 'CANCELED' || st == 'PAYMENT_EXPIRED';
}

class SellerOrdersScreen extends ConsumerStatefulWidget {
  final int initialMode;
  final String? inspectionOrderId;
  final String? focusedOrderId;
  const SellerOrdersScreen({
    super.key,
    this.initialMode = 0,
    this.inspectionOrderId,
    this.focusedOrderId,
  });

  @override
  ConsumerState<SellerOrdersScreen> createState() => _SellerOrdersScreenState();
}

class _SellerOrdersScreenState extends ConsumerState<SellerOrdersScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _searchController = TextEditingController();
  final _inspectionSearchController = TextEditingController();
  final _currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: 'đ');
  final _dateTimeFormat = DateFormat('dd/MM/yyyy HH:mm');
  late int _mainModeIndex; // 0: Đơn hàng, 1: Đơn kiểm định
  String _inspectionStatusFilter = 'ALL';
  final Set<String> _busyActions = <String>{};
  bool _openedFocusedOrder = false;

  String _shortId(String id) => id.length > 8 ? id.substring(0, 8) : id;

  Future<bool> _confirmAction({
    required String title,
    required String message,
    required String confirmLabel,
    Color confirmColor = AppColors.primary,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: Text(
          message,
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: confirmColor),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              confirmLabel,
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _runLockedAction(
    String lockKey,
    Future<void> Function() action,
  ) async {
    if (_busyActions.contains(lockKey)) return;
    setState(() => _busyActions.add(lockKey));
    try {
      await action();
    } finally {
      if (mounted) {
        setState(() => _busyActions.remove(lockKey));
      }
    }
  }

  void _showOrderDetailSheet(
    SellerOrderModel order, {
    ShipmentTrackingModel? activeShipment,
  }) {
    final loadedShipments =
        ref.read(orderListNotifierProvider).orderShipmentsByOrder[order.id] ??
        const <ShipmentTrackingModel>[];
    final resolvedShipment =
        activeShipment ??
        loadedShipments
            .where((s) => s.isReturnLeg && !s.isInterruptedOrRebookable)
            .lastOrNull ??
        loadedShipments
            .where((s) => !s.isReturnLeg && !s.isInterruptedOrRebookable)
            .lastOrNull;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _SellerOrderDetailSheet(
        order: order,
        activeShipment: resolvedShipment,
        cachedCommission:
            ref.read(orderListNotifierProvider).commissionsByOrder[order.id],
        shortId: _shortId(
          (order.orderNumber ?? '').isNotEmpty ? order.orderNumber! : order.id,
        ),
        currencyFormat: _currencyFormat,
        dateTimeFormat: _dateTimeFormat,
      ),
    );
  }

  final List<({String label, OrderStatus? status})> _tabs = [
    (label: 'Tất cả', status: null),
    (label: 'Chờ người mua thanh toán', status: OrderStatus.pendingPayment),
    (label: 'Chờ xử lý', status: OrderStatus.pending),
    (label: 'Đã xác nhận', status: OrderStatus.confirmed),
    (label: 'Chờ trả tiền sau kiểm định', status: OrderStatus.pendingFinalPayment),
    (label: 'Đang giao', status: OrderStatus.shipping),
    (label: 'Hoàn tất', status: OrderStatus.delivered),
    (label: 'Đã hủy / Quá hạn', status: OrderStatus.cancelled),
  ];

  @override
  void initState() {
    super.initState();
    _mainModeIndex = widget.initialMode;
    _tabController = TabController(length: _tabs.length, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        final selectedTab = _tabs[_tabController.index];
        ref
            .read(orderListNotifierProvider.notifier)
            .loadOrders(
              status: selectedTab.status,
              query: _searchController.text.trim(),
            );
      }
    });
    if (widget.inspectionOrderId == null) {
      Future.microtask(() {
        if (mounted) _reloadOrders();
      });
    }
  }

  void _reloadOrders() {
    final orderId = widget.inspectionOrderId;
    if (orderId != null) {
      ref.invalidate(sellerInspectionOrderProvider(orderId));
    } else {
      ref
          .read(orderListNotifierProvider.notifier)
          .loadOrders(
            status: _tabs[_tabController.index].status,
            query: _searchController.text.trim(),
          );
    }
  }

  Widget _buildLoadError(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _reloadOrders,
              icon: const Icon(Icons.refresh),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInspectionOrderDetail(OrderListState state) {
    final orderId = widget.inspectionOrderId!;
    return ref
        .watch(sellerInspectionOrderProvider(orderId))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => _buildLoadError(
            'Không thể tải đề xuất kiểm định: $error',
          ),
          data: (order) => RefreshIndicator(
            onRefresh: () async {
              final refreshed = ref.refresh(sellerInspectionOrderProvider(orderId).future);
              await refreshed;
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [_buildInspectionOrderCard(order, state)],
            ),
          ),
        );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    _inspectionSearchController.dispose();
    super.dispose();
  }

  void _showCancelDialog(BuildContext context, String orderId) {
    String selectedReasonCode = 'SELLER_OUT_OF_STOCK';
    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text('Hủy Đơn Hàng'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Chọn lý do hủy đơn theo quy định. Tiền ký quỹ sẽ được hoàn trả 100% cho người mua và điểm uy tín có thể bị ảnh hưởng.',
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                RadioGroup<String>(
                  groupValue: selectedReasonCode,
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedReasonCode = v);
                  },
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        value: 'SELLER_OUT_OF_STOCK',
                        activeColor: AppColors.error,
                        title: Text(
                          'Hết hàng / Không còn thiết bị',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        value: 'SELLER_CANNOT_FULFILL',
                        activeColor: AppColors.error,
                        title: Text(
                          'Không thể đáp ứng / bàn giao đơn',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Không'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () async {
                Navigator.pop(dialogCtx);
                final success = await ref
                    .read(orderListNotifierProvider.notifier)
                    .cancelOrder(orderId, selectedReasonCode);
                if (mounted) {
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    SnackBar(
                      content: Text(
                        success
                            ? 'Đã hủy đơn hàng thành công'
                            : (ref
                                      .read(orderListNotifierProvider)
                                      .errorMessage ??
                                  'Lỗi khi hủy đơn hàng'),
                      ),
                      backgroundColor: success
                          ? AppColors.success
                          : AppColors.error,
                    ),
                  );
                }
              },
              child: const Text(
                'Xác nhận hủy',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showRespondInspectionDialog(
    SellerInspectionOrderModel order,
    String action,
  ) {
    bool consentZin = false;
    final reasonCtrl = TextEditingController();
    String? rejectError;
    int counterBuyerFeePercent = order.buyerFeePercent ?? 50;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          String title = 'Phê Duyệt Kiểm Định';
          if (action == 'REJECT') title = 'Từ Chối Kiểm Định';
          if (action == 'COUNTER') title = 'Đề Xuất Tỷ Lệ Chia Phí';

          final sellerPct = 100 - counterBuyerFeePercent;
          final derivedFeePayer = counterBuyerFeePercent >= 100
              ? 'BUYER_PAYS'
              : (counterBuyerFeePercent <= 0 ? 'SELLER_PAYS' : 'SPLIT_50_50');

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (action == 'ACCEPT') ...[
                    const Text(
                      'Bằng việc đồng ý, bạn xác nhận sản phẩm đúng như mô tả và sẵn sàng cho quy trình kiểm định.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: consentZin,
                      activeColor: AppColors.primary,
                      title: const Text(
                        'Tôi cam kết máy nguyên zin / đúng tình trạng mô tả',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      onChanged: (val) =>
                          setDialogState(() => consentZin = val ?? false),
                    ),
                  ] else if (action == 'REJECT') ...[
                    const Text(
                      'Vui lòng nhập lý do từ chối yêu cầu kiểm định từ người mua (10–100 ký tự):',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: reasonCtrl,
                      maxLines: 3,
                      maxLength: 100,
                      onChanged: (val) {
                        setDialogState(() {
                          rejectError = val.trim().isEmpty
                              ? null
                              : validateInspectionRejectReason(val);
                        });
                      },
                      decoration: InputDecoration(
                        hintText: 'Nhập lý do từ chối (10–100 ký tự)...',
                        border: const OutlineInputBorder(),
                        errorText: rejectError,
                        counterText: '${reasonCtrl.text.trim().length}/100 ký tự',
                      ),
                    ),
                  ] else if (action == 'COUNTER') ...[
                    const Text(
                      'Chọn tỷ lệ chia phí kiểm định bạn muốn đề xuất lại cho người mua:',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Người mua: $counterBuyerFeePercent%',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: AppColors.primary,
                            ),
                          ),
                          Text(
                            'Bạn chịu: $sellerPct%',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Slider(
                      value: counterBuyerFeePercent.toDouble(),
                      min: 0,
                      max: 100,
                      divisions: 20,
                      label: '$counterBuyerFeePercent%',
                      activeColor: AppColors.primary,
                      onChanged: (val) => setDialogState(
                        () => counterBuyerFeePercent = val.round(),
                      ),
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [100, 70, 50, 30, 0].map((pct) {
                        final selected = counterBuyerFeePercent == pct;
                        return ChoiceChip(
                          label: Text(
                            pct == 100
                                ? 'Người mua 100%'
                                : (pct == 0
                                      ? 'Người bán 100%'
                                      : 'Mua $pct% / Bán ${100 - pct}%'),
                            style: const TextStyle(fontSize: 11),
                          ),
                          selected: selected,
                          onSelected: (_) => setDialogState(
                            () => counterBuyerFeePercent = pct,
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Hủy'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: action == 'REJECT'
                      ? AppColors.error
                      : AppColors.primary,
                ),
                onPressed: () async {
                  if (action == 'ACCEPT' && !consentZin) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Vui lòng tích cam kết máy nguyên zin'),
                        backgroundColor: AppColors.warning,
                      ),
                    );
                    return;
                  }
                  if (action == 'REJECT') {
                    final err = validateInspectionRejectReason(reasonCtrl.text);
                    if (err != null) {
                      setDialogState(() => rejectError = err);
                      return;
                    }
                  }
                  final rejectionText = reasonCtrl.text.trim();
                  Navigator.pop(ctx);
                  final ok = await ref
                      .read(orderListNotifierProvider.notifier)
                      .respondInspection(
                        order.id,
                        action: action,
                        sellerConsentZin: action == 'ACCEPT' ? true : null,
                        rejectionReason: action == 'REJECT'
                            ? rejectionText
                            : null,
                        counterFeePayer: action == 'COUNTER'
                            ? derivedFeePayer
                            : null,
                        counterBuyerFeePercent: action == 'COUNTER'
                            ? counterBuyerFeePercent
                            : null,
                      );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          ok
                              ? 'Đã cập nhật phản hồi kiểm định'
                              : (ref
                                        .read(orderListNotifierProvider)
                                        .errorMessage ??
                                    'Không thể cập nhật phản hồi'),
                        ),
                        backgroundColor: ok
                            ? AppColors.success
                            : AppColors.error,
                      ),
                    );
                  }
                },
                child: Text(
                  action == 'REJECT' ? 'Xác nhận từ chối' : 'Xác nhận',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        },
      ),
    ).whenComplete(reasonCtrl.dispose);
  }

  void _showScheduleAppointmentDialog(SellerInspectionOrderModel order) {
    final now = DateTime.now();
    bool isSameDay(DateTime a, DateTime b) =>
        a.year == b.year && a.month == b.month && a.day == b.day;
    bool isShiftPassed(DateTime date, String shift) {
      if (!isSameDay(date, DateTime.now())) return false;
      final slot = DateTime(
        date.year,
        date.month,
        date.day,
        shift == 'MORNING' ? 9 : 14,
        0,
      );
      return !slot.isAfter(DateTime.now());
    }

    final bothPassedToday =
        isShiftPassed(now, 'MORNING') && isShiftPassed(now, 'AFTERNOON');
    final minDate = bothPassedToday
        ? DateTime(now.year, now.month, now.day + 1)
        : DateTime(now.year, now.month, now.day);

    DateTime selectedDate =
        order.appointmentScheduledAt?.toLocal() ??
        DateTime(now.year, now.month, now.day + 1);
    if (selectedDate.isBefore(minDate)) {
      selectedDate = DateTime(now.year, now.month, now.day + 1);
    }
    String selectedShift =
        (order.appointmentShift?.toUpperCase() == 'AFTERNOON')
        ? 'AFTERNOON'
        : 'MORNING';
    if (isShiftPassed(selectedDate, selectedShift)) {
      selectedShift = isShiftPassed(selectedDate, 'AFTERNOON')
          ? 'MORNING'
          : 'AFTERNOON';
    }
    final noteCtrl = TextEditingController(text: order.appointmentNote ?? '');
    String? scheduleValidationError;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final morningPassed = isShiftPassed(selectedDate, 'MORNING');
          final afternoonPassed = isShiftPassed(selectedDate, 'AFTERNOON');
          if (selectedShift == 'MORNING' && morningPassed && !afternoonPassed) {
            selectedShift = 'AFTERNOON';
          }
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text(
              'Đặt Lịch Hẹn Kỹ Thuật Viên Tại Nhà',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Chọn ngày và ca thuận tiện để Kỹ thuật viên đến kiểm định thiết bị tại địa chỉ của bạn:',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () async {
                      final currentNow = DateTime.now();
                      final firstAllowed =
                          isShiftPassed(currentNow, 'AFTERNOON')
                          ? DateTime(
                              currentNow.year,
                              currentNow.month,
                              currentNow.day + 1,
                            )
                          : DateTime(
                              currentNow.year,
                              currentNow.month,
                              currentNow.day,
                            );
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: selectedDate.isBefore(firstAllowed)
                            ? firstAllowed
                            : selectedDate,
                        firstDate: firstAllowed,
                        lastDate: currentNow.add(const Duration(days: 14)),
                      );
                      if (picked != null) {
                        setDialogState(() {
                          selectedDate = picked;
                          scheduleValidationError = null;
                          if (selectedShift == 'MORNING' &&
                              isShiftPassed(picked, 'MORNING') &&
                              !isShiftPassed(picked, 'AFTERNOON')) {
                            selectedShift = 'AFTERNOON';
                          }
                        });
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(color: AppColors.border),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              DateFormat('dd/MM/yyyy').format(selectedDate),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          const Text(
                            'Đổi ngày',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Chọn ca kiểm định *',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: Text(
                          morningPassed
                              ? 'Ca sáng (đã qua)'
                              : 'Ca sáng (08:30 - 12:00)',
                        ),
                        selected: selectedShift == 'MORNING' && !morningPassed,
                        onSelected: morningPassed
                            ? null
                            : (_) => setDialogState(() {
                                selectedShift = 'MORNING';
                                scheduleValidationError = null;
                              }),
                      ),
                      ChoiceChip(
                        label: Text(
                          afternoonPassed
                              ? 'Ca chiều (đã qua)'
                              : 'Ca chiều (13:30 - 17:30)',
                        ),
                        selected:
                            selectedShift == 'AFTERNOON' && !afternoonPassed,
                        onSelected: afternoonPassed
                            ? null
                            : (_) => setDialogState(() {
                                selectedShift = 'AFTERNOON';
                                scheduleValidationError = null;
                              }),
                      ),
                    ],
                  ),
                  if (scheduleValidationError != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.errorLight,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.error.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        scheduleValidationError!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.error,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Ghi chú cho kỹ thuật viên (tuỳ chọn)',
                      hintText: 'VD: Gọi trước 30 phút, gửi xe hầm B1...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Hủy'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                ),
                onPressed: () async {
                  final scheduledAt = DateTime(
                    selectedDate.year,
                    selectedDate.month,
                    selectedDate.day,
                    selectedShift == 'MORNING' ? 9 : 14,
                    0,
                  );
                  if (!scheduledAt.isAfter(DateTime.now())) {
                    setDialogState(() {
                      scheduleValidationError =
                          'Ca hẹn đã chọn đã qua giờ. Vui lòng chọn ca hoặc ngày khác.';
                    });
                    return;
                  }
                  final slotError = validateSellerRescheduleSlot(
                    proposedAt: scheduledAt,
                    appointmentStatus: order.appointmentStatus,
                    counterScheduledAt: order.counterScheduledAt,
                    previousScheduledAt: order.appointmentScheduledAt,
                  );
                  if (slotError != null) {
                    setDialogState(() {
                      scheduleValidationError = slotError;
                    });
                    return;
                  }
                  final note = noteCtrl.text.trim();
                  Navigator.pop(ctx);
                  final ok = await ref
                      .read(orderListNotifierProvider.notifier)
                      .scheduleAppointment(
                        order.id,
                        scheduledAt: scheduledAt,
                        shift: selectedShift,
                        note: note.isNotEmpty ? note : null,
                      );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          ok
                              ? 'Đã gửi lịch hẹn kiểm định tại nhà thành công'
                              : (ref
                                        .read(orderListNotifierProvider)
                                        .errorMessage ??
                                    'Không thể đặt lịch hẹn'),
                        ),
                        backgroundColor: ok
                            ? AppColors.success
                            : AppColors.error,
                      ),
                    );
                  }
                },
                child: const Text(
                  'Xác nhận đặt lịch',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        },
      ),
    ).whenComplete(noteCtrl.dispose);
  }

  void _showHomeCheckInCodeSheet(SellerInspectionOrderModel order) async {
    if (order.homeCheckInExpired) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Đã quá 30 phút sau giờ hẹn. Vui lòng liên hệ trung tâm để hẹn lại.',
          ),
        ),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final state = ref.watch(orderListNotifierProvider);
          final cachedCode = state.homeCheckInCodes[order.id];
          final code = (cachedCode != null && cachedCode.isNotEmpty)
              ? cachedCode
              : (order.homeCheckInCode != null &&
                        order.homeCheckInCode!.isNotEmpty
                    ? order.homeCheckInCode
                    : null);

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const Icon(
                    Icons.qr_code_scanner,
                    size: 40,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Mã Check-In Kỹ Thuật Viên Tại Nhà',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Cho Kỹ thuật viên quét mã QR hoặc đọc mã check-in bên dưới để xác nhận bắt đầu buổi kiểm định.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (code == null) ...[
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                      ),
                      icon: const Icon(
                        Icons.vpn_key,
                        color: Colors.white,
                        size: 18,
                      ),
                      label: const Text(
                        'Lấy Mã Check-In',
                        style: TextStyle(color: Colors.white),
                      ),
                      onPressed: () async {
                        final generated = await ref
                            .read(orderListNotifierProvider.notifier)
                            .fetchHomeCheckInCode(order.id);
                        if (generated == null && ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            const SnackBar(
                              content: Text('Không thể lấy mã check-in'),
                              backgroundColor: AppColors.error,
                            ),
                          );
                        }
                      },
                    ),
                  ] else ...[
                    SlQrCode(data: code, size: 176),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SelectableText(
                            code,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 2,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          IconButton(
                            icon: const Icon(
                              Icons.copy,
                              size: 20,
                              color: AppColors.primary,
                            ),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: code));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Đã sao chép mã check-in'),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    if (order.homeCheckedInAt != null) ...[
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.check_circle,
                            color: AppColors.success,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Kỹ thuật viên đã check-in lúc: ${DateFormat('HH:mm - dd/MM/yyyy').format(order.homeCheckedInAt!.toLocal())}',
                            style: const TextStyle(
                              color: AppColors.success,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                  const SizedBox(height: 16),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showAppealDialog(SellerInspectionOrderModel order) {
    showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _InspectionAppealDialog(order: order),
    ).then((ok) {
      if (ok == true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Đã gửi khiếu nại thành công. BQT sẽ xem xét trong 24h.',
            ),
            backgroundColor: AppColors.success,
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(orderListNotifierProvider);
    final orders = state.orders;
    final inspectionOrders = state.inspectionOrders;
    final filteredInspectionOrders = filterSellerInspectionOrders(
      inspectionOrders,
      statusGroup: _inspectionStatusFilter,
      query: _inspectionSearchController.text,
    );

    if (widget.focusedOrderId != null &&
        !_openedFocusedOrder &&
        !state.isLoading &&
        orders.isNotEmpty) {
      final targetId = widget.focusedOrderId!;
      final matched = orders
          .where((o) => o.id == targetId || o.orderNumber == targetId)
          .firstOrNull;
      if (matched != null) {
        _openedFocusedOrder = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _showOrderDetailSheet(matched);
        });
      }
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          widget.inspectionOrderId == null
              ? 'Quản Lý Bán Hàng'
              : 'Đề Xuất Kiểm Định',
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Tải lại',
            onPressed: _reloadOrders,
          ),
        ],
        bottom: widget.inspectionOrderId != null
            ? null
            : PreferredSize(
                preferredSize: Size.fromHeight(_mainModeIndex == 0 ? 148 : 148),
                child: Column(
                  children: [
                    Container(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => setState(() => _mainModeIndex = 0),
                              borderRadius: const BorderRadius.horizontal(
                                left: Radius.circular(9),
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: _mainModeIndex == 0
                                      ? AppColors.primary
                                      : Colors.transparent,
                                  borderRadius: const BorderRadius.horizontal(
                                    left: Radius.circular(9),
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'Đơn Mua Bán (${orders.length})',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: _mainModeIndex == 0
                                        ? Colors.white
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: InkWell(
                              onTap: () => setState(() => _mainModeIndex = 1),
                              borderRadius: const BorderRadius.horizontal(
                                right: Radius.circular(9),
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: _mainModeIndex == 1
                                      ? AppColors.primary
                                      : Colors.transparent,
                                  borderRadius: const BorderRadius.horizontal(
                                    right: Radius.circular(9),
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'Đơn Kiểm Định (${inspectionOrders.length})',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: _mainModeIndex == 1
                                        ? Colors.white
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_mainModeIndex == 0) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                        child: SizedBox(
                          height: 38,
                          child: TextField(
                            controller: _searchController,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (val) {
                              final selectedTab = _tabs[_tabController.index];
                              ref
                                  .read(orderListNotifierProvider.notifier)
                                  .loadOrders(
                                    status: selectedTab.status,
                                    query: val.trim(),
                                  );
                            },
                            decoration: InputDecoration(
                              hintText:
                                  'Tìm theo mã đơn, sản phẩm, người mua...',
                              hintStyle: const TextStyle(fontSize: 12),
                              prefixIcon: const Icon(Icons.search, size: 18),
                              suffixIcon: _searchController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear, size: 16),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() {});
                                        final selectedTab =
                                            _tabs[_tabController.index];
                                        ref
                                            .read(
                                              orderListNotifierProvider
                                                  .notifier,
                                            )
                                            .loadOrders(
                                              status: selectedTab.status,
                                              query: '',
                                            );
                                      },
                                    )
                                  : null,
                              filled: true,
                              fillColor: AppColors.surface,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 0,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: AppColors.border,
                                ),
                              ),
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ),
                      TabBar(
                        controller: _tabController,
                        isScrollable: true,
                        labelColor: AppColors.primary,
                        unselectedLabelColor: AppColors.textSecondary,
                        indicatorColor: AppColors.primary,
                        indicatorWeight: 3,
                        tabs: _tabs.map((t) => Tab(text: t.label)).toList(),
                      ),
                    ] else ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                        child: SizedBox(
                          height: 38,
                          child: TextField(
                            controller: _inspectionSearchController,
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              hintText:
                                  'Tìm theo sản phẩm, người mua, trung tâm...',
                              hintStyle: const TextStyle(fontSize: 12),
                              prefixIcon: const Icon(Icons.search, size: 18),
                              suffixIcon:
                                  _inspectionSearchController.text.isNotEmpty
                                      ? IconButton(
                                          icon: const Icon(Icons.clear, size: 16),
                                          onPressed: () {
                                            _inspectionSearchController.clear();
                                            setState(() {});
                                          },
                                        )
                                      : null,
                              filled: true,
                              fillColor: AppColors.surface,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 0,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: AppColors.border,
                                ),
                              ),
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ),
                      SizedBox(
                        height: 46,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          itemCount: kSellerInspectionStatusFilters.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (ctx, idx) {
                            final opt = kSellerInspectionStatusFilters[idx];
                            final selected =
                                _inspectionStatusFilter == opt.code;
                            return ChoiceChip(
                              label: Text(opt.label),
                              selected: selected,
                              selectedColor: AppColors.primaryLight,
                              labelStyle: TextStyle(
                                fontSize: 12,
                                fontWeight: selected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                color: selected
                                    ? AppColors.primary
                                    : AppColors.textPrimary,
                              ),
                              visualDensity: VisualDensity.compact,
                              onSelected: (val) {
                                if (val) {
                                  setState(
                                    () => _inspectionStatusFilter = opt.code,
                                  );
                                }
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
      ),
      body: widget.inspectionOrderId != null
          ? _buildInspectionOrderDetail(state)
          : _mainModeIndex == 0
          ? (state.isLoading && orders.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : state.errorMessage != null && orders.isEmpty
                ? _buildLoadError(
                    'Không thể tải đơn mua bán. Vui lòng thử lại.',
                  )
                : RefreshIndicator(
                    onRefresh: () async {
                      await ref
                          .read(orderListNotifierProvider.notifier)
                          .loadOrders(
                            status: _tabs[_tabController.index].status,
                            query: _searchController.text.trim(),
                          );
                    },
                    child: orders.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              const SizedBox(height: 100),
                              Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: const BoxDecoration(
                                        color: AppColors.divider,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.inbox_outlined,
                                        size: 48,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'Không có đơn hàng nào trong mục này',
                                      style: TextStyle(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(16),
                            itemCount: orders.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final order = orders[index];
                              return _buildOrderCard(order);
                            },
                          ),
                  ))
          : (state.isLoading && inspectionOrders.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : state.inspectionErrorMessage != null &&
                      inspectionOrders.isEmpty
                ? _buildLoadError(
                    'Không thể tải đơn kiểm định. Vui lòng thử lại.',
                  )
                : RefreshIndicator(
                    onRefresh: () async {
                      await ref
                          .read(orderListNotifierProvider.notifier)
                          .loadOrders(
                            status: _tabs[_tabController.index].status,
                            query: _searchController.text.trim(),
                          );
                    },
                    child: filteredInspectionOrders.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              const SizedBox(height: 100),
                              Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: const BoxDecoration(
                                        color: AppColors.divider,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.verified_outlined,
                                        size: 48,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      inspectionOrders.isEmpty
                                          ? 'Chưa có đơn kiểm định nào'
                                          : 'Không có đơn kiểm định nào khớp bộ lọc',
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(16),
                            itemCount: filteredInspectionOrders.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final order = filteredInspectionOrders[index];
                              return _buildInspectionOrderCard(order, state);
                            },
                          ),
                  )),
    );
  }

  Widget _buildOrderCard(SellerOrderModel order) {
    final state = ref.watch(orderListNotifierProvider);
    final loadedShipments = state.orderShipmentsByOrder[order.id] ?? const [];
    final activeOutboundShipment = loadedShipments
        .where((s) => !s.isReturnLeg && !s.isInterruptedOrRebookable)
        .lastOrNull;
    final rebookableShipment = activeOutboundShipment == null
        ? loadedShipments
              .where((s) => !s.isReturnLeg && s.isInterruptedOrRebookable)
              .lastOrNull
        : null;
    final returnShipment = loadedShipments
        .where((s) => s.isReturnLeg && !s.isInterruptedOrRebookable)
        .lastOrNull;
    final trackableShipmentId = returnShipment?.shipmentId ??
        order.orderReturn?.shipmentId ??
        activeOutboundShipment?.shipmentId ??
        order.shipmentId;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Code & Status
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Đơn #${order.orderNumber ?? (order.id.length > 8 ? order.id.substring(0, 8) : order.id)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              if (order.hasActiveDispute)
                const Text('Đang khiếu nại')
              else
                _buildStatusBadge(order.status),
            ],
          ),
          const Divider(height: 20),

          // Product Row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: order.postThumbnail != null
                    ? Image.network(
                        order.postThumbnail!,
                        width: 64,
                        height: 64,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            _buildPlaceholderImage(),
                      )
                    : _buildPlaceholderImage(),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.postTitle,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Người mua: ${order.buyerName} • ${order.buyerPhone}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (order.deliveryAddress != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Giao tới: ${order.deliveryAddress!.fullAddressText}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Payout Calculation Row
          Builder(
            builder: (_) {
              final commission =
                  order.commissionPreview ?? state.commissionsByOrder[order.id];
              final displayPlatformFee =
                  commission?.platformCommission ?? order.platformFee;
              final displayNetPayout =
                  commission?.sellerPayout ??
                  (displayPlatformFee > 0
                      ? (order.itemPrice - displayPlatformFee)
                      : order.netPayout);
              final ratePct = commission != null && commission.rate > 0
                  ? (commission.rate <= 1
                            ? commission.rate * 100
                            : commission.rate)
                        .toStringAsFixed(1)
                        .replaceAll('.0', '')
                  : null;
              return Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Giá bán hàng',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            _currencyFormat.format(order.itemPrice),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ratePct != null ? 'Phí sàn ($ratePct%)' : 'Phí sàn',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            '-${_currencyFormat.format(displayPlatformFee)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                              color: AppColors.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'Thực nhận vào Ví',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            _currencyFormat.format(displayNetPayout),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          if (order.isPendingFinalPayment) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFDBA74)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.timer_outlined,
                    size: 18,
                    color: Color(0xFFC2410C),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Sản phẩm đã kiểm định ĐẠT. Người mua cần thanh toán trước hạn; nếu quá hạn, tiền cọc được xử lý theo trạng thái backend.',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF9A3412),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (order.finalPaymentDeadline != null) ...[
                          const SizedBox(height: 4),
                          InspectionDeadlineCountdown(
                            deadline: order.finalPaymentDeadline!,
                            onExpired: () => ref
                                .read(orderListNotifierProvider.notifier)
                                .loadOrders(),
                          ),
                        ] else
                          const Text(
                            'Chưa nhận được hạn thanh toán; làm mới danh sách để cập nhật.',
                            style: TextStyle(
                              fontSize: 10,
                              color: Color(0xFF9A3412),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (order.isExpiredOrForfeited) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF86EFAC)),
              ),
              child: Row(
                children: const [
                  Icon(
                    Icons.monetization_on_outlined,
                    size: 18,
                    color: Color(0xFF16A34A),
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Đơn hàng kiểm định đã hủy do Người mua quá hạn thanh toán 6 giờ. Tiền cọc kiểm định đã được giải ngân bồi thường vào Ví SecondLife của bạn.',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFF15803D),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (order.canSellerConfirm && order.confirmationDeadline != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.timer_outlined,
                    size: 18,
                    color: Color(0xFF1D4ED8),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Người mua đã thanh toán vào Ví Escrow. Vui lòng xác nhận đơn trước hạn 24h để tránh bị hủy tự động:',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF1E3A8A),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        InspectionDeadlineCountdown(
                          key: ValueKey('${order.id}-seller-confirm-sla'),
                          deadline: order.confirmationDeadline!,
                          onExpired: () => ref
                              .read(orderListNotifierProvider.notifier)
                              .loadOrders(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (order.isAtCenterInspection &&
              order.sellerConfirmedAt != null &&
              activeOutboundShipment == null &&
              order.status != OrderStatus.delivered &&
              order.status != OrderStatus.cancelled) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDFA),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF99F6E4)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warehouse_outlined,
                    size: 18,
                    color: Color(0xFF0F766E),
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Đơn kiểm định tại Trung tâm kiểm định: Chặng giao tới Người mua do Trung tâm Kiểm định đóng gói & tạo mã vận đơn Lalamove.',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFF115E59),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (activeOutboundShipment != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFED7AA)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.local_shipping_outlined,
                        size: 16,
                        color: Color(0xFFEA580C),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Mã vận đơn Lalamove: #${activeOutboundShipment.trackingNumber.isNotEmpty ? activeOutboundShipment.trackingNumber : (activeOutboundShipment.shipmentId.length >= 8 ? activeOutboundShipment.shipmentId.substring(0, 8) : activeOutboundShipment.shipmentId)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF9A3412),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      InkWell(
                        onTap: () {
                          final code =
                              activeOutboundShipment.trackingNumber.isNotEmpty
                              ? activeOutboundShipment.trackingNumber
                              : activeOutboundShipment.shipmentId;
                          Clipboard.setData(ClipboardData(text: code));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Đã sao chép mã vận đơn'),
                              duration: Duration(seconds: 1),
                            ),
                          );
                        },
                        child: const Padding(
                          padding: EdgeInsets.all(2),
                          child: Icon(
                            Icons.copy_rounded,
                            size: 14,
                            color: Color(0xFF9A3412),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${activeOutboundShipment.legLabel} • ${activeOutboundShipment.displayStatusTitle}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF7C2D12),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (rebookableShipment != null &&
              order.canSellerDispatchDirect) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.errorLight,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: AppColors.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Chuyến Lalamove trước đó đã bị hủy/hết hạn${rebookableShipment.lastError != null && rebookableShipment.lastError!.isNotEmpty ? " (${rebookableShipment.lastError})" : ""}. Vui lòng bấm "Tạo Lại Vận Đơn" để điều phối tài xế mới.',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.error,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (order.orderReturn != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.warningLight,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.assignment_return_outlined,
                    size: 18,
                    color: Color(0xFFB45309),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Hoàn hàng tranh chấp${order.orderReturn!.orderCode != null ? ' • Mã ${order.orderReturn!.orderCode}' : ''}${order.orderReturn!.shipmentStatus != null ? ' (${mapShipmentStatusTitle(order.orderReturn!.shipmentStatus) ?? order.orderReturn!.shipmentStatus})' : ''}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF92400E),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const Divider(height: 20),

          // Action Buttons (clean balanced 2-column secondary grid + full-width primary CTA)
          _buildSellerOrderCardActions(
            secondaryActions: [
              OutlinedButton.icon(
                icon: const Icon(
                  Icons.visibility_outlined,
                  size: 15,
                  color: Color(0xFF334155),
                ),
                label: const Text(
                  'Xem chi tiết',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF334155),
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => _showOrderDetailSheet(
                  order,
                  activeShipment: returnShipment ?? activeOutboundShipment,
                ),
              ),
              if (order.hasInspection)
                OutlinedButton.icon(
                  icon: const Icon(
                    Icons.qr_code,
                    size: 15,
                    color: Color(0xFF0F766E),
                  ),
                  label: const Text(
                    'Tem niêm phong',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0F766E),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    side: const BorderSide(color: Color(0xFF99F6E4)),
                    backgroundColor: const Color(0xFFF0FDFA),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () {
                    TamperSealLookupSheet.show(
                      context,
                      repository: ShipmentRepository(
                        client: ref.read(apiClientProvider),
                      ),
                    );
                  },
                ),
              if ((returnShipment != null && !returnShipment.isTerminal) ||
                  (activeOutboundShipment != null &&
                      !activeOutboundShipment.isTerminal) ||
                  (activeOutboundShipment == null &&
                      returnShipment == null &&
                      order.status == OrderStatus.shipping))
                OutlinedButton.icon(
                  icon: _busyActions.contains('track_${order.id}')
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFFEA580C),
                          ),
                        )
                      : const Icon(
                          Icons.navigation_outlined,
                          color: Color(0xFFEA580C),
                          size: 15,
                        ),
                  label: Text(
                    returnShipment != null ? 'Theo dõi hoàn' : 'Theo dõi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFEA580C),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    side: const BorderSide(color: Color(0xFFFDBA74)),
                    backgroundColor: const Color(0xFFFFF7ED),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _busyActions.contains('track_${order.id}')
                      ? null
                      : () async {
                          if (trackableShipmentId != null &&
                              trackableShipmentId.isNotEmpty) {
                            context.push(
                              '/shipments/$trackableShipmentId/tracking',
                              extra: returnShipment ?? activeOutboundShipment,
                            );
                            return;
                          }
                          await _runLockedAction('track_${order.id}', () async {
                            final fetched = await ref
                                .read(orderListNotifierProvider.notifier)
                                .loadOrderShipments(order.id);
                            if (!mounted) return;
                            final resolvedReturn = fetched
                                .where(
                                  (s) =>
                                      s.isReturnLeg &&
                                      !s.isInterruptedOrRebookable,
                                )
                                .lastOrNull;
                            final resolvedOutbound = fetched
                                .where(
                                  (s) =>
                                      !s.isReturnLeg &&
                                      !s.isInterruptedOrRebookable,
                                )
                                .lastOrNull;
                            final resolved =
                                resolvedReturn ??
                                resolvedOutbound ??
                                fetched.lastOrNull;
                            final resolvedId = resolved?.shipmentId.trim();
                            if (resolvedId != null && resolvedId.isNotEmpty) {
                              context.push(
                                '/shipments/$resolvedId/tracking',
                                extra: resolved,
                              );
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Đơn hàng chưa có mã vận đơn Lalamove. Vui lòng tạo vận đơn hoặc thử lại sau.',
                                  ),
                                  backgroundColor: AppColors.warning,
                                ),
                              );
                            }
                          });
                        },
                ),
              if ((order.status == OrderStatus.pending ||
                      order.status == OrderStatus.confirmed) &&
                  activeOutboundShipment == null)
                OutlinedButton.icon(
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 15,
                    color: Color(0xFFDC2626),
                  ),
                  label: const Text(
                    'Hủy đơn',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFDC2626),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    side: const BorderSide(color: Color(0xFFFCA5A5)),
                    backgroundColor: const Color(0xFFFEF2F2),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => _showCancelDialog(context, order.id),
                ),
            ],
            primaryActions: [
              if (order.canSellerConfirm)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 40),
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(
                    Icons.check_circle_outline,
                    color: Colors.white,
                    size: 16,
                  ),
                  label: const Text(
                    'Xác Nhận Đơn',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  onPressed: _busyActions.contains('confirm:${order.id}')
                      ? null
                      : () async {
                          final confirmed = await _confirmAction(
                            title: 'Xác nhận đơn hàng?',
                            message:
                                'Sau khi xác nhận, bạn cam kết chuẩn bị hàng và bàn giao đúng hạn cho đơn vị vận chuyển.',
                            confirmLabel: 'Xác nhận',
                          );
                          if (!confirmed) return;
                          await _runLockedAction('confirm:${order.id}', () async {
                            final ok = await ref
                                .read(orderListNotifierProvider.notifier)
                                .confirmOrder(order.id);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    ok
                                        ? 'Đã xác nhận đơn hàng! Tiếp theo hãy đóng gói và tạo mã vận đơn Lalamove.'
                                        : (ref
                                                  .read(orderListNotifierProvider)
                                                  .errorMessage ??
                                              'Không thể xác nhận đơn hàng'),
                                  ),
                                  backgroundColor: ok
                                      ? AppColors.success
                                      : AppColors.error,
                                ),
                              );
                            }
                          });
                        },
                ),
              if (order.canSellerDispatchDirect &&
                  activeOutboundShipment == null)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 40),
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(
                    Icons.local_shipping_outlined,
                    color: Colors.white,
                    size: 16,
                  ),
                  label: Text(
                    rebookableShipment != null
                        ? 'Tạo Lại Vận Đơn'
                        : (order.sellerReadyAt == null
                              ? 'Đã Gói Hàng • Tạo Vận Đơn'
                              : 'Tạo Vận Đơn Lalamove'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  onPressed: _busyActions.contains('dispatch:${order.id}')
                      ? null
                      : () async {
                          final confirmed = await _confirmAction(
                            title: 'Đặt tài xế Lalamove ngay?',
                            message:
                                'Hệ thống sẽ xác nhận đã đóng gói và gọi tài xế Lalamove đến lấy hàng tại địa chỉ lấy hàng đã cấu hình.',
                            confirmLabel: 'Tạo vận đơn',
                            confirmColor: const Color(0xFF0D9488),
                          );
                          if (!confirmed) return;
                          await _runLockedAction('dispatch:${order.id}', () async {
                            final shipment = await ref
                                .read(orderListNotifierProvider.notifier)
                                .readyForPickupAndCreateShipment(order);
                            if (!mounted) return;
                            if (shipment != null) {
                              final code = shipment.trackingNumber.isNotEmpty
                                  ? '#${shipment.trackingNumber}'
                                  : '';
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    code.isNotEmpty
                                        ? 'Đã tạo vận đơn Lalamove $code thành công!'
                                        : 'Đã gửi yêu cầu tạo vận đơn Lalamove thành công!',
                                  ),
                                  backgroundColor: AppColors.success,
                                ),
                              );
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    ref.read(orderListNotifierProvider).errorMessage ??
                                        'Không thể tạo vận đơn Lalamove. Vui lòng thử lại.',
                                  ),
                                  backgroundColor: AppColors.error,
                                ),
                              );
                            }
                          });
                        },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSellerOrderCardActions({
    required List<Widget> secondaryActions,
    required List<Widget> primaryActions,
  }) {
    final rows = <Widget>[];
    for (var i = 0; i < secondaryActions.length; i += 2) {
      if (rows.isNotEmpty) {
        rows.add(const SizedBox(height: 8));
      }
      if (i + 1 < secondaryActions.length) {
        rows.add(
          Row(
            children: [
              Expanded(child: secondaryActions[i]),
              const SizedBox(width: 8),
              Expanded(child: secondaryActions[i + 1]),
            ],
          ),
        );
      } else {
        rows.add(SizedBox(width: double.infinity, child: secondaryActions[i]));
      }
    }
    for (final primary in primaryActions) {
      if (rows.isNotEmpty) {
        rows.add(const SizedBox(height: 8));
      }
      rows.add(SizedBox(width: double.infinity, child: primary));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }

  Widget _buildPlaceholderImage() {
    return Container(
      width: 64,
      height: 64,
      color: AppColors.divider,
      child: const Icon(
        Icons.kitchen_outlined,
        color: AppColors.textMuted,
        size: 28,
      ),
    );
  }

  Widget _buildStatusBadge(OrderStatus status) {
    switch (status) {
      case OrderStatus.pendingPayment:
        return SlBadge.warning(status.label);
      case OrderStatus.pending:
        return SlBadge.warning('Chờ xác nhận');
      case OrderStatus.pendingFinalPayment:
        return SlBadge.warning(status.label);
      case OrderStatus.confirmed:
        return SlBadge.info('Đã xác nhận');
      case OrderStatus.shipping:
        return SlBadge.info('Đang giao hàng');
      case OrderStatus.delivered:
        return SlBadge.success('Đã giao thành công');
      case OrderStatus.expired:
        return SlBadge.error('Hết hạn thanh toán');
      case OrderStatus.cancelled:
        return SlBadge.error('Đã hủy');
      default:
        return SlBadge.neutral(status.label);
    }
  }

  Widget _buildInspectionStatusBadge(String status) {
    switch (status.toUpperCase()) {
      case 'WAITING_SELLER_APPROVAL':
        return SlBadge.warning('Chờ bạn duyệt');
      case 'WAITING_BUYER_APPROVAL':
        return SlBadge.warning('Chờ người mua xác nhận');
      case 'WAITING_FEE_PAYMENT':
        return SlBadge.warning('Chờ nộp phí');
      case 'CONFIRMED_PENDING_DISPATCH':
        return SlBadge.info('Đủ phí - Chờ gửi');
      case 'DISPATCHED':
        return SlBadge.info('Đang chuyển tới trạm');
      case 'RECEIVED_AT_CENTER':
        return SlBadge.info('Trạm đã nhận hàng');
      case 'SCHEDULED':
        return SlBadge.info('Đã hẹn lịch');
      case 'INSPECTING':
        return SlBadge.info('Đang kiểm định');
      case 'PASSED':
        return SlBadge.success('Kiểm định ĐẠT');
      case 'FAILED':
        return SlBadge.error('Không đạt');
      case 'PAYMENT_EXPIRED':
        return SlBadge.error('Hết hạn thanh toán');
      case 'COMPLETED':
        return SlBadge.success('Hoàn tất');
      case 'CANCELLED':
        return SlBadge.error('Đã hủy');
      case 'DELIVERING_TO_BUYER':
        return SlBadge.success('Đang giao người mua');
      default:
        return SlBadge.neutral('Đang cập nhật');
    }
  }

  Widget _buildInspectionOrderCard(
    SellerInspectionOrderModel order,
    OrderListState state,
  ) {
    final shipments = state.inspectionShipmentsByOrder[order.id] ?? const [];
    final hubInboundShipment = shipments
        .where(
          (s) =>
              s.leg?.toUpperCase() == 'SELLER_TO_CENTER' &&
              !s.isInterruptedOrRebookable,
        )
        .lastOrNull;
    final rebookableHubShipment = hubInboundShipment == null
        ? shipments
              .where(
                (s) =>
                    s.leg?.toUpperCase() == 'SELLER_TO_CENTER' &&
                    s.isInterruptedOrRebookable,
              )
              .lastOrNull
        : null;
    ShipmentTrackingModel? returnShipment;
    try {
      returnShipment = shipments.firstWhere((s) => s.leg == 'CENTER_TO_SELLER');
    } catch (_) {
      returnShipment = null;
    }

    final isInspFailed = isInspectionOrderFailed(order);
    final isInspPassed = isInspectionOrderPassed(order);
    final hideFeeBreakdown = shouldHideInspectionFeeBreakdown(order);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'KĐ #${order.id.length > 8 ? order.id.substring(0, 8) : order.id}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    if (order.isPreListing)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFEFF),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: const Color(
                              0xFF0E7490,
                            ).withValues(alpha: 0.4),
                          ),
                        ),
                        child: const Text(
                          'GIÁ TRỊ CAO',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0E7490),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              _buildInspectionStatusBadge(
                isInspFailed ? 'FAILED' : order.status,
              ),
            ],
          ),
          const Divider(height: 20),

          // Product Row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: order.postImageUrls.isNotEmpty
                    ? Image.network(
                        order.postImageUrls.first,
                        width: 64,
                        height: 64,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            _buildPlaceholderImage(),
                      )
                    : _buildPlaceholderImage(),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.postTitle,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Hình thức: ${order.isAtCenter ? "Tại Trung Tâm" : "Tại Nhà"} • ${order.feePayerLabel}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (order.inspectionCenterName != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Trạm: ${order.inspectionCenterName}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Fee Breakdown Box (hidden when CANCELLED or PAYMENT_EXPIRED)
          if (!hideFeeBreakdown)
            Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Phí kiểm định:',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _currencyFormat.format(order.inspectionFee),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                if (order.isAtCenter) ...[
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Cước gửi trạm (chiều đi):',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _currencyFormat.format(order.shippingFee),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Dự phòng cước trả hàng (chiều về):',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _currencyFormat.format(order.returnShippingReserveFee),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
                const Divider(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Phần Người bán cần trả:',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _currencyFormat.format(order.sellerFeeShare),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: order.sellerPaidAt != null
                            ? AppColors.success
                            : AppColors.error,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        order.sellerPaidAt != null
                            ? 'Trạng thái: Đã thanh toán (${DateFormat('dd/MM HH:mm').format(order.sellerPaidAt!)})'
                            : (order.sellerFeeShare == 0
                                  ? 'Trạng thái: Miễn phí cho người bán'
                                  : 'Trạng thái: Chưa thanh toán'),
                        style: TextStyle(
                          fontSize: 11,
                          color: order.sellerPaidAt != null
                              ? AppColors.success
                              : AppColors.textSecondary,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (order.status == 'WAITING_FEE_PAYMENT' &&
              order.sellerFeeShare > 0 &&
              order.sellerPaidAt == null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFDBA74)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.timer_outlined,
                    size: 18,
                    color: Color(0xFFC2410C),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Hãy thanh toán phần phí kiểm định của bạn trước hạn.',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF9A3412),
                          ),
                        ),
                        if (order.paymentDeadline != null) ...[
                          const SizedBox(height: 4),
                          InspectionDeadlineCountdown(
                            key: ValueKey('${order.id}-fee-deadline'),
                            deadline: order.paymentDeadline!,
                            onExpired: () => ref
                                .read(orderListNotifierProvider.notifier)
                                .loadOrders(),
                          ),
                        ] else
                          const Text(
                            'Chưa nhận được hạn thanh toán; làm mới danh sách để cập nhật.',
                            style: TextStyle(
                              fontSize: 10,
                              color: Color(0xFF9A3412),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (isInspPassed &&
              order.status.toUpperCase() == 'PASSED' &&
              order.finalPaymentPaidAt == null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFDBA74)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.timer_outlined,
                    size: 18,
                    color: Color(0xFFC2410C),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Kiểm định đạt. Người mua cần thanh toán tiền hàng trước hạn; nếu quá hạn, khoản cọc được xử lý theo quy định.',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF9A3412),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (order.finalPaymentDeadline != null) ...[
                          const SizedBox(height: 4),
                          InspectionDeadlineCountdown(
                            key: ValueKey('${order.id}-final-payment-deadline'),
                            deadline: order.finalPaymentDeadline!,
                            onExpired: () => ref
                                .read(orderListNotifierProvider.notifier)
                                .loadOrders(),
                          ),
                        ] else
                          const Text(
                            'Chưa nhận được hạn thanh toán; làm mới danh sách để cập nhật.',
                            style: TextStyle(
                              fontSize: 10,
                              color: Color(0xFF9A3412),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Evidence Photos Strip
          if (order.evidencePhotoUrls.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'Ảnh bằng chứng hiện trạng kiểm định:',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 70,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: order.evidencePhotoUrls.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (ctx, idx) {
                  final photo = order.evidencePhotoUrls[idx];
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      photo,
                      width: 70,
                      height: 70,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 70,
                        height: 70,
                        color: AppColors.divider,
                        child: const Icon(Icons.broken_image, size: 20),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],

          // Leg 1 Shipment Card (SELLER_TO_CENTER)
          if (hubInboundShipment != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Row(
                          children: [
                            Icon(
                              Icons.local_shipping_outlined,
                              size: 16,
                              color: Color(0xFF1D4ED8),
                            ),
                            SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Chặng 1: Gửi Trung Tâm Kiểm Định',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: Color(0xFF1E3A8A),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => context.push(
                          '/shipments/${hubInboundShipment.shipmentId}/tracking',
                          extra: hubInboundShipment,
                        ),
                        child: const Text(
                          'Theo dõi >',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1D4ED8),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Mã Lalamove: #${hubInboundShipment.orderCode ?? hubInboundShipment.trackingNumber} • ${hubInboundShipment.displayStatusTitle}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF1E3A8A),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Return Shipment Card (CENTER_TO_SELLER)
          if (returnShipment != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.assignment_return_outlined,
                            size: 16,
                            color: Color(0xFFB45309),
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Vận đơn hoàn trả về người bán',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ],
                      ),
                      SlBadge.warning(returnShipment.displayStatusTitle),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Mã vận đơn: ${returnShipment.orderCode ?? returnShipment.trackingNumber}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF78350F),
                    ),
                  ),
                  if (returnShipment.senderAddress != null &&
                      returnShipment.receiverAddress != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Tuyến: ${returnShipment.senderAddress} → ${returnShipment.receiverAddress}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF78350F),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    returnShipment.getReturnReserveMessage(
                      order.returnShippingReserveFee,
                    ),
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF92400E),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],

          SellerInspectionReturnFeeCard(
            order: order,
            hasReturnShipment: returnShipment != null,
          ),

          if (order.conditionScore != null ||
              order.status.toUpperCase() == 'PASSED' ||
              order.status.toUpperCase() == 'FAILED' ||
              order.status.toUpperCase() == 'COMPLETED' ||
              order.status.toUpperCase() == 'FINAL_PAYMENT_PAID' ||
              order.status.toUpperCase() == 'PAID_PENDING_DELIVERY' ||
              order.status.toUpperCase() == 'DELIVERING_TO_BUYER' ||
              (order.tamperSealId != null &&
                  order.tamperSealId!.isNotEmpty)) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: const Color(0xFF0D9488),
                  side: const BorderSide(color: Color(0xFF0D9488)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                icon: const Icon(Icons.verified_outlined, size: 16),
                label: const Text(
                  'Chứng Nhận Kiểm Định Số',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                onPressed: () =>
                    DigitalInspectionCertificateSheet.show(context, order),
              ),
            ),
          ],

          // AT_HOME Appointment Status / Counter / Rejection Banners
          if (order.isAtHome && order.appointmentScheduledAt != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.infoLight,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.info.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.event_available_outlined,
                    size: 18,
                    color: AppColors.info,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Lịch hẹn kỹ thuật viên: ${DateFormat('dd/MM/yyyy').format(order.appointmentScheduledAt!.toLocal())}${order.appointmentShiftLabel.isNotEmpty ? ' • ${order.appointmentShiftLabel}' : ''}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (order.appointmentNote != null &&
                            order.appointmentNote!.isNotEmpty)
                          Text(
                            'Ghi chú: ${order.appointmentNote}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (order.hasCounterAppointment) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFDBA74)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.schedule_send_outlined,
                        size: 16,
                        color: Color(0xFFC2410C),
                      ),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Trung tâm đề xuất đổi lịch hẹn kiểm định',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF9A3412),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Lịch mới: ${DateFormat('dd/MM/yyyy').format(order.counterScheduledAt!.toLocal())}${order.counterShift != null ? ' • ${order.counterShift == 'MORNING' ? 'Ca sáng (08:30 - 12:00)' : 'Ca chiều (13:30 - 17:30)'}' : ''}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF9A3412),
                    ),
                  ),
                  if (order.counterNote != null &&
                      order.counterNote!.isNotEmpty)
                    Text(
                      'Ghi chú: ${order.counterNote}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF7C2D12),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () async {
                          final ok = await ref
                              .read(orderListNotifierProvider.notifier)
                              .acceptAppointmentCounter(order.id);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  ok
                                      ? 'Đã đồng ý lịch hẹn mới'
                                      : (ref
                                                .read(orderListNotifierProvider)
                                                .errorMessage ??
                                            'Không thể chấp nhận lịch mới'),
                                ),
                                backgroundColor: ok
                                    ? AppColors.success
                                    : AppColors.error,
                              ),
                            );
                          }
                        },
                        child: const Text(
                          'Đồng Ý Lịch Mới',
                          style: TextStyle(fontSize: 12, color: Colors.white),
                        ),
                      ),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () => _showScheduleAppointmentDialog(order),
                        child: const Text(
                          'Đặt Lại Lịch Khác',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],

          if (order.isAppointmentRejected) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.errorLight,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.event_busy_outlined,
                    size: 18,
                    color: AppColors.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Lịch hẹn trước đó bị từ chối${order.appointmentRejectionReason != null && order.appointmentRejectionReason!.isNotEmpty ? ': ${order.appointmentRejectionReason}' : ''}. Vui lòng chọn ngày/ca khác.',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Action Buttons
          const SizedBox(height: 14),
          if (order.canSellerRespond) ...[
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 48),
                ),
                onPressed: () => _showRespondInspectionDialog(order, 'ACCEPT'),
                child: const Text('Đồng Ý Kiểm Định',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                      minimumSize: const Size(0, 44),
                    ),
                    onPressed: () => _showRespondInspectionDialog(order, 'REJECT'),
                    child: const Text('Từ Chối', style: TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                    onPressed: () => _showRespondInspectionDialog(order, 'COUNTER'),
                    child: const Text('Đổi Chia Phí', style: TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            ),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: [
              if (order.isSellerFeePaymentPending) ...[
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                  ),
                  icon: const Icon(
                    Icons.payment,
                    size: 16,
                    color: Colors.white,
                  ),
                  label: Text(
                    'Nộp Phí (${_currencyFormat.format(order.sellerFeeShare)})',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onPressed: () async {
                    final ok = await ref
                        .read(orderListNotifierProvider.notifier)
                        .payInspectionFee(
                          order.id,
                          preListingQuoteId: order.preListingQuoteId,
                        );
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? 'Đã nộp phí kiểm định thành công'
                                : (ref
                                          .read(orderListNotifierProvider)
                                          .errorMessage ??
                                      'Nộp phí kiểm định thất bại'),
                          ),
                          backgroundColor: ok
                              ? AppColors.success
                              : AppColors.error,
                        ),
                      );
                    }
                  },
                ),
              ],
              if (order.canCreateHubInboundShipment &&
                  hubInboundShipment == null) ...[
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                  ),
                  icon: const Icon(
                    Icons.local_shipping_outlined,
                    size: 16,
                    color: Colors.white,
                  ),
                  label: Text(
                    rebookableHubShipment != null
                        ? 'Tạo Lại Vận Đơn Gửi Trung Tâm Kiểm Định'
                        : 'Đã Gói Hàng • Tạo Vận Đơn Gửi Trung Tâm Kiểm Định',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onPressed: () async {
                    final shipment = await ref
                        .read(orderListNotifierProvider.notifier)
                        .createHubInboundShipment(order.id);
                    if (!mounted) return;
                    if (shipment != null) {
                      final code = shipment.trackingNumber.isNotEmpty
                          ? '#${shipment.trackingNumber}'
                          : '';
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            code.isNotEmpty
                                ? 'Đã tạo vận đơn gửi Trung tâm kiểm định Lalamove $code thành công!'
                                : 'Đã tạo vận đơn gửi Trung tâm Kiểm định thành công!',
                          ),
                          backgroundColor: AppColors.success,
                        ),
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ref.read(orderListNotifierProvider).errorMessage ??
                                'Không thể tạo vận đơn gửi Trung tâm Kiểm định.',
                          ),
                          backgroundColor: AppColors.error,
                        ),
                      );
                    }
                  },
                ),
              ],
              if (order.canScheduleAppointment) ...[
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0E7490),
                  ),
                  icon: const Icon(
                    Icons.calendar_month_outlined,
                    size: 16,
                    color: Colors.white,
                  ),
                  label: Text(
                    order.isAppointmentRejected
                        ? 'Đặt Lại Lịch Kỹ Thuật Viên'
                        : 'Đặt Lịch Hẹn Kỹ Thuật Viên',
                    style: const TextStyle(fontSize: 12, color: Colors.white),
                  ),
                  onPressed: () => _showScheduleAppointmentDialog(order),
                ),
              ],
              if (order.homeCheckInExpired)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFCD34D)),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        size: 18,
                        color: Color(0xFFD97706),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Đã quá giờ check-in. Trung tâm kiểm định sẽ liên hệ hẹn lại lịch mới.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF92400E),
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (order.canRequestHomeCheckInCode) ...[
                OutlinedButton.icon(
                  icon: const Icon(Icons.qr_code, size: 16),
                  label: const Text(
                    'Mã Check-In Kỹ Thuật Viên',
                    style: TextStyle(fontSize: 12),
                  ),
                  onPressed: () => _showHomeCheckInCodeSheet(order),
                ),
              ],
              if (order.canSellerAppeal) ...[
                OutlinedButton(
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Chấp Nhận Kết Quả Không Đạt'),
                        content: const Text(
                          'Xác nhận chấp nhận kết quả kiểm định không đạt để sớm hoàn trả thiết bị về cho bạn và bỏ qua thời gian chờ khiếu nại 24h?',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Hủy'),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                            ),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text(
                              'Chấp nhận',
                              style: TextStyle(color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true) {
                      final ok = await ref
                          .read(orderListNotifierProvider.notifier)
                          .acceptFailedInspection(order.id);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? 'Đã xác nhận chấp nhận kết quả kiểm định'
                                  : 'Không thể cập nhật trạng thái',
                            ),
                            backgroundColor: ok
                                ? AppColors.success
                                : AppColors.error,
                          ),
                        );
                      }
                    }
                  },
                  child: const Text(
                    'Chấp Nhận Kết Quả',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF59E0B),
                  ),
                  icon: const Icon(Icons.gavel, size: 16, color: Colors.white),
                  label: const Text(
                    'Khiếu Nại Kết Quả (24h)',
                    style: TextStyle(fontSize: 12, color: Colors.white),
                  ),
                  onPressed: () => _showAppealDialog(order),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _SellerOrderDetailSheet extends ConsumerStatefulWidget {
  final SellerOrderModel order;
  final ShipmentTrackingModel? activeShipment;
  final SellerCommissionPreviewModel? cachedCommission;
  final String shortId;
  final NumberFormat currencyFormat;
  final DateFormat dateTimeFormat;

  const _SellerOrderDetailSheet({
    required this.order,
    this.activeShipment,
    this.cachedCommission,
    required this.shortId,
    required this.currencyFormat,
    required this.dateTimeFormat,
  });

  @override
  ConsumerState<_SellerOrderDetailSheet> createState() =>
      _SellerOrderDetailSheetState();
}

class _SellerOrderDetailSheetState
    extends ConsumerState<_SellerOrderDetailSheet> {
  Map<String, dynamic>? _commission;
  Map<String, dynamic>? _settlement;
  bool _loadingBreakdown = true;

  @override
  void initState() {
    super.initState();
    _loadFinancialBreakdown();
  }

  Future<void> _loadFinancialBreakdown() async {
    final repo = ref.read(orderRepositoryProvider);
    Map<String, dynamic>? commission;
    Map<String, dynamic>? settlement;
    try {
      final raw = await repo.getCommission(widget.order.id);
      final data = raw['data'] ?? raw;
      if (data is Map) {
        commission = Map<String, dynamic>.from(data);
      }
    } catch (_) {}
    if (widget.order.status == OrderStatus.delivered ||
        widget.order.isCompletedReleased) {
      try {
        final raw = await repo.getSettlement(widget.order.id);
        final data = raw['data'] ?? raw;
        if (data is Map) {
          settlement = Map<String, dynamic>.from(data);
        }
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _commission = commission;
      _settlement = settlement;
      _loadingBreakdown = false;
    });
  }

  double? _asDouble(dynamic val) {
    if (val is num) return val.toDouble();
    return double.tryParse(val?.toString() ?? '');
  }

  Widget _detailRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                color: Color(0xFF64748B),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: valueColor ?? const Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }

  Widget _milestoneRow(
    String label,
    String timeText, {
    bool isHighlight = false,
  }) {
    final dotColor = isHighlight
        ? const Color(0xFF16A34A)
        : const Color(0xFF64748B);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isHighlight ? FontWeight.w700 : FontWeight.w500,
                color: isHighlight
                    ? const Color(0xFF15803D)
                    : const Color(0xFF475569),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            timeText,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: isHighlight
                  ? const Color(0xFF15803D)
                  : const Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final activeShipment = widget.activeShipment;
    final fallbackCommission =
        order.commissionPreview ?? widget.cachedCommission;
    final commissionRate =
        _asDouble(_commission?['rate']) ?? fallbackCommission?.rate;
    final commissionBase = _asDouble(
      _settlement?['commissionBase'] ?? _commission?['commissionBase'],
    );
    final platformCommission =
        _asDouble(
          _settlement?['platformCommission'] ??
              _commission?['platformCommission'],
        ) ??
        fallbackCommission?.platformCommission ??
        order.platformFee;
    final sellerPayout =
        _asDouble(
          _settlement?['sellerPayout'] ?? _commission?['sellerPayout'],
        ) ??
        fallbackCommission?.sellerPayout ??
        (platformCommission > 0
            ? (order.itemPrice - platformCommission)
            : order.netPayout);
    final ruleName = _commission?['ruleName']?.toString();
    final settledAt = DateTime.tryParse(
      _settlement?['settledAt']?.toString() ?? '',
    );
    final ratePct = commissionRate != null && commissionRate > 0
        ? (commissionRate <= 1 ? commissionRate * 100 : commissionRate)
              .toStringAsFixed(1)
              .replaceAll('.0', '')
        : null;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Chi tiết đơn hàng',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: order.id));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Đã sao chép mã đơn hàng'),
                            duration: Duration(seconds: 1),
                          ),
                        );
                      },
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '#${widget.shortId}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.copy_rounded,
                            size: 13,
                            color: Color(0xFF94A3B8),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: Color(0xFF475569)),
                visualDensity: VisualDensity.compact,
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Status & Escrow pills
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: order.status == OrderStatus.delivered
                              ? const Color(0xFFDCFCE7)
                              : order.status == OrderStatus.cancelled ||
                                    order.status == OrderStatus.expired
                              ? const Color(0xFFFEE2E2)
                              : const Color(0xFFE0F2FE),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          order.status.label,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: order.status == OrderStatus.delivered
                                ? const Color(0xFF15803D)
                                : order.status == OrderStatus.cancelled ||
                                      order.status == OrderStatus.expired
                                ? const Color(0xFFB91C1C)
                                : const Color(0xFF0369A1),
                          ),
                        ),
                      ),
                      if (order.escrowStatus != null &&
                          order.escrowStatus!.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.verified_user_outlined,
                                size: 13,
                                color: Color(0xFF0F766E),
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  formatEscrowStatusLabel(order.escrowStatus),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF334155),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // 1. Product & Buyer Card
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: order.postThumbnail != null &&
                                  order.postThumbnail!.isNotEmpty
                              ? Image.network(
                                  order.postThumbnail!,
                                  width: 56,
                                  height: 56,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Container(
                                    width: 56,
                                    height: 56,
                                    color: const Color(0xFFF1F5F9),
                                    child: const Icon(
                                      Icons.image_outlined,
                                      color: Color(0xFF94A3B8),
                                    ),
                                  ),
                                )
                              : Container(
                                  width: 56,
                                  height: 56,
                                  color: const Color(0xFFF1F5F9),
                                  child: const Icon(
                                    Icons.image_outlined,
                                    color: Color(0xFF94A3B8),
                                  ),
                                ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                order.postTitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F172A),
                                  height: 1.3,
                                ),
                              ),
                              if (order.buyerName.isNotEmpty) ...[
                                const SizedBox(height: 5),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.person_outline_rounded,
                                      size: 14,
                                      color: Color(0xFF64748B),
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        order.buyerPhone.isNotEmpty
                                            ? '${order.buyerName} • ${order.buyerPhone}'
                                            : order.buyerName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF64748B),
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 2. Financial & Commission Breakdown Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAF8F5),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE7E2DA)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'CHI TIẾT THANH TOÁN & CHIẾT KHẤU',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                            color: Color(0xFF475569),
                          ),
                        ),
                        const SizedBox(height: 8),
                        _detailRow(
                          'Giá bán sản phẩm',
                          widget.currencyFormat.format(order.itemPrice),
                        ),
                        if (order.shippingFee > 0)
                          _detailRow(
                            'Phí vận chuyển (Người mua trả)',
                            widget.currencyFormat.format(order.shippingFee),
                          ),
                        _detailRow(
                          ratePct != null ? 'Phí sàn ($ratePct%)' : 'Phí sàn',
                          '-${widget.currencyFormat.format(platformCommission)}',
                          valueColor: AppColors.error,
                        ),
                        if (ruleName != null && ruleName.isNotEmpty)
                          _detailRow('Chính sách phí', ruleName),
                        if (commissionBase != null)
                          _detailRow(
                            'Giá trị tính phí',
                            widget.currencyFormat.format(commissionBase),
                          ),
                        const Divider(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                settledAt != null
                                    ? 'Thực nhận đã đối soát'
                                    : 'Thực nhận vào Ví',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              widget.currencyFormat.format(sellerPayout),
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.success,
                              ),
                            ),
                          ],
                        ),
                        if (_loadingBreakdown) ...[
                          const SizedBox(height: 8),
                          const LinearProgressIndicator(minHeight: 2),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 3. Delivery Address & Milestones Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (order.deliveryAddress != null &&
                            order.deliveryAddress!.fullAddressText
                                .trim()
                                .isNotEmpty) ...[
                          const Text(
                            'ĐỊA CHỈ GIAO HÀNG',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                              color: Color(0xFF475569),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 1),
                                child: Icon(
                                  Icons.location_on_outlined,
                                  size: 16,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  order.deliveryAddress!.fullAddressText.trim(),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF1E293B),
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if ((order.createdAt != null &&
                                  order.createdAt!.isNotEmpty) ||
                              order.sellerConfirmedAt != null ||
                              order.shippingDeliveredAt != null ||
                              settledAt != null)
                            const Divider(height: 20),
                        ],
                        if ((order.createdAt != null &&
                                order.createdAt!.isNotEmpty) ||
                            order.sellerConfirmedAt != null ||
                            order.shippingDeliveredAt != null ||
                            settledAt != null) ...[
                          const Text(
                            'MỐC THỜI GIAN',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                              color: Color(0xFF475569),
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (order.createdAt != null &&
                              order.createdAt!.isNotEmpty)
                            _milestoneRow(
                              'Đặt hàng',
                              DateTime.tryParse(order.createdAt!) != null
                                  ? widget.dateTimeFormat.format(
                                      DateTime.parse(
                                        order.createdAt!,
                                      ).toLocal(),
                                    )
                                  : order.createdAt!,
                            ),
                          if (order.sellerConfirmedAt != null)
                            _milestoneRow(
                              'Đã xác nhận',
                              widget.dateTimeFormat.format(
                                order.sellerConfirmedAt!.toLocal(),
                              ),
                            ),
                          if (order.shippingDeliveredAt != null)
                            _milestoneRow(
                              'Giao thành công',
                              widget.dateTimeFormat.format(
                                order.shippingDeliveredAt!.toLocal(),
                              ),
                              isHighlight: true,
                            ),
                          if (settledAt != null)
                            _milestoneRow(
                              'Quyết toán vào Ví',
                              widget.dateTimeFormat.format(settledAt.toLocal()),
                              isHighlight: true,
                            ),
                        ],
                      ],
                    ),
                  ),

                  // 4. Shipment Card (Green completed w/o tracking button when delivered; Orange + CTA when active)
                  if (activeShipment != null) ...[
                    const SizedBox(height: 12),
                    Builder(
                      builder: (_) {
                        final isDeliveredShipment =
                            activeShipment.isDelivered ||
                            (order.status == OrderStatus.delivered &&
                                !activeShipment.isReturnLeg);
                        final canTrackLive =
                            !activeShipment.isTerminal && !isDeliveredShipment;
                        final cardBg = isDeliveredShipment
                            ? const Color(0xFFF0FDF4)
                            : const Color(0xFFFFF7ED);
                        final cardBorder = isDeliveredShipment
                            ? const Color(0xFFBBF7D0)
                            : const Color(0xFFFED7AA);
                        final badgeBg = isDeliveredShipment
                            ? const Color(0xFFDCFCE7)
                            : const Color(0xFFFFEDD5);
                        final accentColor = isDeliveredShipment
                            ? const Color(0xFF15803D)
                            : const Color(0xFFEA580C);
                        final titleColor = isDeliveredShipment
                            ? const Color(0xFF166534)
                            : const Color(0xFF9A3412);
                        final subtitleColor = isDeliveredShipment
                            ? const Color(0xFF15803D)
                            : const Color(0xFF7C2D12);

                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: cardBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: badgeBg,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      activeShipment.carrier.isNotEmpty
                                          ? activeShipment.carrier.toUpperCase()
                                          : 'LALAMOVE',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: accentColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '#${activeShipment.trackingNumber.isNotEmpty ? activeShipment.trackingNumber : (activeShipment.shipmentId.length >= 8 ? activeShipment.shipmentId.substring(0, 8) : activeShipment.shipmentId)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: titleColor,
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(6),
                                    onTap: () {
                                      final code =
                                          activeShipment
                                              .trackingNumber
                                              .isNotEmpty
                                          ? activeShipment.trackingNumber
                                          : activeShipment.shipmentId;
                                      Clipboard.setData(
                                        ClipboardData(text: code),
                                      );
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Đã sao chép mã vận đơn',
                                          ),
                                          duration: Duration(seconds: 1),
                                        ),
                                      );
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: Icon(
                                        Icons.copy_rounded,
                                        size: 15,
                                        color: accentColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Icon(
                                    isDeliveredShipment
                                        ? Icons.check_circle_rounded
                                        : Icons.local_shipping_outlined,
                                    size: 15,
                                    color: accentColor,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      activeShipment.displayStatusTitle,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: subtitleColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (canTrackLive) ...[
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFEA580C),
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 11,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.local_shipping_outlined,
                                      size: 18,
                                    ),
                                    label: const Text(
                                      'Theo dõi hành trình Lalamove',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    onPressed: () {
                                      Navigator.pop(context);
                                      context.push(
                                        '/shipments/${activeShipment.shipmentId}/tracking',
                                        extra: activeShipment,
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InspectionAppealDialog extends ConsumerStatefulWidget {
  final SellerInspectionOrderModel order;

  const _InspectionAppealDialog({required this.order});

  @override
  ConsumerState<_InspectionAppealDialog> createState() =>
      _InspectionAppealDialogState();
}

class _InspectionAppealDialogState
    extends ConsumerState<_InspectionAppealDialog> {
  final _reasonCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _picker = ImagePicker();
  late final List<({String id, String title, String? note})> _failedItems;
  final Set<String> _selectedItemIds = <String>{};
  final List<File> _localPhotos = <File>[];
  bool _submitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _failedItems = parseFailedChecklistItems(widget.order.checklistResultJson);
  }

  @override
  void dispose() {
    _reasonCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    final remaining = 5 - _localPhotos.length;
    if (remaining <= 0) return;
    final picked = await _picker.pickMultiImage(imageQuality: 85);
    if (!mounted || picked.isEmpty) return;
    setState(() {
      _localPhotos.addAll(picked.take(remaining).map((x) => File(x.path)));
    });
  }

  Future<void> _submit() async {
    final reasonText = _reasonCtrl.text.trim();
    final noteText = _noteCtrl.text.trim();
    if (reasonText.isEmpty) {
      setState(() => _errorText = 'Vui lòng nhập lý do khiếu nại.');
      return;
    }
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      final uploadedUrls = <String>[];
      if (_localPhotos.isNotEmpty) {
        final mediaRepo = ref.read(mediaRepositoryProvider);
        for (final file in _localPhotos) {
          final url = await mediaRepo.uploadImage(
            file,
            folder: 'inspection-appeals',
          );
          uploadedUrls.add(url);
        }
      }
      final ok = await ref
          .read(orderListNotifierProvider.notifier)
          .submitInspectionAppeal(
            widget.order.id,
            reason: reasonText,
            note: noteText.isNotEmpty ? noteText : null,
            evidenceUrls: uploadedUrls.isNotEmpty ? uploadedUrls : null,
            contestedItemIds: _selectedItemIds.isNotEmpty
                ? _selectedItemIds.toList()
                : null,
          );
      if (!mounted) return;
      if (ok) {
        Navigator.pop(context, true);
      } else {
        setState(() {
          _submitting = false;
          _errorText =
              ref.read(orderListNotifierProvider).errorMessage ??
              'Không thể gửi khiếu nại. Vui lòng thử lại.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorText = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text(
        'Khiếu Nại Kết Quả Kiểm Định (24h)',
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nếu bạn cho rằng kết quả kiểm định chưa chính xác, hãy gửi yêu cầu khiếu nại kèm bằng chứng để ban quản trị SecondLife xem xét.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            if (_failedItems.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Chọn hạng mục muốn khiếu nại (không bắt buộc):',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              ..._failedItems.map((item) {
                final checked = _selectedItemIds.contains(item.id);
                return CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: checked,
                  activeColor: AppColors.primary,
                  title: Text(
                    item.title,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  subtitle: item.note != null
                      ? Text(
                          item.note!,
                          style: const TextStyle(fontSize: 11),
                        )
                      : null,
                  onChanged: _submitting
                      ? null
                      : (val) => setState(() {
                          if (val == true) {
                            _selectedItemIds.add(item.id);
                          } else {
                            _selectedItemIds.remove(item.id);
                          }
                        }),
                );
              }),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _reasonCtrl,
              enabled: !_submitting,
              decoration: const InputDecoration(
                labelText: 'Lý do khiếu nại *',
                hintText:
                    'VD: Máy hoạt động bình thường, tiêu chí nhiệt độ không chính xác...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              enabled: !_submitting,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Ghi chú thêm',
                hintText: 'Mô tả thêm bằng chứng hoặc trao đổi với admin...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: (_submitting || _localPhotos.length >= 5)
                  ? null
                  : _pickPhotos,
              icon: const Icon(Icons.add_a_photo_outlined, size: 16),
              label: Text('Thêm ảnh bằng chứng (${_localPhotos.length}/5)'),
            ),
            if (_localPhotos.isNotEmpty) ...[
              const SizedBox(height: 8),
              SizedBox(
                height: 68,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _localPhotos.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (ctx, i) => Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          _localPhotos[i],
                          width: 68,
                          height: 68,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 2,
                        right: 2,
                        child: InkWell(
                          onTap: _submitting
                              ? null
                              : () => setState(() => _localPhotos.removeAt(i)),
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              size: 13,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorText!,
                style: const TextStyle(fontSize: 12, color: AppColors.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context, false),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text(
                  'Gửi khiếu nại',
                  style: TextStyle(color: Colors.white),
                ),
        ),
      ],
    );
  }
}
