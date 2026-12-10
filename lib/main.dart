import 'package:dio/dio.dart';
import 'core/network/error_handler.dart';
import 'package:secondlife_realtime/secondlife_realtime.dart';
import 'features/auth/presentation/auth_providers.dart';
import 'features/credits/presentation/credit_providers.dart';
import 'features/negotiations/presentation/negotiation_providers.dart';
import 'features/onboarding/presentation/onboarding_providers.dart';
import 'features/orders/presentation/order_providers.dart';
import 'features/reports/presentation/report_providers.dart';
import 'features/reputation/presentation/reputation_providers.dart';
import 'features/wallet/presentation/wallet_providers.dart';
import 'features/chat/presentation/chat_providers.dart';
import 'features/notifications/presentation/notification_providers.dart';
import 'features/listings/presentation/seller_listings_providers.dart';
import 'features/shipments/data/shipment_repository.dart';
import 'features/shipments/presentation/return_shipping_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/config/app_config.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

Duration? sellerProviderRetryPolicy(int retryCount, Object error) {
  int? statusCode;
  if (error is AppException) {
    statusCode = error.statusCode;
  } else if (error is DioException) {
    statusCode = error.response?.statusCode;
  }
  if (statusCode != null && statusCode >= 400 && statusCode < 500) {
    return null;
  }
  if (retryCount >= 2) return null;
  return Duration(milliseconds: 500 * (1 << retryCount));
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppConfig.init();
  runApp(
    ProviderScope(
      retry: sellerProviderRetryPolicy,
      child: const SecondLifeSellerApp(),
    ),
  );
}

class SecondLifeSellerApp extends ConsumerStatefulWidget {
  const SecondLifeSellerApp({super.key});

  @override
  ConsumerState<SecondLifeSellerApp> createState() =>
      _SecondLifeSellerAppState();
}

class _SecondLifeSellerAppState extends ConsumerState<SecondLifeSellerApp> {
  String? _connectedAccountId;
  bool _hasConsumedInitialResume = false;

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);

    final account = ref.watch(
      authNotifierProvider.select((s) => s.isAuthenticated ? s.user?.id : null),
    );
    if (_connectedAccountId != account) {
      _connectedAccountId = account;
      _hasConsumedInitialResume = false;
    }
    final container = ProviderScope.containerOf(context, listen: false);
    return RealtimeSession(
      account: account,
      origin: AppConfig.baseUrl,
      revalidate: () async {
        await ref.read(apiClientProvider).dio.get('/api/v1/users/me');
      },
      readToken: ref.read(secureStorageProvider).getAccessToken,
      refresh: (changes) async {
        final authState = ref.read(authNotifierProvider);
        if (!authState.isAuthenticated) return;
        final normalized = changes.map((c) => c.toUpperCase()).toSet();
        // Skip the synthetic initial RESUME fired ~200ms after first WebSocket
        // connect right after login so we don't double-fire all startup APIs.
        if (!_hasConsumedInitialResume &&
            normalized.length == 1 &&
            normalized.contains('RESUME')) {
          _hasConsumedInitialResume = true;
          return;
        }
        if (normalized.contains('RESUME')) {
          _hasConsumedInitialResume = true;
        }
        bool needs(String kind) =>
            normalized.contains('RESUME') || normalized.contains(kind);
        final jobs = <Future<void>>[];

        if (needs('NOTIFICATIONS') &&
            container.exists(notificationNotifierProvider)) {
          jobs.add(ref.read(notificationNotifierProvider.notifier).loadData());
        }
        if ((needs('WALLET') || needs('WITHDRAWAL')) &&
            container.exists(sellerWalletNotifierProvider)) {
          jobs.add(
            ref.read(sellerWalletNotifierProvider.notifier).loadWalletData(),
          );
        }
        if ((needs('CREDIT') || needs('WALLET')) &&
            container.exists(creditNotifierProvider)) {
          jobs.add(ref.read(creditNotifierProvider.notifier).loadInitialData());
        }
        if (needs('ORDER') || needs('INSPECTION') || needs('SHIPMENT')) {
          ref.invalidate(shipmentTrackingBundleProvider);
          ref.invalidate(sellerInspectionOrderProvider);
          ref.invalidate(sellerInspectionReturnFeeProvider);
          if (container.exists(orderListNotifierProvider)) {
            jobs.add(
              ref
                  .read(orderListNotifierProvider.notifier)
                  .loadOrders(
                    status: ref.read(orderListNotifierProvider).selectedStatus,
                  ),
            );
          }
        }
        if ((needs('RETURN_SHIPPING_FEE') || needs('ORDER')) &&
            container.exists(returnShippingDebtProvider)) {
          jobs.add(ref.read(returnShippingDebtProvider.notifier).refresh());
        }
        if (needs('NEGOTIATION') &&
            container.exists(sellerNegotiationsNotifierProvider)) {
          jobs.add(
            ref
                .read(sellerNegotiationsNotifierProvider.notifier)
                .fetchNegotiations(),
          );
        }
        if (needs('REPORT') || needs('DISPUTE')) {
          ref.invalidate(sellerUserReportsProvider);
          ref.invalidate(sellerDisputeDetailProvider);
        }
        if (needs('REPUTATION') &&
            container.exists(reputationNotifierProvider)) {
          jobs.add(ref.read(reputationNotifierProvider.notifier).refresh());
        }
        if (needs('EKYC') || needs('SELLER_VERIFICATION')) {
          final isAlreadySeller =
              ref.read(authNotifierProvider).user?.isSeller == true;
          if (!isAlreadySeller && container.exists(onboardingNotifierProvider)) {
            jobs.add(ref.read(onboardingNotifierProvider.notifier).loadState());
          }
          if (normalized.contains('EKYC') ||
              normalized.contains('SELLER_VERIFICATION')) {
            jobs.add(
              ref.read(authNotifierProvider.notifier).refreshUserSilently(),
            );
          }
        }
        if (needs('LISTING')) {
          if (container.exists(sellerListingsNotifierProvider)) {
            jobs.add(
              ref.read(sellerListingsNotifierProvider.notifier).loadListings(),
            );
          }
        }
        if (needs('CHAT')) {
          if (container.exists(chatRoomsNotifierProvider)) {
            jobs.add(ref.read(chatRoomsNotifierProvider.notifier).fetchRooms());
          }
          if (container.exists(chatMessagesNotifierProvider)) {
            final room = ref.read(chatMessagesNotifierProvider).currentRoomId;
            if (room != null) {
              jobs.add(
                ref
                    .read(chatMessagesNotifierProvider.notifier)
                    .fetchMessages(room),
              );
            }
          }
        }
        await Future.wait(jobs);
      },
      child: MaterialApp.router(
        title: AppConfig.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        routerConfig: router,
      ),
    );
  }
}
