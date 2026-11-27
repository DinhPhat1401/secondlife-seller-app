import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_seller/features/orders/domain/order_models.dart';
import 'package:secondlife_app_seller/features/orders/presentation/widgets/digital_inspection_certificate_sheet.dart';

void main() {
  testWidgets('Seller DigitalInspectionCertificateSheet renders score, checklist and seal at 360x800 & 390x844', (
    tester,
  ) async {
    final order = SellerInspectionOrderModel(
      id: 'insp-12345678-abcd',
      postId: 'post-1',
      postTitle: 'Tủ lạnh Inverter Panasonic 322L',
      buyerId: 'buyer-1',
      buyerName: 'Trần Minh Khôi',
      sellerId: 'seller-1',
      orderType: 'AT_CENTER',
      feePayer: 'SPLIT_50_50',
      status: 'PASSED',
      inspectionFee: 150000,
      shippingFee: 60000,
      returnShippingReserveFee: 60000,
      atCenterTotalFee: 270000,
      buyerFeeShare: 135000,
      sellerFeeShare: 135000,
      inspectorName: 'KTV Nguyễn Văn Hùng',
      conditionScore: 92,
      conditionGrade: 'A',
      tamperSealId: 'SL-SEAL-998877',
      note: 'Máy làm lạnh nhanh, êm, nguyên bản.',
      checklistResultJson:
          '[{"title":"Kiểm tra máy nén","isPassed":true,"note":"Ổn định"},{"title":"Ngoại hình vỏ","isPassed":true}]',
      evidencePhotoUrls: const [],
    );

    const sizes = [Size(360, 800), Size(390, 844)];
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final size in sizes) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: DigitalInspectionCertificateSheet(order: order)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chứng Nhận Kiểm Định Số'), findsOneWidget);
      expect(find.text('ĐẠT KIỂM ĐỊNH'), findsOneWidget);
      expect(find.text('Kiểm tra máy nén'), findsOneWidget);
      expect(find.text('SL-SEAL-998877'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Seller Cert @ $size');
    }
  });
}
