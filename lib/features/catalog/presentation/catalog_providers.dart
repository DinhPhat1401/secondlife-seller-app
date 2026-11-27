import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:secondlife_app_seller/features/auth/presentation/auth_providers.dart';
import '../data/catalog_repository.dart';
import '../domain/catalog_models.dart';

final catalogRepositoryProvider = Provider<CatalogRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return CatalogRepository(client: client);
});

final categoriesProvider = FutureProvider<List<CategoryModel>>((ref) async {
  final repo = ref.watch(catalogRepositoryProvider);
  return repo.getCategories();
});

final allItemsProvider = FutureProvider<List<ItemModel>>((ref) async {
  final repo = ref.watch(catalogRepositoryProvider);
  return repo.getAllItems();
});

final itemsByCategoryProvider =
    FutureProvider.family<List<ItemModel>, String>((ref, categoryId) async {
  if (categoryId.isEmpty) return [];
  final repo = ref.watch(catalogRepositoryProvider);
  return repo.getItemsByCategory(categoryId);
});
