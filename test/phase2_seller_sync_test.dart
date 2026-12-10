import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_seller/core/network/api_endpoints.dart';
import 'package:secondlife_app_seller/features/chat/domain/chat_models.dart';
import 'package:secondlife_app_seller/features/listings/domain/post_models.dart';
import 'package:secondlife_app_seller/features/orders/domain/order_models.dart';
import 'package:secondlife_app_seller/features/orders/presentation/screens/seller_orders_screen.dart';

void main() {
  group('Phase 2 Seller Sync - Listing Status & Endpoints', () {
    test('ListingStatus parses INACTIVE with localized Vietnamese label', () {
      final status = ListingStatus.fromCode('INACTIVE');
      expect(status, ListingStatus.inactive);
      expect(status.code, 'INACTIVE');
      expect(status.label, 'Đang tạm ngừng bán');
      expect(status.label, isNot(contains('INACTIVE')));

      final item = SellerListingItemModel.fromJson({
        'id': 'post-1',
        'title': 'Máy giặt LG 9kg',
        'price': 4500000,
        'status': 'INACTIVE',
      });
      expect(item.status, ListingStatus.inactive);
      expect(item.status.label, 'Đang tạm ngừng bán');
    });

    test('ApiEndpoints exposes postAvailability and cancelPendingInspection', () {
      expect(
        ApiEndpoints.postAvailability('post-123'),
        '/api/v1/posts/my-posts/post-123/availability',
      );
      expect(
        ApiEndpoints.cancelPendingInspection('post-123'),
        '/api/v1/posts/post-123/cancel-pending-inspection',
      );
    });
  });

  group('Phase 2 Seller Sync - returnTopUpCollected Parsing', () {
    test('InspectionReturnFeeModel parses returnTopUpCollected & sets hasAnyAdjustment', () {
      final fee = InspectionReturnFeeModel.tryFromJson({
        'data': {
          'reserveFee': 80000,
          'quotedFee': null,
          'actualFee': null,
          'returnTopUpCollected': 45000,
          'buyer': {'percent': 50, 'collected': 0, 'outstanding': 0},
          'seller': {'percent': 50, 'collected': 0, 'outstanding': 0},
        },
      });
      expect(fee, isNotNull);
      expect(fee!.returnTopUpCollected, 45000.0);
      expect(fee.hasAnyAdjustment, isTrue);
    });

    test('SellerInspectionOrderModel parses returnTopUpCollected', () {
      final order = SellerInspectionOrderModel.fromJson({
        'id': 'insp-1',
        'postId': 'post-1',
        'postTitle': 'Tủ lạnh Samsung',
        'buyerId': 'b-1',
        'buyerName': 'Minh',
        'sellerId': 's-1',
        'orderType': 'AT_CENTER',
        'feePayer': 'SPLIT_50_50',
        'status': 'FAILED',
        'returnTopUpCollected': 32000,
      });
      expect(order.returnTopUpCollected, 32000.0);
    });
  });

  group('Phase 2 Seller Sync - Appointment Reschedule Validation', () {
    test('rejects slot matching counterScheduledAt when COUNTERED_BY_CENTER', () {
      final counterTime = DateTime(2026, 12, 15, 9, 0);
      final proposed = DateTime(2026, 12, 15, 9, 0, 30);

      final err = validateSellerRescheduleSlot(
        proposedAt: proposed,
        appointmentStatus: 'COUNTERED_BY_CENTER',
        counterScheduledAt: counterTime,
        previousScheduledAt: DateTime(2026, 12, 14, 14, 0),
      );
      expect(err, isNotNull);
      expect(err, contains('trùng với lịch Trung tâm vừa đề xuất'));
    });

    test('rejects slot matching previous appointmentScheduledAt', () {
      final prevTime = DateTime(2026, 12, 14, 14, 0);
      final proposed = DateTime(2026, 12, 14, 14, 0);

      final err = validateSellerRescheduleSlot(
        proposedAt: proposed,
        appointmentStatus: 'COUNTERED_BY_CENTER',
        counterScheduledAt: DateTime(2026, 12, 15, 9, 0),
        previousScheduledAt: prevTime,
      );
      expect(err, isNotNull);
      expect(err, contains('khác thời gian bạn đã đề xuất trước đó'));
    });

    test('accepts distinct future slot', () {
      final err = validateSellerRescheduleSlot(
        proposedAt: DateTime(2026, 12, 16, 14, 0),
        appointmentStatus: 'COUNTERED_BY_CENTER',
        counterScheduledAt: DateTime(2026, 12, 15, 9, 0),
        previousScheduledAt: DateTime(2026, 12, 14, 14, 0),
      );
      expect(err, isNull);
    });
  });

  group('Phase 2 Seller Sync - Inspection Reject Reason Validation (10-100 chars)', () {
    test('rejects empty, too short (<10), and too long (>100) trimmed reasons', () {
      expect(validateInspectionRejectReason(''), isNotNull);
      expect(validateInspectionRejectReason('   abc   '), isNotNull);
      expect(validateInspectionRejectReason('123456789'), isNotNull);
      expect(validateInspectionRejectReason('a' * 101), isNotNull);
    });

    test('accepts trimmed reason between 10 and 100 chars', () {
      expect(validateInspectionRejectReason('  Sản phẩm đã có người đặt mua  '), isNull);
      expect(validateInspectionRejectReason('a' * 10), isNull);
      expect(validateInspectionRejectReason('a' * 100), isNull);
    });
  });

  group('Phase 2 Seller Sync - FAILED Priority & Cancelled Fee Hide', () {
    SellerInspectionOrderModel makeOrder({
      required String status,
      String? customerStatus,
    }) {
      return SellerInspectionOrderModel.fromJson({
        'id': 'insp-9',
        'postId': 'post-9',
        'postTitle': 'Điều hòa Daikin',
        'buyerId': 'b-1',
        'buyerName': 'An',
        'sellerId': 's-1',
        'orderType': 'AT_HOME',
        'feePayer': 'BUYER_PAYS',
        'status': status,
        'customerStatus': customerStatus,
      });
    }

    test('isInspectionOrderFailed takes precedence over isInspectionOrderPassed', () {
      final failedOrder = makeOrder(status: 'FAILED');
      expect(isInspectionOrderFailed(failedOrder), isTrue);
      expect(isInspectionOrderPassed(failedOrder), isFalse);

      final conflictingOrder = makeOrder(
        status: 'PASSED',
        customerStatus: 'INSPECTION_FAILED',
      );
      expect(isInspectionOrderFailed(conflictingOrder), isTrue);
      expect(isInspectionOrderPassed(conflictingOrder), isFalse);

      final passedOrder = makeOrder(status: 'PASSED');
      expect(isInspectionOrderFailed(passedOrder), isFalse);
      expect(isInspectionOrderPassed(passedOrder), isTrue);
    });

    test('shouldHideInspectionFeeBreakdown hides fees for CANCELLED and PAYMENT_EXPIRED', () {
      expect(
        shouldHideInspectionFeeBreakdown(makeOrder(status: 'CANCELLED')),
        isTrue,
      );
      expect(
        shouldHideInspectionFeeBreakdown(makeOrder(status: 'PAYMENT_EXPIRED')),
        isTrue,
      );
      expect(
        shouldHideInspectionFeeBreakdown(makeOrder(status: 'WAITING_FEE_PAYMENT')),
        isFalse,
      );
    });
  });

  group('Phase 2 Seller Sync - Chat SYSTEM JSON Clean Preview', () {
    test('SYSTEM: {"type":"SYSTEM","message":"..."} renders clean Vietnamese text', () {
      const raw =
          'SYSTEM: {"type":"SYSTEM","message":"Người bán đã tạm ngừng bán sản phẩm này."}';
      expect(
        formatChatPreview(raw),
        'Người bán đã tạm ngừng bán sản phẩm này.',
      );
      final msg = ChatMessageModel(
        id: 'm-1',
        conversationId: 'c-1',
        senderId: 'SYSTEM',
        messageContent: raw,
        sentAt: '2026-12-08T10:00:00Z',
      );
      expect(msg.isSystem, isTrue);
      expect(msg.cleanText, 'Người bán đã tạm ngừng bán sản phẩm này.');
      expect(msg.cleanText, isNot(contains('{')));
      expect(msg.cleanText, isNot(contains('SYSTEM:')));
    });
  });
}
