import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_seller/features/credits/domain/credit_models.dart';
import 'package:secondlife_app_seller/features/listings/domain/post_models.dart';
import 'package:secondlife_app_seller/features/orders/domain/order_models.dart';
import 'package:secondlife_app_seller/features/policy/domain/policy_models.dart';
import 'package:secondlife_app_seller/features/reputation/domain/reputation_models.dart';
import 'package:secondlife_app_seller/features/shipments/domain/shipment_models.dart';
import 'package:secondlife_app_seller/features/shipments/domain/tamper_seal_model.dart';
import 'package:secondlife_app_seller/shared/widgets/sl_badge.dart';

void main() {
  group('Vehicle type Vietnamese localization', () {
    test('maps Lalamove vehicle codes to Vietnamese labels', () {
      expect(formatVehicleTypeLabel('MOTORCYCLE'), 'Xe máy');
      expect(formatVehicleTypeLabel('VAN'), 'Xe Van');
      expect(formatVehicleTypeLabel('VAN_500'), 'Xe Van 500kg');
      expect(formatVehicleTypeLabel('TRUCK'), 'Xe tải');
      expect(formatVehicleTypeLabel('LD_TRUCK_500'), 'Xe tải 500kg');
      expect(formatVehicleTypeLabel('LD_TRUCK_1000'), 'Xe tải 1 tấn');
      expect(formatVehicleTypeLabel('TRUCK_1500'), 'Xe tải 1,5 tấn');
      expect(formatVehicleTypeLabel('UNKNOWN_CODE'), 'Xe vận chuyển');
    });

    test('ShippingVehicleLimitModel exposes localized serviceTypeLabel', () {
      const limit = ShippingVehicleLimitModel(
        serviceType: 'LD_TRUCK_500',
        maxWeightGram: 500000,
        maxLengthCm: 170,
        maxWidthCm: 120,
        maxHeightCm: 120,
      );
      expect(limit.serviceTypeLabel, 'Xe tải 500kg');
    });
  });

  group('Zero raw enum fallbacks in display getters', () {
    test('formatEscrowStatusLabel never leaks unknown raw enum', () {
      expect(formatEscrowStatusLabel('HELD'), 'Đang giữ an toàn trong Escrow');
      expect(formatEscrowStatusLabel('FORFEITED'), 'Đã khấu trừ tiền cọc');
      expect(formatEscrowStatusLabel('RAW_UNKNOWN_STATE'), 'Đang cập nhật');
    });

    test('SlBadge.fromStatus maps common statuses and avoids raw fallback', () {
      expect(SlBadge.fromStatus('ACTIVE').label, 'Đang bán');
      expect(SlBadge.fromStatus('RESERVED').label, 'Đã giữ chỗ');
      expect(SlBadge.fromStatus('SOLD').label, 'Đã bán');
      expect(SlBadge.fromStatus('EXPIRED').label, 'Hết hạn');
      expect(SlBadge.fromStatus('SOMETHING_RAW').label, 'Đang cập nhật');
    });

    test('CreditLedgerItemModel localizes unknown entry and credit types', () {
      const item = CreditLedgerItemModel(
        id: '1',
        creditType: 'UNKNOWN_CREDIT',
        entryType: 'UNKNOWN_ENTRY',
        quantityDelta: 1,
        balanceAfter: 5,
        createdAt: '2026-01-01T00:00:00Z',
      );
      expect(item.creditTypeLabel, 'Tín dụng dịch vụ');
      expect(item.entryTypeLabel, 'Giao dịch tín dụng');
    });

    test('Policy helpers never return raw enum strings', () {
      expect(policyTypeDisplayLabel('UNKNOWN_POLICY'), 'Chính sách hệ thống');
      expect(
        policyAudienceDisplayLabel('UNKNOWN_AUDIENCE'),
        'Người dùng hệ thống',
      );
      expect(policyStatusDisplayLabel('UNKNOWN_STATUS'), 'Đang cập nhật');
    });

    test('Reputation models never return raw enum strings', () {
      const rep = SellerReputationModel(
        sellerId: 'seller-1',
        assessmentStatus: 'UNKNOWN_ASSESSMENT',
      );
      expect(rep.statusDisplay, 'Đang đánh giá');

      final history = ReputationHistoryItemModel(
        id: 'h1',
        eventType: 'UNKNOWN_EVENT',
        createdAt: DateTime(2026, 1, 1),
      );
      expect(history.eventTitle, 'Cập nhật điểm uy tín');
    });

    test('InspectionSealLogModel and SellerInspectionOrderModel avoid raw fallbacks', () {
      final log = InspectionSealLogModel(
        id: 's1',
        stage: 'UNKNOWN_STAGE',
        scannedAt: DateTime(2026, 1, 1),
      );
      expect(log.stageLabel, 'Cập nhật trạng thái niêm phong');

      final order = SellerInspectionOrderModel.fromJson({
        'id': 'io-1',
        'status': 'UNKNOWN_IO_STATUS',
        'feePayer': 'UNKNOWN_PAYER',
        'appointmentShift': 'NIGHT_SHIFT',
      });
      expect(order.statusLabel, 'Đang cập nhật');
      expect(order.feePayerLabel, 'Theo thỏa thuận');
      expect(order.appointmentShiftLabel, 'Theo lịch hẹn');
    });
  });
}
