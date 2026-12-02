import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_seller/core/network/api_client.dart';
import 'package:secondlife_app_seller/features/chat/domain/chat_models.dart';
import 'package:secondlife_app_seller/features/chat/presentation/chat_providers.dart';
import 'package:secondlife_app_seller/features/chat/presentation/screens/chat_conversation_screen.dart';
import 'package:secondlife_app_seller/features/chat/presentation/screens/chat_inbox_screen.dart';
import 'package:secondlife_app_seller/features/credits/presentation/credit_providers.dart';
import 'package:secondlife_app_seller/features/credits/presentation/screens/buy_credits_screen.dart';
import 'package:secondlife_app_seller/features/notifications/domain/notification_models.dart';
import 'package:secondlife_app_seller/features/notifications/presentation/screens/notification_center_screen.dart';
import 'package:secondlife_app_seller/features/orders/domain/order_models.dart';
import 'package:secondlife_app_seller/features/orders/presentation/screens/seller_orders_screen.dart';
import 'package:secondlife_app_seller/features/profile/domain/profile_models.dart';
import 'package:secondlife_app_seller/features/profile/presentation/profile_providers.dart';
import 'package:secondlife_app_seller/features/profile/presentation/screens/seller_profile_screen.dart';
import 'package:secondlife_app_seller/features/profile/presentation/widgets/change_password_sheet.dart';
import 'package:secondlife_app_seller/features/reports/data/user_report_repository.dart';
import 'package:secondlife_app_seller/features/reports/domain/user_report_model.dart';
import 'package:secondlife_app_seller/features/reports/presentation/report_providers.dart';
import 'package:secondlife_app_seller/features/reports/presentation/screens/seller_disputes_screen.dart';
import 'package:secondlife_app_seller/features/reputation/domain/reputation_models.dart';
import 'package:secondlife_app_seller/features/reputation/presentation/reputation_providers.dart';
import 'package:secondlife_app_seller/features/reputation/presentation/screens/seller_reputation_screen.dart';
import 'package:secondlife_app_seller/features/shipments/domain/shipment_models.dart';
import 'package:secondlife_app_seller/features/wallet/presentation/wallet_providers.dart';
import 'package:secondlife_app_seller/shared/widgets/sl_qr_code.dart';

class _EmptyCreditNotifier extends CreditNotifier {
  @override
  CreditState build() => const CreditState(
    isLoading: false,
    topupPackages: [],
    errorMessage: 'Không thể kết nối máy chủ gói tín dụng.',
  );

  @override
  Future<void> loadInitialData() async {}
}

class _IdleWalletNotifier extends SellerWalletNotifier {
  @override
  SellerWalletState build() => const SellerWalletState(isLoading: false);

  @override
  Future<void> loadWalletData() async {}
}

class _FailingPasswordProfileNotifier extends ProfileNotifier {
  @override
  ProfileState build() => const ProfileState(
    isLoading: false,
    profile: SellerProfileModel(
      id: 'seller-1',
      email: 'seller@secondlife.vn',
      fullName: 'Shop Test',
      phone: '0901234567',
    ),
    pickupAddressStatus: PickupAddressStatusModel(
      updatable: false,
      reason: 'Đang có đơn hàng hoạt động nên tạm khóa địa chỉ kho.',
    ),
  );

  @override
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    state = state.copyWith(
      isSaving: false,
      errorMessage: 'Mật khẩu hiện tại không đúng từ BE.',
    );
    return false;
  }
}

class _CountingEvidenceReportRepo extends SellerUserReportRepository {
  _CountingEvidenceReportRepo() : super(ApiClient());

  int readEvidenceCalls = 0;

  // Minimal 1x1 transparent PNG
  static const List<int> _tinyPng = [
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
    0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
    0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
    0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
    0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
    0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
    0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
    0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
    0x42, 0x60, 0x82,
  ];

  @override
  Future<List<int>> readEvidence(String evidenceUrl) async {
    readEvidenceCalls++;
    return _tinyPng;
  }

  @override
  Future<SellerUserReportModel> getSellerDisputeDetail(String disputeId) async {
    return SellerUserReportModel(
      id: disputeId,
      orderId: 'ord-dispute-1',
      postTitle: 'Nồi chiên không dầu Philips',
      reasonCode: 'RETURN_NOT_AS_DESCRIBED',
      description: 'Hàng móp nhẹ phần vỏ',
      status: 'OPEN',
      evidenceUrls: const ['/api/v1/reports/evidence/ev-1'],
      sellerResponseDeadlineAt: DateTime.now().add(const Duration(hours: 12)),
    );
  }
}

class _TestChatRoomsNotifier extends ChatRoomsNotifier {
  @override
  ChatRoomsState build() => ChatRoomsState(
    isLoading: false,
    rooms: const [
      ChatRoomModel(
        id: 'room-1',
        postId: 'post-1',
        postTitle: 'Tủ lạnh Samsung Inverter',
        buyerId: 'b-1',
        buyerName: 'Nguyễn Minh Quân',
        sellerId: 's-1',
        lastMessage: 'Máy còn bảo hành không shop?',
        updatedAt: '2026-11-30T10:00:00Z',
      ),
      ChatRoomModel(
        id: 'room-2',
        postId: 'post-2',
        postTitle: 'Máy giặt LG 9kg',
        buyerId: 'b-2',
        buyerName: 'Trần Thu Hà',
        sellerId: 's-1',
        lastMessage: 'Cho mình xin giá fix nhé',
        updatedAt: '2026-11-30T08:00:00Z',
      ),
    ],
    lastReadByRoom: {'room-2': DateTime.parse('2026-11-30T09:00:00Z')},
  );

  @override
  Future<void> fetchRooms() async {}

  @override
  Future<void> markRoomRead(String roomId, {DateTime? at}) async {
    final next = Map<String, DateTime>.from(state.lastReadByRoom)
      ..[roomId] = (at ?? DateTime.now()).toUtc();
    state = state.copyWith(lastReadByRoom: next);
  }
}

class _TestChatMessagesNotifier extends ChatMessagesNotifier {
  @override
  ChatMessagesState build() => const ChatMessagesState(isLoading: false);

  @override
  Future<void> fetchMessages(String roomId) async {}
}

class _PaginatedReputationNotifier extends ReputationNotifier {
  @override
  ReputationState build() {
    final reviews = List.generate(
      7,
      (i) => SellerOrderReviewItemModel(
        id: 'rev-$i',
        buyerName: 'Khách hàng ${i + 1}',
        rating: 5,
        comment: 'Sản phẩm rất tốt #$i',
        productTitle: 'Thiết bị #$i',
      ),
    );
    return ReputationState(
      isLoading: false,
      reputation: const SellerReputationModel(
        sellerId: 's-1',
        score: 96,
        goodTransactions: 20,
      ),
      reviewSummary: const SellerReviewSummaryModel(
        sellerId: 's-1',
        averageRating: 4.9,
        totalReviews: 12,
        ratingCounts: {5: 11, 4: 1},
      ),
      reviews: reviews,
      hasMoreReviews: true,
    );
  }

  @override
  Future<void> refresh() async {}
}

void main() {
  group('Notification deep-link resolution fixes', () {
    NotificationModel makeNotif({
      String? targetUrl,
      NotificationType type = NotificationType.wallet,
      String? refType,
      String? refId,
    }) => NotificationModel(
      id: 'n-1',
      type: type,
      title: 'Test',
      body: 'Body',
      targetUrl: targetUrl,
      referenceType: refType,
      referenceId: refId,
      isRead: false,
      createdAt: DateTime(2026, 11, 30),
    );

    test('resolves /wallet/withdrawals/:id before generic /wallet', () {
      final target = resolveSellerNotificationTarget(
        makeNotif(targetUrl: '/wallet/withdrawals/wd-999'),
      );
      expect(target?.route, '/wallet/withdrawals/wd-999');
    });

    test('resolves /wallet/withdrawals list before generic /wallet', () {
      final target = resolveSellerNotificationTarget(
        makeNotif(targetUrl: '/wallet/withdrawals'),
      );
      expect(target?.route, '/wallet/withdrawals');
    });

    test('resolves /reports/:reportId to /seller/disputes/:reportId', () {
      final target = resolveSellerNotificationTarget(
        makeNotif(
          targetUrl: '/reports/rep-42',
          type: NotificationType.report,
        ),
      );
      expect(target?.route, '/seller/disputes/rep-42');
    });

    test('resolves /posts/:postId to /seller/posts/:postId', () {
      final target = resolveSellerNotificationTarget(
        makeNotif(
          targetUrl: '/posts/post-77',
          type: NotificationType.listing,
        ),
      );
      expect(target?.route, '/seller/posts/post-77');
    });
  });

  group('Strong password validation & ChangePasswordSheet fresh error', () {
    test('enforces strong password rules matching RegisterScreen', () {
      expect(validateStrongPassword(''), isNotNull);
      expect(validateStrongPassword('Ab1!'), isNotNull);
      expect(validateStrongPassword('alllower1!'), isNotNull);
      expect(validateStrongPassword('ALLUPPER1!'), isNotNull);
      expect(validateStrongPassword('NoDigits!!'), isNotNull);
      expect(validateStrongPassword('NoSpecial12'), isNotNull);
      expect(
        validateStrongPassword('ValidPass1!', currentPassword: 'ValidPass1!'),
        isNotNull,
      );
      expect(
        validateStrongPassword('ValidPass1!', currentPassword: 'OldPass1!'),
        isNull,
      );
    });

    testWidgets('ChangePasswordSheet displays fresh provider error after fail', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profileNotifierProvider.overrideWith(
              _FailingPasswordProfileNotifier.new,
            ),
          ],
          child: const MaterialApp(home: Scaffold(body: ChangePasswordSheet())),
        ),
      );

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'OldPass1!');
      await tester.enterText(fields.at(1), 'NewPass1!');
      await tester.enterText(fields.at(2), 'NewPass1!');
      await tester.tap(find.text('Cập Nhật Mật Khẩu'));
      await tester.pumpAndSettle();

      expect(find.text('Mật khẩu hiện tại không đúng từ BE.'), findsOneWidget);
    });
  });

  group('BuyCreditsScreen empty/error state fix', () {
    testWidgets('shows error message and retry button instead of spinner', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            creditNotifierProvider.overrideWith(_EmptyCreditNotifier.new),
            sellerWalletNotifierProvider.overrideWith(_IdleWalletNotifier.new),
          ],
          child: const MaterialApp(home: BuyCreditsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(
        find.text('Không thể kết nối máy chủ gói tín dụng.'),
        findsOneWidget,
      );
      expect(find.text('Thử lại'), findsOneWidget);
    });
  });

  group('Dispute detail deep-link & buyer evidence caching', () {
    testWidgets(
      'auto-opens initialReportId and caches evidence Future across rebuilds',
      (tester) async {
        final fakeRepo = _CountingEvidenceReportRepo();
        final report = SellerUserReportModel(
          id: 'rep-open-1',
          orderId: 'ord-dispute-1',
          postTitle: 'Nồi chiên không dầu Philips',
          reasonCode: 'RETURN_NOT_AS_DESCRIBED',
          description: 'Hàng móp nhẹ phần vỏ',
          status: 'OPEN',
          evidenceUrls: const ['/api/v1/reports/evidence/ev-1'],
          sellerResponseDeadlineAt: DateTime.now().add(
            const Duration(hours: 12),
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sellerUserReportRepositoryProvider.overrideWithValue(fakeRepo),
              sellerUserReportsProvider.overrideWith((ref) async => [report]),
            ],
            child: const MaterialApp(
              home: SellerDisputesScreen(initialReportId: 'rep-open-1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Bằng chứng Người mua cung cấp'), findsOneWidget);
        expect(fakeRepo.readEvidenceCalls, 1);

        // Typing into the defense message triggers rebuilds; evidence must stay cached!
        final defenseField = find.widgetWithText(
          TextField,
          'Nội dung giải trình *',
        );
        await tester.enterText(defenseField, 'Đã đóng gói xốp chống sốc kỹ');
        await tester.pump();
        await tester.enterText(
          defenseField,
          'Đã đóng gói xốp chống sốc kỹ kèm video',
        );
        await tester.pump();

        expect(fakeRepo.readEvidenceCalls, 1);
      },
    );
  });

  group('QR Code & Inspection Orders filtering + Appeal checklist', () {
    test('QrMatrix encodes check-in codes with valid ISO structure', () {
      final v1 = QrMatrix.encode('CHK-982411');
      expect(v1.version, 1);
      expect(v1.size, 21);
      // Dark module at (size - 8, 8)
      expect(v1.modules[v1.size - 8][8], isTrue);
      // Top-left finder center (3, 3) is dark
      expect(v1.modules[3][3], isTrue);

      final v2 = QrMatrix.encode('SECONDLIFE-CHECKIN-1234567890');
      expect(v2.version, greaterThanOrEqualTo(2));
      expect(v2.size, 17 + 4 * v2.version);
    });

    testWidgets('SlQrCode renders without throwing', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Center(child: SlQrCode(data: 'CHK-123456'))),
        ),
      );
      expect(find.byType(SlQrCode), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('filterSellerInspectionOrders filters by status group and search', () {
      const orders = [
        SellerInspectionOrderModel(
          id: 'insp-1',
          postId: 'p-1',
          postTitle: 'Tủ lạnh Panasonic',
          buyerId: 'b-1',
          buyerName: 'Anh Nam',
          sellerId: 's-1',
          orderType: 'AT_HOME',
          feePayer: 'SPLIT_50_50',
          status: 'WAITING_SELLER_APPROVAL',
        ),
        SellerInspectionOrderModel(
          id: 'insp-2',
          postId: 'p-2',
          postTitle: 'Máy lạnh Daikin',
          buyerId: 'b-2',
          buyerName: 'Chị Lan',
          sellerId: 's-1',
          orderType: 'AT_CENTER',
          feePayer: 'BUYER_PAYS',
          status: 'FAILED',
        ),
        SellerInspectionOrderModel(
          id: 'insp-3',
          postId: 'p-3',
          postTitle: 'Nồi cơm Cuckoo',
          buyerId: 'b-3',
          buyerName: 'Anh Bình',
          sellerId: 's-1',
          orderType: 'AT_CENTER',
          feePayer: 'BUYER_PAYS',
          status: 'PASSED',
        ),
      ];

      expect(
        filterSellerInspectionOrders(
          orders,
          statusGroup: 'WAITING_APPROVAL',
          query: '',
        ).map((e) => e.id),
        ['insp-1'],
      );
      expect(
        filterSellerInspectionOrders(
          orders,
          statusGroup: 'FAILED',
          query: 'daikin',
        ).map((e) => e.id),
        ['insp-2'],
      );
      expect(
        filterSellerInspectionOrders(
          orders,
          statusGroup: 'ALL',
          query: 'bình',
        ).map((e) => e.id),
        ['insp-3'],
      );
    });

    test('parseFailedChecklistItems extracts only failed items with ids', () {
      const jsonStr =
          '[{"id":"item-1","title":"Độ ồn động cơ","isPassed":false,"note":"Kêu to"},{"id":"item-2","title":"Vỏ máy","isPassed":true}]';
      final failed = parseFailedChecklistItems(jsonStr);
      expect(failed, hasLength(1));
      expect(failed.first.id, 'item-1');
      expect(failed.first.title, 'Độ ồn động cơ');
      expect(failed.first.note, 'Kêu to');
    });
  });

  group('Chat unread count, search & truthful conversation subtitle', () {
    test('isChatRoomUnread compares updatedAt against lastReadAt', () {
      const room = ChatRoomModel(
        id: 'r-1',
        postId: 'p-1',
        buyerId: 'b-1',
        sellerId: 's-1',
        lastMessage: 'Xin chào',
        updatedAt: '2026-11-30T10:00:00Z',
      );
      expect(isChatRoomUnread(room, null), isTrue);
      expect(
        isChatRoomUnread(room, DateTime.parse('2026-11-30T09:59:59Z')),
        isTrue,
      );
      expect(
        isChatRoomUnread(room, DateTime.parse('2026-11-30T10:00:00Z')),
        isFalse,
      );
    });

    testWidgets('ChatInboxScreen filters rooms and exposes unread count', (
      tester,
    ) async {
      final container = ProviderContainer(
        overrides: [
          chatRoomsNotifierProvider.overrideWith(_TestChatRoomsNotifier.new),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(unreadChatCountProvider), 1);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: ChatInboxScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Nguyễn Minh Quân'), findsOneWidget);
      expect(find.text('Trần Thu Hà'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Samsung');
      await tester.pump();
      expect(find.text('Nguyễn Minh Quân'), findsOneWidget);
      expect(find.text('Trần Thu Hà'), findsNothing);
    });

    testWidgets(
      'ChatConversationScreen shows truthful subtitle instead of fake online text',
      (tester) async {
        const room = ChatRoomModel(
          id: 'room-1',
          postId: 'post-1',
          postTitle: 'Máy ép chậm Hurom',
          buyerId: 'b-1',
          buyerName: 'Anh Tuấn',
          sellerId: 's-1',
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              chatRoomsNotifierProvider.overrideWith(
                _TestChatRoomsNotifier.new,
              ),
              chatMessagesNotifierProvider.overrideWith(
                _TestChatMessagesNotifier.new,
              ),
            ],
            child: const MaterialApp(
              home: ChatConversationScreen(roomId: 'room-1', room: room),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Đang hoạt động'), findsNothing);
        expect(find.text('Máy ép chậm Hurom'), findsWidgets);
      },
    );
  });

  group('Shipment cancel gating, Profile pickup lock & Reviews pagination', () {
    test('canSellerCancel mirrors BE Lalamove cancellation rules', () {
      const cancellable = ShipmentTrackingModel(
        shipmentId: 'ship-1',
        leg: 'SELLER_TO_BUYER',
        orderCode: 'LLM-123',
        trackingNumber: 'LLM-123',
        carrier: 'LALAMOVE',
        provider: 'LALAMOVE',
        providerStatus: 'ASSIGNING_DRIVER',
        status: 'ASSIGNING_DRIVER',
        statusDescription: '',
      );
      expect(cancellable.canSellerCancel, isTrue);

      const buyerReturn = ShipmentTrackingModel(
        shipmentId: 'ship-2',
        leg: 'BUYER_TO_SELLER',
        orderCode: 'LLM-124',
        trackingNumber: 'LLM-124',
        carrier: 'LALAMOVE',
        provider: 'LALAMOVE',
        providerStatus: 'ASSIGNING_DRIVER',
        status: 'ASSIGNING_DRIVER',
        statusDescription: '',
      );
      expect(buyerReturn.canSellerCancel, isFalse);

      const pickedUp = ShipmentTrackingModel(
        shipmentId: 'ship-3',
        leg: 'SELLER_TO_BUYER',
        orderCode: 'LLM-125',
        trackingNumber: 'LLM-125',
        carrier: 'LALAMOVE',
        provider: 'LALAMOVE',
        providerStatus: 'PICKED_UP',
        status: 'PICKED',
        statusDescription: '',
      );
      expect(pickedUp.canSellerCancel, isFalse);
    });

    testWidgets('SellerProfileScreen shows pickup lock reason and 1.0.0+1', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profileNotifierProvider.overrideWith(
              _FailingPasswordProfileNotifier.new,
            ),
          ],
          child: const MaterialApp(home: SellerProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Đang có đơn hàng hoạt động nên tạm khóa địa chỉ kho.'),
        findsOneWidget,
      );
      expect(find.text('Địa Chỉ Kho Đang Tạm Khóa'), findsOneWidget);
      expect(find.textContaining('1.0.0+1'), findsOneWidget);
    });

    testWidgets(
      'SellerReputationScreen renders all 7 reviews and Load More button',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              reputationNotifierProvider.overrideWith(
                _PaginatedReputationNotifier.new,
              ),
            ],
            child: const MaterialApp(home: SellerReputationScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Khách hàng 7'), findsOneWidget);
        expect(find.text('Xem thêm đánh giá'), findsOneWidget);
      },
    );
  });
}
