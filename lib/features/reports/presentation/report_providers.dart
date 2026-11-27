import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/user_report_repository.dart';
import '../domain/user_report_model.dart';

final sellerUserReportRepositoryProvider = Provider<SellerUserReportRepository>(
  (ref) {
    return SellerUserReportRepository(ref.watch(apiClientProvider));
  },
);

final sellerUserReportsProvider = FutureProvider<List<SellerUserReportModel>>((
  ref,
) async {
  final userId = ref.watch(authNotifierProvider.select((s) => s.user?.id));
  if (userId == null || userId.isEmpty) return const [];
  return ref.watch(sellerUserReportRepositoryProvider).getSellerDisputes();
});

final sellerDisputeDetailProvider = FutureProvider.autoDispose
    .family<SellerUserReportModel, String>((ref, disputeId) {
      return ref
          .watch(sellerUserReportRepositoryProvider)
          .getSellerDisputeDetail(disputeId);
    });
