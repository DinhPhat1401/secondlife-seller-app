import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_seller/core/network/api_client.dart';
import 'package:secondlife_app_seller/core/network/api_response.dart';
import 'package:secondlife_app_seller/core/router/app_router.dart';
import 'package:secondlife_app_seller/features/auth/domain/user_model.dart';
import 'package:secondlife_app_seller/features/auth/presentation/auth_providers.dart';
import 'package:secondlife_app_seller/features/chat/domain/chat_models.dart';
import 'package:secondlife_app_seller/features/chat/presentation/chat_providers.dart';
import 'package:secondlife_app_seller/features/orders/data/order_repository.dart';
import 'package:secondlife_app_seller/features/orders/domain/order_models.dart';
import 'package:secondlife_app_seller/features/orders/presentation/order_providers.dart';
import 'package:secondlife_app_seller/features/orders/presentation/screens/seller_orders_screen.dart';
import 'package:secondlife_app_seller/features/shipments/data/shipment_repository.dart';
import 'package:secondlife_app_seller/features/shipments/domain/shipment_models.dart';

const _summary =
    'Mình đề xuất kiểm định tại Hub với tổng phí dự kiến 759.000 đ; phương án chia phí: Chia đôi 50/50 (Khuyên dùng). Mình chưa thanh toán, nhờ bạn xem và phản hồi giúp nhé.';

ChatMessageModel _message(
  String id,
  String content, {
  String sender = 'buyer',
}) => ChatMessageModel(
  id: id,
  conversationId: 'room',
  senderId: sender,
  messageContent: content,
  sentAt: '2026-11-27T09:26:00Z',
);

ChatMessageModel _proposal(
  String id, {
  String status = 'WAITING_SELLER_APPROVAL',
}) => _message(
  id,
  'SYSTEM: ${jsonEncode({'type': 'INSPECTION_PROPOSAL', 'orderId': 'inspection-123', 'status': status, 'method': 'AT_CENTER', 'feePayer': 'SPLIT_50_50', 'estimatedFeeVnd': 759000, 'sellerFeeShare': 379500})}',
);

SellerInspectionOrderModel _order(String status) =>
    SellerInspectionOrderModel.fromJson({
      'id': 'inspection-123',
      'postId': 'post',
      'postTitle': 'Máy hút bụi',
      'buyerId': 'buyer',
      'buyerName': 'Đình Phát',
      'sellerId': 'seller',
      'orderType': 'AT_CENTER',
      'feePayer': 'SPLIT_50_50',
      'status': status,
      'inspectionFee': 759000,
      'buyerFeeShare': 379500,
      'sellerFeeShare': 379500,
    });

PageResponse<T> _page<T>(List<T> items) => PageResponse(
  items: items,
  page: 0,
  size: 50,
  totalElements: items.length,
  totalPages: 1,
  isLast: true,
);

class _Auth extends AuthNotifier {
  @override
  AuthState build() => AuthState(
    status: AuthStatus.authenticated,
    user: UserModel.fromJson({
      'id': 'seller',
      'roles': ['SELLER'],
      'emailVerified': true,
    }),
  );
}

class _Chat extends ChatMessagesNotifier {
  @override
  ChatMessagesState build() => ChatMessagesState(
    messages: [_proposal('proposal'), _message('summary', _summary)],
  );

  @override
  Future<void> fetchMessages(String roomId) async {}
}

class _Orders extends OrderRepository {
  _Orders() : super(client: ApiClient());
  bool failSales = false;
  bool failInspections = false;
  bool failDetail = false;
  bool includeInspection = false;
  String status = 'WAITING_SELLER_APPROVAL';
  final detailIds = <String>[];
  final responses = <String>[];

  @override
  Future<PageResponse<SellerOrderModel>> getSellerOrders({
    OrderStatus? status,
    String query = '',
    int page = 0,
    int size = 20,
  }) async {
    if (failSales) throw StateError('sales unavailable');
    return _page([]);
  }

  @override
  Future<PageResponse<SellerInspectionOrderModel>> getSellerInspectionOrders({
    int page = 0,
    int size = 20,
  }) async {
    if (failInspections) throw StateError('inspections unavailable');
    return _page(includeInspection ? [_order(status)] : []);
  }

  @override
  Future<SellerInspectionOrderModel> getInspectionOrderDetail(
    String orderId,
  ) async {
    detailIds.add(orderId);
    if (failDetail) throw StateError('detail unavailable');
    return _order(status);
  }

  @override
  Future<SellerInspectionOrderModel> respondInspectionRequest(
    String orderId, {
    required String action,
    bool? sellerConsentZin,
    String? rejectionReason,
    String? counterFeePayer,
    int? counterBuyerFeePercent,
    String? counterOrderType,
  }) async {
    responses.add('$orderId:$action');
    status = 'WAITING_FEE_PAYMENT';
    return _order(status);
  }
}

class _Shipments extends ShipmentRepository {
  _Shipments() : super(client: ApiClient());
  @override
  Future<List<ShipmentTrackingModel>> getInspectionShipments(
    String orderId,
  ) async => [];
}

ProviderContainer _container(_Orders orders) {
  final shipments = _Shipments();
  final container = ProviderContainer(
    overrides: [
      authNotifierProvider.overrideWith(_Auth.new),
      orderRepositoryProvider.overrideWithValue(orders),
      shipmentRepositoryProvider.overrideWithValue(shipments),
      chatMessagesNotifierProvider.overrideWith(_Chat.new),
    ],
  );
  addTearDown(() {
    container.dispose();
    orders.client.dispose();
    shipments.client.dispose();
  });
  return container;
}

void main() {
  test('parses inspection detail when penalty points are a JSON decimal', () {
    final order = SellerInspectionOrderModel.fromJson({
      'id': 'inspection-123',
      'reputationPenaltyPoints': 0.0,
    });
    expect(order.reputationPenaltyPoints, 0);
  });

  test('collapses old summaries and keeps the latest proposal card', () {
    final display = sellerChatMessagesForDisplay([
      _proposal('old'),
      _message('summary', _summary),
      _message('question', 'Khi nào có thể kiểm định?'),
      _proposal('latest', status: 'ACCEPTED'),
    ]);
    expect(display.map((m) => m.id), ['question', 'latest']);
  });

  test('preserves normal messages and summaries without a matching card', () {
    final messages = [
      _message('standalone', _summary),
      _proposal('proposal'),
      _message('other-sender', _summary, sender: 'seller'),
      _message('reply', 'Mình đồng ý, nhờ bạn đặt lịch.'),
    ];
    expect(sellerChatMessagesForDisplay(messages), messages);
  });

  test('inspection list survives failure of the sales endpoint', () async {
    final orders = _Orders()
      ..failSales = true
      ..includeInspection = true;
    final container = _container(orders);
    final notifier = container.read(orderListNotifierProvider.notifier);
    await Future<void>.delayed(Duration.zero);
    await notifier.loadOrders();
    final state = container.read(orderListNotifierProvider);
    expect(state.inspectionOrders.single.id, 'inspection-123');
    expect(state.inspectionErrorMessage, isNull);
  });

  testWidgets(
    'chat opens the exact proposal despite empty lists, then accepts it',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final orders = _Orders()..failSales = true;
      final container = _container(orders);
      final router = container.read(routerProvider);
      addTearDown(router.dispose);
      router.go('/chats/room');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(_summary), findsNothing);
      await tester.tap(find.text('Xem & Phản Hồi Đề Xuất'));
      await tester.pumpAndSettle();
      expect(orders.detailIds, ['inspection-123']);
      expect(find.text('Máy hút bụi'), findsOneWidget);
      expect(find.text('Từ Chối'), findsOneWidget);
      expect(find.text('Đổi Chia Phí'), findsOneWidget);
      await tester.tap(find.text('Đồng Ý Kiểm Định'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();
      expect(orders.responses, ['inspection-123:ACCEPT']);
      expect(orders.detailIds.length, 2);
      expect(find.text('Đồng Ý Kiểm Định'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('failed proposal detail displays an error and supports retry', (
    tester,
  ) async {
    final orders = _Orders()..failDetail = true;
    final container = _container(orders);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: SellerOrdersScreen(
            initialMode: 1,
            inspectionOrderId: 'inspection-123',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Không thể tải đề xuất kiểm định:'),
      findsOneWidget,
    );
    expect(find.text('Chưa có đơn kiểm định nào'), findsNothing);
    orders.failDetail = false;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Máy hút bụi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
