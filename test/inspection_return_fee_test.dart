import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_seller/features/orders/domain/order_models.dart';
import 'package:secondlife_app_seller/features/orders/presentation/order_providers.dart';
import 'package:secondlife_app_seller/features/orders/presentation/widgets/seller_inspection_return_fee_card.dart';
import 'package:secondlife_app_seller/features/wallet/domain/wallet_models.dart';
import 'package:secondlife_app_seller/features/wallet/presentation/wallet_providers.dart';

class _FakeWalletNotifier extends SellerWalletNotifier {
  final double balance;
  _FakeWalletNotifier(this.balance);

  @override
  SellerWalletState build() => SellerWalletState(
    wallet: SellerWalletModel(
      id: 'w-seller',
      userId: 'u-seller',
      balance: balance,
      updatedAt: DateTime(2026, 11, 27),
    ),
  );
}

class _FakeOrderListNotifier extends OrderListNotifier {
  double? lastPaidAmount;

  @override
  OrderListState build() => const OrderListState();

  @override
  Future<InspectionReturnFeeModel?> payInspectionReturnFee(
    String orderId, {
    required double maxAmount,
  }) async {
    lastPaidAmount = maxAmount;
    return const InspectionReturnFeeModel(
      reserveFee: 60000,
      quotedFee: 95000,
      actualFee: 100000,
      buyer: InspectionReturnFeeShareModel(
        percent: 50,
        collected: 20000,
        outstanding: 0,
      ),
      seller: InspectionReturnFeeShareModel(
        percent: 50,
        collected: 20000,
        outstanding: 0,
      ),
    );
  }
}

void main() {
  test('Seller InspectionReturnFeeModel parses BE payload cleanly', () {
    final parsed = InspectionReturnFeeModel.tryFromJson({
      'data': {
        'reserveFee': 60000,
        'quotedFee': 95000,
        'actualFee': null,
        'buyer': {'percent': 50, 'collected': 17500, 'outstanding': 0},
        'seller': {'percent': 50, 'collected': 0, 'outstanding': 17500},
      },
    });

    expect(parsed, isNotNull);
    expect(parsed!.hasAnyAdjustment, isTrue);
    expect(parsed.actualFee, isNull);
    expect(parsed.seller.outstanding, 17500);
  });

  testWidgets(
    'SellerInspectionReturnFeeCard renders seller debt and submits wallet payment',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final orderNotifier = _FakeOrderListNotifier();
      const order = SellerInspectionOrderModel(
        id: 'insp-seller-01',
        postId: 'post-9',
        postTitle: 'Tủ lạnh Inverter Hitachi',
        buyerId: 'b-1',
        buyerName: 'Người mua A',
        sellerId: 's-1',
        orderType: 'AT_CENTER',
        feePayer: 'SPLIT_50_50',
        status: 'FAILED',
      );

      const initialFee = InspectionReturnFeeModel(
        reserveFee: 60000,
        quotedFee: 95000,
        actualFee: 100000,
        buyer: InspectionReturnFeeShareModel(
          percent: 50,
          collected: 20000,
          outstanding: 0,
        ),
        seller: InspectionReturnFeeShareModel(
          percent: 50,
          collected: 0,
          outstanding: 20000,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sellerInspectionReturnFeeProvider('insp-seller-01').overrideWith(
              (ref) async => initialFee,
            ),
            sellerWalletNotifierProvider.overrideWith(
              () => _FakeWalletNotifier(5000),
            ),
            orderListNotifierProvider.overrideWith(() => orderNotifier),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: SellerInspectionReturnFeeCard(order: order),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Đối Soát & Công Nợ Cước Hoàn Từ Trung Tâm Kiểm Định'),
        findsOneWidget,
      );
      expect(find.text('Nạp thêm vào ví'), findsOneWidget);
      expect(find.textContaining('Nộp thêm từ ví'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.textContaining('Nộp thêm từ ví'));
      await tester.pumpAndSettle();

      expect(find.text('Xác Nhận Nộp Cước Hoàn'), findsOneWidget);
      await tester.tap(find.text('Xác nhận nộp'));
      await tester.pumpAndSettle();

      expect(orderNotifier.lastPaidAmount, 20000);
      expect(find.text('Đã hoàn tất phần cước của bạn'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
