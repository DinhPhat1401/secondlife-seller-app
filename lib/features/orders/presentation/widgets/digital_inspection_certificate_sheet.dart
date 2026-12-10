import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/order_models.dart';

class DigitalInspectionCertificateSheet extends StatelessWidget {
  final SellerInspectionOrderModel order;

  const DigitalInspectionCertificateSheet({super.key, required this.order});

  static Future<void> show(
    BuildContext context,
    SellerInspectionOrderModel order,
  ) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DigitalInspectionCertificateSheet(order: order),
    );
  }

  List<Map<String, dynamic>> _parseChecklist() {
    final raw = order.checklistResultJson?.trim();
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
      if (decoded is Map) {
        final items = decoded['items'] ?? decoded['checklistResults'];
        if (items is List) {
          return items
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
    } catch (_) {}
    return const [];
  }

  String _cleanNote(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '';
    return raw
        .replaceAll(
          RegExp(
            r'\[(Tem|Grade|Điểm|Bao bì|Phụ kiện|Photos):.*?\]',
            caseSensitive: false,
          ),
          '',
        )
        .trim();
  }

  @override
  Widget build(BuildContext context) {
    final upperStatus = order.status.toUpperCase();
    final upperCustomerStatus = (order.customerStatus ?? '').toUpperCase();
    final isFailed =
        upperStatus == 'FAILED' ||
        upperStatus == 'REJECTED' ||
        upperCustomerStatus == 'FAILED' ||
        upperCustomerStatus == 'INSPECTION_FAILED';
    final isPassed =
        !isFailed &&
        (upperStatus == 'PASSED' ||
            upperStatus == 'COMPLETED' ||
            upperStatus == 'PAID_PENDING_DELIVERY' ||
            upperStatus == 'DELIVERING_TO_BUYER' ||
            upperStatus == 'FINAL_PAYMENT_PAID');
    final checklist = _parseChecklist();
    final cleanNote = _cleanNote(order.note);
    final maxHeight = MediaQuery.of(context).size.height * 0.88;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
            child: Row(
              children: [
                Icon(
                  Icons.verified_outlined,
                  color: isFailed ? AppColors.error : const Color(0xFF0D9488),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Chứng Nhận Kiểm Định Số',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: AppColors.textSecondary),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header verdict card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isFailed
                          ? const Color(0xFFFEF2F2)
                          : const Color(0xFFF0FDFA),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isFailed
                            ? const Color(0xFFFECACA)
                            : const Color(0xFF99F6E4),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                order.postTitle,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isFailed
                                    ? AppColors.error
                                    : (isPassed
                                          ? const Color(0xFF0D9488)
                                          : AppColors.info),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                isFailed
                                    ? 'KHÔNG ĐẠT'
                                    : (isPassed ? 'ĐẠT KIỂM ĐỊNH' : order.statusLabel),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 12,
                          runSpacing: 6,
                          children: [
                            if (order.conditionScore != null)
                              _chip(
                                Icons.speed_outlined,
                                'Điểm: ${order.conditionScore!.toStringAsFixed(0)}/100',
                              ),
                            if (order.conditionGrade != null &&
                                order.conditionGrade!.isNotEmpty)
                              _chip(
                                Icons.workspace_premium_outlined,
                                'Hạng: ${order.conditionGrade}',
                              ),
                            _chip(
                              order.orderType.toUpperCase() == 'AT_HOME'
                                  ? Icons.home_outlined
                                  : Icons.hub_outlined,
                              order.orderType.toUpperCase() == 'AT_HOME'
                                  ? 'Kiểm định tại nhà'
                                  : 'Tại trung tâm kiểm định',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Metadata rows
                  _infoRow(
                    'Mã chứng nhận',
                    'REP-${order.id.length > 8 ? order.id.substring(0, 8).toUpperCase() : order.id.toUpperCase()}',
                  ),
                  if (order.inspectorName != null &&
                      order.inspectorName!.isNotEmpty)
                    _infoRow('Kỹ thuật viên', order.inspectorName!),
                  if (order.tamperSealId != null &&
                      order.tamperSealId!.isNotEmpty)
                    Row(
                      children: [
                        Expanded(
                          child: _infoRow('Tem niêm phong', order.tamperSealId!),
                        ),
                        IconButton(
                          tooltip: 'Sao chép mã tem',
                          icon: const Icon(Icons.copy, size: 16),
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(text: order.tamperSealId!),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Đã sao chép mã tem niêm phong.'),
                              ),
                            );
                          },
                        ),
                      ],
                    ),

                  if (cleanNote.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'Nhận xét của kỹ thuật viên',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Text(
                        cleanNote,
                        style: const TextStyle(fontSize: 13, height: 1.4),
                      ),
                    ),
                  ],

                  if (checklist.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Chi tiết hạng mục kiểm tra (${checklist.length})',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...checklist.map((item) {
                      final title = (item['title'] ??
                              item['itemTitle'] ??
                              item['name'] ??
                              'Hạng mục kỹ thuật')
                          .toString();
                      final passed = item['isPassed'] ?? item['passed'];
                      final note = (item['note'] ?? item['inspectorNote'] ?? '')
                          .toString()
                          .trim();
                      final isOk = passed == true;
                      final isFail = passed == false;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              isOk
                                  ? Icons.check_circle_outline
                                  : (isFail
                                        ? Icons.cancel_outlined
                                        : Icons.help_outline),
                              size: 18,
                              color: isOk
                                  ? AppColors.success
                                  : (isFail
                                        ? AppColors.error
                                        : AppColors.textMuted),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (note.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      note,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],

                  if (order.evidencePhotoUrls.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Ảnh bằng chứng kiểm định (${order.evidencePhotoUrls.length})',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 92,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: order.evidencePhotoUrls.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, idx) => ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(
                            order.evidencePhotoUrls[idx],
                            width: 92,
                            height: 92,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              width: 92,
                              height: 92,
                              color: const Color(0xFFF1F5F9),
                              child: const Icon(
                                Icons.broken_image_outlined,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],

                  if (order.videoProofUrl != null &&
                      order.videoProofUrl!.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.videocam_outlined, size: 18),
                      label: const Text('Sao chép liên kết video kiểm định'),
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: order.videoProofUrl!),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Đã sao chép đường dẫn video.'),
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

  Widget _chip(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: const Color(0xFF334155)),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF334155),
            ),
          ),
        ),
      ],
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 124,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
