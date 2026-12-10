import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/wallet_repository.dart';
import '../domain/wallet_models.dart';

final walletRepositoryProvider = Provider<WalletRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return WalletRepository(client: client);
});

class SellerWalletState {
  final SellerWalletModel? wallet;
  final List<WalletTransactionModel> transactions;
  final List<WalletWithdrawalModel> withdrawals;
  final List<SavedBankAccountModel> savedBankAccounts;
  final List<BankAccountHistoryModel> bankAccountHistory;
  final String? defaultBankAccountId;
  final String selectedTxType;
  final int txPage;
  final bool hasMoreTransactions;
  final bool isLoadingMoreTx;
  final bool isLoading;
  final bool isSubmittingWithdrawal;
  final String? errorMessage;
  final String? successMessage;

  const SellerWalletState({
    this.wallet,
    this.transactions = const [],
    this.withdrawals = const [],
    this.savedBankAccounts = const [],
    this.bankAccountHistory = const [],
    this.defaultBankAccountId,
    this.selectedTxType = 'ALL',
    this.txPage = 0,
    this.hasMoreTransactions = false,
    this.isLoadingMoreTx = false,
    this.isLoading = false,
    this.isSubmittingWithdrawal = false,
    this.errorMessage,
    this.successMessage,
  });

  SavedBankAccountModel? get defaultBankAccount {
    if (savedBankAccounts.isEmpty) return null;
    for (final acc in savedBankAccounts) {
      if (acc.isPrimary) return acc;
    }
    if (defaultBankAccountId != null) {
      for (final acc in savedBankAccounts) {
        if (acc.id == defaultBankAccountId) return acc;
      }
    }
    return savedBankAccounts.first;
  }

  SellerWalletState copyWith({
    SellerWalletModel? wallet,
    List<WalletTransactionModel>? transactions,
    List<WalletWithdrawalModel>? withdrawals,
    List<SavedBankAccountModel>? savedBankAccounts,
    List<BankAccountHistoryModel>? bankAccountHistory,
    String? defaultBankAccountId,
    String? selectedTxType,
    int? txPage,
    bool? hasMoreTransactions,
    bool? isLoadingMoreTx,
    bool? isLoading,
    bool? isSubmittingWithdrawal,
    String? errorMessage,
    String? successMessage,
  }) {
    return SellerWalletState(
      wallet: wallet ?? this.wallet,
      transactions: transactions ?? this.transactions,
      withdrawals: withdrawals ?? this.withdrawals,
      savedBankAccounts: savedBankAccounts ?? this.savedBankAccounts,
      bankAccountHistory: bankAccountHistory ?? this.bankAccountHistory,
      defaultBankAccountId: defaultBankAccountId ?? this.defaultBankAccountId,
      selectedTxType: selectedTxType ?? this.selectedTxType,
      txPage: txPage ?? this.txPage,
      hasMoreTransactions: hasMoreTransactions ?? this.hasMoreTransactions,
      isLoadingMoreTx: isLoadingMoreTx ?? this.isLoadingMoreTx,
      isLoading: isLoading ?? this.isLoading,
      isSubmittingWithdrawal:
          isSubmittingWithdrawal ?? this.isSubmittingWithdrawal,
      errorMessage: errorMessage,
      successMessage: successMessage,
    );
  }
}

class SellerWalletNotifier extends Notifier<SellerWalletState> {
  @override
  SellerWalletState build() {
    ref.onDispose(() => _readGeneration++);
    final userId = ref.watch(
      authNotifierProvider.select(
        (s) => s.isAuthenticated && s.user?.isSeller == true ? s.user?.id : null,
      ),
    );
    if (userId != null && userId.isNotEmpty) {
      Future.microtask(() => loadWalletData());
      return const SellerWalletState(isLoading: true);
    }
    return const SellerWalletState();
  }

  WalletRepository get _repository => ref.read(walletRepositoryProvider);

  int _readGeneration = 0;

  Future<void> loadWalletData() async {
    final generation = ++_readGeneration;
    final activeType = state.selectedTxType;
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final wallet = await _repository.getMyWallet();
      final txPageResult = await _repository.getTransactionsPage(
        page: 0,
        size: 20,
        type: activeType == 'ALL' ? null : activeType,
      );
      final wds = await _repository.getWithdrawals();
      List<SavedBankAccountModel> banks = state.savedBankAccounts;
      List<BankAccountHistoryModel> hist = state.bankAccountHistory;
      try {
        banks = await _repository.getSavedBankAccounts();
        hist = await _repository.getBankAccountHistory();
      } catch (_) {}
      final primary = banks.where((b) => b.isPrimary).firstOrNull;
      final nextDefault =
          primary?.id ??
          ((state.defaultBankAccountId != null &&
                  banks.any((b) => b.id == state.defaultBankAccountId))
              ? state.defaultBankAccountId
              : (banks.isNotEmpty ? banks.first.id : null));
      if (!ref.mounted || generation != _readGeneration) return;
      state = state.copyWith(
        wallet: wallet,
        transactions: txPageResult.items,
        txPage: 0,
        hasMoreTransactions: txPageResult.hasMore,
        isLoadingMoreTx: false,
        withdrawals: wds,
        savedBankAccounts: banks,
        bankAccountHistory: hist,
        defaultBankAccountId: nextDefault,
        isLoading: false,
      );
    } catch (_) {
      if (!ref.mounted || generation != _readGeneration) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Không thể tải dữ liệu ví. Vui lòng thử lại.',
      );
    }
  }

  Future<void> filterTransactionsByType(String type) async {
    final normalized = type.trim().isEmpty ? 'ALL' : type.trim().toUpperCase();
    final generation = ++_readGeneration;
    state = state.copyWith(
      selectedTxType: normalized,
      txPage: 0,
      hasMoreTransactions: false,
      isLoading: true,
      errorMessage: null,
    );
    try {
      final result = await _repository.getTransactionsPage(
        page: 0,
        size: 20,
        type: normalized == 'ALL' ? null : normalized,
      );
      if (!ref.mounted || generation != _readGeneration) return;
      state = state.copyWith(
        transactions: result.items,
        txPage: 0,
        hasMoreTransactions: result.hasMore,
        isLoading: false,
      );
    } catch (_) {
      if (!ref.mounted || generation != _readGeneration) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Không thể lọc lịch sử giao dịch.',
      );
    }
  }

  Future<void> loadMoreTransactions() async {
    if (state.isLoadingMoreTx || !state.hasMoreTransactions) return;
    final nextPage = state.txPage + 1;
    final activeType = state.selectedTxType;
    state = state.copyWith(isLoadingMoreTx: true, errorMessage: null);
    try {
      final result = await _repository.getTransactionsPage(
        page: nextPage,
        size: 20,
        type: activeType == 'ALL' ? null : activeType,
      );
      if (!ref.mounted || state.selectedTxType != activeType) return;
      final existingIds = state.transactions.map((t) => t.id).toSet();
      final merged = [
        ...state.transactions,
        ...result.items.where((t) => !existingIds.contains(t.id)),
      ];
      state = state.copyWith(
        transactions: merged,
        txPage: nextPage,
        hasMoreTransactions: result.hasMore,
        isLoadingMoreTx: false,
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(isLoadingMoreTx: false);
    }
  }

  Future<void> loadSavedBankAccounts() async {
    try {
      final banks = await _repository.getSavedBankAccounts();
      final hist = await _repository.getBankAccountHistory();
      final primary = banks.where((b) => b.isPrimary).firstOrNull;
      final nextDefault =
          primary?.id ??
          ((state.defaultBankAccountId != null &&
                  banks.any((b) => b.id == state.defaultBankAccountId))
              ? state.defaultBankAccountId
              : (banks.isNotEmpty ? banks.first.id : null));
      state = state.copyWith(
        savedBankAccounts: banks,
        bankAccountHistory: hist,
        defaultBankAccountId: nextDefault,
      );
    } catch (_) {}
  }

  void setDefaultBankAccount(String id) {
    state = state.copyWith(defaultBankAccountId: id);
  }

  Future<bool> saveBankAccount({
    required String bankCode,
    required String bankName,
    required String accountNumber,
    required String accountHolderName,
  }) async {
    try {
      final newId = await _repository.saveBankAccount(
        bankCode: bankCode,
        bankName: bankName,
        accountNumber: accountNumber,
        accountHolderName: accountHolderName,
      );
      await loadSavedBankAccounts();
      if (newId.isNotEmpty) {
        state = state.copyWith(defaultBankAccountId: newId);
      }
      return true;
    } catch (e) {
      state = state.copyWith(
        errorMessage: 'Không thể lưu tài khoản ngân hàng: $e',
      );
      return false;
    }
  }

  Future<bool> updateBankAccount({
    required String id,
    required String bankCode,
    required String bankName,
    required String accountNumber,
    required String accountHolderName,
  }) async {
    try {
      await _repository.updateBankAccount(
        id: id,
        bankCode: bankCode,
        bankName: bankName,
        accountNumber: accountNumber,
        accountHolderName: accountHolderName,
      );
      await loadSavedBankAccounts();
      return true;
    } catch (e) {
      state = state.copyWith(
        errorMessage: 'Không thể cập nhật tài khoản ngân hàng: $e',
      );
      return false;
    }
  }

  Future<bool> deleteBankAccount(String id) async {
    try {
      await _repository.deleteBankAccount(id);
      await loadSavedBankAccounts();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestWithdrawal({
    required double amount,
    required String bankCode,
    required String accountNumber,
    required String accountHolderName,
    required String bankName,
    required String idempotencyKey,
    required String warningVersion,
  }) async {
    if (amount < 10000) {
      state = state.copyWith(
        errorMessage: 'Số tiền rút tối thiểu là 10.000 VND.',
      );
      return false;
    }
    if (state.wallet != null && amount > state.wallet!.balance) {
      state = state.copyWith(errorMessage: 'Số dư khả dụng không đủ.');
      return false;
    }
    state = state.copyWith(isSubmittingWithdrawal: true, errorMessage: null);
    try {
      await _repository.requestWithdrawal(
        amount: amount,
        bankCode: bankCode,
        accountNumber: accountNumber,
        accountHolderName: accountHolderName,
        bankName: bankName,
        idempotencyKey: idempotencyKey,
        warningVersion: warningVersion,
      );
      await loadWalletData();
      state = state.copyWith(
        isSubmittingWithdrawal: false,
        successMessage: kWithdrawalSubmittedNotice,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isSubmittingWithdrawal: false,
        errorMessage: 'Gửi yêu cầu rút tiền thất bại: ${e.toString()}',
      );
      return false;
    }
  }

  Future<String> uploadDisputeEvidenceImage(
    String filePath, {
    String folder = 'secondlife/withdrawals/disputes',
  }) {
    return _repository.uploadEvidenceImage(filePath, folder: folder);
  }

  Future<bool> reportWithdrawalIssue({
    required String withdrawalId,
    required String type,
    required String description,
    List<String> evidenceUrls = const [],
  }) async {
    state = state.copyWith(errorMessage: null);
    try {
      await _repository.reportWithdrawalIssue(
        withdrawalId: withdrawalId,
        type: type,
        description: description,
        evidenceUrls: evidenceUrls,
      );
      await loadWalletData();
      return true;
    } catch (e) {
      state = state.copyWith(
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  Future<bool> requestWithdrawalException({
    required String withdrawalId,
    required String reason,
    List<String> evidenceUrls = const [],
  }) async {
    state = state.copyWith(errorMessage: null);
    try {
      await _repository.requestWithdrawalException(
        withdrawalId: withdrawalId,
        reason: reason,
        evidenceUrls: evidenceUrls,
      );
      await loadWalletData();
      return true;
    } catch (e) {
      state = state.copyWith(
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  Future<bool> confirmReceipt(String withdrawalId) async {
    state = state.copyWith(errorMessage: null);
    try {
      await _repository.confirmReceipt(withdrawalId);
      await loadWalletData();
      return true;
    } catch (e) {
      state = state.copyWith(
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  Future<bool> cancelWithdrawal(String withdrawalId) async {
    state = state.copyWith(errorMessage: null);
    try {
      await _repository.cancelWithdrawal(withdrawalId);
      await loadWalletData();
      return true;
    } catch (e) {
      state = state.copyWith(
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }
}

final sellerWalletNotifierProvider =
    NotifierProvider<SellerWalletNotifier, SellerWalletState>(
      SellerWalletNotifier.new,
    );

class HideWalletBalanceNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;
}

final hideWalletBalanceProvider =
    NotifierProvider<HideWalletBalanceNotifier, bool>(
      HideWalletBalanceNotifier.new,
    );
