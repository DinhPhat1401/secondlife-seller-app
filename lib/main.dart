import 'package:dio/dio.dart';
import 'core/network/error_handler.dart';
import 'package:secondlife_realtime/secondlife_realtime.dart';
import 'features/auth/presentation/auth_providers.dart';
import 'features/orders/presentation/order_providers.dart';
import 'features/wallet/presentation/wallet_providers.dart';
import 'features/chat/presentation/chat_providers.dart';
import 'features/notifications/presentation/notification_providers.dart';
import 'features/listings/presentation/seller_listings_providers.dart';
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

class SecondLifeSellerApp extends ConsumerWidget {
  const SecondLifeSellerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    final account = ref.watch(
      authNotifierProvider.select((s) => s.isAuthenticated ? s.user?.id : null),
    );
    final container = ProviderScope.containerOf(context, listen: false);
    return RealtimeSession(
      account: account,
      origin: AppConfig.baseUrl,
      revalidate: () async {
        await ref.read(apiClientProvider).dio.get('/api/v1/users/me');
      },
      readToken: ref.read(secureStorageProvider).getAccessToken,
      refresh: (changes) async {
        if (!ref.read(authNotifierProvider).isAuthenticated) return;
        bool needs(String kind) =>
            changes.contains('RESUME') || changes.contains(kind);
        final jobs = <Future<void>>[];
        if (needs('NOTIFICATIONS') &&
            container.exists(notificationNotifierProvider))
          jobs.add(ref.read(notificationNotifierProvider.notifier).loadData());
        if ((needs('WALLET') || needs('WITHDRAWAL')) &&
            container.exists(sellerWalletNotifierProvider))
          jobs.add(
            ref.read(sellerWalletNotifierProvider.notifier).loadWalletData(),
          );
        if (needs('ORDER') || needs('INSPECTION') || needs('SHIPMENT')) {
          if (container.exists(orderListNotifierProvider))
            jobs.add(
              ref
                  .read(orderListNotifierProvider.notifier)
                  .loadOrders(
                    status: ref.read(orderListNotifierProvider).selectedStatus,
                  ),
            );
        }
        if (needs('LISTING')) {
          if (container.exists(sellerListingsNotifierProvider))
            jobs.add(
              ref.read(sellerListingsNotifierProvider.notifier).loadListings(),
            );
        }
        if (needs('CHAT')) {
          if (container.exists(chatRoomsNotifierProvider))
            jobs.add(ref.read(chatRoomsNotifierProvider.notifier).fetchRooms());
          if (container.exists(chatMessagesNotifierProvider)) {
            final room = ref.read(chatMessagesNotifierProvider).currentRoomId;
            if (room != null)
              jobs.add(
                ref
                    .read(chatMessagesNotifierProvider.notifier)
                    .fetchMessages(room),
              );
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
