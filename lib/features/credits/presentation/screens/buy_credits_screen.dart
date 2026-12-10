import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:secondlife_app_seller/core/theme/app_colors.dart';
import 'package:secondlife_app_seller/features/credits/domain/credit_models.dart';
import 'package:secondlife_app_seller/features/credits/presentation/credit_providers.dart';
import 'package:secondlife_app_seller/features/wallet/presentation/wallet_providers.dart';
import 'package:secondlife_app_seller/features/wallet/presentation/widgets/vietqr_deposit_sheet.dart';

class BuyCreditsScreen extends ConsumerStatefulWidget {
  const BuyCreditsScreen({super.key});

  @override
  ConsumerState<BuyCreditsScreen> createState() => _BuyCreditsScreenState();
}

class _BuyCreditsScreenState extends ConsumerState<BuyCreditsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: 'đ');
  String? _purchasingPackageId;
  final Map<String, String> _purchaseRequestIds = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _handlePurchasePackage(TopupPackageModel pkg) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Xác nhận mua gói ${pkg.name}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Giá gói: ${_currencyFormat.format(pkg.price)}'),
              const SizedBox(height: 8),
              const Text(
                'Số tiền sẽ được trừ trực tiếp từ số dư ví SecondLife của bạn và điểm tín dụng sẽ được cộng ngay lập tức.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Thanh Toán Trừ Ví', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final purchaseKey = '${pkg.id}:${pkg.packageVersion}:${pkg.price}';
    final requestId = _purchaseRequestIds.putIfAbsent(
      purchaseKey,
      () => const Uuid().v4(),
    );
    setState(() => _purchasingPackageId = pkg.id);
    final ok = await ref.read(creditNotifierProvider.notifier).purchaseTopupPackage(
      packageId: pkg.id,
      requestId: requestId,
      packageVersion: pkg.packageVersion,
      expectedPrice: pkg.price,
    );
    if (!mounted) return;
    setState(() => _purchasingPackageId = null);

    if (ok) {
      _purchaseRequestIds.remove(purchaseKey);
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.check_circle, color: AppColors.success, size: 26),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Mua gói thành công!',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Bạn đã kích hoạt thành công gói ${pkg.name}:'),
                const SizedBox(height: 8),
                if (pkg.postCredits > 0)
                  Text('• +${pkg.postCredits} lượt đăng bài gia dụng', style: const TextStyle(fontWeight: FontWeight.bold)),
                if (pkg.chatCredits > 0)
                  Text('• +${pkg.chatCredits} lượt chat trợ lý AI', style: const TextStyle(fontWeight: FontWeight.bold)),
                if (pkg.valuationCredits > 0)
                  Text('• +${pkg.valuationCredits} lượt định giá AI thông minh', style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Xong', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
    } else {
      final err = ref.read(creditNotifierProvider).errorMessage ?? 'Không thể thanh toán gói';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err), backgroundColor: AppColors.error),
      );
    }
  }

  Future<void> _showQrDepositSheet(double shortageAmount) async {
    await showSellerVietQrDepositSheet(context, ref, initialAmount: shortageAmount);
    if (mounted) {
      await Future.wait([
        ref.read(sellerWalletNotifierProvider.notifier).loadWalletData(),
        ref.read(creditNotifierProvider.notifier).loadInitialData(),
      ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final creditState = ref.watch(creditNotifierProvider);
    final walletState = ref.watch(sellerWalletNotifierProvider);
    final walletBalance = walletState.wallet?.balance ?? 0.0;
    final allPackages = creditState.topupPackages;

    final comboPackages = allPackages.where((p) => p.isCombo).toList();
    final singlePackages = allPackages.where((p) => !p.isCombo).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Mua Gói Tín Dụng'),
        actions: [
          IconButton(
            icon: const Icon(Icons.history_rounded),
            tooltip: 'Lịch sử biến động tín dụng',
            onPressed: () => context.push('/credits/ledger'),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Làm mới',
            onPressed: () async {
              await Future.wait([
                ref.read(creditNotifierProvider.notifier).loadInitialData(),
                ref.read(sellerWalletNotifierProvider.notifier).loadWalletData(),
              ]);
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait([
            ref.read(creditNotifierProvider.notifier).loadInitialData(),
            ref.read(sellerWalletNotifierProvider.notifier).loadWalletData(),
          ]);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Balance & Wallet overview card
              _buildBalanceSummaryCard(creditState.balance, walletBalance),
              const SizedBox(height: 16),

              // Tab selection: Combos vs Single packages
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: TabBar(
                  controller: _tabController,
                  labelColor: AppColors.primary,
                  unselectedLabelColor: AppColors.textSecondary,
                  indicatorColor: AppColors.primary,
                  indicatorWeight: 3,
                  labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  tabs: [
                    Tab(text: 'Gói Combo Ưu Đãi (${comboPackages.length})'),
                    Tab(text: 'Gói Lẻ Từng Phần (${singlePackages.length})'),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Packages Content
              SizedBox(
                height: 520,
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // Tab 1: Combos
                    comboPackages.isEmpty
                        ? _buildEmptyState(
                            isLoading: creditState.isLoading,
                            errorMessage: creditState.errorMessage,
                            emptyMessage: 'Hiện chưa có gói combo ưu đãi nào.',
                          )
                        : ListView.separated(
                            itemCount: comboPackages.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 12),
                            itemBuilder: (ctx, idx) {
                              final pkg = comboPackages[idx];
                              return _buildPackageCard(pkg, walletBalance);
                            },
                          ),

                    // Tab 2: Single packages
                    singlePackages.isEmpty
                        ? _buildEmptyState(
                            isLoading: creditState.isLoading,
                            errorMessage: creditState.errorMessage,
                            emptyMessage: 'Hiện chưa có gói lẻ nào.',
                          )
                        : ListView.separated(
                            itemCount: singlePackages.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 12),
                            itemBuilder: (ctx, idx) {
                              final pkg = singlePackages[idx];
                              return _buildPackageCard(pkg, walletBalance);
                            },
                          ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBalanceSummaryCard(CreditBalanceModel balance, double walletBalance) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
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
        children: [
          Row(
            children: [
              const Expanded(
                child: Row(
                  children: [
                    Icon(Icons.stars_rounded, color: AppColors.primary, size: 20),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Số Dư Tín Dụng Hiện Có',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.account_balance_wallet_outlined, size: 15, color: AppColors.textSecondary),
                  const SizedBox(width: 4),
                  Text(
                    'Ví: ${_currencyFormat.format(walletBalance)}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildCreditStatItem(Icons.post_add, '${balance.postCredits}', 'Lượt Đăng Bài', AppColors.primary),
              Container(width: 1, height: 28, color: AppColors.border),
              _buildCreditStatItem(Icons.auto_awesome, '${balance.chatCredits}', 'Lượt Chat AI', AppColors.info),
              Container(width: 1, height: 28, color: AppColors.border),
              _buildCreditStatItem(Icons.psychology_outlined, '${balance.valuationCredits}', 'Lượt Định Giá', AppColors.success),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCreditStatItem(IconData icon, String value, String label, Color color) {
    return Expanded(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 4),
              Text(
                value,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildPackageCard(TopupPackageModel pkg, double walletBalance) {
    final hasDiscount = pkg.discountPercentage > 0;
    final isAffordable = walletBalance >= pkg.price;
    final shortage = pkg.price - walletBalance;
    final isPurchasing = _purchasingPackageId == pkg.id;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: pkg.isCombo ? const Color(0xFFC34C36).withValues(alpha: 0.3) : AppColors.border,
          width: pkg.isCombo ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Row Header: Name & Discount Badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    pkg.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                if (hasDiscount)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'GIẢM ${pkg.discountPercentage.toStringAsFixed(1).replaceAll('.0', '')}%',
                      style: const TextStyle(
                        color: Color(0xFF15803D),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),

            // Price Row
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  _currencyFormat.format(pkg.price),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
                if (hasDiscount) ...[
                  const SizedBox(width: 8),
                  Text(
                    _currencyFormat.format(pkg.originalPrice),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),

            // Benefits List
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: [
                  if (pkg.postCredits > 0)
                    _buildBenefitRow(Icons.local_offer_outlined, '+${pkg.postCredits} Lượt đăng tin bài'),
                  if (pkg.chatCredits > 0)
                    _buildBenefitRow(Icons.auto_awesome, '+${pkg.chatCredits} Lượt Chat AI'),
                  if (pkg.valuationCredits > 0)
                    _buildBenefitRow(Icons.search, '+${pkg.valuationCredits} Lượt định giá AI'),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // English / Technical description
            Text(
              pkg.description,
              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),

            // Action Row
            Row(
              children: [
                if (!isAffordable) ...[
                  Expanded(
                    child: InkWell(
                      onTap: () => _showQrDepositSheet(shortage),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4.0),
                        child: Row(
                          children: [
                            const Icon(Icons.qr_code_2, size: 18, color: Color(0xFFD97706)),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                'Thiếu ${_currencyFormat.format(shortage)} (Quét QR nạp thêm)',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFD97706),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isAffordable ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                    foregroundColor: isAffordable ? Colors.white : const Color(0xFF94A3B8),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: isAffordable && !isPurchasing
                      ? () => _handlePurchasePackage(pkg)
                      : null,
                  child: isPurchasing
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text(
                          pkg.isCombo ? 'Combo Trừ Ví' : 'Mua Trừ Ví',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isAffordable ? Colors.white : const Color(0xFF64748B),
                          ),
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBenefitRow(IconData icon, String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        children: [
          Icon(icon, size: 14, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState({
    required bool isLoading,
    required String? errorMessage,
    required String emptyMessage,
  }) {
    if (isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text(
              'Đang tải danh sách gói tín dụng...',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    final hasError = errorMessage != null && errorMessage.trim().isNotEmpty;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              hasError ? Icons.cloud_off_outlined : Icons.inventory_2_outlined,
              size: 44,
              color: hasError ? AppColors.error : AppColors.textMuted,
            ),
            const SizedBox(height: 12),
            Text(
              hasError ? errorMessage : emptyMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () async {
                await Future.wait([
                  ref.read(creditNotifierProvider.notifier).loadInitialData(),
                  ref
                      .read(sellerWalletNotifierProvider.notifier)
                      .loadWalletData(),
                ]);
              },
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }
}
