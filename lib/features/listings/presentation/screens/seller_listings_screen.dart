import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../catalog/domain/catalog_models.dart';
import '../../../catalog/presentation/catalog_providers.dart';
import '../../domain/post_models.dart';
import '../create_listing_providers.dart';
import '../seller_listings_providers.dart';
import '../widgets/pre_listing_inspection_sheet.dart';

class SellerListingsScreen extends ConsumerStatefulWidget {
  final String? focusedPostId;

  const SellerListingsScreen({super.key, this.focusedPostId});

  @override
  ConsumerState<SellerListingsScreen> createState() =>
      _SellerListingsScreenState();
}

class _SellerListingsScreenState extends ConsumerState<SellerListingsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  String? _publishingPostId;
  String? _handledFocusedPostId;

  final List<({String label, String code})> _statusTabs = const [
    (label: 'Tất cả', code: 'ALL'),
    (label: 'Đang bán', code: 'ACTIVE'),
    (label: 'Tạm ngừng bán', code: 'INACTIVE'),
    (label: 'Chờ kiểm định', code: 'PENDING_INSPECTION'),
    (label: 'Sẵn sàng đăng bán', code: 'READY_TO_PUBLISH'),
    (label: 'Chờ duyệt', code: 'PENDING'),
    (label: 'Giữ chỗ', code: 'RESERVED'),
    (label: 'Đã bán', code: 'SOLD'),
    (label: 'Bản nháp', code: 'DRAFT'),
    (label: 'Bị từ chối', code: 'REJECTED'),
  ];

  @override
  void initState() {
    super.initState();
    final selectedStatus = ref
        .read(sellerListingsNotifierProvider)
        .selectedStatus;
    final selectedTabIndex = _statusTabs.indexWhere(
      (tab) => tab.code == selectedStatus,
    );
    _tabController = TabController(
      length: _statusTabs.length,
      initialIndex: selectedTabIndex < 0 ? 0 : selectedTabIndex,
      vsync: this,
    );
    _tabController.addListener(() {
      final code = _statusTabs[_tabController.index].code;
      if (ref.read(sellerListingsNotifierProvider).selectedStatus != code) {
        ref.read(sellerListingsNotifierProvider.notifier).filterByStatus(code);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Color _getStatusColor(ListingStatus status) {
    switch (status) {
      case ListingStatus.active:
        return AppColors.active;
      case ListingStatus.inactive:
        return const Color(0xFFB45309);
      case ListingStatus.pendingInspection:
        return const Color(0xFF0E7490);
      case ListingStatus.readyToPublish:
        return const Color(0xFF15803D);
      case ListingStatus.pending:
        return AppColors.pending;
      case ListingStatus.reserved:
        return const Color(0xFF8B5CF6);
      case ListingStatus.sold:
        return AppColors.sold;
      case ListingStatus.draft:
      case ListingStatus.hidden:
        return AppColors.draft;
      case ListingStatus.rejected:
        return AppColors.rejected;
    }
  }

  Color _getStatusBgColor(ListingStatus status) {
    switch (status) {
      case ListingStatus.active:
        return AppColors.successLight;
      case ListingStatus.inactive:
        return const Color(0xFFFEF3C7);
      case ListingStatus.pendingInspection:
        return const Color(0xFFECFEFF);
      case ListingStatus.readyToPublish:
        return const Color(0xFFDCFCE7);
      case ListingStatus.pending:
        return AppColors.warningLight;
      case ListingStatus.reserved:
        return const Color(0xFFEDE9FE);
      case ListingStatus.sold:
        return const Color(0xFFF3F4F6);
      case ListingStatus.draft:
      case ListingStatus.hidden:
        return const Color(0xFFF3F4F6);
      case ListingStatus.rejected:
        return AppColors.errorLight;
    }
  }

  int _getCountForTab(String code, List<SellerListingItemModel> allListings) {
    if (code == 'ALL') return allListings.length;
    return allListings.where((item) {
      switch (code) {
        case 'ACTIVE':
          return item.status == ListingStatus.active;
        case 'INACTIVE':
          return item.status == ListingStatus.inactive;
        case 'PENDING_INSPECTION':
          return item.status == ListingStatus.pendingInspection;
        case 'READY_TO_PUBLISH':
          return item.status == ListingStatus.readyToPublish;
        case 'PENDING':
          return item.status == ListingStatus.pending;
        case 'RESERVED':
          return item.status == ListingStatus.reserved;
        case 'SOLD':
          return item.status == ListingStatus.sold;
        case 'DRAFT':
          return item.status == ListingStatus.draft;
        case 'REJECTED':
          return item.status == ListingStatus.rejected;
        default:
          return false;
      }
    }).length;
  }

  Future<void> _confirmToggleListingPaused(
    SellerListingItemModel item, {
    required bool paused,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          paused ? 'Tạm ngừng bán tin đăng' : 'Mở bán lại tin đăng',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Text(
            paused
                ? 'Tin đăng "${item.title}" sẽ tạm ẩn khỏi sàn và người mua không thể đặt mua cho đến khi bạn mở bán lại.'
                : 'Tin đăng "${item.title}" sẽ hiển thị trở lại trên sàn để người mua có thể xem và đặt mua.',
            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: paused
                  ? const Color(0xFFD97706)
                  : AppColors.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(paused ? 'Tạm ngừng bán' : 'Mở bán lại'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await ref
        .read(sellerListingsNotifierProvider.notifier)
        .setListingPaused(item.id, paused: paused);
    if (!mounted) return;
    final state = ref.read(sellerListingsNotifierProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (state.actionSuccessMessage ??
                    (paused
                        ? 'Đã tạm ngừng bán tin đăng.'
                        : 'Đã mở bán lại tin đăng.'))
              : (state.errorMessage ??
                    'Không thể cập nhật trạng thái tin đăng.'),
        ),
        backgroundColor: ok ? AppColors.success : AppColors.error,
      ),
    );
  }

  Future<void> _confirmCancelPendingInspection(
    SellerListingItemModel item,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Hủy chờ kiểm định',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Text(
            'Bạn có chắc chắn muốn hủy yêu cầu chờ kiểm định cho "${item.title}" không? Thao tác này chỉ áp dụng khi chưa thanh toán phí kiểm định.',
            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Không'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hủy chờ kiểm định'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await ref
        .read(sellerListingsNotifierProvider.notifier)
        .cancelPendingInspection(item.id);
    if (!mounted) return;
    final state = ref.read(sellerListingsNotifierProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (state.actionSuccessMessage ??
                    'Đã hủy chờ kiểm định thành công.')
              : (state.errorMessage ?? 'Không thể hủy chờ kiểm định.'),
        ),
        backgroundColor: ok ? AppColors.success : AppColors.error,
      ),
    );
  }

  Future<void> _showReclassifyItemDialog(SellerListingItemModel item) async {
    final categoryId = item.categoryId;
    if (categoryId == null || categoryId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không tìm thấy danh mục sản phẩm để phân loại lại.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    List<ItemModel> items;
    try {
      items = await ref.read(catalogRepositoryProvider).getItemsByCategory(
            categoryId,
          );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Không tải được danh sách loại thiết bị: $e'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    if (!mounted) return;
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Danh mục này chưa có loại thiết bị khả dụng.'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    String? selectedItemId = items.any((i) => i.id == item.itemId)
        ? item.itemId
        : items.first.id;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Chọn Lại Loại Thiết Bị',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Chọn loại thiết bị chính xác cho bài đăng của bạn:',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey('reclassify-$selectedItemId'),
                  initialValue: selectedItemId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Loại thiết bị mới *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: items
                      .map(
                        (it) => DropdownMenuItem<String>(
                          value: it.id,
                          child: Text(
                            it.name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (val) => setDialogState(() => selectedItemId = val),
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
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              onPressed: selectedItemId == null
                  ? null
                  : () => Navigator.pop(ctx, true),
              child: const Text('Cập nhật'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || selectedItemId == null || !mounted) return;
    final ok = await ref
        .read(sellerListingsNotifierProvider.notifier)
        .reclassifyItem(postId: item.id, itemId: selectedItemId!);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Đã cập nhật loại thiết bị thành công.'
              : (ref.read(sellerListingsNotifierProvider).errorMessage ??
                    'Không thể cập nhật loại thiết bị.'),
        ),
        backgroundColor: ok ? AppColors.success : AppColors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final listingsState = ref.watch(sellerListingsNotifierProvider);
    final currencyFormatter = NumberFormat.currency(
      locale: 'vi_VN',
      symbol: 'đ',
    );
    final targetTabIdx = _statusTabs.indexWhere(
      (t) => t.code == listingsState.selectedStatus,
    );
    if (targetTabIdx >= 0 &&
        _tabController.index != targetTabIdx &&
        !_tabController.indexIsChanging) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _tabController.index != targetTabIdx) {
          _tabController.animateTo(targetTabIdx);
        }
      });
    }

    final focusedId = widget.focusedPostId?.trim();
    if (focusedId != null &&
        focusedId.isNotEmpty &&
        _handledFocusedPostId != focusedId &&
        !listingsState.isLoading &&
        listingsState.listings.isNotEmpty) {
      final hasMatch = listingsState.listings.any((p) => p.id == focusedId);
      if (hasMatch) {
        _handledFocusedPostId = focusedId;
        if (listingsState.selectedStatus != 'ALL') {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              ref
                  .read(sellerListingsNotifierProvider.notifier)
                  .filterByStatus('ALL');
              _tabController.animateTo(0);
            }
          });
        }
      }
    }

    var filteredList = listingsState.filteredListings;
    if (focusedId != null && focusedId.isNotEmpty) {
      final idx = filteredList.indexWhere((item) => item.id == focusedId);
      if (idx > 0) {
        filteredList = [
          filteredList[idx],
          ...filteredList.sublist(0, idx),
          ...filteredList.sublist(idx + 1),
        ];
      }
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Quản Lý Tin Đăng',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Làm mới',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.read(sellerListingsNotifierProvider.notifier).loadListings();
            },
          ),
          IconButton(
            tooltip: 'Đăng tin mới',
            icon: const Icon(
              Icons.add_circle_outline,
              color: AppColors.primary,
            ),
            onPressed: () {
              ref.read(createListingNotifierProvider.notifier).reset();
              context.push('/create-listing');
            },
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(104),
          child: Column(
            children: [
              // Search Input
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 4.0,
                ),
                child: Container(
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (val) {
                      ref
                          .read(sellerListingsNotifierProvider.notifier)
                          .search(val);
                    },
                    decoration: InputDecoration(
                      hintText: 'Tìm kiếm theo tên thiết bị...',
                      hintStyle: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textMuted,
                      ),
                      prefixIcon: const Icon(
                        Icons.search,
                        size: 20,
                        color: AppColors.textMuted,
                      ),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                ref
                                    .read(
                                      sellerListingsNotifierProvider.notifier,
                                    )
                                    .search('');
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
              ),
              // TabBar Filters
              TabBar(
                controller: _tabController,
                isScrollable: true,
                labelColor: AppColors.primary,
                unselectedLabelColor: AppColors.textSecondary,
                indicatorColor: AppColors.primary,
                indicatorWeight: 3,
                tabAlignment: TabAlignment.start,
                labelStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.normal,
                ),
                onTap: (index) {
                  final code = _statusTabs[index].code;
                  ref
                      .read(sellerListingsNotifierProvider.notifier)
                      .filterByStatus(code);
                },
                tabs: _statusTabs.map((t) {
                  final count = _getCountForTab(t.code, listingsState.listings);
                  return Tab(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(t.label),
                        if (count > 0) ...[
                          const SizedBox(width: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight.withValues(
                                alpha: 0.35,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$count',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () =>
            ref.read(sellerListingsNotifierProvider.notifier).loadListings(),
        child: listingsState.isLoading
            ? const Center(child: CircularProgressIndicator())
            : (listingsState.errorMessage != null &&
                  listingsState.listings.isEmpty)
            ? _buildErrorState(listingsState.errorMessage!)
            : filteredList.isEmpty
            ? _buildEmptyState()
            : ListView.separated(
                controller: _scrollController,
                padding: const EdgeInsets.all(16),
                itemCount: filteredList.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final item = filteredList[index];
                  final isFocused =
                      focusedId != null &&
                      focusedId.isNotEmpty &&
                      item.id == focusedId;
                  return _buildListingCard(
                    item,
                    currencyFormatter,
                    isFocused: isFocused,
                  );
                },
              ),
      ),
    );
  }

  Widget _buildErrorState(String message) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 80),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              const Icon(
                Icons.cloud_off_outlined,
                size: 52,
                color: AppColors.error,
              ),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => ref
                    .read(sellerListingsNotifierProvider.notifier)
                    .loadListings(),
                icon: const Icon(Icons.refresh),
                label: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 80),
        Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight.withValues(alpha: 0.4),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.inventory_2_outlined,
                  size: 56,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Chưa có tin đăng nào phù hợp',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Đăng tin thanh lý ngay bằng quy trình AI thông minh',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.add, size: 20),
                label: const Text(
                  'Đăng tin thanh lý mới',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: () {
                  ref.read(createListingNotifierProvider.notifier).reset();
                  context.push('/create-listing');
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildListingCard(
    SellerListingItemModel item,
    NumberFormat currencyFormatter, {
    bool isFocused = false,
  }) {
    final statusColor = _getStatusColor(item.status);
    final statusBgColor = _getStatusBgColor(item.status);

    return Container(
      decoration: BoxDecoration(
        color: isFocused
            ? AppColors.primaryLight.withValues(alpha: 0.12)
            : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isFocused ? AppColors.primary : AppColors.border,
          width: isFocused ? 1.8 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Product Thumbnail
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: item.primaryImageUrl.isNotEmpty
                      ? Image.network(
                          item.primaryImageUrl,
                          width: 86,
                          height: 86,
                          fit: BoxFit.cover,
                          errorBuilder: (context, url, error) => Container(
                            width: 86,
                            height: 86,
                            color: const Color(0xFFF3F4F6),
                            child: const Icon(
                              Icons.inventory_2_outlined,
                              color: AppColors.textMuted,
                            ),
                          ),
                        )
                      : Container(
                          width: 86,
                          height: 86,
                          color: const Color(0xFFF3F4F6),
                          child: const Icon(
                            Icons.inventory_2_outlined,
                            color: AppColors.textMuted,
                          ),
                        ),
                ),
                const SizedBox(width: 12),
                // Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Status Badge & Condition Tag
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: statusBgColor,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              item.status.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: statusColor,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              item.itemCondition.label,
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              currencyFormatter.format(item.price),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          if (item.shippingWeight != null) ...[
                            const SizedBox(width: 6),
                            Text(
                              '${(item.shippingWeight! / 1000).toStringAsFixed(1)} kg',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (item.status == ListingStatus.rejected &&
              item.rejectionReason != null &&
              item.rejectionReason!.isNotEmpty)
            Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.errorLight,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 14,
                    color: AppColors.error,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Lý do từ chối: ${item.rejectionReason}',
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
          const Divider(height: 1, color: AppColors.divider),
          // Action Buttons Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                // If Pending Pre-Listing Inspection
                if (item.status == ListingStatus.pendingInspection)
                  Flexible(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0E7490),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.verified_user_outlined, size: 15),
                      label: const Text(
                        'Kiểm Định Trước Khi Đăng',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      onPressed: () {
                        showPreListingInspectionSheet(
                          context,
                          postId: item.id,
                          postTitle: item.title,
                          postPrice: item.price,
                        );
                      },
                    ),
                  ),
                if (item.status == ListingStatus.readyToPublish)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF15803D),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: _publishingPostId == item.id
                        ? const SizedBox.square(
                            dimension: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.sell_outlined, size: 15),
                    label: const Text(
                      'Đăng bán',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onPressed: _publishingPostId != null
                        ? null
                        : () async {
                            setState(() => _publishingPostId = item.id);
                            final published = await ref
                                .read(sellerListingsNotifierProvider.notifier)
                                .publishInspectedPost(item.id);
                            if (!mounted) return;
                            setState(() => _publishingPostId = null);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  published
                                      ? 'Đã đăng bán sản phẩm.'
                                      : ref
                                                .read(
                                                  sellerListingsNotifierProvider,
                                                )
                                                .errorMessage ??
                                            'Không thể đăng bán sản phẩm. Vui lòng thử lại.',
                                ),
                                backgroundColor: published
                                    ? AppColors.success
                                    : AppColors.error,
                              ),
                            );
                          },
                  ),
                // If Draft: Continue listing button
                if (item.status == ListingStatus.draft)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.edit_note_rounded, size: 16),
                    label: const Text(
                      'Tiếp Tục Đăng',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onPressed: () async {
                      await context.push('/create-listing/${item.id}/edit');
                      if (mounted) {
                        await ref
                            .read(sellerListingsNotifierProvider.notifier)
                            .loadListings();
                      }
                    },
                  ),
                // If Reservation active (BE-TASK-003)
                if (item.status == ListingStatus.reserved)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF7C3AED),
                      side: const BorderSide(color: Color(0xFFDDD6FE)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.handshake_outlined, size: 15),
                    label: const Text(
                      'Xem Đàm Phán',
                      style: TextStyle(fontSize: 12),
                    ),
                    onPressed: () => context.push('/negotiations'),
                  ),
                const SizedBox(width: 8),
                // Popup Menu
                PopupMenuButton<String>(
                  icon: const Icon(
                    Icons.more_vert,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  onSelected: (val) async {
                    if (val == 'delete' && item.status == ListingStatus.draft) {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Xóa bản nháp'),
                          content: Text(
                            'Bạn có chắc chắn muốn xóa bản nháp "${item.title}" không? Thao tác này không thể hoàn tác.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Không'),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.error,
                              ),
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Xóa ngay'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true) {
                        final ok = await ref
                            .read(sellerListingsNotifierProvider.notifier)
                            .deleteDraft(item.id);
                        if (mounted && ok) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Đã xóa bản nháp.'),
                            ),
                          );
                        } else if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Không thể xóa bản nháp. Vui lòng thử lại.',
                              ),
                              backgroundColor: AppColors.error,
                            ),
                          );
                        }
                      }
                    } else if (val == 'chat') {
                      context.push('/chats');
                    } else if (val == 'pause') {
                      await _confirmToggleListingPaused(item, paused: true);
                    } else if (val == 'resume') {
                      await _confirmToggleListingPaused(item, paused: false);
                    } else if (val == 'cancel_pending_inspection') {
                      await _confirmCancelPendingInspection(item);
                    } else if (val == 'reclassify_item') {
                      await _showReclassifyItemDialog(item);
                    } else if (val == 'edit') {
                      await context.push('/create-listing/${item.id}/edit');
                      if (mounted) {
                        await ref
                            .read(sellerListingsNotifierProvider.notifier)
                            .loadListings();
                      }
                    }
                  },
                  itemBuilder: (ctx) {
                    final actions = item.effectiveSellerActions;
                    return [
                      if (item.status == ListingStatus.active)
                        const PopupMenuItem(
                          value: 'pause',
                          child: Row(
                            children: [
                              Icon(
                                Icons.pause_circle_outline,
                                size: 18,
                                color: Color(0xFFB45309),
                              ),
                              SizedBox(width: 10),
                              Text('Tạm ngừng bán'),
                            ],
                          ),
                        ),
                      if (item.status == ListingStatus.inactive)
                        const PopupMenuItem(
                          value: 'resume',
                          child: Row(
                            children: [
                              Icon(
                                Icons.play_circle_outline,
                                size: 18,
                                color: AppColors.primary,
                              ),
                              SizedBox(width: 10),
                              Text('Mở bán lại'),
                            ],
                          ),
                        ),
                      if (item.status == ListingStatus.pendingInspection)
                        const PopupMenuItem(
                          value: 'cancel_pending_inspection',
                          child: Row(
                            children: [
                              Icon(
                                Icons.cancel_outlined,
                                size: 18,
                                color: AppColors.error,
                              ),
                              SizedBox(width: 10),
                              Text(
                                'Hủy chờ kiểm định',
                                style: TextStyle(color: AppColors.error),
                              ),
                            ],
                          ),
                        ),
                      if (actions.editContent)
                        const PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(
                                Icons.edit_outlined,
                                size: 18,
                                color: AppColors.textSecondary,
                              ),
                              SizedBox(width: 10),
                              Text('Chỉnh sửa tin đăng'),
                            ],
                          ),
                        ),
                      if (actions.reclassifyItem)
                        const PopupMenuItem(
                          value: 'reclassify_item',
                          child: Row(
                            children: [
                              Icon(
                                Icons.category_outlined,
                                size: 18,
                                color: AppColors.textSecondary,
                              ),
                              SizedBox(width: 10),
                              Text('Chọn lại loại thiết bị'),
                            ],
                          ),
                        ),
                      const PopupMenuItem(
                        value: 'chat',
                        child: Row(
                          children: [
                            Icon(
                              Icons.chat_bubble_outline,
                              size: 18,
                              color: AppColors.textSecondary,
                            ),
                            SizedBox(width: 10),
                            Text('Tin nhắn liên quan'),
                          ],
                        ),
                      ),
                      if (item.status == ListingStatus.draft &&
                          actions.editContent)
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(
                                Icons.delete_outline,
                                size: 18,
                                color: AppColors.error,
                              ),
                              SizedBox(width: 10),
                              Text(
                                'Xóa bản nháp',
                                style: TextStyle(color: AppColors.error),
                              ),
                            ],
                          ),
                        ),
                    ];
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
