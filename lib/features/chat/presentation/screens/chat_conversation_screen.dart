import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/auth_providers.dart';
import '../../../negotiations/presentation/negotiation_providers.dart';
import '../../domain/chat_models.dart';
import '../chat_providers.dart';

class ChatConversationScreen extends ConsumerStatefulWidget {
  final String roomId;
  final ChatRoomModel? room;

  const ChatConversationScreen({super.key, required this.roomId, this.room});

  @override
  ConsumerState<ChatConversationScreen> createState() =>
      _ChatConversationScreenState();
}

class _ChatConversationScreenState
    extends ConsumerState<ChatConversationScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final Set<String> _actingOfferIds = <String>{};
  bool _isSending = false;
  bool _isSendingOffer = false;
  int _lastMessageCount = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      if (widget.room == null &&
          ref.read(chatRoomsNotifierProvider).rooms.isEmpty) {
        ref.read(chatRoomsNotifierProvider.notifier).fetchRooms();
      }
      await ref
          .read(chatMessagesNotifierProvider.notifier)
          .fetchMessages(widget.roomId);
      if (mounted) {
        ref
            .read(chatRoomsNotifierProvider.notifier)
            .markRoomRead(widget.roomId);
      }
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _handleSendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending) return;

    setState(() => _isSending = true);
    _messageController.clear();

    final success = await ref
        .read(chatMessagesNotifierProvider.notifier)
        .sendMessage(widget.roomId, text);

    if (!mounted) return;
    setState(() => _isSending = false);

    if (success) {
      ref.read(chatRoomsNotifierProvider.notifier).markRoomRead(widget.roomId);
      _scrollToBottom();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể gửi tin nhắn. Vui lòng thử lại.'),
        ),
      );
    }
  }

  ChatRoomModel? _resolveRoom(ChatRoomsState roomsState) {
    if (widget.room != null) return widget.room;
    for (final r in roomsState.rooms) {
      if (r.id == widget.roomId) return r;
    }
    return null;
  }

  Future<void> _handleAcceptOffer(String negotiationId) async {
    if (negotiationId.isEmpty || _actingOfferIds.contains(negotiationId)) return;
    setState(() => _actingOfferIds.add(negotiationId));
    final ok = await ref
        .read(sellerNegotiationsNotifierProvider.notifier)
        .acceptNegotiation(negotiationId);
    if (!mounted) return;
    setState(() => _actingOfferIds.remove(negotiationId));
    if (ok) {
      await ref
          .read(chatMessagesNotifierProvider.notifier)
          .fetchMessages(widget.roomId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã chấp thuận đề xuất giá của người mua.')),
      );
    } else {
      final err = ref.read(sellerNegotiationsNotifierProvider).actionErrorMessage;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            err != null && err.isNotEmpty
                ? err
                : 'Không thể chấp thuận đề xuất giá. Vui lòng thử lại.',
          ),
        ),
      );
    }
  }

  Future<void> _handleRejectOffer(String negotiationId) async {
    if (negotiationId.isEmpty || _actingOfferIds.contains(negotiationId)) return;
    setState(() => _actingOfferIds.add(negotiationId));
    final ok = await ref
        .read(sellerNegotiationsNotifierProvider.notifier)
        .rejectNegotiation(negotiationId);
    if (!mounted) return;
    setState(() => _actingOfferIds.remove(negotiationId));
    if (ok) {
      await ref
          .read(chatMessagesNotifierProvider.notifier)
          .fetchMessages(widget.roomId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Đã từ chối đề xuất. Bạn có thể bấm "Đề xuất giá" để gửi mức giá mong muốn.',
          ),
        ),
      );
    } else {
      final err = ref.read(sellerNegotiationsNotifierProvider).actionErrorMessage;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            err != null && err.isNotEmpty
                ? err
                : 'Không thể từ chối đề xuất giá. Vui lòng thử lại.',
          ),
        ),
      );
    }
  }

  Future<void> _handleCancelSellerOffer({
    required String negotiationId,
    required double price,
  }) async {
    if (negotiationId.isEmpty || _actingOfferIds.contains(negotiationId)) return;
    setState(() => _actingOfferIds.add(negotiationId));

    final isLegacySynthetic =
        negotiationId.startsWith('seller-offer-') ||
        negotiationId.startsWith('seller-sug-');

    if (!isLegacySynthetic) {
      final ok = await ref
          .read(sellerNegotiationsNotifierProvider.notifier)
          .cancelNegotiation(negotiationId);
      if (!mounted) return;
      setState(() => _actingOfferIds.remove(negotiationId));
      if (ok) {
        await ref
            .read(chatMessagesNotifierProvider.notifier)
            .fetchMessages(widget.roomId);
        if (!mounted) return;
        ref
            .read(chatRoomsNotifierProvider.notifier)
            .markRoomRead(widget.roomId);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã hủy đề xuất giá của bạn.')),
        );
      } else {
        final err = ref
            .read(sellerNegotiationsNotifierProvider)
            .actionErrorMessage;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              err != null && err.isNotEmpty
                  ? err
                  : 'Không thể hủy đề xuất giá. Vui lòng thử lại.',
            ),
          ),
        );
      }
      return;
    }

    final payload = jsonEncode({
      'type': 'OFFER',
      'status': 'CANCELLED',
      'price': price.round(),
      'negotiationId': negotiationId,
      'senderRole': 'seller',
    });
    final ok = await ref
        .read(chatMessagesNotifierProvider.notifier)
        .sendMessage(widget.roomId, 'SYSTEM: $payload');
    if (!mounted) return;
    setState(() => _actingOfferIds.remove(negotiationId));
    if (ok) {
      ref.read(chatRoomsNotifierProvider.notifier).markRoomRead(widget.roomId);
      _scrollToBottom();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã hủy đề xuất giá của bạn.')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể hủy đề xuất giá. Vui lòng thử lại.'),
        ),
      );
    }
  }

  Future<void> _showSellerCounterOfferDialog(
    ChatRoomModel? room,
    SellerNegotiationBounds bounds,
  ) async {
    if (_isSendingOffer) return;
    if (room == null || room.postId.isEmpty || room.buyerId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Không đủ thông tin sản phẩm hoặc người mua để gửi đề xuất giá.',
          ),
        ),
      );
      return;
    }
    final confirmedPrice = await showDialog<int>(
      context: context,
      builder: (_) => _SellerCounterOfferDialog(
        postPrice: room.postPrice,
        bounds: bounds,
      ),
    );
    if (confirmedPrice == null || !mounted) return;

    setState(() => _isSendingOffer = true);
    final ok = await ref
        .read(sellerNegotiationsNotifierProvider.notifier)
        .createSellerCounterOffer(
          postId: room.postId,
          buyerId: room.buyerId,
          offeredPrice: confirmedPrice.toDouble(),
        );
    if (!mounted) return;
    setState(() => _isSendingOffer = false);

    if (ok) {
      await ref
          .read(chatMessagesNotifierProvider.notifier)
          .fetchMessages(widget.roomId);
      if (!mounted) return;
      ref.read(chatRoomsNotifierProvider.notifier).markRoomRead(widget.roomId);
      _scrollToBottom();
    } else {
      final err = ref
          .read(sellerNegotiationsNotifierProvider)
          .actionErrorMessage;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            err != null && err.isNotEmpty
                ? err
                : 'Không thể gửi đề xuất giá. Vui lòng thử lại.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final messagesState = ref.watch(chatMessagesNotifierProvider);
    final roomsState = ref.watch(chatRoomsNotifierProvider);
    final currentUserId = ref.watch(
      authNotifierProvider.select((s) => s.user?.id),
    );
    final resolvedRoom = _resolveRoom(roomsState);
    final partnerName = resolvePartnerName(
      room: resolvedRoom,
      currentUserId: currentUserId,
    );
    final partnerAvatar = resolvePartnerAvatar(
      room: resolvedRoom,
      currentUserId: currentUserId,
    );
    final isSeller = isSellerInRoom(
      currentUserId: currentUserId,
      room: resolvedRoom,
    );
    final displayMessages = sellerChatMessagesForDisplay(messagesState.messages);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.primary.withValues(alpha: 0.15),
              foregroundImage: partnerAvatar != null
                  ? NetworkImage(partnerAvatar)
                  : null,
              onForegroundImageError: partnerAvatar != null ? (_, _) {} : null,
              child: Text(
                partnerName.isNotEmpty ? partnerName[0].toUpperCase() : 'U',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    partnerName,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    (resolvedRoom?.postTitle ?? '').trim().isNotEmpty
                        ? resolvedRoom!.postTitle!.trim()
                        : (isSeller
                              ? 'Người mua SecondLife'
                              : 'Người bán SecondLife'),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref
                .read(chatMessagesNotifierProvider.notifier)
                .fetchMessages(widget.roomId),
          ),
        ],
      ),
      body: Column(
        children: [
          if (resolvedRoom != null &&
              (resolvedRoom.postTitle ?? '').trim().isNotEmpty)
            _buildProductBanner(resolvedRoom),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              border: Border(
                bottom: BorderSide(color: Colors.amber.shade200),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  size: 15,
                  color: Colors.amber.shade900,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Không chia sẻ SĐT/STK hoặc giao dịch ngoài sàn. Chốt đơn qua Ví Escrow SecondLife để được bảo vệ.',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.amber.shade900,
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _buildMessagesList(
              messagesState,
              displayMessages,
              resolvedRoom,
              currentUserId,
            ),
          ),
          _buildInputBar(displayMessages, resolvedRoom, currentUserId),
        ],
      ),
    );
  }

  Widget _buildMessagesList(
    ChatMessagesState messagesState,
    List<ChatMessageModel> displayMessages,
    ChatRoomModel? resolvedRoom,
    String? currentUserId,
  ) {
    if (messagesState.isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (messagesState.errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 40, color: AppColors.error),
              const SizedBox(height: 10),
              Text(
                'Lỗi tải tin nhắn: ${messagesState.errorMessage}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => ref
                    .read(chatMessagesNotifierProvider.notifier)
                    .fetchMessages(widget.roomId),
                icon: const Icon(Icons.refresh),
                label: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      );
    }

    final messages = messagesState.messages;
    if (messages.length > _lastMessageCount) {
      _lastMessageCount = messages.length;
      _scrollToBottom();
    } else if (messages.length < _lastMessageCount) {
      _lastMessageCount = messages.length;
    }

    if (messages.isEmpty) {
      return const Center(
        child: Text(
          'Chưa có tin nhắn nào. Hãy gửi lời chào đến người mua!',
          style: TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: displayMessages.length,
      itemBuilder: (context, index) {
        final msg = displayMessages[index];
        return _buildMessageItem(msg, resolvedRoom, currentUserId);
      },
    );
  }

  Widget _buildProductBanner(ChatRoomModel room) {
    final currencyFormat = NumberFormat.currency(
      locale: 'vi_VN',
      symbol: 'đ',
      decimalDigits: 0,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: room.postImageUrl != null && room.postImageUrl!.isNotEmpty
                ? Image.network(
                    room.postImageUrl!,
                    width: 38,
                    height: 38,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        _buildPlaceholderSquare(),
                  )
                : _buildPlaceholderSquare(),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  room.postTitle ?? '',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (room.postPrice != null && room.postPrice! > 0)
                  Text(
                    currencyFormat.format(room.postPrice),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
              ],
            ),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: Size.zero,
            ),
            icon: const Icon(
              Icons.handshake_outlined,
              size: 16,
              color: AppColors.primary,
            ),
            label: const Text(
              'Xem Trả Giá',
              style: TextStyle(fontSize: 12, color: AppColors.primary),
            ),
            onPressed: () => context.push('/negotiations'),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaceholderSquare() {
    return Container(
      width: 38,
      height: 38,
      color: AppColors.divider,
      child: const Icon(
        Icons.kitchen_outlined,
        size: 20,
        color: AppColors.textMuted,
      ),
    );
  }

  Widget _buildMessageItem(
    ChatMessageModel msg,
    ChatRoomModel? resolvedRoom,
    String? currentUserId,
  ) {
    if (msg.isSystem) {
      if (msg.isInspectionProposal) {
        return _buildInspectionProposalBubble(msg, resolvedRoom, currentUserId);
      }
      if (msg.isOffer) {
        return _buildSystemOfferBubble(msg, resolvedRoom, currentUserId);
      }
      return _buildGenericSystemBubble(msg);
    }

    final isMe = isOwnChatMessage(
      message: msg,
      currentUserId: currentUserId,
      room: resolvedRoom,
    );

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isMe ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft: Radius.circular(isMe ? 14 : 2),
            bottomRight: Radius.circular(isMe ? 2 : 14),
          ),
          border: isMe ? null : Border.all(color: AppColors.divider),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: isMe
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Text(
              msg.messageContent,
              style: TextStyle(
                color: isMe ? Colors.white : AppColors.textPrimary,
                fontSize: 14,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _formatMessageTime(msg.sentAt),
              style: TextStyle(
                color: isMe
                    ? Colors.white.withValues(alpha: 0.7)
                    : AppColors.textMuted,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInspectionProposalBubble(
    ChatMessageModel msg,
    ChatRoomModel? resolvedRoom,
    String? currentUserId,
  ) {
    final payload = msg.inspectionProposalPayload ?? {};
    final status = msg.effectiveInspectionStatus;
    final proposedByRole = msg.inspectionProposedByRole;
    final isSeller = isSellerInRoom(
      currentUserId: currentUserId,
      room: resolvedRoom,
    );
    final orderId = payload['orderId']?.toString() ?? '';
    final method = payload['method']?.toString() ?? 'AT_CENTER';
    final isAtHome = method.toUpperCase() == 'AT_HOME';
    final feeSplit =
        (payload['feeSplit'] ?? payload['feePayer'])
            ?.toString()
            .toUpperCase() ??
        'BUYER_100';
    final rawTotalFee =
        payload['estimatedFeeVnd'] ??
        payload['totalAtCenterFee'] ??
        payload['baseInspectionFee'];
    final totalFee = rawTotalFee is num
        ? rawTotalFee.toDouble()
        : (double.tryParse(rawTotalFee?.toString() ?? '') ?? 0.0);
    final sellerFeeShare = (payload['sellerFeeShare'] as num?)?.toDouble();
    final centerName = payload['centerName']?.toString();

    final isAccepted = status == 'ACCEPTED';
    final isRejected = status == 'REJECTED';
    final isCancelled = status == 'CANCELLED';
    final isWaitingFeePayment = status == 'WAITING_FEE_PAYMENT';
    final isWaitingBuyer =
        status == 'WAITING_BUYER_APPROVAL' ||
        status == 'COUNTERED' ||
        (status == 'PENDING' && proposedByRole == 'seller');
    final isWaitingSeller =
        status == 'WAITING_SELLER_APPROVAL' ||
        (status == 'PENDING' && proposedByRole != 'seller');
    final isMyTurn =
        (isSeller && isWaitingSeller) || (!isSeller && isWaitingBuyer);

    final Color bgColor;
    final Color borderColor;
    final Color accentColor;
    final String statusLabel;
    final Color statusTextColor;
    final Color statusBgColor;

    if (isAccepted) {
      bgColor = const Color(0xFFF0FDF4);
      borderColor = const Color(0xFFBBF7D0);
      accentColor = const Color(0xFF16A34A);
      statusLabel = 'Đã chấp thuận';
      statusTextColor = const Color(0xFF15803D);
      statusBgColor = const Color(0xFFDCFCE7);
    } else if (isRejected) {
      bgColor = const Color(0xFFFFF1F2);
      borderColor = const Color(0xFFFECDD3);
      accentColor = const Color(0xFFE11D48);
      statusLabel = 'Đã từ chối';
      statusTextColor = const Color(0xFFBE123C);
      statusBgColor = const Color(0xFFFFE4E6);
    } else if (isCancelled) {
      bgColor = const Color(0xFFF9FAFB);
      borderColor = const Color(0xFFE5E7EB);
      accentColor = AppColors.textMuted;
      statusLabel = 'Đã hủy';
      statusTextColor = AppColors.textSecondary;
      statusBgColor = const Color(0xFFF3F4F6);
    } else if (isWaitingFeePayment) {
      bgColor = const Color(0xFFF0F9FF);
      borderColor = const Color(0xFFBAE6FD);
      accentColor = const Color(0xFF0284C7);
      statusLabel = 'Chờ nộp phí kiểm định';
      statusTextColor = const Color(0xFF0369A1);
      statusBgColor = const Color(0xFFE0F2FE);
    } else if (isWaitingBuyer) {
      bgColor = isMyTurn ? const Color(0xFFFFF7ED) : const Color(0xFFEFF6FF);
      borderColor = isMyTurn ? const Color(0xFFFED7AA) : const Color(0xFFBFDBFE);
      accentColor = isMyTurn ? const Color(0xFFEA580C) : const Color(0xFF2563EB);
      statusLabel = isMyTurn ? 'Chờ bạn phản hồi' : 'Chờ người mua phản hồi';
      statusTextColor =
          isMyTurn ? const Color(0xFF9A3412) : const Color(0xFF1D4ED8);
      statusBgColor =
          isMyTurn ? const Color(0xFFFFEDD5) : const Color(0xFFDBEAFE);
    } else {
      bgColor = isMyTurn ? const Color(0xFFFFF7ED) : const Color(0xFFEFF6FF);
      borderColor = isMyTurn ? const Color(0xFFFED7AA) : const Color(0xFFBFDBFE);
      accentColor = isMyTurn ? const Color(0xFFEA580C) : const Color(0xFF2563EB);
      statusLabel = isMyTurn ? 'Chờ bạn phản hồi' : 'Chờ người bán phản hồi';
      statusTextColor =
          isMyTurn ? const Color(0xFF9A3412) : const Color(0xFF1D4ED8);
      statusBgColor =
          isMyTurn ? const Color(0xFFFFEDD5) : const Color(0xFFDBEAFE);
    }

    final buyerPct = (payload['buyerFeePercent'] as num?)?.toInt();
    final feeSplitText = buyerPct != null
        ? 'Người mua $buyerPct% / Người bán ${100 - buyerPct}%'
        : (feeSplit == 'BUYER_100' || feeSplit == 'BUYER_PAYS')
        ? 'Người mua chịu 100%'
        : (feeSplit == 'SELLER_100' || feeSplit == 'SELLER_PAYS')
        ? 'Người bán chịu 100%'
        : 'Hai bên chia đôi 50/50';

    final currencyFormat = NumberFormat.currency(
      locale: 'vi_VN',
      symbol: 'đ',
      decimalDigits: 0,
    );

    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.90,
        ),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bgColor,
          border: Border.all(color: borderColor, width: 1.2),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.verified_outlined,
                    color: accentColor,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ĐỀ XUẤT KIỂM ĐỊNH SẢN PHẨM',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: accentColor,
                          letterSpacing: 0.2,
                        ),
                      ),
                      if (orderId.isNotEmpty)
                        Text(
                          'Mã đơn: #${orderId.length > 8 ? orderId.substring(0, 8) : orderId}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: statusBgColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                      color: statusTextColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: borderColor.withValues(alpha: 0.6)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(
                        isAtHome
                            ? Icons.home_outlined
                            : Icons.storefront_outlined,
                        size: 15,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'Hình thức: ',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          isAtHome
                              ? 'Kỹ thuật viên kiểm định tại nhà'
                              : 'Tại trung tâm kiểm định (${centerName ?? 'Trung tâm SecondLife'})',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.pie_chart_outline_rounded,
                        size: 15,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'Phân chia phí: ',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          feeSplitText,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (totalFee > 0) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.payments_outlined,
                          size: 15,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'Tổng phí dự kiến: ',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            currencyFormat.format(totalFee),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: accentColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (sellerFeeShare != null && sellerFeeShare > 0) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const SizedBox(width: 21),
                        const Text(
                          'Phần bạn cần trả: ',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            currencyFormat.format(sellerFeeShare),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFC2410C),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: accentColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                icon: const Icon(Icons.assignment_outlined, size: 16),
                label: Text(
                  isMyTurn
                      ? 'Xem & Phản Hồi Đề Xuất'
                      : 'Xem Chi Tiết Đơn Kiểm Định',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onPressed: orderId.isEmpty
                    ? null
                    : () async {
                        await context.push(
                          '/orders/inspection/${Uri.encodeComponent(orderId)}',
                        );
                        if (!mounted) return;
                        ref
                            .read(chatMessagesNotifierProvider.notifier)
                            .fetchMessages(widget.roomId);
                      },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSystemOfferBubble(
    ChatMessageModel msg,
    ChatRoomModel? resolvedRoom,
    String? currentUserId,
  ) {
    final price = msg.offerPrice;
    final status = msg.offerStatus ?? 'PENDING';
    final negId = msg.offerNegotiationId ?? '';
    final isSellerOffer = msg.isSellerOffer;
    final isSeller = isSellerInRoom(
      currentUserId: currentUserId,
      room: resolvedRoom,
    );
    final isProposerMe = isSellerOffer ? isSeller : !isSeller;
    final isRecipientMe = isSellerOffer ? !isSeller : isSeller;
    final isActing = negId.isNotEmpty && _actingOfferIds.contains(negId);

    final rawExpiredAt = msg.offerExpiredAt;
    final expiredAtLocal = rawExpiredAt != null && rawExpiredAt.isNotEmpty
        ? DateTime.tryParse(rawExpiredAt)?.toLocal()
        : null;

    final isAccepted = status == 'ACCEPTED';
    final isCompleted = status == 'COMPLETED';
    final isRejected = status == 'REJECTED';
    final isCancelled = status == 'CANCELLED';
    final isExpired =
        status == 'EXPIRED' ||
        (status == 'PENDING' &&
            expiredAtLocal != null &&
            DateTime.now().isAfter(expiredAtLocal));
    final isPending =
        !isAccepted && !isCompleted && !isRejected && !isCancelled && !isExpired;

    final Color bgColor;
    final Color borderColor;
    final Color accentColor;
    final Color titleColor;
    final IconData headerIcon;
    final String headerTitle;

    if (isAccepted || isCompleted) {
      bgColor = const Color(0xFFF0FDF4);
      borderColor = const Color(0xFFBBF7D0);
      accentColor = const Color(0xFF16A34A);
      titleColor = const Color(0xFF166534);
      headerIcon = isCompleted
          ? Icons.verified_outlined
          : Icons.check_circle_outline_rounded;
      headerTitle = isCompleted
          ? 'ĐƠN HÀNG ĐÃ HOÀN TẤT THEO GIÁ THƯƠNG LƯỢNG'
          : 'ĐỀ XUẤT GIÁ ĐÃ ĐƯỢC CHẤP NHẬN';
    } else if (isRejected) {
      bgColor = const Color(0xFFFFF1F2);
      borderColor = const Color(0xFFFECDD3);
      accentColor = const Color(0xFFE11D48);
      titleColor = const Color(0xFF9F1239);
      headerIcon = Icons.cancel_outlined;
      headerTitle = 'ĐỀ XUẤT GIÁ ĐÃ BỊ TỪ CHỐI';
    } else if (isCancelled || isExpired) {
      bgColor = const Color(0xFFF8FAFC);
      borderColor = const Color(0xFFE2E8F0);
      accentColor = const Color(0xFF64748B);
      titleColor = const Color(0xFF475569);
      headerIcon = isCancelled ? Icons.block_rounded : Icons.schedule_rounded;
      headerTitle = isCancelled
          ? 'ĐỀ XUẤT GIÁ ĐÃ BỊ HỦY'
          : 'ĐỀ XUẤT GIÁ ĐÃ HẾT HẠN';
    } else {
      bgColor = const Color(0xFFFFFBEB);
      borderColor = const Color(0xFFFDE68A);
      accentColor = const Color(0xFFD97706);
      titleColor = const Color(0xFF92400E);
      headerIcon = Icons.local_offer_outlined;
      if (isSellerOffer) {
        headerTitle = isProposerMe
            ? 'BẠN ĐỀ XUẤT MỨC GIÁ MỚI'
            : 'NGƯỜI BÁN ĐỀ XUẤT MỨC GIÁ MỚI';
      } else {
        headerTitle = isRecipientMe
            ? 'NGƯỜI MUA ĐỀ XUẤT TRẢ GIÁ'
            : 'ĐỀ XUẤT THƯƠNG LƯỢNG GIÁ MỚI';
      }
    }

    final currencyFormat = NumberFormat.currency(
      locale: 'vi_VN',
      symbol: 'đ',
      decimalDigits: 0,
    );
    final originalPrice = resolvedRoom?.postPrice;
    final savings =
        (price != null && originalPrice != null && originalPrice > price)
        ? originalPrice - price
        : null;

    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.90,
        ),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bgColor,
          border: Border.all(color: borderColor, width: 1.2),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(headerIcon, color: accentColor, size: 17),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    headerTitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: titleColor,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ],
            ),
            if (price != null) ...[
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    currencyFormat.format(price),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: titleColor,
                    ),
                  ),
                  if (originalPrice != null && originalPrice > price)
                    Text(
                      currencyFormat.format(originalPrice),
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textMuted,
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                ],
              ),
              if (savings != null && savings > 0) ...[
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Giảm ${currencyFormat.format(savings)} so với giá niêm yết',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF15803D),
                    ),
                  ),
                ),
              ],
            ] else ...[
              const SizedBox(height: 6),
              Text(
                msg.cleanText,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: titleColor,
                ),
              ),
            ],
            if ((isPending || isAccepted) && expiredAtLocal != null) ...[
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    size: 13,
                    color: titleColor.withValues(alpha: 0.75),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Hiệu lực đến ${DateFormat('HH:mm dd/MM').format(expiredAtLocal)}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: titleColor.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            if (isPending && isRecipientMe && !isSellerOffer) ...[
              if (negId.isNotEmpty)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFBE123C),
                          side: const BorderSide(color: Color(0xFFFDA4AF)),
                          backgroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: isActing
                            ? null
                            : () => _handleRejectOffer(negId),
                        icon: isActing
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.close_rounded, size: 16),
                        label: const Text(
                          'Từ chối',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF16A34A),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: isActing
                            ? null
                            : () => _handleAcceptOffer(negId),
                        icon: isActing
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.check_rounded, size: 16),
                        label: const Text(
                          'Chấp nhận',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              else
                InkWell(
                  onTap: () => context.push('/negotiations'),
                  child: const Text(
                    'Xem trong danh sách trả giá',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.primary,
                      decoration: TextDecoration.underline,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ] else if (isPending && isProposerMe && isSellerOffer) ...[
              const Text(
                'Đề xuất giá đã gửi tới người mua, đang chờ phản hồi...',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                  height: 1.3,
                ),
              ),
              if (negId.isNotEmpty && price != null) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFBE123C),
                    side: const BorderSide(color: Color(0xFFFDA4AF)),
                    backgroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: isActing
                      ? null
                      : () => _handleCancelSellerOffer(
                          negotiationId: negId,
                          price: price,
                        ),
                  icon: isActing
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.close_rounded, size: 16),
                  label: const Text(
                    'Hủy đề xuất',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ] else if (isPending) ...[
              Text(
                isProposerMe
                    ? 'Đề xuất đã được gửi, đang chờ đối phương phản hồi...'
                    : 'Đề xuất giá đang chờ phản hồi...',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ] else if (isAccepted) ...[
              const Text(
                'Sản phẩm vẫn mở bán trên sàn cho đến khi người mua thanh toán hoặc đóng phí kiểm định vào Escrow.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF166534),
                  height: 1.3,
                ),
              ),
            ] else if (isRejected && isSeller) ...[
              const Text(
                'Bạn có thể bấm "Đề xuất giá" bên dưới để gửi mức giá mong muốn cho người mua.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF9F1239),
                  height: 1.3,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildGenericSystemBubble(ChatMessageModel msg) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.85,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFF3F4F6),
          border: Border.all(color: const Color(0xFFE5E7EB)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          msg.cleanText,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          softWrap: true,
        ),
      ),
    );
  }

  Widget _buildInputBar(
    List<ChatMessageModel> displayMessages,
    ChatRoomModel? resolvedRoom,
    String? currentUserId,
  ) {
    final isSeller = isSellerInRoom(
      currentUserId: currentUserId,
      room: resolvedRoom,
    );
    final hasPendingOffer = displayMessages.any((m) {
      if (!m.isOffer) return false;
      final status = m.offerStatus;
      if (status != null && status != 'PENDING') return false;
      final rawExp = m.offerExpiredAt;
      final exp = rawExp != null ? DateTime.tryParse(rawExp)?.toLocal() : null;
      if (exp != null && DateTime.now().isAfter(exp)) return false;
      return true;
    });
    final hasAcceptedOrCompletedOffer = displayMessages.any(
      (m) =>
          m.isOffer &&
          (m.offerStatus == 'ACCEPTED' || m.offerStatus == 'COMPLETED'),
    );
    final hasBuyerRequestedNegotiation = displayMessages.any(
      (m) => m.isOffer && !m.isSellerOffer,
    );
    final negotiationBounds = computeSellerNegotiationBounds(
      displayMessages,
      resolvedRoom?.postPrice,
    );
    final canProposeSellerOffer =
        isSeller &&
        !hasPendingOffer &&
        !hasAcceptedOrCompletedOffer &&
        hasBuyerRequestedNegotiation &&
        !negotiationBounds.isNegotiationClosed &&
        !negotiationBounds.isSellerMaxRejectionsReached;

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.divider)),
        ),
        child: Row(
          children: [
            if (canProposeSellerOffer) ...[
              Tooltip(
                message: 'Đề xuất mức giá mới',
                child: InkWell(
                  onTap: _isSendingOffer
                      ? null
                      : () => _showSellerCounterOfferDialog(
                            resolvedRoom,
                            negotiationBounds,
                          ),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF7ED),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFFED7AA)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_isSendingOffer)
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.primary,
                            ),
                          )
                        else
                          const Icon(
                            Icons.local_offer_outlined,
                            size: 16,
                            color: Color(0xFFEA580C),
                          ),
                        const SizedBox(width: 4),
                        const Text(
                          'Đề xuất giá',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF9A3412),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(24),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _messageController,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _handleSendMessage(),
                  decoration: const InputDecoration(
                    hintText: 'Nhập tin nhắn trả lời...',
                    hintStyle: TextStyle(
                      fontSize: 14,
                      color: AppColors.textMuted,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: _isSending
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                    )
                  : const Icon(Icons.send_rounded, color: AppColors.primary),
              onPressed: _handleSendMessage,
            ),
          ],
        ),
      ),
    );
  }

  String _formatMessageTime(String raw) {
    try {
      final date = DateTime.parse(raw).toLocal();
      return DateFormat('HH:mm').format(date);
    } catch (_) {
      return '';
    }
  }
}

class _SellerCounterOfferDialog extends StatefulWidget {
  final double? postPrice;
  final SellerNegotiationBounds bounds;

  const _SellerCounterOfferDialog({
    this.postPrice,
    required this.bounds,
  });

  @override
  State<_SellerCounterOfferDialog> createState() =>
      _SellerCounterOfferDialogState();
}

class _SellerCounterOfferDialogState extends State<_SellerCounterOfferDialog> {
  final _priceController = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _priceController.dispose();
    super.dispose();
  }

  void _submit() {
    final currencyFormat = NumberFormat.currency(
      locale: 'vi_VN',
      symbol: 'đ',
      decimalDigits: 0,
    );
    final parsed = int.tryParse(_priceController.text.trim());
    final error = validateSellerNegotiationOffer(
      parsedPrice: parsed,
      listingPrice: widget.postPrice,
      bounds: widget.bounds,
      currencyFormat: currencyFormat,
    );
    if (error != null) {
      setState(() => _errorText = error);
      return;
    }
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(
      locale: 'vi_VN',
      symbol: 'đ',
      decimalDigits: 0,
    );
    final bounds = widget.bounds;
    return AlertDialog(
      title: const Row(
        children: [
          Icon(
            Icons.local_offer_outlined,
            color: AppColors.primary,
            size: 20,
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Đề xuất mức giá mới',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.postPrice != null && widget.postPrice! > 0) ...[
              Text(
                'Giá niêm yết: ${currencyFormat.format(widget.postPrice)}',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
            ],
            if (bounds.floor > 0 || bounds.minRejectedSellerPrice != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFED7AA)),
                ),
                child: Text(
                  bounds.floor > 0 && bounds.ceiling > 0
                      ? 'Khoảng hợp lệ: lớn hơn ${currencyFormat.format(bounds.floor)} và nhỏ hơn ${currencyFormat.format(bounds.ceiling)} (bội số 1.000đ).'
                      : bounds.ceiling > 0
                          ? 'Khoảng hợp lệ: nhỏ hơn ${currencyFormat.format(bounds.ceiling)} (bội số 1.000đ).'
                          : 'Mức giá phải là bội số của 1.000đ.',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF9A3412),
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _priceController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Mức giá đề xuất (VNĐ)',
                hintText: 'Ví dụ: 5000000',
                suffixText: 'đ',
                errorText: _errorText,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onChanged: (_) {
                if (_errorText != null) {
                  setState(() => _errorText = null);
                }
              },
            ),
            const SizedBox(height: 8),
            const Text(
              'Mức giá này sẽ được gửi vào khung chat để người mua xem và chấp nhận hoặc từ chối.',
              style: TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            FocusScope.of(context).unfocus();
            Navigator.of(context).pop();
          },
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          onPressed: _submit,
          child: const Text('Gửi đề xuất'),
        ),
      ],
    );
  }
}
