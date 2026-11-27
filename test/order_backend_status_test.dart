import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_seller/features/orders/domain/order_models.dart';
import 'package:secondlife_app_seller/features/shipments/domain/shipment_models.dart';

void main() {
  test('Backend order lifecycle maps to seller workflow', () {
    expect(OrderStatus.fromString('PENDING_PAYMENT'), OrderStatus.pendingPayment);
    expect(OrderStatus.fromString('PENDING_FINAL_PAYMENT'), OrderStatus.pendingFinalPayment);
    expect(SellerOrderModel.fromJson({'status': 'PENDING_PAYMENT'}).canSellerConfirm, isFalse);
    expect(OrderStatus.fromString('PROCESSING'), OrderStatus.pending);
    expect(OrderStatus.fromString('CONFIRMED'), OrderStatus.confirmed);
    expect(OrderStatus.fromString('SHIPPED'), OrderStatus.shipping);
    expect(OrderStatus.fromString('DELIVERED'), OrderStatus.delivered);
    expect(OrderStatus.fromString('COMPLETED'), OrderStatus.delivered);
    expect(OrderStatus.fromString('CANCELLED'), OrderStatus.cancelled);
  });

  test('Seller post-payment confirmation and Lalamove dispatch rules match Web FE', () {
    final awaitingConfirm = SellerOrderModel.fromJson({
      'id': 'ord-1',
      'status': 'PROCESSING',
      'escrowStatus': 'HELD',
    });
    expect(awaitingConfirm.canSellerConfirm, isTrue);
    expect(awaitingConfirm.canSellerDispatchDirect, isFalse);

    final directConfirmed = SellerOrderModel.fromJson({
      'id': 'ord-2',
      'status': 'CONFIRMED',
      'escrowStatus': 'HELD',
      'sellerConfirmedAt': '2026-11-27T10:00:00Z',
    });
    expect(directConfirmed.canSellerConfirm, isFalse);
    expect(directConfirmed.canSellerDispatchDirect, isTrue);

    final atCenterOrder = SellerOrderModel.fromFeedItem({
      'order': {
        'id': 'ord-3',
        'status': 'CONFIRMED',
        'escrowStatus': 'HELD',
        'sellerConfirmedAt': '2026-11-27T10:00:00Z',
      },
      'inspection': {
        'id': 'insp-center-1',
        'orderType': 'AT_CENTER',
        'status': 'DELIVERING_TO_BUYER',
      },
    });
    expect(atCenterOrder.isAtCenterInspection, isTrue);
    expect(atCenterOrder.canSellerDispatchDirect, isFalse);

    final hubPendingDispatch = SellerInspectionOrderModel.fromJson({
      'id': 'insp-1',
      'postId': 'post-1',
      'postTitle': 'Máy giặt LG',
      'buyerId': 'b-1',
      'buyerName': 'Buyer',
      'sellerId': 's-1',
      'orderType': 'AT_CENTER',
      'feePayer': 'SPLIT_50_50',
      'status': 'CONFIRMED_PENDING_DISPATCH',
    });
    expect(hubPendingDispatch.canCreateHubInboundShipment, isTrue);

    final rejectedShipment = ShipmentTrackingModel.fromJson({
      'shipmentId': 'ship-1',
      'orderCode': 'LLM-001',
      'status': 'FAILED',
      'providerStatus': 'EXPIRED',
      'canRebook': true,
    });
    expect(rejectedShipment.isInterruptedOrRebookable, isTrue);
  });
}
