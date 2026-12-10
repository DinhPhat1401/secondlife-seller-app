import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/error_handler.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/post_repository.dart';
import '../domain/post_models.dart';
import 'create_listing_providers.dart' show postRepositoryProvider;

class SellerListingsState {
  final List<SellerListingItemModel> listings;
  final bool isLoading;
  final String selectedStatus;
  final String searchQuery;
  final String? errorMessage;
  final String? actionSuccessMessage;

  const SellerListingsState({
    this.listings = const [],
    this.isLoading = false,
    this.selectedStatus = 'ALL',
    this.searchQuery = '',
    this.errorMessage,
    this.actionSuccessMessage,
  });

  SellerListingsState copyWith({
    List<SellerListingItemModel>? listings,
    bool? isLoading,
    String? selectedStatus,
    String? searchQuery,
    String? errorMessage,
    String? actionSuccessMessage,
  }) {
    return SellerListingsState(
      listings: listings ?? this.listings,
      isLoading: isLoading ?? this.isLoading,
      selectedStatus: selectedStatus ?? this.selectedStatus,
      searchQuery: searchQuery ?? this.searchQuery,
      errorMessage: errorMessage,
      actionSuccessMessage: actionSuccessMessage,
    );
  }

  List<SellerListingItemModel> get filteredListings {
    var result = listings;

    // Filter strictly by selected tab status
    if (selectedStatus != 'ALL') {
      result = result.where((item) {
        switch (selectedStatus) {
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
          case 'HIDDEN':
            return item.status == ListingStatus.hidden;
          default:
            return true;
        }
      }).toList();
    }

    if (searchQuery.trim().isEmpty) return result;
    final q = searchQuery.toLowerCase().trim();
    return result.where((item) {
      return item.title.toLowerCase().contains(q) ||
          item.description.toLowerCase().contains(q);
    }).toList();
  }
}

class SellerListingsNotifier extends Notifier<SellerListingsState> {
  @override
  SellerListingsState build() {
    final userId = ref.watch(
      authNotifierProvider.select(
        (s) => s.isAuthenticated && s.user?.isSeller == true ? s.user?.id : null,
      ),
    );
    if (userId != null && userId.isNotEmpty) {
      Future.microtask(() => loadListings());
      return const SellerListingsState(isLoading: true);
    }
    return const SellerListingsState();
  }

  PostRepository get _repository => ref.read(postRepositoryProvider);

  Future<void> loadListings() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final items = await _repository.getMyPosts();
      state = state.copyWith(listings: items, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Không thể tải danh sách tin đăng. Vui lòng thử lại.',
      );
    }
  }

  void filterByStatus(String status) {
    state = state.copyWith(selectedStatus: status);
  }

  void search(String query) {
    state = state.copyWith(searchQuery: query);
  }

  Future<bool> boostListing(String postId) async {
    try {
      await _repository.boostListing(postId);
      state = state.copyWith(
        actionSuccessMessage:
            'Đã đẩy tin thành công! Tin đăng được ưu tiên tiếp cận người mua.',
      );
      await loadListings();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteListing(String postId) async {
    try {
      await _repository.deletePost(postId);
      state = state.copyWith(
        listings: state.listings.where((item) => item.id != postId).toList(),
        actionSuccessMessage: 'Đã gỡ bài đăng thành công.',
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> updateShippingPackage({
    required String postId,
    required int weightGrams,
    required int lengthCm,
    required int widthCm,
    required int heightCm,
  }) async {
    try {
      await _repository.updateShippingPackage(
        postId: postId,
        weightGrams: weightGrams,
        lengthCm: lengthCm,
        widthCm: widthCm,
        heightCm: heightCm,
      );
      await loadListings();
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> publishInspectedPost(String postId) async {
    try {
      await _repository.publishInspectedPost(postId);
      await loadListings();
      state = state.copyWith(
        actionSuccessMessage: 'Đã đăng bán sản phẩm.',
        errorMessage: null,
      );
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> reclassifyItem({
    required String postId,
    required String itemId,
  }) async {
    try {
      await _repository.reclassifyPostItem(postId: postId, itemId: itemId);
      await loadListings();
      state = state.copyWith(
        actionSuccessMessage: 'Đã cập nhật loại thiết bị thành công.',
        errorMessage: null,
      );
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> setListingPaused(
    String postId, {
    required bool paused,
  }) async {
    state = state.copyWith(errorMessage: null, actionSuccessMessage: null);
    try {
      await _repository.setListingPaused(postId, paused: paused);
      await loadListings();
      state = state.copyWith(
        actionSuccessMessage: paused
            ? 'Đã tạm ngừng bán tin đăng.'
            : 'Đã mở bán lại tin đăng.',
        errorMessage: null,
      );
      return true;
    } on AppException catch (e) {
      final msg = e.statusCode == 409
          ? (e.message.trim().isNotEmpty
                ? e.message
                : 'Không thể thay đổi trạng thái tin đăng do đang có đơn hàng, giữ chỗ hoặc yêu cầu kiểm định đang xử lý.')
          : e.message;
      state = state.copyWith(errorMessage: msg);
      return false;
    } catch (e) {
      state = state.copyWith(
        errorMessage:
            'Không thể cập nhật trạng thái bán lúc này. Vui lòng thử lại.',
      );
      return false;
    }
  }

  Future<bool> cancelPendingInspection(String postId) async {
    state = state.copyWith(errorMessage: null, actionSuccessMessage: null);
    try {
      await _repository.cancelPendingInspection(postId);
      await loadListings();
      state = state.copyWith(
        actionSuccessMessage: 'Đã hủy chờ kiểm định thành công.',
        errorMessage: null,
      );
      return true;
    } on AppException catch (e) {
      final msg = e.statusCode == 409
          ? (e.message.trim().isNotEmpty
                ? e.message
                : 'Không thể hủy chờ kiểm định do đơn kiểm định đã được thanh toán hoặc đang xử lý.')
          : e.message;
      state = state.copyWith(errorMessage: msg);
      return false;
    } catch (e) {
      state = state.copyWith(
        errorMessage: 'Không thể hủy chờ kiểm định lúc này. Vui lòng thử lại.',
      );
      return false;
    }
  }

  Future<bool> deleteDraft(String postId) async {
    try {
      await _repository.deleteDraft(postId);
      state = state.copyWith(
        listings: state.listings.where((item) => item.id != postId).toList(),
        actionSuccessMessage: 'Đã xóa bản nháp.',
        errorMessage: null,
      );
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }
}

final sellerListingsNotifierProvider =
    NotifierProvider<SellerListingsNotifier, SellerListingsState>(
      SellerListingsNotifier.new,
    );
