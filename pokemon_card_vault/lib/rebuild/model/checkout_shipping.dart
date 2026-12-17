class CheckoutShippingRequest {
  const CheckoutShippingRequest(
      {required this.fromCountry,
      required this.toCountry,
      required this.cards,
      this.toPostalCode = ''});
  final String fromCountry, toCountry, toPostalCode;
  final int cards;
  @override
  bool operator ==(Object other) =>
      other is CheckoutShippingRequest &&
      fromCountry == other.fromCountry &&
      toCountry == other.toCountry &&
      cards == other.cards &&
      toPostalCode == other.toPostalCode;
  @override
  int get hashCode => Object.hash(fromCountry, toCountry, cards, toPostalCode);
}

class CheckoutShippingOption {
  const CheckoutShippingOption(
      {required this.id,
      required this.amountCents,
      required this.tracked,
      this.carrier = '',
      this.serviceName = ''});
  final String id, carrier, serviceName;
  final int amountCents;
  final bool tracked;
  String get label => tracked ? 'Tracked' : 'Untracked';
}

class CheckoutParcel {
  const CheckoutParcel(
      {required this.id,
      required this.sellerName,
      required this.request,
      required this.identityKnown,
      this.cardNames = const [],
      this.listingIds = const []});
  final String id, sellerName;
  final List<String> cardNames, listingIds;
  final CheckoutShippingRequest request;
  final bool identityKnown;
  bool get canQuote =>
      identityKnown &&
      RegExp(r'^[A-Z]{2}$').hasMatch(request.fromCountry) &&
      RegExp(r'^[A-Z]{2}$').hasMatch(request.toCountry) &&
      request.cards > 0;
}

class CheckoutParcelQuote {
  CheckoutParcelQuote(
      {required this.parcel,
      Iterable<CheckoutShippingOption> options = const [],
      this.failed = false})
      : options = List.unmodifiable(options);
  final CheckoutParcel parcel;
  final List<CheckoutShippingOption> options;
  final bool failed;

  CheckoutShippingIssue? issue({required bool allowUntracked}) {
    if (!parcel.identityKnown) return CheckoutShippingIssue.missingSeller;
    if (!parcel.canQuote) return CheckoutShippingIssue.invalidRoute;
    if (failed) return CheckoutShippingIssue.requestFailed;
    if (options.isEmpty) return CheckoutShippingIssue.noRates;
    if (!allowUntracked && options.every((option) => !option.tracked)) {
      return CheckoutShippingIssue.noEligibleService;
    }
    return null;
  }
}

enum CheckoutShippingIssue {
  missingSeller,
  invalidRoute,
  requestFailed,
  noRates,
  noEligibleService,
}

class CheckoutShippingChoice {
  const CheckoutShippingChoice(
      {required this.id, required this.amountCents, required this.parcels});
  final String id;
  final int amountCents, parcels;
  String get label => id == 'tracked' ? 'Tracked' : 'Untracked';
}

enum CheckoutPaymentMethod { card }
