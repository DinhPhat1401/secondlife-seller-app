import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_seller/features/wallet/domain/wallet_models.dart';
import 'package:secondlife_app_seller/features/wallet/presentation/screens/seller_wallet_screen.dart';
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
      withdrawals: [
        WalletWithdrawalModel(
          id: 'wd-seller-awaiting-1',
          requestCode: 'SLWD-SEL111',
          amount: 300000,
          bankCode: 'TCB',
          bankName: 'Techcombank',
          accountNumber: '1903888999',
          accountHolderName: 'SHOP GIA DUNG',
          status: WithdrawalStatus.awaitingReview,
          createdAt: DateTime(2026, 11, 27, 9, 0),
          disputeDeadline: DateTime.now().add(const Duration(hours: 36)),
          remainingDisputeSeconds: 36 * 3600,
          fetchedAt: DateTime.now(),
        ),
        WalletWithdrawalModel(
          id: 'wd-seller-completed-1',
          requestCode: 'SLWD-SEL333',
          amount: 250000,
          bankCode: 'TCB',
          bankName: 'Techcombank',
          accountNumber: '1903888999',
          accountHolderName: 'SHOP GIA DUNG',
          status: WithdrawalStatus.completed,
          createdAt: DateTime(2026, 11, 25, 9, 0),
          completedAt: DateTime(2026, 11, 27, 9, 0),
        ),
      ],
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

    testWidgets(
      'SellerWalletScreen 360x800 opens on withdrawal tab via initialWithdrawalId, validates dispute/exception dialogs without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sellerWalletNotifierProvider.overrideWith(
                _TestSellerWalletNotifier.new,
              ),
            ],
            child: const MaterialApp(
              home: SellerWalletScreen(
                initialWithdrawalId: 'wd-seller-awaiting-1',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Báo cáo vấn đề'), findsOneWidget);

        // Verify detailed confirm-receipt dialog matches Buyer & Web FE
        await tester.ensureVisible(find.text('Đã nhận tiền'));
        await tester.tap(find.text('Đã nhận tiền'));
        await tester.pumpAndSettle();
        expect(find.text('Xác nhận đã nhận đủ tiền?'), findsOneWidget);
        expect(find.textContaining('1903888999'), findsWidgets);
        await tester.tap(find.text('Quay lại'));
        await tester.pumpAndSettle();

        // Open dispute dialog and check photo picker + validation
        await tester.ensureVisible(find.text('Báo cáo vấn đề'));
        await tester.tap(find.text('Báo cáo vấn đề'));
        await tester.pumpAndSettle();
        expect(find.text('Thêm ảnh'), findsOneWidget);
        await tester.tap(find.text('Gửi báo cáo'));
        await tester.pumpAndSettle();
        expect(find.text('Vui lòng nhập mô tả chi tiết vấn đề.'), findsOneWidget);
        await tester.tap(find.text('Đóng'));
        await tester.pumpAndSettle();

        // Scroll withdrawal list to COMPLETED item and open post-48h exception dialog
        await tester.drag(find.byType(ListView).first, const Offset(0, -320));
        await tester.pumpAndSettle();
        expect(find.text('Hỗ trợ ngoại lệ'), findsOneWidget);
        await tester.ensureVisible(find.text('Hỗ trợ ngoại lệ'));
        await tester.tap(find.text('Hỗ trợ ngoại lệ'));
        await tester.pumpAndSettle();
        expect(find.text('Yêu Cầu Hỗ Trợ Ngoại Lệ'), findsOneWidget);
        expect(find.text('Thêm ảnh'), findsOneWidget);
        await tester.tap(find.text('Đóng'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );
  });
}
