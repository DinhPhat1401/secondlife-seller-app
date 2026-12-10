import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/user_report_model.dart';
import '../report_providers.dart';

const _reasonLabels = <String, String>{
  'MISLEADING_DESCRIPTION': 'Mô tả sai lệch / không đúng thực tế',
  'COUNTERFEIT': 'Hàng giả / hàng nhái',
  'FRAUD': 'Dấu hiệu lừa đảo / gian lận',
  'ITEM_NOT_RECEIVED': 'Chưa nhận được hàng',
  'OTHER': 'Lý do khác',
  'LATE_HANDOVER': 'Chậm bàn giao hàng hóa',
  'SELLER_CANCELLATION': 'Người bán tự ý hủy giao dịch',
  'RETURN_NOT_AS_DESCRIBED': 'Hàng nhận được hư hỏng / khác biệt',
  'DUPLICATE_LISTING': 'Tin đăng trùng lặp',
};

String _disputeReasonLabel(String code) =>
    _reasonLabels[code.trim().toUpperCase()] ?? 'Lý do khác';

String _disputeStatusLabel(String status) =>
    switch (status.trim().toUpperCase()) {
      'OPEN' => 'Chờ giải trình',
      'IN_REVIEW' => 'Đang BQT xử lý',
      'CONFIRMED' => 'Đã xác nhận',
      'DISMISSED' => 'Đã bác bỏ',
      'RESOLVED' => 'Đã giải quyết',
      'CLOSED' => 'Đã đóng',
      'PENDING' => 'Chờ xử lý',
      _ => 'Đang xử lý',
    };

String _resolutionActionLabel(String action) =>
    switch (action.trim().toUpperCase()) {
      'REFUND_BUYER' || 'FULL_REFUND' => 'Hoàn tiền cho người mua',
      'PARTIAL_REFUND' => 'Hoàn tiền một phần cho người mua',
      'RETURN_AND_REFUND' || 'RETURN_REFUND' => 'Trả hàng và hoàn tiền',
      'RELEASE_TO_SELLER' || 'RELEASE_ESCROW' => 'Giải ngân cho người bán',
      'DISMISS' || 'DISMISSED' || 'NO_ACTION' => 'Bác bỏ khiếu nại',
      'PENALIZE_SELLER' => 'Xử phạt người bán',
      'WARNING' => 'Cảnh cáo vi phạm',
      'SUSPEND_SELLER' => 'Tạm khóa tài khoản người bán',
      _ => 'Đã có quyết định xử lý',
    };

class SellerDisputesScreen extends ConsumerStatefulWidget {
  final String? initialReportId;

  const SellerDisputesScreen({super.key, this.initialReportId});

  @override
  ConsumerState<SellerDisputesScreen> createState() =>
      _SellerDisputesScreenState();
}

class _SellerDisputesScreenState extends ConsumerState<SellerDisputesScreen> {
  final _searchController = TextEditingController();
  String _status = 'ALL';
  String _query = '';
  bool _openedInitialReport = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<SellerUserReportModel> _filter(List<SellerUserReportModel> reports) {
    final query = _query.trim().toLowerCase();
    return reports
        .where((report) {
          if (_status != 'ALL' &&
              report.status.trim().toUpperCase() != _status) {
            return false;
          }
          if (query.isEmpty) return true;
          return report.description.toLowerCase().contains(query) ||
              report.reasonCode.toLowerCase().contains(query) ||
              (report.postTitle?.toLowerCase().contains(query) ?? false) ||
              (report.orderId?.toLowerCase().contains(query) ?? false) ||
              (report.postId?.toLowerCase().contains(query) ?? false);
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final reports = ref.watch(sellerUserReportsProvider);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Tranh Chấp Đơn Hàng'),
        actions: [
          IconButton(
            tooltip: 'Làm mới',
            onPressed: () => ref.invalidate(sellerUserReportsProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: reports.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _errorState(error),
        data: (items) {
          final targetId = widget.initialReportId?.trim();
          if (targetId != null && targetId.isNotEmpty && !_openedInitialReport) {
            final matched = items
                .where((r) => r.id == targetId || r.orderId == targetId)
                .firstOrNull;
            _openedInitialReport = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              _showDetails(
                matched ??
                    SellerUserReportModel(
                      id: targetId,
                      reasonCode: 'OTHER',
                      description: '',
                      status: 'OPEN',
                    ),
              );
            });
          }
          final filtered = _filter(items);
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(sellerUserReportsProvider),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  sliver: SliverToBoxAdapter(child: _filters()),
                ),
                if (filtered.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _emptyState(items.isEmpty),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    sliver: SliverList.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) =>
                          _reportCard(filtered[index]),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _filters() => Column(
    children: [
      TextField(
        controller: _searchController,
        onChanged: (value) => setState(() => _query = value),
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search),
          hintText: 'Tìm theo tên sản phẩm, nội dung hoặc mã đơn...',
          border: OutlineInputBorder(),
          isDense: true,
        ),
      ),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(
        initialValue: _status,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Trạng thái tranh chấp',
          border: OutlineInputBorder(),
          isDense: true,
        ),
        items: const [
          DropdownMenuItem(value: 'ALL', child: Text('Tất cả')),
          DropdownMenuItem(value: 'OPEN', child: Text('Chờ giải trình / Mới mở')),
          DropdownMenuItem(value: 'IN_REVIEW', child: Text('Đang BQT xem xét')),
          DropdownMenuItem(value: 'CONFIRMED', child: Text('Đã xác nhận vi phạm')),
          DropdownMenuItem(
            value: 'DISMISSED',
            child: Text('Bác bỏ khiếu nại'),
          ),
        ],
        onChanged: (value) => setState(() => _status = value ?? 'ALL'),
      ),
    ],
  );

  Widget _reportCard(SellerUserReportModel report) {
    final date = report.createdAt == null
        ? 'Chưa rõ thời gian'
        : DateFormat('dd/MM/yyyy HH:mm').format(report.createdAt!.toLocal());
    final status = _statusLabel(report.status);
    final deadlineText = _deadlineRemainingLabel(report.sellerResponseDeadlineAt);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: report.canSellerRespond
              ? AppColors.warning
              : AppColors.border,
          width: report.canSellerRespond ? 1.3 : 1,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _showDetails(report),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Chip(
                    label: Text(
                      status,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: _statusColor(report.status),
                      ),
                    ),
                    visualDensity: VisualDensity.compact,
                    backgroundColor: _statusColor(
                      report.status,
                    ).withValues(alpha: .12),
                  ),
                  Text(
                    date,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              if (report.postTitle != null && report.postTitle!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  report.postTitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Text(
                _disputeReasonLabel(report.reasonCode),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.error,
                  fontSize: 12,
                ),
              ),
              if (report.description.isNotEmpty) ...[
                const SizedBox(height: 5),
                Text(
                  report.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
              if (report.canSellerRespond) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.warningLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.timer_outlined,
                        size: 15,
                        color: Color(0xFFB45309),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          deadlineText != null
                              ? 'Cần gửi giải trình & bằng chứng đóng gói ($deadlineText)'
                              : 'Cần gửi giải trình & bằng chứng đóng gói. Tiền Escrow đang tạm giữ.',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (report.sellerRespondedAt != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      size: 14,
                      color: AppColors.success,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Đã gửi giải trình lúc ${DateFormat('dd/MM HH:mm').format(report.sellerRespondedAt!.toLocal())}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.success,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    report.orderId != null
                        ? 'Đơn hàng #${report.orderId!.substring(0, report.orderId!.length.clamp(0, 8))}'
                        : 'Bài đăng #${(report.postId ?? '').substring(0, (report.postId ?? '').length.clamp(0, 8))}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const Text(
                    'Xem chi tiết →',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showDetails(SellerUserReportModel report) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _SellerDisputeDetailSheet(summary: report),
    );
  }

  String? _deadlineRemainingLabel(DateTime? deadline) {
    if (deadline == null) return null;
    final diff = deadline.difference(DateTime.now());
    if (diff.isNegative) return 'Đã quá hạn';
    final hours = diff.inHours;
    final mins = diff.inMinutes % 60;
    return 'còn ${hours}h ${mins}p';
  }

  Widget _errorState(Object error) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 44),
          const SizedBox(height: 12),
          const Text('Không thể tải danh sách tranh chấp. Vui lòng thử lại.'),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => ref.invalidate(sellerUserReportsProvider),
            icon: const Icon(Icons.refresh),
            label: const Text('Thử lại'),
          ),
          if (error.toString().isNotEmpty)
            Text(
              error.toString(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    ),
  );

  Widget _emptyState(bool noReports) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.verified_outlined,
            size: 48,
            color: AppColors.textMuted,
          ),
          const SizedBox(height: 12),
          Text(
            noReports
                ? 'Tuyệt vời! Bạn hiện không có đơn hàng nào bị khiếu nại.'
                : 'Không có tranh chấp nào khớp bộ lọc.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );

  String _statusLabel(String status) => _disputeStatusLabel(status);

  Color _statusColor(String status) => switch (status) {
    'CONFIRMED' => AppColors.error,
    'DISMISSED' => AppColors.success,
    'IN_REVIEW' => AppColors.warning,
    _ => AppColors.primary,
  };
}

class _SellerDisputeDetailSheet extends ConsumerStatefulWidget {
  final SellerUserReportModel summary;

  const _SellerDisputeDetailSheet({required this.summary});

  @override
  ConsumerState<_SellerDisputeDetailSheet> createState() =>
      _SellerDisputeDetailSheetState();
}

class _SellerDisputeDetailSheetState
    extends ConsumerState<_SellerDisputeDetailSheet> {
  final _messageCtrl = TextEditingController();
  final _picker = ImagePicker();
  final List<File> _localPhotos = [];
  final Map<String, Future<Uint8List>> _evidenceFutureCache = {};
  bool _submitting = false;
  String? _submitError;

  Future<Uint8List> _getEvidenceFuture(String url) {
    return _evidenceFutureCache.putIfAbsent(
      url,
      () => ref
          .read(sellerUserReportRepositoryProvider)
          .readEvidence(url)
          .then(Uint8List.fromList),
    );
  }

  @override
  void dispose() {
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    final remaining = 5 - _localPhotos.length;
    if (remaining <= 0) return;
    final picked = await _picker.pickMultiImage(imageQuality: 80);
    if (!mounted || picked.isEmpty) return;
    setState(() {
      _localPhotos.addAll(
        picked.take(remaining).map((x) => File(x.path)),
      );
    });
  }

  Future<void> _submitDefense(String reportId) async {
    final msg = _messageCtrl.text.trim();
    if (msg.isEmpty) {
      setState(() => _submitError = 'Vui lòng nhập nội dung giải trình của bạn.');
      return;
    }
    setState(() {
      _submitting = true;
      _submitError = null;
    });
    try {
      final repo = ref.read(sellerUserReportRepositoryProvider);
      final uploadedUrls = <String>[];
      for (final file in _localPhotos) {
        final url = await repo.uploadEvidence(file.path);
        uploadedUrls.add(url);
      }
      await repo.submitSellerDefense(
        reportId: reportId,
        message: msg,
        evidenceUrls: uploadedUrls,
      );
      ref.invalidate(sellerUserReportsProvider);
      ref.invalidate(sellerDisputeDetailProvider(reportId));
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã gửi giải trình & bằng chứng thành công.'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(
      sellerDisputeDetailProvider(widget.summary.id),
    );
    final report = detailAsync.asData?.value ?? widget.summary;
    final currency = NumberFormat.currency(locale: 'vi_VN', symbol: 'đ');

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
          child: ListView(
            shrinkWrap: true,
            children: [
              Text(
                _disputeReasonLabel(report.reasonCode),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (report.postTitle != null && report.postTitle!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  report.postTitle!,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              if (detailAsync.isLoading)
                const LinearProgressIndicator(minHeight: 2),
              const SizedBox(height: 6),
              Text('Trạng thái: ${_disputeStatusLabel(report.status)}'),
              if (report.orderId != null) Text('Mã đơn: ${report.orderId}'),
              if (report.createdAt != null)
                Text(
                  'Ngày mở khiếu nại: ${DateFormat('dd/MM/yyyy HH:mm').format(report.createdAt!.toLocal())}',
                ),
              if (report.sellerResponseDeadlineAt != null)
                Text(
                  'Hạn gửi giải trình: ${DateFormat('dd/MM/yyyy HH:mm').format(report.sellerResponseDeadlineAt!.toLocal())}',
                  style: const TextStyle(
                    color: Color(0xFFB45309),
                    fontWeight: FontWeight.w600,
                  ),
                ),

              if (report.status == 'OPEN' || report.status == 'IN_REVIEW') ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.warningLight,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.4),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.lock_clock_outlined,
                        size: 18,
                        color: Color(0xFFB45309),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Tiền ký quỹ (Escrow) của đơn hàng này đang tạm đóng băng cho đến khi BQT giải quyết tranh chấp.',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 14),
              const Text(
                'Nội dung khiếu nại của Người mua',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 4),
              Text(
                report.description.isNotEmpty
                    ? report.description
                    : 'Không có mô tả chi tiết.',
                style: const TextStyle(fontSize: 13),
              ),

              if (report.evidenceUrls.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text(
                  'Bằng chứng Người mua cung cấp',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 88,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: report.evidenceUrls.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) =>
                        _evidenceTile(report.evidenceUrls[index]),
                  ),
                ),
              ],

              if (report.decisionReason?.isNotEmpty == true) ...[
                const SizedBox(height: 14),
                const Text(
                  'Kết luận của Ban Quản Trị',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(report.decisionReason!),
                if (report.resolutionAction != null)
                  Text(
                    'Hướng xử lý: ${_resolutionActionLabel(report.resolutionAction!)}',
                  ),
                if (report.refundAmount != null)
                  Text(
                    'Số tiền hoàn người mua: ${currency.format(report.refundAmount)}',
                  ),
              ],

              if (report.canSellerRespond) ...[
                const Divider(height: 28),
                const Text(
                  'Gửi Giải Trình & Bằng Chứng Đóng Gói',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Cung cấp ảnh/video đóng gói trước khi giao hoặc lời giải trình rõ ràng để bảo vệ quyền lợi của bạn.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _messageCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Nội dung giải trình *',
                    hintText:
                        'VD: Thiết bị hoạt động bình thường trước khi đóng gói, đã dán xốp chống sốc kỹ...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed:
                          _submitting || _localPhotos.length >= 5
                          ? null
                          : _pickPhotos,
                      icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                      label: Text('Thêm ảnh (${_localPhotos.length}/5)'),
                    ),
                  ],
                ),
                if (_localPhotos.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 76,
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
                              width: 76,
                              height: 76,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 2,
                            right: 2,
                            child: InkWell(
                              onTap: () =>
                                  setState(() => _localPhotos.removeAt(i)),
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close,
                                  size: 14,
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
                if (_submitError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _submitError!,
                    style: const TextStyle(
                      color: AppColors.error,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _submitting
                      ? null
                      : () => _submitDefense(report.id),
                  icon: _submitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                  label: const Text(
                    'Gửi Giải Trình & Bằng Chứng',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _evidenceTile(String url) {
    final future = _getEvidenceFuture(url);
    return FutureBuilder<Uint8List>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const SizedBox(
            width: 88,
            child: Icon(
              Icons.broken_image_outlined,
              color: AppColors.textMuted,
            ),
          );
        }
        if (!snapshot.hasData) {
          return const SizedBox(
            width: 88,
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        final bytes = snapshot.data!;
        return GestureDetector(
          onTap: () => showDialog<void>(
            context: context,
            builder: (context) => Dialog(
              child: InteractiveViewer(
                child: Image.memory(bytes),
              ),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.memory(
              bytes,
              width: 88,
              height: 88,
              fit: BoxFit.cover,
            ),
          ),
        );
      },
    );
  }
}
