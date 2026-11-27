import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';

class MediaRepository {
  final ApiClient client;

  MediaRepository({required this.client});

  /// Compress and upload an image to Cloudinary via Backend
  Future<String> uploadImage(
    File file, {
    String folder = 'seller-verifications',
  }) async {
    // Compress image before upload
    final filePath = file.absolute.path;
    final separatorIndex = filePath.lastIndexOf(Platform.pathSeparator);
    final extensionIndex = filePath.lastIndexOf('.');
    final basePath = extensionIndex > separatorIndex
        ? filePath.substring(0, extensionIndex)
        : filePath;
    final outPath = '${basePath}_compressed.jpg';

    final compressed = await FlutterImageCompress.compressAndGetFile(
      file.absolute.path,
      outPath,
      quality: 85,
      minWidth: 1600,
      minHeight: 1600,
    );

    final uploadFile = compressed != null ? File(compressed.path) : file;
    final fileName = uploadFile.path.split(Platform.pathSeparator).last;
    try {
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          uploadFile.path,
          filename: fileName,
        ),
        'folder': folder,
      });

      final response = await client.post<Map<String, dynamic>>(
        ApiEndpoints.mediaUpload,
        data: formData,
      );

      final data = response.data;
      if (data != null && data['url'] != null) {
        return data['url'] as String;
      }

      throw Exception('Không nhận được URL ảnh sau khi tải lên');
    } finally {
      if (compressed != null) {
        try {
          await File(compressed.path).delete();
        } catch (_) {
          // Temporary compression cleanup must not hide upload results.
        }
      }
    }
  }
}
