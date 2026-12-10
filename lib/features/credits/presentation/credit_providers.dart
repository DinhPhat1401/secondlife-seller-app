import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:secondlife_app_seller/features/auth/presentation/auth_providers.dart';
import '../../wallet/presentation/wallet_providers.dart';
import '../data/credit_repository.dart';
import '../domain/credit_models.dart';

final creditRepositoryProvider = Provider<CreditRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return CreditRepository(client: client);
});

class CreditState {
  final bool isLoading;
  final String? errorMessage;
  final CreditBalanceModel balance;
  final List<CreditPricingRuleModel> prices;
  final List<CreditDiscountTierModel> discountTiers;
  final CreditQuoteModel quote;
  final List<CreditLedgerItemModel> ledger;
  final List<TopupPackageModel> topupPackages;

  const CreditState({
    this.isLoading = false,
    this.errorMessage,
    this.balance = const CreditBalanceModel(),
    this.prices = const [],
    this.discountTiers = const [],
    this.quote = const CreditQuoteModel(),
    this.ledger = const [],
    this.topupPackages = const [],
  });

  CreditState copyWith({
    bool? isLoading,
    String? errorMessage,
    CreditBalanceModel? balance,
    List<CreditPricingRuleModel>? prices,
    List<CreditDiscountTierModel>? discountTiers,
    CreditQuoteModel? quote,
    List<CreditLedgerItemModel>? ledger,
    List<TopupPackageModel>? topupPackages,
  }) {
    return CreditState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      balance: balance ?? this.balance,
      prices: prices ?? this.prices,
      discountTiers: discountTiers ?? this.discountTiers,
      quote: quote ?? this.quote,
      ledger: ledger ?? this.ledger,
      topupPackages: topupPackages ?? this.topupPackages,
    );
  }
}

class CreditNotifier extends Notifier<CreditState> {
  @override
  CreditState build() {
    final userId = ref.watch(
      authNotifierProvider.select(
        (s) => s.isAuthenticated && s.user?.isSeller == true ? s.user?.id : null,
      ),
    );
    if (userId != null && userId.isNotEmpty) {
      Future.microtask(() => loadInitialData());
      return const CreditState(isLoading: true);
    }
    return const CreditState();
  }

  CreditRepository get _repo => ref.read(creditRepositoryProvider);

  Future<void> fetchBalance() async {
    try {
      final balance = await _repo.getCredits();
      state = state.copyWith(balance: balance);
    } catch (_) {}
  }

  Future<void> loadInitialData() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final balance = await _repo.getCredits();
      state = state.copyWith(balance: balance);
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return;
    }

    try {
      final packages = await _repo.getTopupPackages();
      state = state.copyWith(topupPackages: packages);
    } catch (_) {}

    try {
      final pricingData = await _repo.getPricing();
      final prices =
          pricingData['prices'] as List<CreditPricingRuleModel>? ?? [];
      final discountTiers =
          pricingData['discountTiers'] as List<CreditDiscountTierModel>? ?? [];
      final quote = pricingData['quote'] as CreditQuoteModel?;

      state = state.copyWith(
        isLoading: false,
        prices: prices,
        discountTiers: discountTiers,
        quote: quote,
      );
    } catch (_) {
      // If server has not configured credit pricing yet, finish loading with existing state
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> updateQuote({
    required int listingQty,
    required int valuationQty,
  }) async {
    try {
      final pricingData = await _repo.getPricing(
        listingQuantity: listingQty,
        valuationQuantity: valuationQty,
      );

      final serverQuote = pricingData['quote'] as CreditQuoteModel?;
      if (serverQuote == null) {
        state = state.copyWith(
          errorMessage: 'Máy chủ chưa trả về báo giá tín dụng hợp lệ.',
        );
        return;
      }
      state = state.copyWith(quote: serverQuote, errorMessage: null);
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
    }
  }

  Future<CreditPurchaseModel?> purchaseCredits({
    required int listingQty,
    required int valuationQty,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final purchase = await _repo.createPurchase(
        listingQuantity: listingQty,
        valuationQuantity: valuationQty,
      );

      // Refresh balance after purchase
      final newBalance = await _repo.getCredits();
      state = state.copyWith(isLoading: false, balance: newBalance);
      return purchase;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return null;
    }
  }

  Future<bool> purchaseTopupPackage({
    required String packageId,
    required String requestId,
    required int packageVersion,
    required double expectedPrice,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final newBalance = await _repo.purchaseTopupPackage(
        packageId: packageId,
        requestId: requestId,
        packageVersion: packageVersion,
        expectedPrice: expectedPrice,
      );
      state = state.copyWith(isLoading: false, balance: newBalance);
      // Reload wallet balance to reflect payment deduction
      ref.read(sellerWalletNotifierProvider.notifier).loadWalletData();
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<void> loadLedger() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final page = await _repo.getLedger(page: 0, size: 50);
      state = state.copyWith(isLoading: false, ledger: page.items);
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }
}

final creditNotifierProvider = NotifierProvider<CreditNotifier, CreditState>(
  CreditNotifier.new,
);
