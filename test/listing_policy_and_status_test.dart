import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_seller/features/listings/domain/post_models.dart';
import 'package:secondlife_app_seller/features/listings/presentation/create_listing_providers.dart';

void main() {
  group('Seller listing publication policy', () {
    test(
      'uses strict greater-than comparison for the configured threshold',
      () {
        const atThreshold = CreateListingState(
          userPriceVnd: 10000000,
          highValueThreshold: 10000000,
          highValuePolicyLoaded: true,
        );
        const aboveThreshold = CreateListingState(
          userPriceVnd: 10000001,
          highValueThreshold: 10000000,
          highValuePolicyLoaded: true,
        );

        expect(atThreshold.isHighValueListing, isFalse);
        expect(aboveThreshold.isHighValueListing, isTrue);
      },
    );

    test('does not classify a listing before loading the server policy', () {
      const state = CreateListingState(
        userPriceVnd: 10000001,
        highValueThreshold: 0,
      );

      expect(state.isHighValueListing, isFalse);
      expect(
        () => HighValuePolicyModel.fromJson({'data': {}}),
        throwsFormatException,
      );
    });

    test('preserves READY_TO_PUBLISH as a separate listing status', () {
      expect(
        ListingStatus.fromCode('READY_TO_PUBLISH'),
        ListingStatus.readyToPublish,
      );
    });

    test('reads the inspection center selected by the quote response', () {
      final quote = PreListingQuoteModel.fromJson({
        'quoteId': 'quote-1',
        'orderType': 'AT_CENTER',
        'quote': {
          'inspectionCenterId': 'center-1',
          'inspectionCenterName': 'SecondLife Hub',
          'baseInspectionFee': 100000,
          'shippingToCenterFee': 20000,
          'returnShippingReserveFee': 30000,
          'atCenterTotalFee': 150000,
        },
      });

      expect(quote.inspectionCenterId, 'center-1');
      expect(quote.inspectionCenterName, 'SecondLife Hub');
      expect(quote.totalFee, 150000);
    });
  });
}
