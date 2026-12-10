import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/presentation/auth_providers.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/verify_email_screen.dart';
import '../../features/auth/presentation/password_recovery_screen.dart';
import '../../features/policy/domain/policy_models.dart';
import '../../features/policy/presentation/terms_of_service_screen.dart';
import '../../features/splash/presentation/splash_screen.dart';
import '../../features/credits/presentation/screens/buy_credits_screen.dart';
import '../../features/credits/presentation/screens/credit_ledger_screen.dart';
import '../../features/dashboard/presentation/main_shell_screen.dart';
import '../../features/listings/presentation/screens/create_listing_wizard_screen.dart';
import '../../features/listings/presentation/screens/edit_listing_draft_screen.dart';
import '../../features/onboarding/presentation/screens/address_map_picker_screen.dart';
import '../../features/onboarding/presentation/screens/seller_onboarding_wizard_screen.dart';
import '../../features/orders/presentation/screens/seller_orders_screen.dart';
import '../../features/shipments/domain/shipment_models.dart';
import '../../features/shipments/presentation/screens/shipment_tracking_screen.dart';
import '../../features/negotiations/presentation/screens/seller_negotiations_screen.dart';
import '../../features/chat/domain/chat_models.dart';
import '../../features/chat/presentation/screens/chat_inbox_screen.dart';
import '../../features/chat/presentation/screens/chat_conversation_screen.dart';
import '../../features/wallet/presentation/screens/seller_wallet_screen.dart';
import '../../features/wallet/presentation/screens/withdrawal_history_screen.dart';
import '../../features/notifications/presentation/screens/notification_center_screen.dart';
import '../../features/profile/presentation/screens/seller_profile_screen.dart';
import '../../features/reputation/presentation/screens/seller_reputation_screen.dart';
import '../../features/shipments/presentation/screens/return_shipping_debt_screen.dart';
import '../../features/reports/presentation/screens/seller_disputes_screen.dart';

class RouterNotifier extends ChangeNotifier {
  final Ref _ref;

  RouterNotifier(this._ref) {
    _ref.listen<AuthState>(authNotifierProvider, (_, _) => notifyListeners());
  }

  String _emailVerificationPath(AuthState authState) {
    final email = authState.user?.email ?? '';
    return Uri(
      path: '/verify-email',
      queryParameters: {'email': email, 'continueToSellerOnboarding': 'true'},
    ).toString();
  }

  String? redirect(BuildContext context, GoRouterState state) {
    if (state.matchedLocation == '/splash') {
      return null;
    }

    final authState = _ref.read(authNotifierProvider);
    final isAuth = authState.isAuthenticated;
    final isSeller = authState.user?.isSeller == true;
    final user = authState.user;
    final isUnauthorized = state.matchedLocation == '/unauthorized';
    final isSellerSetupRoute =
        state.matchedLocation == '/seller-onboarding' ||
        state.matchedLocation == '/seller/onboarding' ||
        state.matchedLocation == '/seller-address';
    final isEmailVerificationRoute = state.matchedLocation == '/verify-email';
    final isPublicPolicyRoute = state.matchedLocation == '/terms-of-service';
    final isAuthRoute =
        state.matchedLocation == '/login' ||
        state.matchedLocation == '/register' ||
        state.matchedLocation == '/forgot-password';

    if (isPublicPolicyRoute) {
      return null;
    }

    // 1. While initial session is being checked from secure storage
    if (authState.status == AuthStatus.initial) {
      return null;
    }

    // 2. While login/register or background profile refresh is in progress,
    // stay on the current screen (never kick an already-loaded user to /login).
    if (authState.status == AuthStatus.loading &&
        (isAuthRoute || authState.user != null)) {
      return null;
    }

    if (isUnauthorized) return null;

    // 3. Unauthenticated user trying to access protected screen -> redirect to /login
    if (!isAuth && !isAuthRoute && !isEmailVerificationRoute) {
      return '/login';
    }

    // 4. Authenticated user trying to access /login or /register -> redirect by role
    if (isAuth && isAuthRoute) {
      if (!isSeller && user?.isBuyer != true) {
        return '/unauthorized';
      }
      if (authState.user?.emailVerified != true) {
        return _emailVerificationPath(authState);
      }
      return isSeller ? '/dashboard' : '/seller-onboarding';
    }

    // Non-seller accounts in the seller app must resume onboarding after
    // login/app restart rather than landing on seller tools.
    if (isAuth &&
        !isSeller &&
        user?.isBuyer == true &&
        !isSellerSetupRoute &&
        !isEmailVerificationRoute &&
        !isAuthRoute) {
      if (authState.user?.emailVerified != true) {
        return _emailVerificationPath(authState);
      }
      return '/seller-onboarding';
    }

    if (isAuth &&
        !isSeller &&
        user?.isBuyer != true &&
        !isAuthRoute &&
        !isEmailVerificationRoute) {
      return '/unauthorized';
    }

    return null;
  }
}

final routerNotifierProvider = Provider<RouterNotifier>((ref) {
  return RouterNotifier(ref);
});

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = ref.watch(routerNotifierProvider);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: notifier,
    redirect: notifier.redirect,

    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/verify-email',
        builder: (context, state) {
          final extra = state.extra;
          final email = extra is Map<String, dynamic>
              ? extra['email'] as String? ?? ''
              : extra as String? ?? state.uri.queryParameters['email'] ?? '';
          final continueToSellerOnboarding = extra is Map<String, dynamic>
              ? extra['continueToSellerOnboarding'] as bool? ?? false
              : state.uri.queryParameters['continueToSellerOnboarding'] ==
                    'true';
          return VerifyEmailScreen(
            email: email,
            continueToSellerOnboarding: continueToSellerOnboarding,
          );
        },
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const PasswordRecoveryScreen(),
      ),
      GoRoute(
        path: '/terms-of-service',
        builder: (context, state) {
          final policy = state.extra is PolicyVersionModel
              ? state.extra as PolicyVersionModel
              : null;
          return TermsOfServiceScreen(initialPolicy: policy);
        },
      ),
      GoRoute(
        path: '/unauthorized',
        builder: (context, state) => const _UnauthorizedScreen(),
      ),
      GoRoute(
        path: '/',
        redirect: (_, _) => '/dashboard',
      ),
      GoRoute(
        path: '/dashboard',
        builder: (context, state) {
          final tabStr = state.uri.queryParameters['tab'];
          final tab = int.tryParse(tabStr ?? '') ?? 0;
          return MainShellScreen(initialTab: tab);
        },
      ),
      GoRoute(
        path: '/seller/dashboard',
        builder: (context, state) => const MainShellScreen(initialTab: 0),
      ),
      GoRoute(
        path: '/create-listing',
        builder: (context, state) => const CreateListingWizardScreen(),
      ),
      GoRoute(
        path: '/create-listing/:productId/edit',
        builder: (context, state) =>
            EditListingDraftScreen(postId: state.pathParameters['productId']!),
      ),
      GoRoute(
        path: '/seller/posts/:productId/edit',
        builder: (context, state) =>
            EditListingDraftScreen(postId: state.pathParameters['productId']!),
      ),
      GoRoute(
        path: '/seller/posts/:postId',
        builder: (context, state) => MainShellScreen(
          initialTab: 1,
          focusedPostId: state.pathParameters['postId'],
        ),
      ),
      GoRoute(
        path: '/posts/:postId',
        builder: (context, state) => MainShellScreen(
          initialTab: 1,
          focusedPostId: state.pathParameters['postId'],
        ),
      ),
      GoRoute(
        path: '/seller-onboarding',
        builder: (context, state) => const SellerOnboardingWizardScreen(),
      ),
      GoRoute(
        path: '/seller/onboarding',
        builder: (context, state) => const SellerOnboardingWizardScreen(),
      ),
      GoRoute(
        path: '/seller-address',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return AddressMapPickerScreen(
            initialLat: extra?['initialLat'] as double?,
            initialLng: extra?['initialLng'] as double?,
            initialAddress: extra?['initialAddress'] as String?,
          );
        },
      ),
      GoRoute(
        path: '/credits/buy',
        builder: (context, state) => const BuyCreditsScreen(),
      ),
      GoRoute(
        path: '/credits/ledger',
        builder: (context, state) => const CreditLedgerScreen(),
      ),
      GoRoute(
        path: '/orders/inspection/:orderId',
        builder: (context, state) => SellerOrdersScreen(
          initialMode: 1,
          inspectionOrderId: state.pathParameters['orderId']!,
        ),
      ),
      GoRoute(
        path: '/seller/inspections/:orderId',
        builder: (context, state) => SellerOrdersScreen(
          initialMode: 1,
          inspectionOrderId: state.pathParameters['orderId']!,
        ),
      ),
      GoRoute(
        path: '/seller/inspections/:orderId/decision',
        builder: (context, state) => SellerOrdersScreen(
          initialMode: 1,
          inspectionOrderId: state.pathParameters['orderId']!,
        ),
      ),
      GoRoute(
        path: '/seller/orders/:orderId',
        builder: (context, state) => SellerOrdersScreen(
          initialMode: 0,
          focusedOrderId: state.pathParameters['orderId'],
        ),
      ),
      GoRoute(
        path: '/orders/:orderId',
        builder: (context, state) => SellerOrdersScreen(
          initialMode: 0,
          focusedOrderId: state.pathParameters['orderId'],
        ),
      ),
      GoRoute(
        path: '/orders',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final mode = extra?['mode'] as int? ?? 0;
          return SellerOrdersScreen(initialMode: mode);
        },
      ),
      GoRoute(
        path: '/shipments/:id/tracking',
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          final extra = state.extra is ShipmentTrackingModel
              ? state.extra as ShipmentTrackingModel
              : null;
          return ShipmentTrackingScreen(
            shipmentId: id,
            initialShipment: extra,
          );
        },
      ),
      GoRoute(
        path: '/negotiations',
        builder: (context, state) => const SellerNegotiationsScreen(),
      ),
      GoRoute(
        path: '/seller/negotiations',
        builder: (context, state) => const SellerNegotiationsScreen(),
      ),
      GoRoute(
        path: '/chats',
        builder: (context, state) => const ChatInboxScreen(),
      ),
      GoRoute(
        path: '/chats/:id',
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          final room = state.extra as ChatRoomModel?;
          return ChatConversationScreen(roomId: id, room: room);
        },
      ),
      GoRoute(
        path: '/wallet',
        builder: (context, state) => const SellerWalletScreen(),
      ),
      GoRoute(
        path: '/wallet/withdrawals',
        builder: (context, state) => const WithdrawalHistoryScreen(),
      ),
      GoRoute(
        path: '/wallet/withdrawals/:id',
        builder: (context, state) => WithdrawalHistoryScreen(
          initialWithdrawalId: state.pathParameters['id'],
        ),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationCenterScreen(),
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const SellerProfileScreen(),
      ),
      GoRoute(
        path: '/profile/security',
        builder: (context, state) => const SellerProfileScreen(),
      ),
      GoRoute(
        path: '/reputation',
        builder: (context, state) => const SellerReputationScreen(),
      ),
      GoRoute(
        path: '/disputes',
        builder: (context, state) => const SellerDisputesScreen(),
      ),
      GoRoute(
        path: '/disputes/:reportId',
        builder: (context, state) => SellerDisputesScreen(
          initialReportId: state.pathParameters['reportId'],
        ),
      ),
      GoRoute(
        path: '/seller/disputes',
        builder: (context, state) => const SellerDisputesScreen(),
      ),
      GoRoute(
        path: '/seller/disputes/:reportId',
        builder: (context, state) => SellerDisputesScreen(
          initialReportId: state.pathParameters['reportId'],
        ),
      ),
      GoRoute(
        path: '/reports',
        builder: (context, state) => const SellerDisputesScreen(),
      ),
      GoRoute(
        path: '/reports/:reportId',
        builder: (context, state) => SellerDisputesScreen(
          initialReportId: state.pathParameters['reportId'],
        ),
      ),
      GoRoute(
        path: '/return-shipping-debt',
        builder: (context, state) => const ReturnShippingDebtScreen(),
      ),
    ],
  );
});

class _UnauthorizedScreen extends ConsumerWidget {
  const _UnauthorizedScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 56,
                  color: theme.colorScheme.error,
                ),
                const SizedBox(height: 16),
                Text(
                  'Không có quyền truy cập',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Tài khoản này không có quyền sử dụng ứng dụng người bán.',
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () async {
                    await ref.read(authNotifierProvider.notifier).logout();
                    if (context.mounted) {
                      context.go('/login');
                    }
                  },
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Đăng xuất'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
