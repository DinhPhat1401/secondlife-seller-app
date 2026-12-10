import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_seller/features/listings/domain/post_models.dart';
import 'package:secondlife_app_seller/features/notifications/domain/notification_models.dart';
import 'package:secondlife_app_seller/features/orders/domain/order_models.dart';
import 'package:secondlife_app_seller/features/orders/presentation/screens/seller_orders_screen.dart';
import 'package:secondlife_app_seller/shared/widgets/sl_qr_code.dart';

void main() {
  group('Seller FE-Mobile Sync Regression Tests', () {
    test(
      'filterSellerInspectionOrders includes RECEIVED_AT_CENTER and PAYMENT_EXPIRED',
      () {
        final receivedAtCenter = SellerInspectionOrderModel.fromJson({
          'id': 'insp-received-1',
          'postTitle': 'Tủ lạnh Samsung',
          'orderType': 'AT_CENTER',
          'status': 'RECEIVED_AT_CENTER',
        });
        final paymentExpired = SellerInspectionOrderModel.fromJson({
          'id': 'insp-expired-1',
          'postTitle': 'Máy giặt LG',
          'orderType': 'AT_HOME',
          'status': 'PAYMENT_EXPIRED',
        });

        final pendingDispatch = filterSellerInspectionOrders(
          [receivedAtCenter, paymentExpired],
          statusGroup: 'PENDING_DISPATCH_SCHEDULE',
          query: '',
        );
        expect(pendingDispatch.map((e) => e.id), ['insp-received-1']);

        final failedGroup = filterSellerInspectionOrders(
          [receivedAtCenter, paymentExpired],
          statusGroup: 'FAILED',
          query: '',
        );
        expect(failedGroup.map((e) => e.id), ['insp-expired-1']);
      },
    );

    test('ApplianceCondition.brandNew and ListingStatus.fromCode have Vietnamese labels', () {
      expect(ApplianceCondition.brandNew.label, isNot('Khá'));
      expect(ApplianceCondition.brandNew.label.isNotEmpty, isTrue);
      expect(ListingStatus.fromCode('PENDING_INSPECTION').label, 'Chờ kiểm định');
      expect(ListingStatus.fromCode('REJECTED').label, 'Bị từ chối');
    });

    testWidgets('SlQrCode handles payload > 106 UTF-8 bytes without crashing', (
      tester,
    ) async {
      final veryLongPayload = List.filled(140, 'A').join();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SlQrCode(data: veryLongPayload, size: 180),
            ),
          ),
        ),
      );

      expect(find.text('Mã QR quá dài để hiển thị'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('formatVndAmountsInText formats raw VND numbers in notification text', () {
      final n = NotificationModel.fromJson({
        'id': 'notif-1',
        'title': 'Giải ngân +940000.00 VND thành công',
        'message': 'Đã cộng 11550000 VND và hoàn 940,000.00 VNĐ cho 2 đơn hàng (không đổi 5000 đơn)',
        'createdAt': '2026-12-10T10:00:00Z',
      });
      expect(n.title, 'Giải ngân +940.000 VND thành công');
      expect(
        n.body,
        'Đã cộng 11.550.000 VND và hoàn 940.000 VNĐ cho 2 đơn hàng (không đổi 5000 đơn)',
      );
      expect(formatVndAmountsInText('Phí 200.000 đ'), 'Phí 200.000 đ');
      expect(formatVndAmountsInText('Số dư 1.250.000,50 VND'), 'Số dư 1.250.000,5 VND');
    });
  });
}
