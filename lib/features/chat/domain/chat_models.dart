import 'dart:convert';
import 'package:intl/intl.dart';

double? _parseChatDouble(dynamic raw) {
  if (raw is num) return raw.toDouble();
  if (raw is String) return double.tryParse(raw.trim());
  return null;
}

int? _parseChatInt(dynamic raw) {
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim());
  return null;
}

String _nonEmptyOrDefault(dynamic raw, String fallback) {
  final value = raw?.toString().trim() ?? '';
  return value.isNotEmpty ? value : fallback;
}

bool isSameUserId(String? a, String? b) {
  final left = a?.trim().toLowerCase() ?? '';
  final right = b?.trim().toLowerCase() ?? '';
  return left.isNotEmpty && right.isNotEmpty && left == right;
}

bool isSellerInRoom({required String? currentUserId, ChatRoomModel? room}) {
  if (room == null) return true;
  if (currentUserId == null || currentUserId.trim().isEmpty) return true;
  if (isSameUserId(room.sellerId, currentUserId)) return true;
  if (isSameUserId(room.buyerId, currentUserId)) return false;
  return true;
}

bool isOwnChatMessage({
  required ChatMessageModel message,
  required String? currentUserId,
  ChatRoomModel? room,
}) {
  if (message.senderId == 'ME') return true;
  if (currentUserId != null && currentUserId.trim().isNotEmpty) {
    return isSameUserId(message.senderId, currentUserId);
  }
  if (room != null && room.sellerId.trim().isNotEmpty) {
    return isSameUserId(message.senderId, room.sellerId);
  }
  return false;
}

String resolvePartnerName({
  required ChatRoomModel? room,
  required String? currentUserId,
}) {
  if (room == null) return 'Khách hàng';
  final isSeller = isSellerInRoom(currentUserId: currentUserId, room: room);
  if (!isSeller) {
    return _nonEmptyOrDefault(room.sellerName, 'Người bán');
  }
  return _nonEmptyOrDefault(room.buyerName, 'Người mua');
}

String? resolvePartnerAvatar({
  required ChatRoomModel? room,
  required String? currentUserId,
}) {
  if (room == null) return null;
  final isSeller = isSellerInRoom(currentUserId: currentUserId, room: room);
  final raw = isSeller ? room.buyerAvatar : room.sellerAvatar;
  final trimmed = raw?.trim() ?? '';
  return trimmed.isNotEmpty ? trimmed : null;
}

String? _parseSystemPayloadToPreview(Map parsed) {
  final type = parsed['type']?.toString().toUpperCase();
  final status = parsed['status']?.toString().toUpperCase();

  if (type == 'OFFER' || type == 'COUNTER_OFFER') {
    final price = _parseChatDouble(parsed['price']);
    final formattedPrice = price != null
        ? NumberFormat.currency(
            locale: 'vi_VN',
            symbol: 'đ',
            decimalDigits: 0,
          ).format(price)
        : '';
    final senderRole = (parsed['senderRole'] ?? parsed['proposedByRole'])
        ?.toString()
        .toLowerCase();
    final negId = (parsed['negotiationId'] ?? parsed['id'])?.toString();
    final isSellerOffer =
        senderRole == 'seller' ||
        (negId != null &&
            (negId.startsWith('seller-offer-') ||
                negId.startsWith('seller-sug-'))) ||
        type == 'COUNTER_OFFER';

    if (status == 'ACCEPTED') {
      return formattedPrice.isNotEmpty
          ? 'Đã chấp thuận đề xuất giá: $formattedPrice'
          : 'Đã chấp thuận đề xuất giá';
    } else if (status == 'COMPLETED') {
      return formattedPrice.isNotEmpty
          ? 'Đã hoàn tất đơn hàng với giá: $formattedPrice'
          : 'Đã hoàn tất đơn hàng theo giá thương lượng';
    } else if (status == 'REJECTED') {
      return formattedPrice.isNotEmpty
          ? 'Đã từ chối đề xuất giá: $formattedPrice'
          : 'Đã từ chối đề xuất giá';
    } else if (status == 'CANCELLED') {
      return 'Đề xuất giá đã bị hủy';
    } else if (status == 'EXPIRED') {
      return 'Đề xuất giá đã hết hiệu lực';
    } else if (isSellerOffer) {
      return formattedPrice.isNotEmpty
          ? 'Người bán đề xuất giá: $formattedPrice'
          : 'Người bán gửi đề xuất giá mới';
    } else {
      return formattedPrice.isNotEmpty
          ? 'Đề xuất giá mới: $formattedPrice'
          : 'Đã gửi đề xuất giá mới';
    }
  }

  if (type == 'INSPECTION_PROPOSAL') {
    final method = parsed['method']?.toString().toUpperCase();
    final methodLabel = method == 'AT_HOME' ? 'tại nhà' : 'tại trung tâm kiểm định';
    final buyerPct = _parseChatInt(parsed['buyerFeePercent']);
    final feeSplit = (parsed['feeSplit'] ?? parsed['feePayer'])
        ?.toString()
        .toUpperCase();
    final splitLabel = buyerPct != null
        ? 'Người mua $buyerPct% / Người bán ${100 - buyerPct}%'
        : (feeSplit == 'BUYER_100' || feeSplit == 'BUYER_PAYS')
        ? 'Người mua chịu 100%'
        : (feeSplit == 'SELLER_100' || feeSplit == 'SELLER_PAYS')
        ? 'Người bán chịu 100%'
        : 'Chia đôi 50/50';

    final fee = _parseChatDouble(
      parsed['estimatedFeeVnd'] ??
          parsed['totalAtCenterFee'] ??
          parsed['baseInspectionFee'],
    );
    final formattedFee = fee != null && fee > 0
        ? ' (${NumberFormat.currency(locale: 'vi_VN', symbol: 'đ', decimalDigits: 0).format(fee)})'
        : '';

    final effectiveStatus =
        (parsed['orderStatus'] ?? parsed['status'])?.toString().toUpperCase();

    if (effectiveStatus == 'ACCEPTED') {
      return 'Đã chấp thuận đề xuất kiểm định $methodLabel';
    } else if (effectiveStatus == 'REJECTED') {
      return 'Đã từ chối đề xuất kiểm định $methodLabel';
    } else if (effectiveStatus == 'CANCELLED') {
      return 'Đề xuất kiểm định đã bị hủy';
    } else if (effectiveStatus == 'COUNTERED' ||
        effectiveStatus == 'WAITING_BUYER_APPROVAL') {
      return 'Người bán đề xuất lại chia phí kiểm định';
    } else if (effectiveStatus == 'WAITING_FEE_PAYMENT') {
      return 'Đã thống nhất kiểm định • Chờ nộp phí';
    } else {
      return 'Đề xuất kiểm định $methodLabel • $splitLabel$formattedFee';
    }
  }

  if (parsed.containsKey('message') && parsed['message'] != null) {
    final msg = parsed['message'].toString().trim();
    if (msg.isNotEmpty) return msg;
  }
  if (parsed.containsKey('text') && parsed['text'] != null) {
    final txt = parsed['text'].toString().trim();
    if (txt.isNotEmpty) return txt;
  }

  return 'Thông báo hệ thống';
}

String formatChatPreview(String? rawMessage) {
  if (rawMessage == null || rawMessage.trim().isEmpty) {
    return 'Bắt đầu cuộc trò chuyện...';
  }
  final trimmed = rawMessage.trim();

  // Handle "SYSTEM: {...}" format
  if (trimmed.startsWith('SYSTEM:')) {
    final payloadStr = trimmed.length > 7 ? trimmed.substring(7).trim() : '';
    if (payloadStr.isEmpty) {
      return 'Thông báo hệ thống';
    }
    try {
      final parsed = jsonDecode(payloadStr);
      if (parsed is Map) {
        final preview = _parseSystemPayloadToPreview(parsed);
        if (preview != null) return preview;
      }
    } catch (_) {}
    return 'Thông báo hệ thống';
  }

  // Handle raw JSON format: {"type":"OFFER", ...}
  if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
    try {
      final parsed = jsonDecode(trimmed);
      if (parsed is Map) {
        final preview = _parseSystemPayloadToPreview(parsed);
        if (preview != null) return preview;
      }
    } catch (_) {}
    return 'Thông báo hệ thống';
  }

  return rawMessage;
}

class ChatRoomModel {
  final String id;
  final String postId;
  final String? postTitle;
  final String? postImageUrl;
  final String buyerId;
  final String buyerName;
  final String? buyerAvatar;
  final String sellerId;
  final String sellerName;
  final String? sellerAvatar;
  final String? lastMessage;
  final String? updatedAt;
  final double? postPrice;

  const ChatRoomModel({
    required this.id,
    required this.postId,
    this.postTitle,
    this.postImageUrl,
    this.postPrice,
    required this.buyerId,
    this.buyerName = 'Người mua',
    this.buyerAvatar,
    required this.sellerId,
    this.sellerName = 'Người bán',
    this.sellerAvatar,
    this.lastMessage,
    this.updatedAt,
  });

  String get displayLastMessage => formatChatPreview(lastMessage);

  factory ChatRoomModel.fromJson(Map<String, dynamic> json) {
    return ChatRoomModel(
      id: json['id']?.toString() ?? '',
      postId: json['postId']?.toString() ?? '',
      postTitle: json['postTitle']?.toString() ?? '',
      postImageUrl:
          json['postImageUrl']?.toString() ?? json['thumbnailUrl']?.toString(),
      postPrice: _parseChatDouble(
        json['postPrice'] ?? json['price'] ?? json['originalPrice'],
      ),
      buyerId: json['buyerId']?.toString() ?? '',
      buyerName: _nonEmptyOrDefault(json['buyerName'], 'Người mua'),
      buyerAvatar: json['buyerAvatar']?.toString(),
      sellerId: json['sellerId']?.toString() ?? '',
      sellerName: _nonEmptyOrDefault(json['sellerName'], 'Người bán'),
      sellerAvatar: json['sellerAvatar']?.toString(),
      lastMessage: json['lastMessage']?.toString(),
      updatedAt: json['updatedAt']?.toString(),
    );
  }
}

/// Keep the latest card for each proposal and omit summaries generated by older
/// buyer apps only when they immediately follow the corresponding proposal.
List<ChatMessageModel> sellerChatMessagesForDisplay(
  List<ChatMessageModel> messages,
) {
  final legacySummary = RegExp(
    r'^Mình đề xuất kiểm định (tại nhà người bán|tại Hub|tại trung tâm kiểm định) với tổng phí dự kiến .+; phương án chia phí: .+\. Mình chưa thanh toán, nhờ bạn xem và phản hồi giúp nhé\.$',
  );
  final filtered = <ChatMessageModel>[];
  final seenProposalKeys = <String>{};
  for (var index = messages.length - 1; index >= 0; index--) {
    final message = messages[index];
    if (!message.isSystem &&
        index > 0 &&
        legacySummary.hasMatch(message.messageContent.trim())) {
      final previous = messages[index - 1];
      if (previous.isInspectionProposal &&
          previous.conversationId == message.conversationId &&
          previous.senderId == message.senderId) {
        continue;
      }
    }
    if (message.isInspectionProposal) {
      final orderId = message.inspectionProposalOrderId ?? '';
      final key = orderId.isNotEmpty
          ? 'insp_$orderId'
          : 'insp_${message.sentAt}';
      if (!seenProposalKeys.add(key)) continue;
    }
    if (message.isOffer) {
      final negId = message.offerNegotiationId?.trim() ?? '';
      if (negId.isNotEmpty) {
        final key = 'offer_$negId';
        if (!seenProposalKeys.add(key)) continue;
      }
    }
    filtered.add(message);
  }
  return filtered.reversed.toList();
}

const int kNegotiationPriceStep = 1000;
const int kNegotiationMaxRejectionsPerRole = 3;

class SellerNegotiationBounds {
  final int floor;
  final int ceiling;
  final int? minRejectedSellerPrice;
  final int buyerRejectedCount;
  final int sellerRejectedCount;
  final bool isDeadlocked;
  final bool isBuyerMaxRejectionsReached;
  final bool isSellerMaxRejectionsReached;
  final bool isBothExhausted;
  final bool isNegotiationClosed;

  const SellerNegotiationBounds({
    required this.floor,
    required this.ceiling,
    this.minRejectedSellerPrice,
    required this.buyerRejectedCount,
    required this.sellerRejectedCount,
    required this.isDeadlocked,
    required this.isBuyerMaxRejectionsReached,
    required this.isSellerMaxRejectionsReached,
    required this.isBothExhausted,
    required this.isNegotiationClosed,
  });
}

SellerNegotiationBounds computeSellerNegotiationBounds(
  List<ChatMessageModel> messages,
  double? listingPrice, {
  int maxRejectionsPerRole = kNegotiationMaxRejectionsPerRole,
}) {
  int floor = 0;
  int? minRejectedSellerPrice;
  int buyerRejectedCount = 0;
  int sellerRejectedCount = 0;

  for (final msg in messages) {
    if (!msg.isOffer) continue;
    if ((msg.offerStatus ?? '').toUpperCase() != 'REJECTED') continue;
    final price = (msg.offerPrice ?? 0).round();
    if (msg.isSellerOffer) {
      sellerRejectedCount += 1;
      if (price > 0 &&
          (minRejectedSellerPrice == null || price < minRejectedSellerPrice)) {
        minRejectedSellerPrice = price;
      }
    } else {
      buyerRejectedCount += 1;
      if (price > floor) {
        floor = price;
      }
    }
  }

  final safeListingPrice = (listingPrice ?? 0).round();
  final ceiling = (minRejectedSellerPrice != null &&
          (safeListingPrice <= 0 || minRejectedSellerPrice < safeListingPrice))
      ? minRejectedSellerPrice
      : safeListingPrice;

  final isDeadlocked =
      ceiling > 0 && (ceiling - floor) <= kNegotiationPriceStep;
  final isBuyerMaxReached = buyerRejectedCount >= maxRejectionsPerRole;
  final isSellerMaxReached = sellerRejectedCount >= maxRejectionsPerRole;
  final isBothExhausted = isBuyerMaxReached && isSellerMaxReached;

  return SellerNegotiationBounds(
    floor: floor,
    ceiling: ceiling,
    minRejectedSellerPrice: minRejectedSellerPrice,
    buyerRejectedCount: buyerRejectedCount,
    sellerRejectedCount: sellerRejectedCount,
    isDeadlocked: isDeadlocked,
    isBuyerMaxRejectionsReached: isBuyerMaxReached,
    isSellerMaxRejectionsReached: isSellerMaxReached,
    isBothExhausted: isBothExhausted,
    isNegotiationClosed: isDeadlocked || isBothExhausted,
  );
}

String? validateSellerNegotiationOffer({
  required int? parsedPrice,
  required double? listingPrice,
  required SellerNegotiationBounds bounds,
  required NumberFormat currencyFormat,
}) {
  if (parsedPrice == null || parsedPrice < kNegotiationPriceStep) {
    return 'Vui lòng nhập mức giá hợp lệ (tối thiểu 1.000đ)';
  }
  if (parsedPrice % kNegotiationPriceStep != 0) {
    return 'Mức giá đề xuất phải là bội số của 1.000đ';
  }
  if (bounds.isDeadlocked || bounds.isBothExhausted) {
    return 'Thương lượng đã kết thúc do không còn khoảng giá phù hợp giữa hai bên.';
  }
  if (bounds.isSellerMaxRejectionsReached) {
    return 'Bạn đã hết số lần đề xuất giá ngược bị từ chối tối đa ($kNegotiationMaxRejectionsPerRole lần).';
  }
  if (bounds.floor > 0 && parsedPrice <= bounds.floor) {
    return 'Mức giá đề xuất phải lớn hơn mức cao nhất người mua đã bị từ chối (${currencyFormat.format(bounds.floor)})';
  }
  if (bounds.ceiling > 0 && parsedPrice >= bounds.ceiling) {
    if (bounds.minRejectedSellerPrice != null &&
        bounds.ceiling == bounds.minRejectedSellerPrice) {
      return 'Mức giá đề xuất phải thấp hơn mức thấp nhất người bán đã bị từ chối (${currencyFormat.format(bounds.ceiling)})';
    }
    return 'Mức giá đề xuất phải thấp hơn giá niêm yết (${currencyFormat.format(listingPrice ?? bounds.ceiling)})';
  }
  return null;
}

class ChatMessageModel {
  final String id;
  final String conversationId;
  final String senderId;
  final String messageContent;
  final String sentAt;

  const ChatMessageModel({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.messageContent,
    required this.sentAt,
  });

  bool get isSystem {
    final trimmed = messageContent.trim();
    if (trimmed.startsWith('SYSTEM:')) return true;
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      try {
        final parsed = jsonDecode(trimmed);
        if (parsed is Map && parsed.containsKey('type')) return true;
      } catch (_) {}
    }
    return false;
  }

  String get cleanText => formatChatPreview(messageContent);

  Map<String, dynamic>? get systemPayload {
    final trimmed = messageContent.trim();
    String jsonStr = '';
    if (trimmed.startsWith('SYSTEM:')) {
      jsonStr = trimmed.substring(7).trim();
    } else if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      jsonStr = trimmed;
    }
    if (jsonStr.isEmpty) return null;
    try {
      final parsed = jsonDecode(jsonStr);
      if (parsed is Map<String, dynamic>) return parsed;
      if (parsed is Map) return Map<String, dynamic>.from(parsed);
    } catch (_) {}
    return null;
  }

  String? get systemType => systemPayload?['type']?.toString().toUpperCase();

  bool get isOffer {
    final type = systemType;
    return type == 'OFFER' || type == 'COUNTER_OFFER';
  }

  Map<String, dynamic>? get offerPayload => isOffer ? systemPayload : null;

  double? get offerPrice {
    final payload = offerPayload;
    final raw = payload?['price'];
    if (raw is num) return raw.toDouble();
    if (raw != null) return double.tryParse(raw.toString());
    return null;
  }

  String? get offerNegotiationId {
    final payload = offerPayload;
    return payload?['negotiationId']?.toString() ?? payload?['id']?.toString();
  }

  String? get offerStatus {
    final payload = offerPayload;
    return payload?['status']?.toString().toUpperCase();
  }

  String? get offerExpiredAt =>
      offerPayload?['expiredAt']?.toString() ??
      offerPayload?['expiresAt']?.toString();

  String? get offerSenderRole {
    final payload = offerPayload;
    final raw = payload?['senderRole'] ?? payload?['proposedByRole'];
    return raw?.toString().toLowerCase();
  }

  bool get isSellerOffer =>
      offerSenderRole == 'seller' ||
      (offerNegotiationId != null &&
          (offerNegotiationId!.startsWith('seller-offer-') ||
              offerNegotiationId!.startsWith('seller-sug-'))) ||
      systemType == 'COUNTER_OFFER';

  bool get isInspectionProposal {
    return systemType == 'INSPECTION_PROPOSAL';
  }

  Map<String, dynamic>? get inspectionProposalPayload =>
      isInspectionProposal ? systemPayload : null;

  String? get inspectionProposalStatus =>
      inspectionProposalPayload?['status']?.toString().toUpperCase();

  String? get inspectionOrderStatus =>
      inspectionProposalPayload?['orderStatus']?.toString().toUpperCase();

  String get effectiveInspectionStatus =>
      inspectionOrderStatus ?? inspectionProposalStatus ?? 'PENDING';

  String? get inspectionProposalOrderId =>
      inspectionProposalPayload?['orderId']?.toString();

  String? get inspectionProposedByRole =>
      inspectionProposalPayload?['proposedByRole']?.toString().toLowerCase();

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    return ChatMessageModel(
      id:
          json['id']?.toString() ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      conversationId: json['conversationId']?.toString() ?? '',
      senderId: json['senderId']?.toString() ?? '',
      messageContent: json['messageContent']?.toString() ?? '',
      sentAt: json['sentAt']?.toString() ?? DateTime.now().toIso8601String(),
    );
  }
}
