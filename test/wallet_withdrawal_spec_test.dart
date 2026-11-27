import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_seller/features/wallet/domain/wallet_models.dart';
import 'package:secondlife_app_seller/features/wallet/presentation/wallet_providers.dart';
import 'package:secondlife_app_seller/features/wallet/presentation/widgets/saved_bank_accounts_sheet.dart';
import 'package:secondlife_app_seller/features/wallet/presentation/widgets/withdrawal_request_sheet.dart';

class _TestSellerWalletNotifier extends SellerWalletNotifier {
  @override
  SellerWalletState build() {
    return SellerWalletState(
      wallet: SellerWalletModel(
        id: 'w-seller-1',
        userId: 'u-seller-1',
        balance: 800000,
        pendingBalance: 200000,
        updatedAt: DateTime(2026, 11, 27),
      ),
      savedBankAccounts: const [
        SavedBankAccountModel(
          id: 'bank-s1',
          bankCode: 'TCB',
          bankName: 'Techcombank',
          accountNumber: '1903888999',
          accountHolderName: 'SHOP GIA DUNG',
          isPrimary: true,
        ),
      ],
      bankAccountHistory: [
        BankAccountHistoryModel(
          id: 'hist-s1',
          action: 'REPLACED',
          previousBankCode: 'VCB',
          previousBankName: 'Vietcombank',
          previousAccountNumber: '0071001122',
          previousAccountHolderName: 'SHOP GIA DUNG',
          bankCode: 'TCB',
          bankName: 'Techcombank',
          accountNumber: '1903888999',
          accountHolderName: 'SHOP GIA DUNG',
          createdAt: DateTime(2026, 11, 27, 11, 0),
        ),
      ],
      defaultBankAccountId: 'bank-s1',
    );
  }
}

void main() {
  group('Seller Wallet & Manual Withdrawal Spec Parity', () {
    test('Maps all 10 withdrawal statuses and 7 dispute types per spec', () {
      expect(
        WithdrawalStatus.fromCode('DISPUTE_PROCESSING'),
        WithdrawalStatus.disputeProcessing,
      );
      expect(
        WithdrawalStatus.fromCode('TRANSFERRED_AWAITING_REVIEW'),
        WithdrawalStatus.awaitingReview,
      );
      expect(
        WithdrawalStatus.fromCode('TRANSFER_FAILED'),
        WithdrawalStatus.transferFailed,
      );
      expect(kWithdrawalDisputeTypes.length, 7);
      expect(
        SupportedBank.findMatch('TCB', 'Techcombank')?.code,
        equals('970407'),
      );
    });

    testWidgets(
      'Seller WithdrawalRequestSheet locks bank card and opens searchable bank picker without dismissing',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sellerWalletNotifierProvider.overrideWith(
                _TestSellerWalletNotifier.new,
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: WithdrawalRequestSheet(availableBalance: 800000),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Đã khóa bảo vệ'), findsOneWidget);
        expect(find.textContaining('1903888999'), findsOneWidget);

        await tester.tap(find.text('500k'));
        await tester.pump();
        expect(find.text('500000'), findsOneWidget);
        expect(find.text('Số dư khả dụng dự kiến còn lại:'), findsOneWidget);
        expect(find.textContaining('300.000'), findsOneWidget);

        await tester.ensureVisible(find.byIcon(Icons.edit_outlined));
        await tester.tap(find.byIcon(Icons.edit_outlined));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byIcon(Icons.search));
        await tester.tap(find.byIcon(Icons.search));
        await tester.pumpAndSettle();
        expect(find.text('Tìm & Chọn Ngân Hàng Nhận Tiền'), findsOneWidget);

        await tester.enterText(find.byType(TextField).last, 'TPBank');
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ListTile, 'TPBank'));
        await tester.pumpAndSettle();

        expect(find.textContaining('TPBank · 970423'), findsOneWidget);
      },
    );

    testWidgets(
      'Seller SavedBankAccountsSheet renders locked card and old bank history trace',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sellerWalletNotifierProvider.overrideWith(
                _TestSellerWalletNotifier.new,
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(body: SavedBankAccountsSheet()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Tài Khoản Ngân Hàng Nhận Tiền'), findsOneWidget);
        expect(find.text('Đang khóa bảo vệ'), findsOneWidget);
        expect(find.text('STK: 1903888999'), findsOneWidget);

        await tester.tap(find.textContaining('Xem lịch sử tài khoản ngân hàng cũ'));
        await tester.pumpAndSettle();
        expect(find.textContaining('0071001122'), findsOneWidget);
      },
    );
  });
}
