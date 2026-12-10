import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_seller/core/network/api_client.dart';
import 'package:secondlife_app_seller/core/storage/secure_storage_service.dart';
import 'package:secondlife_app_seller/features/auth/data/auth_repository.dart';
import 'package:secondlife_app_seller/features/auth/domain/user_model.dart';
import 'package:secondlife_app_seller/features/auth/presentation/auth_providers.dart';

class _FakeAuthRepository extends AuthRepository {
  UserModel? currentUser;
  bool throwOnGetCurrentUser = false;

  _FakeAuthRepository({this.currentUser})
    : super(
        client: ApiClient(storageService: SecureStorageService()),
        storage: SecureStorageService(),
      );

  @override
  Future<UserModel?> getCurrentUser() async {
    if (throwOnGetCurrentUser) {
      throw Exception('Transient network error');
    }
    return currentUser;
  }
}

void main() {
  group('Seller eKYC & Auth Flicker Regression', () {
    final buyerUser = UserModel(
      id: 'user-1',
      email: 'seller-candidate@secondlife.vn',
      fullName: 'Người Bán Mới',
      roles: const ['BUYER'],
      permissions: const [],
      accountStatus: 'ACTIVE',
      emailVerified: true,
    );

    final approvedSellerUser = UserModel(
      id: 'user-1',
      email: 'seller-candidate@secondlife.vn',
      fullName: 'Người Bán Mới',
      roles: const ['BUYER', 'SELLER'],
      permissions: const [],
      accountStatus: 'ACTIVE',
      emailVerified: true,
    );

    test(
      'refreshUserSilently upgrades BUYER to SELLER without emitting loading or unauthenticated',
      () async {
        final fakeRepo = _FakeAuthRepository(currentUser: buyerUser);
        final container = ProviderContainer(
          overrides: [authRepositoryProvider.overrideWithValue(fakeRepo)],
        );
        addTearDown(container.dispose);

        // Trigger initial build() + checkAuth microtask
        container.read(authNotifierProvider);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(container.read(authNotifierProvider).isAuthenticated, isTrue);
        expect(container.read(authNotifierProvider).user?.isSeller, isFalse);

        final observedStatuses = <AuthStatus>[];
        final sub = container.listen<AuthState>(
          authNotifierProvider,
          (_, next) => observedStatuses.add(next.status),
        );
        addTearDown(sub.close);

        fakeRepo.currentUser = approvedSellerUser;
        await container
            .read(authNotifierProvider.notifier)
            .refreshUserSilently();

        final updated = container.read(authNotifierProvider);
        expect(updated.isAuthenticated, isTrue);
        expect(updated.user?.isSeller, isTrue);
        expect(observedStatuses, isNot(contains(AuthStatus.loading)));
        expect(observedStatuses, isNot(contains(AuthStatus.unauthenticated)));
      },
    );

    test(
      'checkAuth when already authenticated refreshes silently without flickering to loading',
      () async {
        final fakeRepo = _FakeAuthRepository(currentUser: approvedSellerUser);
        final container = ProviderContainer(
          overrides: [authRepositoryProvider.overrideWithValue(fakeRepo)],
        );
        addTearDown(container.dispose);

        // Trigger initial build() + checkAuth microtask
        container.read(authNotifierProvider);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(container.read(authNotifierProvider).isAuthenticated, isTrue);

        final observedStatuses = <AuthStatus>[];
        final sub = container.listen<AuthState>(
          authNotifierProvider,
          (_, next) => observedStatuses.add(next.status),
        );
        addTearDown(sub.close);

        await container.read(authNotifierProvider.notifier).checkAuth();

        expect(container.read(authNotifierProvider).isAuthenticated, isTrue);
        expect(observedStatuses, isNot(contains(AuthStatus.loading)));
        expect(observedStatuses, isNot(contains(AuthStatus.unauthenticated)));
      },
    );

    test(
      'refreshUserSilently preserves authenticated state on transient network error',
      () async {
        final fakeRepo = _FakeAuthRepository(currentUser: buyerUser);
        final container = ProviderContainer(
          overrides: [authRepositoryProvider.overrideWithValue(fakeRepo)],
        );
        addTearDown(container.dispose);

        // Trigger initial build() + checkAuth microtask
        container.read(authNotifierProvider);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(container.read(authNotifierProvider).isAuthenticated, isTrue);

        fakeRepo.throwOnGetCurrentUser = true;
        await container
            .read(authNotifierProvider.notifier)
            .refreshUserSilently();

        final afterError = container.read(authNotifierProvider);
        expect(afterError.isAuthenticated, isTrue);
        expect(afterError.user?.id, 'user-1');
      },
    );
  });
}
