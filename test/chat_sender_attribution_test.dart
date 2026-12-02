import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_seller/features/chat/domain/chat_models.dart';
import 'package:secondlife_app_seller/features/negotiations/domain/negotiation_model.dart';

void main() {
  group('ChatMessageModel offer attribution', () {
    test('identifies seller offer by senderRole, prefix, or COUNTER_OFFER', () {
      const byRole = ChatMessageModel(
        id: '1',
        conversationId: 'room-1',
        senderId: 'seller-1',
        messageContent:
            'SYSTEM: {"type":"OFFER","status":"PENDING","price":5000000,"negotiationId":"neg-1","senderRole":"seller"}',
        sentAt: '2026-12-03T00:00:00Z',
      );
      const byPrefixOffer = ChatMessageModel(
        id: '2',
        conversationId: 'room-1',
        senderId: 'seller-1',
        messageContent:
            'SYSTEM: {"type":"OFFER","status":"PENDING","price":5000000,"negotiationId":"seller-offer-12345"}',
        sentAt: '2026-12-03T00:01:00Z',
      );
      const byPrefixSug = ChatMessageModel(
        id: '3',
        conversationId: 'room-1',
        senderId: 'seller-1',
        messageContent:
            'SYSTEM: {"type":"OFFER","status":"PENDING","price":5000000,"negotiationId":"seller-sug-12345"}',
        sentAt: '2026-12-03T00:02:00Z',
      );
      const byCounterType = ChatMessageModel(
        id: '4',
        conversationId: 'room-1',
        senderId: 'seller-1',
        messageContent:
            'SYSTEM: {"type":"COUNTER_OFFER","status":"PENDING","price":5000000,"negotiationId":"neg-4"}',
        sentAt: '2026-12-03T00:03:00Z',
      );
      const buyerOffer = ChatMessageModel(
        id: '5',
        conversationId: 'room-1',
        senderId: 'buyer-1',
        messageContent:
            'SYSTEM: {"type":"OFFER","status":"PENDING","price":4800000,"negotiationId":"550e8400-e29b-41d4-a716-446655440000"}',
        sentAt: '2026-12-03T00:04:00Z',
      );

      expect(byRole.isSellerOffer, isTrue);
      expect(byPrefixOffer.isSellerOffer, isTrue);
      expect(byPrefixSug.isSellerOffer, isTrue);
      expect(byCounterType.isSellerOffer, isTrue);
      expect(buyerOffer.isSellerOffer, isFalse);
    });
  });

  group('sellerChatMessagesForDisplay offer deduplication', () {
    test('keeps only latest status per negotiationId', () {
      const pending = ChatMessageModel(
        id: 'm1',
        conversationId: 'room-1',
        senderId: 'buyer-1',
        messageContent:
            'SYSTEM: {"type":"OFFER","status":"PENDING","price":4800000,"negotiationId":"neg-1"}',
        sentAt: '2026-12-03T00:00:00Z',
      );
      const rejected = ChatMessageModel(
        id: 'm2',
        conversationId: 'room-1',
        senderId: 'seller-1',
        messageContent:
            'SYSTEM: {"type":"OFFER","status":"REJECTED","price":4800000,"negotiationId":"neg-1"}',
        sentAt: '2026-12-03T00:01:00Z',
      );
      const sellerPending = ChatMessageModel(
        id: 'm3',
        conversationId: 'room-1',
        senderId: 'seller-1',
        messageContent:
            'SYSTEM: {"type":"OFFER","status":"PENDING","price":5000000,"negotiationId":"seller-offer-100","senderRole":"seller"}',
        sentAt: '2026-12-03T00:02:00Z',
      );
      const sellerCancelled = ChatMessageModel(
        id: 'm4',
        conversationId: 'room-1',
        senderId: 'seller-1',
        messageContent:
            'SYSTEM: {"type":"OFFER","status":"CANCELLED","price":5000000,"negotiationId":"seller-offer-100","senderRole":"seller"}',
        sentAt: '2026-12-03T00:03:00Z',
      );

      final result = sellerChatMessagesForDisplay([
        pending,
        rejected,
        sellerPending,
        sellerCancelled,
      ]);

      expect(result.length, 2);
      expect(result[0].id, 'm2');
      expect(result[0].offerStatus, 'REJECTED');
      expect(result[1].id, 'm4');
      expect(result[1].offerStatus, 'CANCELLED');
    });
  });

  group('Room role and own message attribution', () {
    const room = ChatRoomModel(
      id: 'room-1',
      postId: 'post-1',
      buyerId: 'BUYER-UUID-1234',
      buyerName: 'Nguyễn Mua',
      buyerAvatar: 'https://cdn.example.com/buyer.jpg',
      sellerId: 'SELLER-UUID-5678',
      sellerName: 'Trần Bán',
      sellerAvatar: 'https://cdn.example.com/seller.jpg',
    );

    test('matches UUIDs case-insensitively and never forces sellerId right when user is buyer', () {
      const sellerMsg = ChatMessageModel(
        id: '1',
        conversationId: 'room-1',
        senderId: 'seller-uuid-5678',
        messageContent: 'Chào bạn',
        sentAt: '2026-12-03T00:00:00Z',
      );
      const buyerMsg = ChatMessageModel(
        id: '2',
        conversationId: 'room-1',
        senderId: 'buyer-uuid-1234',
        messageContent: 'Mình hỏi giá',
        sentAt: '2026-12-03T00:01:00Z',
      );

      // Logged in as seller (different casing)
      expect(
        isOwnChatMessage(
          message: sellerMsg,
          currentUserId: 'SELLER-UUID-5678',
          room: room,
        ),
        isTrue,
      );
      expect(
        isOwnChatMessage(
          message: buyerMsg,
          currentUserId: 'SELLER-UUID-5678',
          room: room,
        ),
        isFalse,
      );

      // Logged in as buyer in this room
      expect(
        isSellerInRoom(currentUserId: 'buyer-uuid-1234', room: room),
        isFalse,
      );
      expect(
        isOwnChatMessage(
          message: sellerMsg,
          currentUserId: 'buyer-uuid-1234',
          room: room,
        ),
        isFalse,
      );
      expect(
        isOwnChatMessage(
          message: buyerMsg,
          currentUserId: 'buyer-uuid-1234',
          room: room,
        ),
        isTrue,
      );
      expect(
        resolvePartnerName(room: room, currentUserId: 'buyer-uuid-1234'),
        'Trần Bán',
      );
      expect(
        resolvePartnerAvatar(room: room, currentUserId: 'buyer-uuid-1234'),
        'https://cdn.example.com/seller.jpg',
      );
    });

    test('falls back to default names when JSON fields are empty', () {
      final parsed = ChatRoomModel.fromJson({
        'id': 'room-2',
        'postId': 'post-2',
        'buyerId': 'b-1',
        'buyerName': '   ',
        'sellerId': 's-1',
        'sellerName': '',
      });

      expect(parsed.buyerName, 'Người mua');
      expect(parsed.sellerName, 'Người bán');
    });
  });

  group('Inspection status and preview formatting', () {
    test('effectiveInspectionStatus prioritizes orderStatus over status', () {
      const msg = ChatMessageModel(
        id: 'insp-1',
        conversationId: 'room-1',
        senderId: 'seller-1',
        messageContent:
            'SYSTEM: {"type":"INSPECTION_PROPOSAL","status":"PENDING","orderStatus":"WAITING_FEE_PAYMENT","orderId":"ord-1","proposedByRole":"seller"}',
        sentAt: '2026-12-03T00:00:00Z',
      );

      expect(msg.effectiveInspectionStatus, 'WAITING_FEE_PAYMENT');
      expect(msg.inspectionProposedByRole, 'seller');
      expect(msg.cleanText, contains('Chờ nộp phí'));
    });

    test('distinguishes CANCELLED, EXPIRED, COMPLETED, and seller counter-offer previews', () {
      expect(
        formatChatPreview(
          'SYSTEM: {"type":"OFFER","status":"CANCELLED","price":5000000,"negotiationId":"seller-offer-1","senderRole":"seller"}',
        ),
        'Đề xuất giá đã bị hủy',
      );
      expect(
        formatChatPreview(
          'SYSTEM: {"type":"OFFER","status":"EXPIRED","price":5000000,"negotiationId":"neg-1"}',
        ),
        'Đề xuất giá đã hết hiệu lực',
      );
      expect(
        formatChatPreview(
          'SYSTEM: {"type":"OFFER","status":"COMPLETED","price":5000000,"negotiationId":"neg-1"}',
        ),
        contains('Đã hoàn tất đơn hàng'),
      );
      expect(
        formatChatPreview(
          'SYSTEM: {"type":"OFFER","status":"PENDING","price":5000000,"negotiationId":"seller-offer-1","senderRole":"seller"}',
        ),
        contains('Người bán đề xuất giá'),
      );
      expect(
        formatChatPreview(
          'SYSTEM: {"type":"INSPECTION_PROPOSAL","status":"COUNTERED","orderId":"ord-2"}',
        ),
        'Người bán đề xuất lại chia phí kiểm định',
      );
    });
  });

  group('Offer expiry and NegotiationModel metadata', () {
    test('extracts offerExpiredAt from expiredAt or expiresAt', () {
      const withExpiredAt = ChatMessageModel(
        id: 'exp-1',
        conversationId: 'room-1',
        senderId: 'buyer-1',
        messageContent:
            'SYSTEM: {"type":"OFFER","status":"PENDING","price":4500000,"negotiationId":"neg-1","expiredAt":"2026-12-04T10:30:00Z"}',
        sentAt: '2026-12-03T10:30:00Z',
      );
      const withExpiresAt = ChatMessageModel(
        id: 'exp-2',
        conversationId: 'room-1',
        senderId: 'seller-1',
        messageContent:
            'SYSTEM: {"type":"COUNTER_OFFER","status":"PENDING","price":4700000,"negotiationId":"neg-2","expiresAt":"2026-12-04T12:00:00Z"}',
        sentAt: '2026-12-03T12:00:00Z',
      );
      const plainText = ChatMessageModel(
        id: 'exp-3',
        conversationId: 'room-1',
        senderId: 'buyer-1',
        messageContent: 'Xin chào',
        sentAt: '2026-12-03T12:01:00Z',
      );

      expect(withExpiredAt.offerExpiredAt, '2026-12-04T10:30:00Z');
      expect(withExpiresAt.offerExpiredAt, '2026-12-04T12:00:00Z');
      expect(plainText.offerExpiredAt, isNull);
    });

    test('parses proposedByRole, expiredAt fallback, and isEffectivelyExpired', () {
      final pastIso = DateTime.now()
          .toUtc()
          .subtract(const Duration(minutes: 5))
          .toIso8601String();
      final futureIso = DateTime.now()
          .toUtc()
          .add(const Duration(hours: 12))
          .toIso8601String();

      final sellerCounter = NegotiationModel.fromJson({
        'id': 'neg-seller-1',
        'postId': 'post-1',
        'postTitle': 'Tủ lạnh Inverter',
        'offeredPrice': 4800000,
        'status': 'PENDING',
        'proposedByRole': 'seller',
        'expiresAt': futureIso,
      });

      final expiredPending = NegotiationModel.fromJson({
        'id': 'neg-expired-1',
        'postId': 'post-1',
        'postTitle': 'Tủ lạnh Inverter',
        'offeredPrice': 4500000,
        'status': 'PENDING',
        'expiredAt': pastIso,
      });

      final explicitExpired = NegotiationModel.fromJson({
        'id': 'neg-expired-2',
        'postId': 'post-1',
        'postTitle': 'Tủ lạnh Inverter',
        'offeredPrice': 4500000,
        'status': 'EXPIRED',
        'expiredAt': futureIso,
      });

      expect(sellerCounter.proposedByRole, 'SELLER');
      expect(sellerCounter.expiredAt, futureIso);
      expect(sellerCounter.isEffectivelyExpired, isFalse);

      expect(expiredPending.proposedByRole, 'BUYER');
      expect(expiredPending.expiredAt, pastIso);
      expect(expiredPending.isEffectivelyExpired, isTrue);

      expect(explicitExpired.isEffectivelyExpired, isTrue);
    });
  });
}
