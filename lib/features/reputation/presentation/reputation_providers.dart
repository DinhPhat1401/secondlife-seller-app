import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:secondlife_app_seller/features/auth/presentation/auth_providers.dart';
import '../data/reputation_repository.dart';
import '../domain/reputation_models.dart';

final reputationRepositoryProvider = Provider<ReputationRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return ReputationRepository(client: client);
});

class ReputationState {
  final bool isLoading;
  final String? errorMessage;
  final SellerReputationModel? reputation;
  final List<ReputationHistoryItemModel> history;
  final SellerReviewSummaryModel? reviewSummary;
  final List<SellerOrderReviewItemModel> reviews;
  final int reviewsPage;
  final bool hasMoreReviews;
  final bool isLoadingMoreReviews;

  const ReputationState({
    this.isLoading = false,
    this.errorMessage,
    this.reputation,
    this.history = const [],
    this.reviewSummary,
    this.reviews = const [],
    this.reviewsPage = 0,
    this.hasMoreReviews = false,
    this.isLoadingMoreReviews = false,
  });

  ReputationState copyWith({
    bool? isLoading,
    String? errorMessage,
    SellerReputationModel? reputation,
    List<ReputationHistoryItemModel>? history,
    SellerReviewSummaryModel? reviewSummary,
    List<SellerOrderReviewItemModel>? reviews,
    int? reviewsPage,
    bool? hasMoreReviews,
    bool? isLoadingMoreReviews,
  }) {
    return ReputationState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      reputation: reputation ?? this.reputation,
      history: history ?? this.history,
      reviewSummary: reviewSummary ?? this.reviewSummary,
      reviews: reviews ?? this.reviews,
      reviewsPage: reviewsPage ?? this.reviewsPage,
      hasMoreReviews: hasMoreReviews ?? this.hasMoreReviews,
      isLoadingMoreReviews: isLoadingMoreReviews ?? this.isLoadingMoreReviews,
    );
  }
}

class ReputationNotifier extends Notifier<ReputationState> {
  @override
  ReputationState build() {
    final userId = ref.watch(
      authNotifierProvider.select(
        (s) => s.isAuthenticated && s.user?.isSeller == true ? s.user?.id : null,
      ),
    );
    if (userId != null && userId.isNotEmpty) {
      Future.microtask(() => refresh());
      return const ReputationState(isLoading: true);
    }
    return const ReputationState();
  }

  ReputationRepository get _repository => ref.read(reputationRepositoryProvider);

  Future<void> fetchReputation() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final rep = await _repository.getMyReputation();
      state = state.copyWith(isLoading: false, reputation: rep);
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  Future<void> fetchHistory() async {
    try {
      final history = await _repository.getMyReputationHistory();
      state = state.copyWith(history: history);
    } catch (e) {
      // Keep existing history on error
    }
  }

  Future<void> fetchReviews() async {
    final sellerId =
        ref.read(authNotifierProvider).user?.id ?? state.reputation?.sellerId;
    if (sellerId == null || sellerId.isEmpty) return;
    try {
      final summary = await _repository.getSellerReviewsSummary(sellerId);
      final pageResult = await _repository.getSellerReviewsPage(
        sellerId,
        page: 0,
        size: 10,
      );
      if (!ref.mounted) return;
      state = state.copyWith(
        reviewSummary: summary,
        reviews: pageResult.items,
        reviewsPage: 0,
        hasMoreReviews: pageResult.hasMore,
        isLoadingMoreReviews: false,
      );
    } catch (_) {}
  }

  Future<void> loadMoreReviews() async {
    if (state.isLoadingMoreReviews || !state.hasMoreReviews) return;
    final sellerId =
        ref.read(authNotifierProvider).user?.id ?? state.reputation?.sellerId;
    if (sellerId == null || sellerId.isEmpty) return;
    final nextPage = state.reviewsPage + 1;
    state = state.copyWith(isLoadingMoreReviews: true);
    try {
      final pageResult = await _repository.getSellerReviewsPage(
        sellerId,
        page: nextPage,
        size: 10,
      );
      if (!ref.mounted) return;
      final existingIds = state.reviews.map((r) => r.id).toSet();
      final merged = [
        ...state.reviews,
        ...pageResult.items.where((r) => !existingIds.contains(r.id)),
      ];
      state = state.copyWith(
        reviews: merged,
        reviewsPage: nextPage,
        hasMoreReviews: pageResult.hasMore,
        isLoadingMoreReviews: false,
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(isLoadingMoreReviews: false);
    }
  }

  Future<void> refresh() async {
    await Future.wait([
      fetchReputation(),
      fetchHistory(),
      fetchReviews(),
    ]);
  }
}

final reputationNotifierProvider = NotifierProvider<ReputationNotifier, ReputationState>(() {
  return ReputationNotifier();
});
