import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/auth_providers.dart';
import '../../domain/chat_models.dart';
import '../chat_providers.dart';

class ChatInboxScreen extends ConsumerStatefulWidget {
  const ChatInboxScreen({super.key});

  @override
  ConsumerState<ChatInboxScreen> createState() => _ChatInboxScreenState();
}

class _ChatInboxScreenState extends ConsumerState<ChatInboxScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(chatRoomsNotifierProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Tin Nhắn & Đàm Phán',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.handshake_outlined, color: AppColors.primary),
            tooltip: 'Yêu cầu trả giá',
            onPressed: () => context.push('/negotiations'),
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.read(chatRoomsNotifierProvider.notifier).fetchRooms(),
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _searchQuery = value),
              decoration: InputDecoration(
                hintText: 'Tìm theo tên người mua hoặc sản phẩm...',
                hintStyle: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.textMuted),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: Colors.white,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
          ),
          // Banner directing to Negotiations
          InkWell(
            onTap: () => context.push('/negotiations'),
            child: Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFF3E0), Color(0xFFFFE0B2)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFFCC80)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.local_offer_outlined, color: Color(0xFFE65100), size: 24),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Yêu Cầu Thương Lượng Giá',
                          style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFE65100), fontSize: 13),
                        ),
                        Text(
                          'Xem danh sách khách hàng đang đề xuất mặc cả sản phẩm',
                          style: TextStyle(fontSize: 11, color: Color(0xFF795548)),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: Color(0xFFE65100)),
                ],
              ),
            ),
          ),
          Expanded(
            child: _buildInboxContent(chatState),
          ),
        ],
      ),
    );
  }

  Widget _buildInboxContent(ChatRoomsState chatState) {
    if (chatState.isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }

    if (chatState.errorMessage != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: AppColors.error),
            const SizedBox(height: 12),
            Text('Lỗi: ${chatState.errorMessage}', style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => ref.read(chatRoomsNotifierProvider.notifier).fetchRooms(),
              child: const Text('Thử lại'),
            ),
          ],
        ),
      );
    }

    final currentUserId = ref.watch(
      authNotifierProvider.select((s) => s.user?.id),
    );
    final query = _searchQuery.trim().toLowerCase();
    final filteredRooms = query.isEmpty
        ? chatState.rooms
        : chatState.rooms.where((room) {
            final partnerName = resolvePartnerName(
              room: room,
              currentUserId: currentUserId,
            );
            return partnerName.toLowerCase().contains(query) ||
                (room.postTitle ?? '').toLowerCase().contains(query) ||
                room.displayLastMessage.toLowerCase().contains(query);
          }).toList();

    if (filteredRooms.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.chat_bubble_outline_rounded,
                size: 64, color: AppColors.textMuted.withValues(alpha: 0.5)),
            const SizedBox(height: 12),
            Text(
              query.isEmpty
                  ? 'Chưa có tin nhắn nào'
                  : 'Không tìm thấy cuộc trò chuyện phù hợp',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              query.isEmpty
                  ? 'Khi khách hàng hỏi mua sản phẩm, cuộc trò chuyện sẽ hiện ở đây'
                  : 'Thử tìm bằng tên khách hàng hoặc từ khóa khác',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => ref.read(chatRoomsNotifierProvider.notifier).fetchRooms(),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        itemCount: filteredRooms.length,
        separatorBuilder: (context, index) => const Divider(height: 1, indent: 68),
        itemBuilder: (context, index) {
          final room = filteredRooms[index];
          return _buildRoomTile(
            context,
            room,
            currentUserId: currentUserId,
            isUnread: chatState.isUnread(room),
          );
        },
      ),
    );
  }

  Widget _buildRoomTile(
    BuildContext context,
    ChatRoomModel room, {
    required String? currentUserId,
    required bool isUnread,
  }) {
    final partnerName = resolvePartnerName(
      room: room,
      currentUserId: currentUserId,
    );
    final partnerAvatar = resolvePartnerAvatar(
      room: room,
      currentUserId: currentUserId,
    );
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      onTap: () {
        ref.read(chatRoomsNotifierProvider.notifier).markRoomRead(room.id);
        context.push('/chats/${room.id}', extra: room);
      },
      leading: Stack(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: AppColors.primary.withValues(alpha: 0.12),
            foregroundImage: partnerAvatar != null
                ? NetworkImage(partnerAvatar)
                : null,
            onForegroundImageError: partnerAvatar != null ? (_, _) {} : null,
            child: Text(
              partnerName.isNotEmpty ? partnerName[0].toUpperCase() : 'U',
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
          if (room.postImageUrl != null && room.postImageUrl!.isNotEmpty)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                  image: DecorationImage(
                    image: NetworkImage(room.postImageUrl!),
                    fit: BoxFit.cover,
                    onError: (_, _) {},
                  ),
                ),
              ),
            ),
        ],
      ),
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              partnerName,
              style: TextStyle(
                fontWeight: isUnread ? FontWeight.w800 : FontWeight.bold,
                fontSize: 14,
                color: AppColors.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (room.updatedAt != null)
            Text(
              _formatTime(room.updatedAt!),
              style: TextStyle(
                fontSize: 11,
                fontWeight: isUnread ? FontWeight.w700 : FontWeight.normal,
                color: isUnread ? AppColors.primary : AppColors.textMuted,
              ),
            ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (room.postTitle != null && room.postTitle!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              'Tin: ${room.postTitle}',
              style: const TextStyle(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w500),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  room.displayLastMessage,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isUnread ? FontWeight.w600 : FontWeight.normal,
                    color: isUnread
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isUnread) ...[
                const SizedBox(width: 8),
                Container(
                  width: 9,
                  height: 9,
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  String _formatTime(String raw) {
    try {
      final date = DateTime.parse(raw).toLocal();
      final now = DateTime.now();
      if (date.day == now.day && date.month == now.month && date.year == now.year) {
        return DateFormat('HH:mm').format(date);
      }
      return DateFormat('dd/MM').format(date);
    } catch (_) {
      return '';
    }
  }
}
