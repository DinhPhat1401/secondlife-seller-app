import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_seller/features/listings/domain/post_models.dart';
import 'package:secondlife_app_seller/features/listings/presentation/widgets/valuation_evidence_card.dart';

void main() {
  group('AiPriceEstimationModel Hybrid RAG parsing', () {
    test('parses 3-tier evidence metadata and maps Vietnamese labels without raw enums', () {
      final model = AiPriceEstimationModel.fromJson({
        'suggestedPrice': 31000000,
        'fairPriceMin': 26000000,
        'fairPriceMax': 35000000,
        'confidenceLevel': 'MEDIUM',
        'confidenceScore': 65,
        'pricingRegime': 'APPRECIATING_OR_COLLECTIBLE',
        'abstained': false,
        'guardrailApplied': false,
        'guardrailNote': 'Áp dụng chế độ Hàng sưu tầm / có thể tăng giá.',
        'evidenceSummary': 'Căn cứ dữ liệu: 1 chuẩn giá hệ thống RAG | 2 nguồn thị trường web.',
        'comparableCount': 0,
        'benchmarkCount': 1,
        'webSourceCount': 2,
        'evidences': [
          {
            'sourceTier': 'ADMIN_BENCHMARK',
            'title': 'La Pavoni Europiccola Vintage',
            'priceMin': 18000000,
            'priceMax': 36000000,
            'sourceName': 'Cộng đồng Espresso cổ điển',
            'sourceUrl': 'https://www.lapavoni.com',
          },
          {
            'sourceTier': 'WEB_GROUNDING',
            'title': 'Giá máy pha cà phê La Pavoni cũ',
            'referencePrice': 30000000,
            'sourceName': 'Google Search Grounding',
            'sourceUrl': 'https://example.com/lapavoni',
          },
        ],
      });

      expect(model.confidenceLevelLabel, 'Trung bình');
      expect(model.pricingRegimeLabel, 'Hàng sưu tầm / Có thể tăng giá');
      expect(model.evidences.length, 2);
      expect(model.evidences[0].sourceTierLabel, 'Chuẩn giá RAG hệ thống');
      expect(model.evidences[1].sourceTierLabel, 'Nguồn thị trường web');
    });
  });

  group('ValuationEvidenceCard responsive zero-overflow tests', () {
    final groundedModel = AiPriceEstimationModel.fromJson({
      'suggestedPrice': 5200000,
      'fairPriceMin': 4800000,
      'fairPriceMax': 5800000,
      'confidenceLevel': 'HIGH',
      'confidenceScore': 90,
      'pricingRegime': 'STANDARD_DEPRECIATION',
      'abstained': false,
      'guardrailApplied': true,
      'guardrailNote': 'Guardrail đã điều chỉnh giá gợi ý không vượt biên trên bằng chứng thị trường (+35%).',
      'evidenceSummary': 'Căn cứ dữ liệu: 4 giao dịch/tin đăng nội sàn | 1 chuẩn giá hệ thống RAG.',
      'comparableCount': 4,
      'benchmarkCount': 1,
      'webSourceCount': 0,
      'evidences': [
        {
          'sourceTier': 'INTERNAL_COMPARABLE',
          'title': 'Máy lạnh Daikin Inverter 1HP còn bảo hành',
          'referencePrice': 5200000,
          'sourceName': 'Giao dịch hoàn tất nội sàn',
        },
        {
          'sourceTier': 'ADMIN_BENCHMARK',
          'title': 'Daikin Inverter 1HP',
          'priceMin': 4200000,
          'priceMax': 6800000,
          'sourceName': 'Điện máy Xanh & Chợ Tốt VN',
          'sourceUrl': 'https://www.dienmayxanh.com/may-lanh-daikin',
        },
      ],
    });

    final abstainedModel = AiPriceEstimationModel.fromJson({
      'confidenceLevel': 'INSUFFICIENT_DATA',
      'confidenceScore': 0,
      'pricingRegime': 'APPRECIATING_OR_COLLECTIBLE',
      'abstained': true,
      'guardrailApplied': true,
      'guardrailNote': 'Chưa đủ dữ liệu thị trường đáng tin cậy ở cả 3 tầng nguồn. Hệ thống không trừ lượt định giá AI của bạn.',
      'comparableCount': 0,
      'benchmarkCount': 0,
      'webSourceCount': 0,
      'evidences': [],
    });

    for (final size in const [Size(360, 800), Size(390, 844)]) {
      testWidgets(
        'renders grounded & abstained cards cleanly with 0 overflow at ${size.width.toInt()}x${size.height.toInt()}',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      ValuationEvidenceCard(estimation: groundedModel),
                      const SizedBox(height: 12),
                      ValuationEvidenceCard(estimation: abstainedModel),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text('Độ tin cậy: Cao (90/100)'), findsOneWidget);
          expect(find.text('Khấu hao chuẩn'), findsOneWidget);
          expect(find.text('Giao dịch nội sàn: 4'), findsOneWidget);
          expect(find.text('Chuẩn giá hệ thống: 1'), findsOneWidget);
          expect(find.text('Nguồn thị trường web: 0'), findsNWidgets(2));
          expect(find.textContaining('Không trừ lượt định giá AI'), findsOneWidget);

          // Expand evidence list and confirm zero overflow on expanded rows too
          await tester.tap(find.text('Xem chi tiết 2 nguồn dữ liệu tham chiếu'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Giao dịch nội sàn'), findsOneWidget);
          expect(find.text('Chuẩn giá RAG hệ thống'), findsOneWidget);

          // Zero raw English enum leaked to UI
          expect(find.text('STANDARD_DEPRECIATION'), findsNothing);
          expect(find.text('APPRECIATING_OR_COLLECTIBLE'), findsNothing);
          expect(find.text('INSUFFICIENT_DATA'), findsNothing);
        },
      );
    }
  });
}
