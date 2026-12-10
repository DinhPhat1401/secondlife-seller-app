import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/negotiation_repository.dart';
import '../domain/negotiation_model.dart';

class NegotiationsState {
  final bool isLoading;
  final String? errorMessage;
  final String? actionErrorMessage;
  final Set<String> mutatingIds;
  final List<NegotiationModel> negotiations;

  const NegotiationsState({
    this.isLoading = false,
    this.errorMessage,
    this.actionErrorMessage,
    this.mutatingIds = const {},
    this.negotiations = const [],
  });

  NegotiationsState copyWith({
    bool? isLoading,
    String? errorMessage,
    String? actionErrorMessage,
    Set<String>? mutatingIds,
    List<NegotiationModel>? negotiations,
  }) {
    return NegotiationsState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      actionErrorMessage: actionErrorMessage,
      mutatingIds: mutatingIds ?? this.mutatingIds,
      negotiations: negotiations ?? this.negotiations,
    );
  }
}

final sellerNegotiationsNotifierProvider =
    NotifierProvider<SellerNegotiationsNotifier, NegotiationsState>(SellerNegotiationsNotifier.new);

class SellerNegotiationsNotifier extends Notifier<NegotiationsState> {
  @override
  NegotiationsState build() {
    final userId = ref.watch(
      authNotifierProvider.select(
        (s) => s.isAuthenticated && s.user?.isSeller == true ? s.user?.id : null,
      ),
    );
    if (userId != null && userId.isNotEmpty) {
      Future.microtask(() => fetchNegotiations());
      return const NegotiationsState(isLoading: true);
    }
    return const NegotiationsState();
  }

  NegotiationRepository get _repository => ref.read(negotiationRepositoryProvider);

  Future<void> fetchNegotiations() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final list = await _repository.getSellerNegotiations();
      state = state.copyWith(isLoading: false, negotiations: list);
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  Future<bool> acceptNegotiation(String id) async {
    if (state.mutatingIds.contains(id)) return false;
    state = state.copyWith(
      mutatingIds: {...state.mutatingIds, id},
      actionErrorMessage: null,
    );
    try {
      final updated = await _repository.acceptNegotiation(id);
      final updatedList =
          state.negotiations.map((item) => item.id == id ? updated : item).toList();
      final nextMutating = Set<String>.from(state.mutatingIds)..remove(id);
      state = state.copyWith(
        negotiations: updatedList,
        mutatingIds: nextMutating,
        actionErrorMessage: null,
      );
      return true;
    } catch (e) {
      final nextMutating = Set<String>.from(state.mutatingIds)..remove(id);
      final msg = e.toString().replaceFirst('Exception: ', '');
      state = state.copyWith(
        mutatingIds: nextMutating,
        actionErrorMessage: msg,
        errorMessage: state.errorMessage,
      );
      return false;
    }
  }

  Future<bool> rejectNegotiation(String id) async {
    if (state.mutatingIds.contains(id)) return false;
    state = state.copyWith(
      mutatingIds: {...state.mutatingIds, id},
      actionErrorMessage: null,
    );
    try {
      final updated = await _repository.rejectNegotiation(id);
      final updatedList =
          state.negotiations.map((item) => item.id == id ? updated : item).toList();
      final nextMutating = Set<String>.from(state.mutatingIds)..remove(id);
      state = state.copyWith(
        negotiations: updatedList,
        mutatingIds: nextMutating,
        actionErrorMessage: null,
      );
      return true;
    } catch (e) {
      final nextMutating = Set<String>.from(state.mutatingIds)..remove(id);
      final msg = e.toString().replaceFirst('Exception: ', '');
      state = state.copyWith(
        mutatingIds: nextMutating,
        actionErrorMessage: msg,
        errorMessage: state.errorMessage,
      );
      return false;
    }
  }

  Future<bool> createSellerCounterOffer({
    required String postId,
    required String buyerId,
    required double offeredPrice,
  }) async {
    state = state.copyWith(
      actionErrorMessage: null,
      errorMessage: state.errorMessage,
    );
    try {
      final created = await _repository.createSellerCounterOffer(
        postId: postId,
        buyerId: buyerId,
        offeredPrice: offeredPrice,
      );
      final existingIndex =
          state.negotiations.indexWhere((item) => item.id == created.id);
      final updatedList = List<NegotiationModel>.from(state.negotiations);
      if (existingIndex >= 0) {
        updatedList[existingIndex] = created;
      } else {
        updatedList.insert(0, created);
      }
      state = state.copyWith(
        negotiations: updatedList,
        actionErrorMessage: null,
        errorMessage: state.errorMessage,
      );
      return true;
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      state = state.copyWith(
        actionErrorMessage: msg,
        errorMessage: state.errorMessage,
      );
      return false;
    }
  }

  Future<bool> cancelNegotiation(String id) async {
    if (state.mutatingIds.contains(id)) return false;
    state = state.copyWith(
      mutatingIds: {...state.mutatingIds, id},
      actionErrorMessage: null,
      errorMessage: state.errorMessage,
    );
    try {
      final updated = await _repository.cancelNegotiation(id);
      final updatedList = state.negotiations
          .map((item) => item.id == id ? updated : item)
          .toList();
      final nextMutating = Set<String>.from(state.mutatingIds)..remove(id);
      state = state.copyWith(
        negotiations: updatedList,
        mutatingIds: nextMutating,
        actionErrorMessage: null,
        errorMessage: state.errorMessage,
      );
      return true;
    } catch (e) {
      final nextMutating = Set<String>.from(state.mutatingIds)..remove(id);
      final msg = e.toString().replaceFirst('Exception: ', '');
      state = state.copyWith(
        mutatingIds: nextMutating,
        actionErrorMessage: msg,
        errorMessage: state.errorMessage,
      );
      return false;
    }
  }
}
