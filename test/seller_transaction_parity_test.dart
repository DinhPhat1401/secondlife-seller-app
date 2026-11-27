import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_seller/core/network/api_client.dart';
import 'package:secondlife_app_seller/core/network/error_handler.dart';
import 'package:secondlife_app_seller/features/auth/presentation/auth_providers.dart';
import 'package:secondlife_app_seller/features/notifications/data/notification_repository.dart';
import 'package:secondlife_app_seller/features/notifications/domain/notification_models.dart';
import 'package:secondlife_app_seller/features/notifications/presentation/notification_providers.dart';
import 'package:secondlife_app_seller/features/orders/domain/order_models.dart';
import 'package:secondlife_app_seller/features/shipments/data/shipment_repository.dart';
import 'package:secondlife_app_seller/features/shipments/domain/tamper_seal_model.dart';
import 'package:secondlife_app_seller/features/shipments/presentation/widgets/tamper_seal_lookup_sheet.dart';
import 'package:secondlife_app_seller/features/wallet/domain/wallet_models.dart';
import 'package:secondlife_app_seller/features/wallet/presentation/widgets/vietqr_deposit_sheet.dart';
import 'package:secondlife_app_seller/shared/widgets/inspection_deadline_countdown.dart';

class _IdleAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(status: AuthStatus.unauthenticated);
}

class _FailingShipmentRepo extends ShipmentRepository {
  _FailingShipmentRepo() : super(client: ApiClient());

  @override
  Future<TamperSealModel?> verifyTamperSeal(String sealId) async {
    throw AppException(message: 'Không tìm thấy tem niêm phong $sealId');
  }
}

class _FakeNotificationRepo extends NotificationRepository {
  _FakeNotificationRepo() : super(client: ApiClient());
  int markReadCalls = 0;

  @override
  Future<int> getUnreadCount() async => 1;

  @override
  Future<List<NotificationModel>> getNotifications({
    bool? unreadOnly,
    String? type,
    int page = 0,
    int size = 20,
  }) async => [
    NotificationModel(
      id: 'n-read',
      title: 'Đã đọc',
      body: 'Tin đã đọc',
      type: NotificationType.order,
      isRead: true,
      createdAt: DateTime(2026, 11, 20),
    ),
    NotificationModel(
      id: 'n-unread',
      title: 'Chưa đọc',
      body: 'Tin chưa đọc',
      type: NotificationType.order,
      isRead: false,
      createdAt: DateTime(2026, 11, 21),
    ),
  ];

  @override
  Future<bool> markAsRead(String id) async {
    markReadCalls++;
    return true;
  }

  @override
  Future<bool> deleteNotification(String id) async => true;
}

void main() {
  group('Seller Transaction Parity Unit Tests (TXN-01..TXN-12)', () {
    test('WalletTransactionType and WalletTransactionModel classify credit/debit accurately', () {
      expect(WalletTransactionType.fromCode('RETURN_SHIPPING_FEE').isCredit, isFalse);
      expect(WalletTransactionType.fromCode('SHIPPING_REIMBURSE').isCredit, isTrue);
      expect(WalletTransactionType.fromCode('EARNING').isCredit, isTrue);
      expect(WalletTransactionType.fromCode('WITHDRAW').isCredit, isFalse);

      final negativeAdjustment = WalletTransactionModel.fromJson({
        'id': 'tx-1',
        'amount': -50000,
        'type': 'ADJUSTMENT',
        'description': 'Khấu trừ bồi hoàn',
        'createdAt': '2026-11-27T10:00:00Z',
      });
      expect(negativeAdjustment.isCredit, isFalse);

      final explicitDebit = WalletTransactionModel.fromJson({
        'id': 'tx-2',
        'amount': 35000,
        'type': 'RETURN_SHIPPING_FEE',
        'direction': 'DEBIT',
        'description': 'Cước hoàn hàng',
        'createdAt': '2026-11-27T10:00:00Z',
      });
      expect(explicitDebit.isCredit, isFalse);
    });

    test('SellerOrderModel.isExpiredOrForfeited does not misclassify direct or seller-cancelled orders', () {
      final directExpired = SellerOrderModel.fromJson({
        'id': 'ord-direct-exp',
        'postTitle': 'Tủ lạnh mini',
        'status': 'EXPIRED',
        'hasInspection': false,
        'finalPrice': 1200000,
      });
      expect(directExpired.isExpiredOrForfeited, isFalse);

      final sellerCancelledInsp = SellerOrderModel.fromJson({
        'id': 'ord-seller-cancel',
        'postTitle': 'Máy giặt cũ',
        'status': 'CANCELLED',
        'hasInspection': true,
        'cancelledBy': 'SELLER',
        'cancelReason': 'SELLER_OUT_OF_STOCK',
        'finalPrice': 2500000,
      });
      expect(sellerCancelledInsp.isExpiredOrForfeited, isFalse);

      final buyerForfeitedInsp = SellerOrderModel.fromJson({
        'id': 'ord-forfeited',
        'postTitle': 'Tivi OLED',
        'status': 'EXPIRED',
        'hasInspection': true,
        'finalPrice': 5500000,
      });
      expect(buyerForfeitedInsp.isExpiredOrForfeited, isTrue);
    });

    test('AppException.fromDio handles numeric code safely and preserves 403/413/422/503', () {
      DioException makeErr(int status, dynamic data) => DioException(
        requestOptions: RequestOptions(path: '/api/v1/orders'),
        response: Response(
          requestOptions: RequestOptions(path: '/api/v1/orders'),
          statusCode: status,
          data: data,
        ),
        type: DioExceptionType.badResponse,
      );

      final e403 = AppException.fromDio(
        makeErr(403, {'message': 'Tài khoản người bán bị tạm khóa', 'code': 4039}),
      );
      expect(e403.message, 'Tài khoản người bán bị tạm khóa');
      expect(e403.errorCode, '4039');
      expect(AppException.fromDio(makeErr(413, null)).statusCode, 413);
      expect(AppException.fromDio(makeErr(422, null)).statusCode, 422);
      expect(AppException.fromDio(makeErr(503, null)).statusCode, 503);
    });

    test('NotificationNotifier.markAsRead skips already-read items & delete is safe', () async {
      final repo = _FakeNotificationRepo();
      final container = ProviderContainer(
        overrides: [
          authNotifierProvider.overrideWith(_IdleAuthNotifier.new),
          notificationRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(notificationNotifierProvider.notifier);
      await notifier.loadData();
      expect(container.read(notificationNotifierProvider).unreadCount, 1);

      await notifier.markAsRead('n-read');
      expect(repo.markReadCalls, 0);
      expect(container.read(notificationNotifierProvider).unreadCount, 1);

      await notifier.markAsRead('n-unread');
      expect(repo.markReadCalls, 1);
      expect(container.read(notificationNotifierProvider).unreadCount, 0);

      await notifier.deleteNotification('missing-id');
      expect(container.read(notificationNotifierProvider).notifications.length, 2);
    });
  });

  group('Seller Transaction Parity Widget & Responsive Tests (360x800 & 390x844)', () {
    testWidgets('InspectionDeadlineCountdown displays hours modulo 24 when > 1 day', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InspectionDeadlineCountdown(
              deadline: DateTime.now().add(const Duration(days: 1, hours: 6, minutes: 5)),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining('1 ngày 06:'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('TamperSealLookupSheet handles 404/network error cleanly', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TamperSealLookupSheet(
              repository: _FailingShipmentRepo(),
              initialSealId: 'SL-SEAL-404',
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('SL-SEAL-404'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SellerVietQrDepositSheet renders with zero overflow at 360x800 and 390x844', (
      tester,
    ) async {
      const sizes = [Size(360, 800), Size(390, 844)];
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final size in sizes) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authNotifierProvider.overrideWith(_IdleAuthNotifier.new),
            ],
            child: const MaterialApp(
              home: Scaffold(body: SellerVietQrDepositSheet()),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull, reason: 'VietQr @ $size');

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
    });
  });
}
