import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_seller/features/listings/domain/shipping_specs_sync.dart';
import 'package:secondlife_app_seller/features/shipments/domain/shipment_models.dart';

void main() {
  group('shipping_specs_sync', () {
    test('parses weight, 3D cm dimensions, and disassembly flag', () {
      final parsed = parseShippingSpecsFromText(
        'Máy hút bụi nặng 5 kg, kích thước 40 x 30 x 20 cm, có thể tháo rời khi vận chuyển.',
      );

      expect(parsed.weightKg, 5.0);
      expect(parsed.lengthCm, 40.0);
      expect(parsed.widthCm, 30.0);
      expect(parsed.heightCm, 20.0);
      expect(parsed.canDisassemble, isTrue);
    });

    test('parses Vietnamese meter shorthand 1m6 and 1m65 and decimal kg', () {
      final parsed = parseShippingSpecsFromText(
        'Tủ lạnh nặng 5.5kg, cao 1m65, dài 1m6, rộng 60 cm. Hàng nguyên khối không tháo rời.',
      );

      expect(parsed.weightKg, 5.5);
      expect(parsed.lengthCm, 160.0);
      expect(parsed.widthCm, 60.0);
      expect(parsed.heightCm, 165.0);
      expect(parsed.canDisassemble, isFalse);
    });

    test('parses standalone 1m6 meter shorthand', () {
      final parsed = parseShippingSpecsFromText('Tủ đứng cao cấp 1m6, tháo rời được');

      expect(parsed.lengthCm, 160.0);
      expect(parsed.canDisassemble, isTrue);
    });

    test('upsertShippingSpecsInDescription is idempotent and avoids duplicates', () {
      const base = 'Máy còn rất mới, ít dùng.';

      final first = upsertShippingSpecsInDescription(
        description: base,
        weightKg: 5,
        lengthCm: 40,
        widthCm: 30,
        heightCm: 20,
        canDisassemble: true,
      );

      expect(first, contains(kShippingSpecsHeader));
      expect(first, contains('- Khối lượng: 5 kg'));
      expect(first, contains('- Kích thước (Dài × Rộng × Cao): 40 × 30 × 20 cm'));
      expect(first, contains('- Tháo rời khi vận chuyển: Có (tháo rời được)'));

      final second = upsertShippingSpecsInDescription(
        description: first,
        weightKg: 6.5,
        lengthCm: 50,
        widthCm: 35,
        heightCm: 25,
        canDisassemble: false,
      );

      expect(
        kShippingSpecsHeader.allMatches(second).length,
        1,
      );
      expect(second, contains(base));
      expect(second, contains('- Khối lượng: 6.5 kg'));
      expect(second, contains('- Kích thước (Dài × Rộng × Cao): 50 × 35 × 25 cm'));
      expect(second, contains('- Tháo rời khi vận chuyển: Không (nguyên khối)'));
      expect(second, isNot(contains('- Khối lượng: 5 kg')));

      // Calling again with identical values produces identical output
      final third = upsertShippingSpecsInDescription(
        description: second,
        weightKg: 6.5,
        lengthCm: 50,
        widthCm: 35,
        heightCm: 25,
        canDisassemble: false,
      );
      expect(third, equals(second));
    });
  });

  group('ShipmentTrackingModel.pendingDeliveryProofLabel & legLabel', () {
    test('returns pending label for SIGNED and DELIVERED POD before final completion', () {
      final signed = ShipmentTrackingModel(
        shipmentId: 's1',
        trackingNumber: 'LLM-1',
        carrier: 'LALAMOVE',
        status: 'SHIPPED',
        providerStatus: 'PICKED_UP',
        proofOfDeliveryStatus: 'SIGNED',
        statusDescription: '',
      );
      expect(
        signed.pendingDeliveryProofLabel,
        'Đã ký nhận · Chờ Lalamove chốt vận đơn',
      );

      final deliveredPod = ShipmentTrackingModel(
        shipmentId: 's2',
        trackingNumber: 'LLM-2',
        carrier: 'LALAMOVE',
        status: 'SHIPPED',
        providerStatus: 'PICKED_UP',
        proofOfDeliveryStatus: 'DELIVERED',
        statusDescription: '',
      );
      expect(
        deliveredPod.pendingDeliveryProofLabel,
        'Đã có bằng chứng giao · Chờ Lalamove chốt vận đơn',
      );
    });

    test('returns null once shipment is delivered or cancelled', () {
      final completed = ShipmentTrackingModel(
        shipmentId: 's3',
        trackingNumber: 'LLM-3',
        carrier: 'LALAMOVE',
        status: 'DELIVERED',
        providerStatus: 'COMPLETED',
        proofOfDeliveryStatus: 'SIGNED',
        statusDescription: '',
      );
      expect(completed.pendingDeliveryProofLabel, isNull);

      final cancelled = ShipmentTrackingModel(
        shipmentId: 's4',
        trackingNumber: 'LLM-4',
        carrier: 'LALAMOVE',
        status: 'CANCELLED',
        providerStatus: 'CANCELED',
        proofOfDeliveryStatus: 'SIGNED',
        statusDescription: '',
      );
      expect(cancelled.pendingDeliveryProofLabel, isNull);
    });

    test('uses Trung tâm kiểm định in legLabel', () {
      final leg1 = ShipmentTrackingModel(
        shipmentId: 's5',
        trackingNumber: 'LLM-5',
        carrier: 'LALAMOVE',
        leg: 'SELLER_TO_CENTER',
        status: 'PENDING',
        statusDescription: '',
      );
      final leg2 = ShipmentTrackingModel(
        shipmentId: 's6',
        trackingNumber: 'LLM-6',
        carrier: 'LALAMOVE',
        leg: 'CENTER_TO_BUYER',
        status: 'PENDING',
        statusDescription: '',
      );
      expect(leg1.legLabel, 'Chặng 1: Người bán → Trung tâm kiểm định');
      expect(leg2.legLabel, 'Chặng 2: Trung tâm kiểm định → Người mua');
    });
  });
}
