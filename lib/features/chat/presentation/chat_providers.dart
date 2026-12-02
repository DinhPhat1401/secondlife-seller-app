import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/chat_repository.dart';
import '../domain/chat_models.dart';

bool isChatRoomUnread(ChatRoomModel room, DateTime? lastReadAt) {
  final rawUpdated = room.updatedAt?.trim();
  if (rawUpdated == null || rawUpdated.isEmpty) return false;
  final updated = DateTime.tryParse(rawUpdated);
  if (updated == null) return false;
  if (lastReadAt == null) {
    return (room.lastMessage ?? '').trim().isNotEmpty;
  }
  return updated.toUtc().isAfter(lastReadAt.toUtc());
}

int countUnreadChatRooms(
  List<ChatRoomModel> rooms,
  Map<String, DateTime> lastReadByRoom,
) {
  var count = 0;
  for (final room in rooms) {
    if (isChatRoomUnread(room, lastReadByRoom[room.id])) {
      count++;
    }
  }
  return count;
}

abstract class ChatReadTracker {
  Future<DateTime?> getLastReadAt(String userId, String roomId);
  Future<void> setLastReadAt(String userId, String roomId, DateTime timestamp);
}

class SecureChatReadTracker implements ChatReadTracker {
  final FlutterSecureStorage _storage;

  SecureChatReadTracker([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(resetOnError: true),
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.first_unlock,
              ),
            );

  String _key(String userId, String roomId) =>
      'chat_room_last_read_${roomId}_$userId';

  @override
  Future<DateTime?> getLastReadAt(String userId, String roomId) async {
    try {
      final raw = await _storage.read(key: _key(userId, roomId));
      if (raw == null || raw.isEmpty) return null;
      return DateTime.tryParse(raw);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> setLastReadAt(
    String userId,
    String roomId,
    DateTime timestamp,
  ) async {
    try {
      await _storage.write(
        key: _key(userId, roomId),
        value: timestamp.toUtc().toIso8601String(),
      );
    } catch (_) {}
  }
}

final chatReadTrackerProvider = Provider<ChatReadTracker>(
  (_) => SecureChatReadTracker(),
);

class ChatRoomsState {
  final bool isLoading;
  final String? errorMessage;
  final List<ChatRoomModel> rooms;
  final Map<String, DateTime> lastReadByRoom;

  const ChatRoomsState({
    this.isLoading = false,
    this.errorMessage,
    this.rooms = const [],
    this.lastReadByRoom = const {},
  });

  int get unreadCount => countUnreadChatRooms(rooms, lastReadByRoom);

  bool isUnread(ChatRoomModel room) =>
      isChatRoomUnread(room, lastReadByRoom[room.id]);

  ChatRoomsState copyWith({
    bool? isLoading,
    String? errorMessage,
    List<ChatRoomModel>? rooms,
    Map<String, DateTime>? lastReadByRoom,
  }) {
    return ChatRoomsState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      rooms: rooms ?? this.rooms,
      lastReadByRoom: lastReadByRoom ?? this.lastReadByRoom,
    );
  }
}

final chatRoomsNotifierProvider =
    NotifierProvider<ChatRoomsNotifier, ChatRoomsState>(ChatRoomsNotifier.new);

final unreadChatCountProvider = Provider<int>((ref) {
  return ref.watch(chatRoomsNotifierProvider).unreadCount;
});

class ChatRoomsNotifier extends Notifier<ChatRoomsState> {
  @override
  ChatRoomsState build() {
    final userId = ref.watch(authNotifierProvider.select((s) => s.user?.id));
    if (userId != null && userId.isNotEmpty) {
      Future.microtask(() => fetchRooms());
      return const ChatRoomsState(isLoading: true);
    }
    return const ChatRoomsState();
  }

  ChatRepository get _repository => ref.read(chatRepositoryProvider);
  ChatReadTracker get _readTracker => ref.read(chatReadTrackerProvider);

  Future<void> fetchRooms() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final rooms = await _repository.getChatRooms();
      final userId = ref.read(authNotifierProvider).user?.id ?? '';
      final nextLastRead = Map<String, DateTime>.from(state.lastReadByRoom);
      if (userId.isNotEmpty) {
        await Future.wait(
          rooms.map((room) async {
            final saved = await _readTracker.getLastReadAt(userId, room.id);
            if (saved != null) {
              final existing = nextLastRead[room.id];
              if (existing == null || saved.isAfter(existing)) {
                nextLastRead[room.id] = saved;
              }
            }
          }),
        );
      }
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        rooms: rooms,
        lastReadByRoom: nextLastRead,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  Future<void> markRoomRead(String roomId, {DateTime? at}) async {
    if (roomId.trim().isEmpty) return;
    final room = state.rooms.where((r) => r.id == roomId).firstOrNull;
    final roomUpdated = room?.updatedAt != null
        ? DateTime.tryParse(room!.updatedAt!)?.toUtc()
        : null;
    final nowUtc = (at ?? DateTime.now()).toUtc();
    final readAt = (roomUpdated != null && roomUpdated.isAfter(nowUtc))
        ? roomUpdated
        : nowUtc;

    final nextLastRead = Map<String, DateTime>.from(state.lastReadByRoom)
      ..[roomId] = readAt;
    state = state.copyWith(lastReadByRoom: nextLastRead);

    final userId = ref.read(authNotifierProvider).user?.id ?? '';
    if (userId.isNotEmpty) {
      await _readTracker.setLastReadAt(userId, roomId, readAt);
    }
  }
}

class ChatMessagesState {
  final bool isLoading;
  final String? errorMessage;
  final String? currentRoomId;
  final List<ChatMessageModel> messages;

  const ChatMessagesState({
    this.isLoading = false,
    this.errorMessage,
    this.currentRoomId,
    this.messages = const [],
  });

  ChatMessagesState copyWith({
    bool? isLoading,
    String? errorMessage,
    String? currentRoomId,
    List<ChatMessageModel>? messages,
  }) {
    return ChatMessagesState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      currentRoomId: currentRoomId ?? this.currentRoomId,
      messages: messages ?? this.messages,
    );
  }
}

final chatMessagesNotifierProvider =
    NotifierProvider<ChatMessagesNotifier, ChatMessagesState>(ChatMessagesNotifier.new);

class ChatMessagesNotifier extends Notifier<ChatMessagesState> {
  @override
  ChatMessagesState build() {
    ref.onDispose(() => _readGeneration++);
    return const ChatMessagesState();
  }

  ChatRepository get _repository => ref.read(chatRepositoryProvider);

  int _readGeneration = 0;

  Future<void> fetchMessages(String roomId) async {
    final generation = ++_readGeneration;
    state = state.copyWith(isLoading: true, errorMessage: null, currentRoomId: roomId);
    try {
      final messages = await _repository.getMessages(roomId);
      if (!ref.mounted || generation != _readGeneration) return;
      state = state.copyWith(isLoading: false, messages: messages);
    } catch (e) {
      if (!ref.mounted || generation != _readGeneration) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  Future<bool> sendMessage(String roomId, String content) async {
    if (content.trim().isEmpty) return false;

    final tempId = DateTime.now().millisecondsSinceEpoch.toString();
    final optimisticMsg = ChatMessageModel(
      id: tempId,
      conversationId: roomId,
      senderId: 'ME',
      messageContent: content,
      sentAt: DateTime.now().toIso8601String(),
    );

    final currentMessages = state.messages;
    state = state.copyWith(messages: [...currentMessages, optimisticMsg]);

    try {
      final sent = await _repository.sendMessage(roomId, content);
      final updated = state.messages.map((m) => m.id == tempId ? sent : m).toList();
      state = state.copyWith(messages: updated);
      return true;
    } catch (e) {
      state = state.copyWith(messages: currentMessages);
      return false;
    }
  }
}
