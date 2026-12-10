import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/wallet_models.dart';
import '../wallet_providers.dart';
import '../widgets/saved_bank_accounts_sheet.dart';
import '../widgets/vietqr_deposit_sheet.dart';
import '../widgets/withdrawal_request_sheet.dart';
import '../widgets/withdrawal_status_timeline.dart';

class SellerWalletScreen extends ConsumerStatefulWidget {
  final String? initialWithdrawalId;

  const SellerWalletScreen({super.key, this.initialWithdrawalId});

  @override
  ConsumerState<SellerWalletScreen> createState() => _SellerWalletScreenState();
}

class _SellerWalletScreenState extends ConsumerState<SellerWalletScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialWithdrawalId != null ? 1 : 0,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _formatRemaining48h(WalletWithdrawalModel wd) {
    final diff = wd.remainingDisputeDuration;
    if (diff == null || diff <= Duration.zero) {
      return 'Đã hết hạn báo cáo 48 giờ';
    }
    final hours = diff.inHours;
    final mins = diff.inMinutes.remainder(60);
    return 'Còn $hours giờ $mins phút để kiểm tra & báo lỗi';
  }

  Widget _buildNetworkEvidenceWrap(List<String> urls) {
    if (urls.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: urls
            .map(
              (url) => ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  url,
                  width: 64,
                  height: 64,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    width: 64,
                    height: 64,
                    color: const Color(0xFFF1F5F9),
                    child: const Icon(
                      Icons.broken_image_outlined,
                      size: 20,
                      color: Colors.grey,
                    ),
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Future<void> _openWithdrawalDetailSheet(
    WalletWithdrawalModel wd,
    NumberFormat currencyFormatter,
    DateFormat dateFormatter,
  ) async {
    final repo = ref.read(walletRepositoryProvider);
    final historyFuture = repo.getWithdrawalHistory(wd.id);
    final Future<Uint8List?>? evidenceFuture = wd.evidenceUrl != null
        ? repo.getWithdrawalEvidenceBytes(wd.evidenceUrl!)
        : null;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.85,
        ),
        padding: const EdgeInsets.all(18),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Chi Tiết Yêu Cầu #${wd.requestCode ?? (wd.id.length > 8 ? wd.id.substring(0, 8) : wd.id)}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const Divider(),
              _detailRow('Số tiền rút:', currencyFormatter.format(wd.amount)),
              _detailRow(
                'Ngân hàng nhận:',
                '${wd.bankName ?? wd.bankCode} (${wd.bankCode})',
              ),
              _detailRow('Số tài khoản:', wd.accountNumber),
              _detailRow('Tên chủ tài khoản:', wd.accountHolderName),
              _detailRow('Trạng thái:', wd.status.label),
              _detailRow('Thời điểm gửi:', dateFormatter.format(wd.createdAt)),
              if (wd.transferredAt != null)
                _detailRow(
                  'Xác nhận chuyển khoản:',
                  dateFormatter.format(wd.transferredAt!),
                ),
              if (wd.disputeDeadline != null)
                _detailRow(
                  'Hạn báo cáo lỗi (48h):',
                  dateFormatter.format(wd.disputeDeadline!),
                ),
              if (wd.disputeType != null) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7ED),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFED7AA)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Báo cáo lỗi: ${kWithdrawalDisputeTypes[wd.disputeType] ?? wd.disputeType}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF9A3412),
                        ),
                      ),
                      if (wd.disputeDescription != null)
                        Text(
                          wd.disputeDescription!,
                          style: const TextStyle(fontSize: 12),
                        ),
                      _buildNetworkEvidenceWrap(wd.disputeEvidenceUrls),
                      if (wd.disputeResolutionOutcome != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Phương án xử lý: ${kWithdrawalResolutionOutcomes[wd.disputeResolutionOutcome] ?? wd.disputeResolutionOutcome}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF065F46),
                          ),
                        ),
                      ],
                      if (wd.disputeResolution != null)
                        Text(
                          'Kết quả xử lý: ${wd.disputeResolution!}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF065F46),
                          ),
                        ),
                      if (wd.disputeResolutionEvidenceUrl != null &&
                          wd.disputeResolutionEvidenceUrl!.isNotEmpty)
                        _buildNetworkEvidenceWrap([
                          wd.disputeResolutionEvidenceUrl!,
                        ]),
                    ],
                  ),
                ),
              ],
              if (wd.exceptionRequestedAt != null) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF2FF),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFC7D2FE)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Yêu cầu hỗ trợ ngoại lệ (${dateFormatter.format(wd.exceptionRequestedAt!)})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF3730A3),
                        ),
                      ),
                      if (wd.exceptionReason != null &&
                          wd.exceptionReason!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            wd.exceptionReason!,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Text(
                          'Đang chờ Admin/Manager xem xét thủ công (không tự động hoàn tiền).',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF4338CA),
                          ),
                        ),
                      ),
                      _buildNetworkEvidenceWrap(wd.exceptionEvidenceUrls),
                    ],
                  ),
                ),
              ],
              if (evidenceFuture != null) ...[
                const SizedBox(height: 12),
                const Text(
                  'Ảnh minh chứng giao dịch chuyển khoản:',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                FutureBuilder<Uint8List?>(
                  future: evidenceFuture,
                  builder: (_, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    if (snap.data == null) {
                      return const Text(
                        'Chưa thể hiển thị ảnh minh chứng.',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      );
                    }
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(
                        snap.data!,
                        height: 220,
                        width: double.infinity,
                        fit: BoxFit.contain,
                      ),
                    );
                  },
                ),
              ],
              const SizedBox(height: 12),
              const Text(
                'Lịch sử cập nhật trạng thái:',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              FutureBuilder<List<WithdrawalStatusHistoryModel>>(
                future: historyFuture,
                builder: (_, snap) {
                  final items = snap.data ?? const [];
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(12),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (items.isEmpty) {
                    return const Text(
                      'Chưa có lịch sử chuyển trạng thái chi tiết.',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    );
                  }
                  return WithdrawalStatusTimeline(
                    items: items,
                    dateFormatter: dateFormatter,
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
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

  @override
  Widget build(BuildContext context) {
    final walletState = ref.watch(sellerWalletNotifierProvider);
    final wallet = walletState.wallet;
    final currencyFormatter = NumberFormat.currency(
      locale: 'vi_VN',
      symbol: 'đ',
      decimalDigits: 0,
    );
    final dateFormatter = DateFormat('dd/MM/yyyy HH:mm');
    final hideBalance = ref.watch(hideWalletBalanceProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Ví Doanh Thu Người Bán',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Danh bạ ngân hàng',
            icon: const Icon(Icons.account_balance_outlined),
            onPressed: () => SavedBankAccountsSheet.show(context),
          ),
          IconButton(
            tooltip: 'Làm mới',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.read(sellerWalletNotifierProvider.notifier).loadWalletData();
            },
          ),
        ],
      ),
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFC34C36), Color(0xFFA83E2A)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Số dư khả dụng',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Row(
                              children: [
                                Icon(
                                  Icons.shield_outlined,
                                  color: Colors.white,
                                  size: 13,
                                ),
                                SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    'Bảo chứng SecondLife',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            hideBalance
                                ? '•••••••• đ'
                                : currencyFormatter.format(
                                    wallet?.balance ?? 0,
                                  ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: Icon(
                            hideBalance
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            color: Colors.white70,
                            size: 20,
                          ),
                          tooltip: hideBalance ? 'Hiện số dư' : 'Ẩn số dư',
                          onPressed: () {
                            ref
                                .read(hideWalletBalanceProvider.notifier)
                                .toggle();
                          },
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Divider(color: Colors.white24, height: 1),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Đang phong tỏa / Chờ xử lý',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.white70,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                hideBalance
                                    ? '•••••••• đ'
                                    : currencyFormatter.format(
                                        wallet?.pendingBalance ?? 0,
                                      ),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Tổng số dư ví',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.white70,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                hideBalance
                                    ? '•••••••• đ'
                                    : currencyFormatter.format(
                                        wallet?.totalBalance ?? 0,
                                      ),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppColors.primary,
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 0,
                            ),
                            icon: const Icon(
                              Icons.qr_code_2_rounded,
                              size: 18,
                            ),
                            label: const Text(
                              'Nạp Tiền VietQR',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            onPressed: () {
                              showSellerVietQrDepositSheet(context, ref);
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(
                                color: Colors.white,
                                width: 1.5,
                              ),
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(
                              Icons.account_balance_wallet_outlined,
                              size: 18,
                            ),
                            label: const Text(
                              'Rút Tiền Về NH',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            onPressed: () async {
                              final success =
                                  await WithdrawalRequestSheet.show(
                                    context,
                                    wallet?.balance ?? 0.0,
                                  );
                              if (success == true && context.mounted) {
                                _tabController.animateTo(1);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      kWithdrawalSubmittedNotice,
                                    ),
                                    backgroundColor: AppColors.success,
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _WalletTabBarHeaderDelegate(
              TabBar(
                controller: _tabController,
                labelColor: AppColors.primary,
                unselectedLabelColor: AppColors.textSecondary,
                indicatorColor: AppColors.primary,
                indicatorWeight: 3,
                labelStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
                tabs: const [
                  Tab(text: 'Biến Động Số Dư'),
                  Tab(text: 'Lịch Sử Rút Tiền'),
                ],
              ),
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabController,
          children: [
            // Tab 1: Transactions with filter chips & pagination
            Column(
              children: [
                _buildTransactionTypeFilterBar(walletState.selectedTxType),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => ref
                        .read(sellerWalletNotifierProvider.notifier)
                        .loadWalletData(),
                    child: Builder(
                      builder: (context) {
                        final sortedTxs = [...walletState.transactions]
                          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
                        if (walletState.isLoading && sortedTxs.isEmpty) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        if (sortedTxs.isEmpty) {
                          return ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              const SizedBox(height: 60),
                              _buildEmptyTab(
                                walletState.selectedTxType == 'ALL'
                                    ? 'Chưa có biến động số dư nào'
                                    : 'Không có giao dịch nào thuộc loại đã chọn',
                              ),
                            ],
                          );
                        }
                        final itemCount =
                            sortedTxs.length +
                            (walletState.hasMoreTransactions ? 1 : 0);
                        return ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(16),
                          itemCount: itemCount,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (ctx, idx) {
                            if (idx >= sortedTxs.length) {
                              return Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  child: OutlinedButton.icon(
                                    onPressed: walletState.isLoadingMoreTx
                                        ? null
                                        : () => ref
                                              .read(
                                                sellerWalletNotifierProvider
                                                    .notifier,
                                              )
                                              .loadMoreTransactions(),
                                    icon: walletState.isLoadingMoreTx
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.expand_more_rounded,
                                            size: 18,
                                          ),
                                    label: Text(
                                      walletState.isLoadingMoreTx
                                          ? 'Đang tải...'
                                          : 'Tải thêm',
                                    ),
                                  ),
                                ),
                              );
                            }
                            final tx = sortedTxs[idx];
                            return _buildTransactionCard(
                              tx,
                              currencyFormatter,
                              dateFormatter,
                            );
                          },
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),

            // Tab 2: Withdrawals
            RefreshIndicator(
              onRefresh: () => ref
                  .read(sellerWalletNotifierProvider.notifier)
                  .loadWalletData(),
              child: Builder(
                builder: (context) {
                  final sortedWds = [...walletState.withdrawals]
                    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
                  if (sortedWds.isEmpty) {
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 60),
                        _buildEmptyTab('Chưa có yêu cầu rút tiền nào'),
                      ],
                    );
                  }
                  return ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    itemCount: sortedWds.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (ctx, idx) {
                      final wd = sortedWds[idx];
                      return _buildWithdrawalCard(
                        wd,
                        currencyFormatter,
                        dateFormatter,
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const List<({String label, String code})> _txTypeFilters = [
    (label: 'Tất cả', code: 'ALL'),
    (label: 'Nạp tiền', code: 'DEPOSIT'),
    (label: 'Rút tiền', code: 'WITHDRAW'),
    (label: 'Thanh toán', code: 'PAYMENT'),
    (label: 'Thu nhập', code: 'EARNING'),
    (label: 'Hoàn tiền', code: 'REFUND'),
    (label: 'Cước trả hàng', code: 'RETURN_SHIPPING_FEE'),
    (label: 'Bồi hoàn cước', code: 'SHIPPING_REIMBURSE'),
  ];

  Widget _buildTransactionTypeFilterBar(String selectedType) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: _txTypeFilters.map((filter) {
            final isSelected = selectedType == filter.code;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(filter.label),
                selected: isSelected,
                selectedColor: AppColors.primaryLight,
                visualDensity: VisualDensity.compact,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected ? AppColors.primary : AppColors.textPrimary,
                ),
                onSelected: (selected) {
                  if (selected) {
                    ref
                        .read(sellerWalletNotifierProvider.notifier)
                        .filterTransactionsByType(filter.code);
                  }
                },
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildEmptyTab(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.receipt_long_outlined,
            size: 48,
            color: AppColors.textMuted,
          ),
          const SizedBox(height: 12),
          Text(
            message,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionCard(
    WalletTransactionModel tx,
    NumberFormat currencyFormatter,
    DateFormat dateFormatter,
  ) {
    final isCredit = tx.isCredit;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isCredit ? AppColors.successLight : AppColors.errorLight,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isCredit ? Icons.arrow_downward : Icons.arrow_upward,
              color: isCredit ? AppColors.success : AppColors.error,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tx.description,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  dateFormatter.format(tx.createdAt),
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${isCredit ? "+" : "-"}${currencyFormatter.format(tx.amount.abs())}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: isCredit ? AppColors.success : AppColors.error,
                ),
              ),
              if (tx.balanceAfter != null)
                Text(
                  'Dư: ${currencyFormatter.format(tx.balanceAfter)}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWithdrawalCard(
    WalletWithdrawalModel wd,
    NumberFormat currencyFormatter,
    DateFormat dateFormatter,
  ) {
    Color statusColor;
    Color statusBgColor;
    switch (wd.status) {
      case WithdrawalStatus.approved:
      case WithdrawalStatus.completed:
      case WithdrawalStatus.disputeResolved:
        statusColor = AppColors.success;
        statusBgColor = AppColors.successLight;
        break;
      case WithdrawalStatus.rejected:
      case WithdrawalStatus.transferFailed:
      case WithdrawalStatus.disputed:
        statusColor = AppColors.error;
        statusBgColor = AppColors.errorLight;
        break;
      case WithdrawalStatus.cancelled:
        statusColor = AppColors.textMuted;
        statusBgColor = const Color(0xFFF3F4F6);
        break;
      default:
        statusColor = AppColors.warning;
        statusBgColor = AppColors.warningLight;
        break;
    }

    return InkWell(
      onTap: () =>
          _openWithdrawalDetailSheet(wd, currencyFormatter, dateFormatter),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '#${wd.requestCode ?? (wd.id.length > 8 ? wd.id.substring(0, 8) : wd.id)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: statusBgColor,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      wd.status.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: statusColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${wd.bankName ?? wd.bankCode} • ${wd.accountNumber}',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              wd.accountHolderName,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    dateFormatter.format(wd.createdAt),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  currencyFormatter.format(wd.amount),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            if (wd.status == WithdrawalStatus.pendingReview) ...[
              const SizedBox(height: 4),
              const Text(
                'Thông tin ngân hàng đã cố định cho lệnh này. Muốn đổi TK nhận, vui lòng hủy và tạo yêu cầu mới.',
                style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
              ),
            ],
            if (wd.isWithin48hReview) ...[
              const SizedBox(height: 6),
              Text(
                _formatRemaining48h(wd),
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F766E),
                ),
              ),
            ],
            if (wd.exceptionRequestedAt != null) ...[
              const SizedBox(height: 6),
              const Text(
                'Đã gửi yêu cầu hỗ trợ ngoại lệ (chờ Admin/Manager xem xét)',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF4338CA),
                ),
              ),
            ],
            if (wd.adminNote != null && wd.adminNote!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.errorLight.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 14,
                      color: AppColors.error,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Ghi chú: ${wd.adminNote!}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            Wrap(
              spacing: 8,
              alignment: WrapAlignment.end,
              children: [
                TextButton(
                  onPressed: () => _openWithdrawalDetailSheet(
                    wd,
                    currencyFormatter,
                    dateFormatter,
                  ),
                  child: const Text(
                    'Xem chi tiết',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                if (wd.status == WithdrawalStatus.pendingReview)
                  TextButton.icon(
                    onPressed: () => _cancelWithdrawal(wd),
                    icon: const Icon(Icons.cancel_outlined, size: 15),
                    label: const Text(
                      'Hủy yêu cầu',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                if (wd.isWithin48hReview) ...[
                  TextButton.icon(
                    onPressed: () => _reportWithdrawalIssue(wd),
                    icon: const Icon(Icons.report_problem_outlined, size: 15),
                    label: const Text(
                      'Báo cáo vấn đề',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Xác nhận đã nhận đủ tiền?'),
                          content: Text(
                            'Bạn xác nhận đã nhận đủ ${currencyFormatter.format(wd.amount)} vào tài khoản ${wd.bankName ?? wd.bankCode} (${wd.accountNumber})?\n\nSau khi xác nhận, yêu cầu rút tiền sẽ được hoàn tất và không thể gửi khiếu nại giao dịch này.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Quay lại'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF059669),
                              ),
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Xác nhận đã nhận tiền'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true || !mounted) return;
                      final ok = await ref
                          .read(sellerWalletNotifierProvider.notifier)
                          .confirmReceipt(wd.id);
                      if (mounted) {
                        final err = ref
                            .read(sellerWalletNotifierProvider)
                            .errorMessage;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? 'Đã xác nhận nhận đủ tiền.'
                                  : (err ??
                                      'Không thể xác nhận. Vui lòng tải lại lịch sử.'),
                            ),
                            backgroundColor: ok
                                ? AppColors.success
                                : AppColors.error,
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.check_circle_outline, size: 15),
                    label: const Text(
                      'Đã nhận tiền',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
                if (wd.status == WithdrawalStatus.disputed ||
                    wd.status == WithdrawalStatus.disputeProcessing)
                  TextButton.icon(
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text(
                            'Đóng báo cáo và xác nhận đã nhận tiền?',
                          ),
                          content: Text(
                            'Bạn đã nhận được đủ ${currencyFormatter.format(wd.amount)} vào tài khoản ${wd.bankName ?? wd.bankCode} (${wd.accountNumber}) và muốn đóng báo cáo sự cố để hoàn tất yêu cầu rút tiền này?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Quay lại'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF059669),
                              ),
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Đóng báo cáo & xác nhận'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true || !mounted) return;
                      final ok = await ref
                          .read(sellerWalletNotifierProvider.notifier)
                          .confirmReceipt(wd.id);
                      if (mounted) {
                        final err = ref
                            .read(sellerWalletNotifierProvider)
                            .errorMessage;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? 'Đã đóng báo cáo sự cố và xác nhận nhận đủ tiền.'
                                  : (err ??
                                      'Không thể xác nhận. Vui lòng tải lại lịch sử.'),
                            ),
                            backgroundColor: ok
                                ? AppColors.success
                                : AppColors.error,
                          ),
                        );
                      }
                    },
                    icon: const Icon(
                      Icons.check_circle_outline,
                      size: 15,
                      color: Color(0xFF059669),
                    ),
                    label: const Text(
                      'Đóng báo cáo & đã nhận tiền',
                      style: TextStyle(fontSize: 12, color: Color(0xFF059669)),
                    ),
                  ),
                if (wd.status == WithdrawalStatus.completed &&
                    wd.exceptionRequestedAt == null)
                  TextButton.icon(
                    onPressed: () => _requestWithdrawalException(wd),
                    icon: const Icon(Icons.help_outline, size: 15),
                    label: const Text(
                      'Hỗ trợ ngoại lệ',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _reportWithdrawalIssue(WalletWithdrawalModel withdrawal) async {
    String selected = kWithdrawalDisputeTypes.keys.first;
    final description = TextEditingController();
    String? descriptionError;
    final evidenceUrls = <String>[];
    bool uploading = false;
    final picker = ImagePicker();

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text(
            'Báo Cáo Vấn Đề Chuyển Khoản',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selected,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Loại vấn đề gặp phải *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: kWithdrawalDisputeTypes.entries
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(
                            e.value,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selected = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: description,
                  maxLines: 4,
                  onChanged: (_) {
                    if (descriptionError != null) {
                      setDialogState(() => descriptionError = null);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'Mô tả chi tiết vấn đề *',
                    border: const OutlineInputBorder(),
                    errorText: descriptionError,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Ảnh minh chứng sao kê (tối đa 3 ảnh, không bắt buộc)',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (int i = 0; i < evidenceUrls.length; i++)
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(
                              evidenceUrls[i],
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                width: 56,
                                height: 56,
                                color: const Color(0xFFF1F5F9),
                                child: const Icon(Icons.image_outlined, size: 18),
                              ),
                            ),
                          ),
                          Positioned(
                            top: -6,
                            right: -6,
                            child: InkWell(
                              onTap: () => setDialogState(
                                () => evidenceUrls.removeAt(i),
                              ),
                              child: const CircleAvatar(
                                radius: 10,
                                backgroundColor: Colors.red,
                                child: Icon(
                                  Icons.close,
                                  size: 12,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    if (evidenceUrls.length < 3)
                      OutlinedButton.icon(
                        onPressed: uploading
                            ? null
                            : () async {
                                final file = await picker.pickImage(
                                  source: ImageSource.gallery,
                                  imageQuality: 82,
                                );
                                if (file == null || !ctx.mounted) return;
                                setDialogState(() => uploading = true);
                                try {
                                  final url = await ref
                                      .read(sellerWalletNotifierProvider.notifier)
                                      .uploadDisputeEvidenceImage(file.path);
                                  if (!ctx.mounted) return;
                                  setDialogState(() => evidenceUrls.add(url));
                                } catch (_) {
                                  if (!ctx.mounted) return;
                                  setDialogState(() {
                                    descriptionError =
                                        'Không thể tải ảnh minh chứng lên. Vui lòng thử lại.';
                                  });
                                } finally {
                                  if (ctx.mounted) {
                                    setDialogState(() => uploading = false);
                                  }
                                }
                              },
                        icon: uploading
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.add_photo_alternate_outlined, size: 16),
                        label: const Text('Thêm ảnh', style: TextStyle(fontSize: 12)),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Không nhập mật khẩu hoặc mã OTP ngân hàng.',
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Đóng'),
            ),
            FilledButton(
              onPressed: uploading
                  ? null
                  : () {
                      final clean = description.text.trim();
                      if (clean.isEmpty) {
                        setDialogState(() {
                          descriptionError =
                              'Vui lòng nhập mô tả chi tiết vấn đề.';
                        });
                        return;
                      }
                      Navigator.pop(ctx, {
                        'type': selected,
                        'description': clean,
                        'evidenceUrls': List<String>.from(evidenceUrls),
                      });
                    },
              child: const Text('Gửi báo cáo'),
            ),
          ],
        ),
      ),
    );
    if (result != null && mounted) {
      if (result['type'] == 'NOT_RECEIVED') {
        final confirmBankDelay = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text(
              'Lưu ý thời gian xử lý giao dịch ngân hàng',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
            ),
            content: const Text(
              'Có thể ngân hàng đang xử lý giao dịch, vui lòng chờ thêm hoặc xác nhận báo cáo lỗi.',
              style: TextStyle(fontSize: 13),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Chờ thêm'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Xác nhận báo cáo lỗi'),
              ),
            ],
          ),
        );
        if (confirmBankDelay != true || !mounted) {
          description.dispose();
          return;
        }
      }
      final ok = await ref
          .read(sellerWalletNotifierProvider.notifier)
          .reportWithdrawalIssue(
            withdrawalId: withdrawal.id,
            type: result['type'] as String,
            description: result['description'] as String,
            evidenceUrls:
                (result['evidenceUrls'] as List<String>?) ?? const [],
          );
      if (mounted) {
        final err = ref.read(sellerWalletNotifierProvider).errorMessage;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? 'Báo cáo đã được ghi nhận và đang chờ bộ phận phụ trách xử lý.'
                  : (err ?? 'Không thể gửi báo cáo. Vui lòng thử lại.'),
            ),
            backgroundColor: ok ? AppColors.success : AppColors.error,
          ),
        );
      }
    }
    description.dispose();
  }

  Future<void> _requestWithdrawalException(
    WalletWithdrawalModel withdrawal,
  ) async {
    final reasonCtrl = TextEditingController();
    String? reasonError;
    final evidenceUrls = <String>[];
    bool uploading = false;
    final picker = ImagePicker();

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text(
            'Yêu Cầu Hỗ Trợ Ngoại Lệ',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: const Text(
                    'Giao dịch đã hoàn tất sau thời hạn đối soát 48 giờ. Yêu cầu ngoại lệ sẽ được chuyển đến Admin/Manager xem xét thủ công và không tự động hoàn tiền.',
                    style: TextStyle(fontSize: 11.5, color: Color(0xFF92400E)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 4,
                  onChanged: (_) {
                    if (reasonError != null) {
                      setDialogState(() => reasonError = null);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'Lý do cần hỗ trợ ngoại lệ *',
                    border: const OutlineInputBorder(),
                    errorText: reasonError,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (int i = 0; i < evidenceUrls.length; i++)
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(
                              evidenceUrls[i],
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                width: 56,
                                height: 56,
                                color: const Color(0xFFF1F5F9),
                                child: const Icon(Icons.image_outlined, size: 18),
                              ),
                            ),
                          ),
                          Positioned(
                            top: -6,
                            right: -6,
                            child: InkWell(
                              onTap: () => setDialogState(
                                () => evidenceUrls.removeAt(i),
                              ),
                              child: const CircleAvatar(
                                radius: 10,
                                backgroundColor: Colors.red,
                                child: Icon(
                                  Icons.close,
                                  size: 12,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    if (evidenceUrls.length < 3)
                      OutlinedButton.icon(
                        onPressed: uploading
                            ? null
                            : () async {
                                final file = await picker.pickImage(
                                  source: ImageSource.gallery,
                                  imageQuality: 82,
                                );
                                if (file == null || !ctx.mounted) return;
                                setDialogState(() => uploading = true);
                                try {
                                  final url = await ref
                                      .read(sellerWalletNotifierProvider.notifier)
                                      .uploadDisputeEvidenceImage(
                                        file.path,
                                        folder:
                                            'secondlife/withdrawals/exceptions',
                                      );
                                  if (!ctx.mounted) return;
                                  setDialogState(() => evidenceUrls.add(url));
                                } catch (_) {
                                  if (!ctx.mounted) return;
                                  setDialogState(() {
                                    reasonError =
                                        'Không thể tải ảnh minh chứng lên. Vui lòng thử lại.';
                                  });
                                } finally {
                                  if (ctx.mounted) {
                                    setDialogState(() => uploading = false);
                                  }
                                }
                              },
                        icon: uploading
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.add_photo_alternate_outlined, size: 16),
                        label: const Text('Thêm ảnh', style: TextStyle(fontSize: 12)),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Đóng'),
            ),
            FilledButton(
              onPressed: uploading
                  ? null
                  : () {
                      final clean = reasonCtrl.text.trim();
                      if (clean.isEmpty) {
                        setDialogState(() {
                          reasonError =
                              'Vui lòng nhập lý do cần hỗ trợ ngoại lệ.';
                        });
                        return;
                      }
                      Navigator.pop(ctx, {
                        'reason': clean,
                        'evidenceUrls': List<String>.from(evidenceUrls),
                      });
                    },
              child: const Text('Gửi yêu cầu'),
            ),
          ],
        ),
      ),
    );
    if (result != null && mounted) {
      final ok = await ref
          .read(sellerWalletNotifierProvider.notifier)
          .requestWithdrawalException(
            withdrawalId: withdrawal.id,
            reason: result['reason'] as String,
            evidenceUrls:
                (result['evidenceUrls'] as List<String>?) ?? const [],
          );
      if (mounted) {
        final err = ref.read(sellerWalletNotifierProvider).errorMessage;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? 'Yêu cầu hỗ trợ ngoại lệ đã được ghi nhận để Admin/Manager xem xét.'
                  : (err ?? 'Không thể gửi yêu cầu hỗ trợ ngoại lệ lúc này.'),
            ),
            backgroundColor: ok ? AppColors.success : AppColors.error,
          ),
        );
      }
    }
    reasonCtrl.dispose();
  }

  Future<void> _cancelWithdrawal(WalletWithdrawalModel withdrawal) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hủy yêu cầu rút tiền?'),
        content: const Text(
          'Số tiền đang phong tỏa sẽ được cộng lại ngay vào số dư khả dụng nếu yêu cầu chưa được nhân viên tiếp nhận.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hủy yêu cầu'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      final ok = await ref
          .read(sellerWalletNotifierProvider.notifier)
          .cancelWithdrawal(withdrawal.id);
      if (mounted) {
        final err = ref.read(sellerWalletNotifierProvider).errorMessage;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? 'Đã hủy yêu cầu rút tiền và giải phóng số dư.'
                  : (err ?? 'Chỉ yêu cầu đang chờ tiếp nhận mới có thể hủy.'),
            ),
            backgroundColor: ok ? AppColors.success : AppColors.error,
          ),
        );
      }
    }
  }
}

class _WalletTabBarHeaderDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;

  const _WalletTabBarHeaderDelegate(this.tabBar);

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(color: Colors.white, child: tabBar);
  }

  @override
  bool shouldRebuild(covariant _WalletTabBarHeaderDelegate oldDelegate) {
    return tabBar != oldDelegate.tabBar;
  }
}
