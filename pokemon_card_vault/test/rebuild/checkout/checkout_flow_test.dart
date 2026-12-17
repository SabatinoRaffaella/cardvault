import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pokoin/rebuild/controller/cart_controller.dart';
import 'package:pokoin/rebuild/controller/checkout_controller.dart';
import 'package:pokoin/rebuild/controller/shipping_addresses_controller.dart';
import 'package:pokoin/rebuild/model/card.dart';
import 'package:pokoin/rebuild/model/cart_item.dart';
import 'package:pokoin/rebuild/model/checkout_shipping.dart';
import 'package:pokoin/rebuild/model/listing.dart';
import 'package:pokoin/rebuild/model/shipping_address.dart';
import 'package:pokoin/rebuild/presentation/checkout/checkout_screen.dart';
import 'package:pokoin/rebuild/presentation/checkout/component/checkout_review_dialog.dart';
import 'package:pokoin/rebuild/presentation/checkout/component/checkout_payment_bar.dart';
import 'package:pokoin/rebuild/presentation/checkout/component/checkout_shipping_methods.dart';
import 'package:pokoin/rebuild/provider/checkout_shipping_provider.dart';
import 'package:pokoin/rebuild/service/cart_service.dart';
import 'package:pokoin/rebuild/service/checkout_shipping_service.dart';
import 'package:pokoin/rebuild/service/shipping_addresses_service.dart';

const address = ShippingAddress(
    id: 'home',
    fullName: 'Test Recipient',
    addressLine1: 'Via Example 1',
    postalCode: '00100',
    city: 'Rome',
    countryCode: 'IT',
    isDefault: true);
const card = MarketplaceCard(
    id: '24', name: 'Pikachu', expansion: 'Set', number: '1', imageUrl: '');
MarketplaceListing offer(String id,
        {String uid = 'seller-a', double price = 200, String country = 'IT'}) =>
    MarketplaceListing(
        id: id,
        cardId: '24',
        sellerName: 'Same display name',
        country: country,
        condition: 'NM',
        language: 'EN',
        pricePkn: price,
        stock: 100,
        sourceData: {if (uid.isNotEmpty) 'sellerUid': uid});
http.Response response(http.Request request,
        {int untracked = 130, bool empty = false}) =>
    http.Response(
        jsonEncode({
          'fromCountry': request.url.queryParameters['fromCountry'],
          'toCountry': request.url.queryParameters['toCountry'],
          'cards': int.parse(request.url.queryParameters['cards']!),
          'options': empty
              ? []
              : [
                  {
                    'id': 'untracked',
                    'amountCents': untracked,
                    'currency': 'EUR',
                    'tracked': false,
                    'carrier': 'Poste Italiane',
                    'serviceName': 'Posta Ordinaria'
                  },
                  {
                    'id': 'tracked',
                    'amountCents': 499,
                    'currency': 'EUR',
                    'tracked': true,
                    'carrier': 'InPost'
                  },
                ]
        }),
        200);

class AddressApi extends ShippingAddressesService {
  int writes = 0;
  @override
  Future<List<ShippingAddress>> read(String uid) async => [address];
  @override
  Future<void> save(String uid, ShippingAddress address) async {
    writes++;
  }
}

void main() {
  test('public shipping GET validates route, count and EUR cents', () async {
    final provider =
        CheckoutShippingProvider(client: MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/marketplace-shipping-options');
      expect(request.url.queryParameters, {
        'fromCountry': 'IT',
        'toCountry': 'IT',
        'cards': '3',
        'toZip': '00100'
      });
      expect(request.headers.containsKey('authorization'), isFalse);
      return response(request);
    }));
    final options = await provider.fetch(const CheckoutShippingRequest(
        fromCountry: 'IT', toCountry: 'IT', cards: 3, toPostalCode: '00100'));
    expect(options.map((o) => o.amountCents), [130, 499]);
    final invalid = CheckoutShippingProvider(
        client:
            MockClient((request) async => response(request, untracked: -1)));
    await expectLater(
        invalid.fetch(const CheckoutShippingRequest(
            fromCountry: 'IT', toCountry: 'IT', cards: 1)),
        throwsFormatException);
    final failed = CheckoutShippingProvider(
        client: MockClient((request) async => http.Response('limited', 429)));
    await expectLater(
        failed.fetch(const CheckoutShippingRequest(
            fromCountry: 'IT', toCountry: 'IT', cards: 1)),
        throwsStateError);
  });

  test('same seller combines copies; equal seller names never merge identities',
      () {
    final parcels = CheckoutShippingService.parcels([
      ListingCartItem(card: card, listing: offer('a'), quantity: 2),
      ListingCartItem(card: card, listing: offer('b'), quantity: 1),
      ListingCartItem(
          card: card, listing: offer('c', uid: 'seller-b'), quantity: 1),
    ], address);
    expect(parcels, hasLength(2));
    expect(parcels.map((p) => p.request.cards), [3, 1]);
    expect(
        CheckoutShippingService.itemsEuroCents([
          ListingCartItem(card: card, listing: offer('a'), quantity: 2),
          ListingCartItem(
              card: card, listing: offer('b', price: 100), quantity: 1),
        ]),
        250);
  });

  test('request deduplication never removes per-seller shipping charges',
      () async {
    var gets = 0;
    final service = CheckoutShippingService(
        provider: CheckoutShippingProvider(client: MockClient((request) async {
      gets++;
      return response(request);
    })));
    final parcels = CheckoutShippingService.parcels([
      ListingCartItem(card: card, listing: offer('a'), quantity: 1),
      ListingCartItem(
          card: card, listing: offer('b', uid: 'seller-b'), quantity: 1),
    ], address);
    final quotes = await service.load(parcels);
    expect(gets, 1);
    expect(
        CheckoutShippingService.choices(quotes, allowUntracked: true)
            .firstWhere((c) => c.id == 'untracked')
            .amountCents,
        260);
    await service.load(parcels);
    expect(gets, 1);
    service.clear();
  });

  test(
      'missing seller identity and unsupported routes never become free shipping',
      () async {
    var gets = 0;
    final service = CheckoutShippingService(
        provider: CheckoutShippingProvider(client: MockClient((request) async {
      gets++;
      return response(request, empty: true);
    })));
    final unknown = CheckoutShippingService.parcels([
      ListingCartItem(card: card, listing: offer('a', uid: ''), quantity: 1),
    ], address);
    expect(
        CheckoutShippingService.choices(await service.load(unknown),
            allowUntracked: true),
        isEmpty);
    expect(gets, 0);
    final known = CheckoutShippingService.parcels([
      ListingCartItem(card: card, listing: offer('b'), quantity: 1),
    ], address);
    expect(
        CheckoutShippingService.choices(await service.load(known),
            allowUntracked: true),
        isEmpty);
    expect(gets, 1);
    service.clear();
  });

  late AddressApi api;
  late ShippingAddressesController book;
  late CartService cartService;
  late CartController cart;
  setUp(() async {
    api = AddressApi();
    book = ShippingAddressesController(service: api)..setUser('owner');
    await book.load();
    cartService = CartService();
    cart = CartController(service: cartService);
  });
  tearDown(() {
    cart.dispose();
    cartService.dispose();
    book.dispose();
  });

  testWidgets(
      'EUR total recalculates and untracked eligibility follows item value',
      (tester) async {
    cart.addListing(card, offer('a'));
    final controller = CheckoutController(cart,
        addresses: book,
        shipping: CheckoutShippingService(
            provider: CheckoutShippingProvider(
                client: MockClient((r) async => response(r)))));
    addTearDown(controller.dispose);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    controller.selectShipping('untracked');
    controller.selectPayment(CheckoutPaymentMethod.card);
    expect(controller.totalEuroCents, 230);
    expect(controller.canReview, isTrue);
    cart.addListing(card, offer('a'));
    expect(controller.totalEuroCents, isNull);
    expect(controller.canReview, isFalse);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(controller.totalEuroCents, 330);
    cart.addListing(card, offer('expensive', uid: 'seller-b', price: 5000));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(controller.allowUntracked, isFalse);
    expect(controller.selectedShipping, isNull);
    controller.selectShipping('untracked');
    expect(controller.selectedShipping, isNull);
    controller.selectShipping('tracked');
    expect(controller.totalEuroCents, 3698); // €27 items + 2 × €4.99 shipping.
    expect(api.writes, 0);
  });

  testWidgets('late shipping responses cannot restore a previous account quote',
      (tester) async {
    cart.addListing(card, offer('a'));
    final pending = Completer<http.Response>();
    http.Request? sent;
    final controller = CheckoutController(cart, addresses: book, shipping:
        CheckoutShippingService(
            provider: CheckoutShippingProvider(client: MockClient((request) {
      sent = request;
      return pending.future;
    }))));
    addTearDown(controller.dispose);
    await tester.pump(const Duration(milliseconds: 300));
    controller.selectPayment(CheckoutPaymentMethod.card);
    book.setUser(null);
    pending.complete(response(sent!));
    await tester.pumpAndSettle();
    expect(controller.shippingQuotes, isEmpty);
    expect(controller.paymentMethod, isNull);
    expect(controller.totalEuroCents, isNull);
    expect(controller.canReview, isFalse);
  });

  testWidgets(
      'compact choices collapse and review remains accessible at 320px with large text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    cart.addListing(card, offer('a'));
    final requests = <http.Request>[];
    final shipping = CheckoutShippingService(
        provider: CheckoutShippingProvider(client: MockClient((r) async {
      requests.add(r);
      return response(r);
    })));
    await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!),
        home: CheckoutScreen(cart: cart, addresses: book, shipping: shipping)));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    final screenController = tester
        .widget<CheckoutPaymentBar>(find.byType(CheckoutPaymentBar))
        .controller;
    expect(screenController.shippingChoices.map((choice) => choice.id),
        contains('untracked'),
        reason:
            'Screen quote should resolve before opening options: loading=${screenController.shippingLoading}, requests=${requests.length}');
    await tester.tap(find.byTooltip('Delivery & payment'));
    await tester.pumpAndSettle();
    final untracked = find.text('Untracked · €1.30');
    final optionsScroll = find.descendant(
        of: find.byType(BottomSheet), matching: find.byType(Scrollable));
    for (var step = 0;
        step < 30 && untracked.hitTestable().evaluate().isEmpty;
        step++) {
      await tester.drag(optionsScroll, const Offset(0, -100));
      await tester.pumpAndSettle();
    }
    expect(untracked.hitTestable(), findsOneWidget);
    await tester.tap(untracked.hitTestable());
    await tester.pumpAndSettle();
    expect(screenController.selectedShipping?.id, 'untracked');
    expect(find.byType(CheckoutShippingMethods), findsNothing);
    final pay = find.text('Card (Stripe)');
    for (var step = 0;
        step < 30 && pay.hitTestable().evaluate().isEmpty;
        step++) {
      await tester.drag(optionsScroll, const Offset(0, -100));
      await tester.pumpAndSettle();
    }
    expect(pay.hitTestable(), findsOneWidget);
    await tester.tap(pay.hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('Card (Stripe)'), findsNothing);
    final review = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byWidgetPredicate((widget) => widget is FilledButton));
    expect(tester.widget<FilledButton>(review).onPressed, isNotNull);
    await tester.tap(review);
    await tester.pumpAndSettle();
    expect(find.byType(CheckoutReviewDialog), findsOneWidget);
    expect(
        tester
            .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Confirm payment'))
            .onPressed,
        isNull);
    expect(
        find.descendant(
            of: find.byType(CheckoutReviewDialog),
            matching: find.text('€2.30')),
        findsOneWidget);
    expect(cartService.listingQuantity('a'), 1);
    expect(api.writes, 0);
    expect(
        requests.every((r) =>
            r.method == 'GET' &&
            r.url.path == '/api/marketplace-shipping-options'),
        isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}
