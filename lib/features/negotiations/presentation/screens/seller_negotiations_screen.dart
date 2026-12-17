import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/sl_badge.dart';
import '../../domain/negotiation_model.dart';
import '../negotiation_providers.dart';

class SellerNegotiationsScreen extends ConsumerStatefulWidget {
  const SellerNegotiationsScreen({super.key});

  @override
  ConsumerState<SellerNegotiationsScreen> createState() => _SellerNegotiationsScreenState();
}

class _SellerNegotiationsScreenState extends ConsumerState<SellerNegotiationsScreen> {
  String _activeFilter = 'ALL'; // ALL, PENDING, ACCEPTED, COMPLETED, REJECTED, CANCELLED, EXPIRED

  final NumberFormat _currencyFormatter = NumberFormat.currency(locale: 'vi_VN', symbol: 'đ');
  final DateFormat _dateFormatter = DateFormat('dd/MM/yyyy HH:mm');

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sellerNegotiationsNotifierProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Thương Lượng Giá',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () =>
                ref.read(sellerNegotiationsNotifierProvider.notifier).fetchNegotiations(),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildFilterChips(),
          Expanded(
            child: _buildBody(state),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(NegotiationsState state) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }

    if (state.errorMessage != null && state.negotiations.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48, color: AppColors.error),
              const SizedBox(height: 12),
              Text(
                'Lỗi: ${state.errorMessage}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () =>
                    ref.read(sellerNegotiationsNotifierProvider.notifier).fetchNegotiations(),
                child: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      );
    }

    final filtered = state.negotiations.where((item) {
      if (_activeFilter == 'ALL') return true;
      final effectiveStatus = (item.isPending && item.isEffectivelyExpired)
          ? 'EXPIRED'
          : item.status.toUpperCase();
      return effectiveStatus == _activeFilter;
    }).toList();

    if (filtered.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.handshake_outlined, size: 64, color: AppColors.textMuted.withValues(alpha: 0.5)),
            const SizedBox(height: 12),
            const Text(
              'Chưa có yêu cầu thương lượng nào',
              style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () =>
          ref.read(sellerNegotiationsNotifierProvider.notifier).fetchNegotiations(),
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: filtered.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          return _buildNegotiationCard(filtered[index], state);
        },
      ),
    );
  }

  Widget _buildFilterChips() {
    final filters = [
      {'label': 'Tất cả', 'value': 'ALL'},
      {'label': 'Chờ phản hồi', 'value': 'PENDING'},
      {'label': 'Đã đồng ý', 'value': 'ACCEPTED'},
      {'label': 'Hoàn tất', 'value': 'COMPLETED'},
      {'label': 'Đã từ chối', 'value': 'REJECTED'},
      {'label': 'Đã hủy', 'value': 'CANCELLED'},
      {'label': 'Hết hạn', 'value': 'EXPIRED'},
    ];

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: filters.map((f) {
            final isSelected = _activeFilter == f['value'];
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                selected: isSelected,
                label: Text(f['label']!),
                labelStyle: TextStyle(
                  color: isSelected ? Colors.white : AppColors.textPrimary,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  fontSize: 13,
                ),
                backgroundColor: AppColors.background,
                selectedColor: AppColors.primary,
                checkmarkColor: Colors.white,
                onSelected: (_) => setState(() => _activeFilter = f['value']!),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildNegotiationCard(NegotiationModel n, NegotiationsState state) {
    final isMutating = state.mutatingIds.contains(n.id);
    final expiredAtLocal = n.expiredAtLocal;
    final isPendingExpired = n.isPending && n.isEffectivelyExpired;
    final isSellerProposed = n.proposedByRole.toUpperCase() == 'SELLER';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: n.productImageUrl != null && n.productImageUrl!.isNotEmpty
                    ? Image.network(
                        n.productImageUrl!,
                        width: 60,
                        height: 60,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => _buildPlaceholderImage(),
                      )
                    : _buildPlaceholderImage(),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      n.postTitle,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.person_outline, size: 14, color: AppColors.textSecondary),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            n.buyerName.isNotEmpty ? n.buyerName : 'Người mua',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ),
                      ],
                    ),
                    if (expiredAtLocal != null) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(Icons.schedule_outlined, size: 13, color: AppColors.textMuted),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Hết hạn: ${_dateFormatter.format(expiredAtLocal)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _buildStatusBadge(isPendingExpired ? 'EXPIRED' : n.status),
            ],
          ),
          const Divider(height: 24),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                if (n.originalPrice != null)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Giá niêm yết:', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                      Text(
                        _currencyFormatter.format(n.originalPrice),
                        style: const TextStyle(
                          fontSize: 14,
                          decoration: TextDecoration.lineThrough,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Giá đề xuất mặc cả:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary)),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          _currencyFormatter.format(n.offeredPrice),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                        if (n.discountPercentage != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.errorLight,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '-${n.discountPercentage!.toStringAsFixed(0)}%',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.error),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (n.isPending && !n.isEffectivelyExpired && isSellerProposed) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: const BorderSide(color: AppColors.error),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
                onPressed: isMutating ? null : () => _handleCancel(n.id),
                child: isMutating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.error,
                        ),
                      )
                    : const Text('Hủy đề xuất', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ] else if (n.isPending && !n.isEffectivelyExpired) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    onPressed: isMutating ? null : () => _handleReject(n.id),
                    child: const Text('Từ chối', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    onPressed: isMutating ? null : () => _handleAccept(n.id),
                    child: isMutating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Đồng ý bán', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ] else if (isPendingExpired) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.divider),
              ),
              child: const Row(
                children: [
                  Icon(Icons.schedule_rounded, color: AppColors.textMuted, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Đề xuất giá này đã hết hiệu lực.',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (n.isAccepted) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.successLight,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Icon(Icons.check_circle, color: AppColors.success, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Sản phẩm vẫn mở bán trên sàn cho đến khi người mua thanh toán hoặc đóng phí kiểm định vào Escrow.',
                      style: TextStyle(fontSize: 12, color: AppColors.success, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPlaceholderImage() {
    return Container(
      width: 60,
      height: 60,
      color: AppColors.divider,
      child: const Icon(Icons.kitchen_outlined, color: AppColors.textMuted, size: 28),
    );
  }

  Widget _buildStatusBadge(String status) {
    switch (status.toUpperCase()) {
      case 'PENDING':
        return SlBadge.warning('Chờ phản hồi');
      case 'ACCEPTED':
        return SlBadge.success('Đã đồng ý');
      case 'COMPLETED':
        return SlBadge.success('Hoàn tất');
      case 'REJECTED':
        return SlBadge.error('Đã từ chối');
      case 'CANCELLED':
        return SlBadge.neutral('Đã hủy');
      case 'EXPIRED':
        return SlBadge.neutral('Hết hạn');
      default:
        return SlBadge.neutral('Đang cập nhật');
    }
  }

  Future<void> _handleAccept(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Chấp thuận giá thương lượng?'),
        content: const Text('Người mua sẽ được phép thanh toán đơn hàng với mức giá đề xuất này.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.success),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Đồng ý', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final success = await ref.read(sellerNegotiationsNotifierProvider.notifier).acceptNegotiation(id);
      if (mounted) {
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Đã chấp thuận thương lượng thành công!'), backgroundColor: AppColors.success),
          );
        } else {
          final err = ref.read(sellerNegotiationsNotifierProvider).actionErrorMessage;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(err ?? 'Không thể chấp thuận thương lượng'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    }
  }

  Future<void> _handleReject(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Từ chối giá thương lượng?'),
        content: const Text('Yêu cầu trả giá này sẽ bị hủy bỏ.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Đóng')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Từ chối', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final success = await ref.read(sellerNegotiationsNotifierProvider.notifier).rejectNegotiation(id);
      if (mounted) {
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Đã từ chối đề xuất thương lượng'), backgroundColor: AppColors.textSecondary),
          );
        } else {
          final err = ref.read(sellerNegotiationsNotifierProvider).actionErrorMessage;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(err ?? 'Có lỗi xảy ra khi từ chối thương lượng'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    }
  }

  Future<void> _handleCancel(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hủy đề xuất giá?'),
        content: const Text('Đề xuất giá bạn gửi cho người mua sẽ bị hủy bỏ.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Đóng')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hủy đề xuất', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final success = await ref.read(sellerNegotiationsNotifierProvider.notifier).cancelNegotiation(id);
      if (mounted) {
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Đã hủy đề xuất giá của bạn'), backgroundColor: AppColors.textSecondary),
          );
        } else {
          final err = ref.read(sellerNegotiationsNotifierProvider).actionErrorMessage;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(err ?? 'Có lỗi xảy ra khi hủy đề xuất'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    }
  }
}
