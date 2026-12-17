import 'package:flutter/foundation.dart';
import 'dart:async';
import 'dart:convert';
import '../constants/checkout_constants.dart';
import '../model/checkout_shipping.dart';
import '../service/checkout_shipping_service.dart';
import '../model/cart_item.dart';
import '../model/checkout_group.dart';
import '../service/checkout_service.dart';
import 'cart_controller.dart';
import 'shipping_addresses_controller.dart';
import '../model/shipping_address.dart';

/// Owns temporary checkout selection; the shared cart owns persistence/session.
class CheckoutController extends ChangeNotifier {
  CheckoutController(this.cart,
      {this.addresses, CheckoutShippingService? shipping})
      : _shippingService = shipping ?? CheckoutShippingService(),
        _checkoutSession = cart.sessionVersion {
    _synchronize();
    _addressScope = addresses?.scopeRevision;
    cart.addListener(_changed);
    addresses?.addListener(_addressChanged);
    _scheduleShipping();
  }
  final CartController cart;
  final ShippingAddressesController? addresses;
  final CheckoutShippingService _shippingService;
  int _checkoutSession;
  Timer? _shippingTimer;
  int _shippingGeneration = 0;
  String? _shippingSignature, _shippingMethod;
  CheckoutPaymentMethod? _paymentMethod;
  bool _shippingLoading = false;
  List<CheckoutParcelQuote> _shippingQuotes = const [];
  DateTime? _shippingLoadedAt;

  bool get deliveryReady {
    final address = deliveryAddress;
    return address != null &&
        address.fullName.trim().isNotEmpty &&
        address.addressLine1.trim().isNotEmpty &&
        address.city.trim().isNotEmpty &&
        address.postalCode.trim().isNotEmpty &&
        RegExp(r'^[A-Z]{2}$')
            .hasMatch(address.countryCode.trim().toUpperCase());
  }

  bool get shippingLoading => _shippingLoading;
  List<CheckoutParcelQuote> get shippingQuotes =>
      List.unmodifiable(_shippingQuotes);
  List<CheckoutParcelQuote> get shippingProblems => _shippingLoading
      ? const []
      : List.unmodifiable(_shippingQuotes.where(
          (quote) => quote.issue(allowUntracked: allowUntracked) != null));
  CheckoutPaymentMethod? get paymentMethod => _paymentMethod;
  int? get itemsEuroCents =>
      CheckoutShippingService.itemsEuroCents(selectedItems);
  bool get allowUntracked =>
      itemsEuroCents != null &&
      itemsEuroCents! <= CheckoutConstants.untrackedMaxItemsCents;
  List<CheckoutShippingChoice> get shippingChoices => _shippingLoading
      ? const []
      : CheckoutShippingService.choices(_shippingQuotes,
          allowUntracked: allowUntracked);
  CheckoutShippingChoice? get selectedShipping => shippingChoices
      .where((choice) => choice.id == _shippingMethod)
      .firstOrNull;
  int? get totalEuroCents {
    final items = itemsEuroCents, shipping = selectedShipping;
    return selectedCount == 0 || items == null || shipping == null
        ? null
        : items + shipping.amountCents;
  }

  bool get canReview =>
      !_disposed &&
      cart.canEdit &&
      !cart.isLoading &&
      selectedCount > 0 &&
      deliveryReady &&
      addresses?.busy != true &&
      addresses?.loading != true &&
      totalEuroCents != null &&
      _paymentMethod != null &&
      selectedItems.every((item) =>
          item.listing.isAvailable && item.quantity <= item.listing.stock);
  String get reviewBlocker {
    if (selectedCount == 0) return 'Select cards to continue.';
    if (cart.isLoading || !cart.canEdit) return 'Wait for your cart to load.';
    if (deliveryAddress == null) return 'Choose a delivery address.';
    if (!deliveryReady) return 'Complete your delivery address.';
    if (addresses?.busy == true || addresses?.loading == true) {
      return 'Wait for your address to finish updating.';
    }
    if (_shippingLoading) return 'Loading shipping options…';
    if (shippingProblems.isNotEmpty) {
      return 'Shipping is unavailable for ${shippingProblems.length} selected '
          '${shippingProblems.length == 1 ? 'parcel' : 'parcels'}. Review the shipping details.';
    }
    if (selectedShipping == null) return 'Choose an available shipping method.';
    if (_paymentMethod == null) return 'Choose a payment method.';
    if (!canReview) return 'Review item availability before continuing.';
    return 'Preview only. Payment is not available yet.';
  }

  void selectShipping(String id) {
    if (_disposed || !shippingChoices.any((choice) => choice.id == id)) return;
    _shippingMethod = id;
    notifyListeners();
  }

  /// Excludes only this current problem parcel from the temporary purchase.
  /// The shared cart and its stored quantities remain unchanged.
  bool excludeShippingParcel(String id) {
    if (_disposed || !cart.canEdit || cart.isLoading || _shippingLoading) {
      return false;
    }
    final parcel = shippingProblems
        .where((quote) => quote.parcel.id == id)
        .firstOrNull
        ?.parcel;
    if (parcel == null || parcel.listingIds.isEmpty) return false;
    for (final listingId in parcel.listingIds) {
      if (_items.containsKey(listingId)) _selected[listingId] = 0;
    }
    _scheduleShipping();
    notifyListeners();
    return true;
  }

  void selectPayment(CheckoutPaymentMethod method) {
    if (_disposed || !cart.canEdit) return;
    _paymentMethod = method;
    notifyListeners();
  }

  void retryShipping() {
    _scheduleShipping(force: true);
    notifyListeners();
  }

  void refreshShippingIfStale() {
    if (_shippingLoadedAt != null &&
        DateTime.now().difference(_shippingLoadedAt!) >=
            CheckoutConstants.shippingCacheAge) {
      retryShipping();
    }
  }

  void _scheduleShipping({bool force = false}) {
    if (_disposed) return;
    if (_shippingMethod == 'untracked' && !allowUntracked) {
      _shippingMethod = null;
    }
    final address = deliveryAddress;
    final ready = address != null &&
        selectedCount > 0 &&
        cart.canEdit &&
        !cart.isLoading &&
        addresses?.busy != true &&
        addresses?.loading != true;
    final parcels = ready
        ? CheckoutShippingService.parcels(selectedItems, address)
        : <CheckoutParcel>[];
    final signature = jsonEncode([
      cart.sessionVersion,
      addresses?.scopeRevision,
      address?.id,
      for (final parcel in parcels)
        [
          parcel.id,
          parcel.request.fromCountry,
          parcel.request.toCountry,
          parcel.request.cards,
          parcel.request.toPostalCode
        ]
    ]);
    if (!force && signature == _shippingSignature) return;
    _shippingSignature = signature;
    _shippingTimer?.cancel();
    final generation = ++_shippingGeneration;
    _shippingQuotes = const [];
    _shippingLoading = parcels.isNotEmpty;
    if (force) _shippingService.clear();
    if (parcels.isEmpty) return;
    _shippingTimer = Timer(CheckoutConstants.shippingDebounce, () async {
      try {
        final quotes = await _shippingService.load(parcels);
        if (_disposed || generation != _shippingGeneration) return;
        _shippingQuotes = quotes;
      } catch (_) {
        if (_disposed || generation != _shippingGeneration) return;
        _shippingQuotes = [
          for (final parcel in parcels)
            CheckoutParcelQuote(parcel: parcel, failed: true)
        ];
      }
      if (_disposed || generation != _shippingGeneration) return;
      _shippingLoading = false;
      _shippingLoadedAt = DateTime.now();
      if (!shippingChoices.any((choice) => choice.id == _shippingMethod)) {
        _shippingMethod = null;
      }
      notifyListeners();
    });
  }

  String? _deliveryAddressId;
  int? _addressScope;
  ShippingAddress? get deliveryAddress {
    final book = addresses;
    if (book == null ||
        !book.authenticated ||
        !book.loaded ||
        book.error != null) {
      return null;
    }
    return book.items.where((a) => a.id == _deliveryAddressId).firstOrNull ??
        book.items.where((a) => a.isDefault).firstOrNull ??
        book.items.firstOrNull;
  }

  void selectDeliveryAddress(String id) {
    final book = addresses;
    if (_disposed ||
        book == null ||
        !book.loaded ||
        book.busy ||
        book.loading ||
        book.error != null ||
        !book.items.any((a) => a.id == id)) {
      return;
    }
    _deliveryAddressId = id;
    _addressScope = book.scopeRevision;
    _scheduleShipping();
    notifyListeners();
  }

  void _addressChanged() {
    if (_disposed) return;
    final book = addresses!;
    if (_addressScope != book.scopeRevision) {
      _shippingService.clear();
      _shippingMethod = null;
      _paymentMethod = null;
    }
    if (_addressScope != book.scopeRevision ||
        !book.items.any((a) => a.id == _deliveryAddressId)) {
      _deliveryAddressId = null;
    }
    _addressScope = book.scopeRevision;
    _scheduleShipping();
    notifyListeners();
  }

  List<CheckoutGroup> _groups = const [];
  List<CheckoutPile> _piles = const [];
  Map<String, ListingCartItem> _items = {};
  final _selected = <String, int>{};
  final _active = <CheckoutGroupKey, String>{};
  final _activeGroups = <String, CheckoutGroupKey>{};
  ({
    ListingCartItem item,
    int selectedBefore,
    int selectedAfter,
    int session
  })? _removal;
  bool _disposed = false;

  bool get canUndo =>
      !_disposed &&
      _removal != null &&
      _removal!.session == cart.sessionVersion &&
      cart.canEdit;
  ListingCartItem? get removedItem => canUndo ? _removal?.item : null;
  CheckoutGroup activeGroup(CheckoutPile pile) =>
      pile.groups.firstWhere((group) => group.key == _activeGroups[pile.id],
          orElse: () => pile.groups.first);
  void selectPileGroup(CheckoutPile pile, CheckoutGroupKey key) {
    if (_disposed || !pile.groups.any((group) => group.key == key)) return;
    _activeGroups[pile.id] = key;
    notifyListeners();
  }

  List<CheckoutGroup> get groups => _groups;
  List<CheckoutPile> get piles => _piles;
  int selectedQuantity(String id) => _selected[id] ?? 0;
  int get selectedCount => _selected.values.fold(0, (sum, n) => sum + n);
  double get selectedTotalPkn => _items.values.fold(
      0,
      (sum, item) =>
          sum + item.listing.pricePkn * selectedQuantity(item.listing.id));
  List<ListingCartItem> get selectedItems => List.unmodifiable(_items.values
      .where((item) => selectedQuantity(item.listing.id) > 0)
      .map((item) => item.withQuantity(selectedQuantity(item.listing.id))));
  int selectedIn(CheckoutGroup group) => group.offers
      .fold(0, (sum, item) => sum + selectedQuantity(item.listing.id));
  bool? selectionFor(CheckoutGroup group) {
    final count = selectedIn(group);
    return count == 0
        ? false
        : count == group.quantity
            ? true
            : null;
  }

  ListingCartItem activeOffer(CheckoutGroup group) =>
      group.offers.firstWhere((item) => item.listing.id == _active[group.key],
          orElse: () => group.offers.first);

  void selectOffer(CheckoutGroup group, String id) {
    if (!group.offers.any((item) => item.listing.id == id) ||
        !_items.containsKey(id) ||
        _active[group.key] == id) {
      return;
    }
    _active[group.key] = id;
    notifyListeners();
  }

  void selectGroup(CheckoutGroup group, bool selected) {
    if (!cart.canEdit) return;
    for (final item in group.offers) {
      final current = _items[item.listing.id];
      if (current != null) {
        _selected[item.listing.id] = selected ? current.quantity : 0;
      }
    }
    _scheduleShipping();
    notifyListeners();
  }

  void selectAll(bool selected) {
    if (!cart.canEdit) return;
    for (final item in _items.values) {
      _selected[item.listing.id] = selected ? item.quantity : 0;
    }
    _scheduleShipping();
    notifyListeners();
  }

  void setSelectedQuantity(String id, int quantity) {
    final item = _items[id];
    if (!cart.canEdit || item == null) return;
    final next = quantity.clamp(0, item.quantity);
    if (_selected[id] == next) return;
    _selected[id] = next;
    _scheduleShipping();
    notifyListeners();
  }

  bool removeCopy(String id) {
    final item = _items[id];
    if (_disposed || !cart.canEdit || item == null) return false;
    final before = selectedQuantity(id);
    final session = cart.sessionVersion;
    cart.decreaseListing(id);
    if (_disposed || session != cart.sessionVersion) return false;
    if (cart.listingItems.any(
        (row) => row.listing.id == id && row.quantity != item.quantity - 1)) {
      return false;
    }
    _removal = (
      item: item,
      selectedBefore: before,
      selectedAfter: selectedQuantity(id),
      session: session
    );
    notifyListeners();
    return true;
  }

  bool undoRemoval() {
    if (!canUndo) return false;
    final removal = _removal!;
    final selected = selectedQuantity(removal.item.listing.id) +
        removal.selectedBefore -
        removal.selectedAfter;
    _removal = null;
    final restored = cart.restoreListingCopy(removal.item);
    if (restored) {
      final item = _items[removal.item.listing.id];
      if (item != null) {
        _selected[item.listing.id] = selected.clamp(0, item.quantity);
        for (final pile in _piles) {
          for (final group in pile.groups) {
            if (group.offers.any((row) => row.listing.id == item.listing.id)) {
              _active[group.key] = item.listing.id;
              _activeGroups[pile.id] = group.key;
            }
          }
        }
      }
    }
    _scheduleShipping();
    notifyListeners();
    return restored;
  }

  void removeOffer(String id) {
    if (_disposed || !cart.canEdit) return;
    _removal = null;
    cart.removeListing(id);
  }

  void _synchronize() {
    final previous = _items;
    _items = {for (final item in cart.listingItems) item.listing.id: item};
    _selected.removeWhere((id, _) => !_items.containsKey(id));
    for (final item in _items.values) {
      final id = item.listing.id;
      final selected = _selected[id];
      _selected[id] = selected == null || selected == previous[id]?.quantity
          ? item.quantity
          : selected.clamp(0, item.quantity);
    }
    _groups = CheckoutService.group(_items.values);
    _piles = CheckoutService.piles(_groups);
    _activeGroups.removeWhere((id, key) => !_piles.any((pile) =>
        pile.id == id && pile.groups.any((group) => group.key == key)));
    _active.removeWhere((key, _) => !_groups.any((group) => group.key == key));
    for (final group in _groups) {
      if (!group.offers.any((item) => item.listing.id == _active[group.key])) {
        _active[group.key] = group.offers.first.listing.id;
      }
    }
  }

  void _changed() {
    if (_checkoutSession != cart.sessionVersion) {
      _checkoutSession = cart.sessionVersion;
      _shippingService.clear();
      _shippingMethod = null;
      _paymentMethod = null;
    }
    if (cart.isLoading ||
        (_removal != null && _removal!.session != cart.sessionVersion)) {
      _removal = null;
    }
    _synchronize();
    _scheduleShipping();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _removal = null;
    _shippingTimer?.cancel();
    _shippingGeneration++;
    _shippingService.clear();
    cart.removeListener(_changed);
    addresses?.removeListener(_addressChanged);
    super.dispose();
  }
}
