import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../domain/user_report_model.dart';

class SellerUserReportRepository {
  const SellerUserReportRepository(this._client);

  final ApiClient _client;

  /// GET /api/v1/reports/seller — Order disputes filed by buyers against seller's orders
  Future<List<SellerUserReportModel>> getSellerDisputes({
    int page = 0,
    int size = 50,
  }) async {
    final response = await _client.get<Map<String, dynamic>>(
      ApiEndpoints.sellerDisputes,
      queryParameters: {'page': page, 'size': size},
    );
    final raw = response.data;
    final payload = raw?['data'] is Map<String, dynamic>
        ? raw!['data'] as Map<String, dynamic>
        : raw;
    final rawItems = payload?['items'] ?? payload?['content'];
    if (rawItems is! List) return const [];
    return rawItems
        .whereType<Map<String, dynamic>>()
        .map(SellerUserReportModel.fromJson)
        .toList(growable: false);
  }

  /// GET /api/v1/reports/seller/{id} — Detailed buyer complaint + buyerEvidenceUrls
  Future<SellerUserReportModel> getSellerDisputeDetail(String id) async {
    final response = await _client.get<Map<String, dynamic>>(
      ApiEndpoints.sellerDisputeDetail(id),
    );
    final raw = response.data;
    final payload = raw?['data'] is Map<String, dynamic>
        ? raw!['data'] as Map<String, dynamic>
        : raw;
    return SellerUserReportModel.fromJson(
      payload ?? const <String, dynamic>{},
    );
  }

  /// POST /api/v1/reports/evidence — Upload private packaging/defense evidence
  Future<String> uploadEvidence(String filePath) async {
    final ext = filePath.split('.').last.toLowerCase();
    final subtype = ext == 'jpg' ? 'jpeg' : ext;
    final file = await MultipartFile.fromFile(
      filePath,
      contentType: DioMediaType(
        'image',
        subtype == 'png' || subtype == 'webp' ? subtype : 'jpeg',
      ),
    );
    final response = await _client.post<Map<String, dynamic>>(
      ApiEndpoints.reportEvidence,
      data: FormData.fromMap({'file': file}),
    );
    final raw = response.data;
    final payload = raw?['data'] is Map<String, dynamic>
        ? raw!['data'] as Map<String, dynamic>
        : raw;
    final url = payload?['evidenceUrl']?.toString();
    if (url == null || url.isEmpty) {
      throw const FormatException('Không nhận được evidenceUrl từ máy chủ.');
    }
    return url;
  }

  /// POST /api/v1/reports/{reportId}/responses — Seller defense & packaging proof
  Future<void> submitSellerDefense({
    required String reportId,
    required String message,
    required List<String> evidenceUrls,
  }) async {
    await _client.post<Map<String, dynamic>>(
      ApiEndpoints.reportSubmissions(reportId),
      data: {
        'requestId': const Uuid().v4(),
        'description': message.trim(),
        'evidenceUrls': evidenceUrls,
      },
    );
  }

  Future<List<int>> readEvidence(String evidenceUrl) async {
    final match = RegExp(
      r'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}',
    ).firstMatch(evidenceUrl);
    if (match == null) {
      throw const FormatException('Đường dẫn bằng chứng không hợp lệ.');
    }
    final response = await _client.dio.get<List<int>>(
      '/api/v1/reports/evidence/${match.group(0)}',
      options: Options(responseType: ResponseType.bytes),
    );
    return response.data ?? const <int>[];
  }
}
