import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pokoin/rebuild/controller/cart_controller.dart';
import 'package:pokoin/rebuild/controller/checkout_controller.dart';
import 'package:pokoin/rebuild/controller/shipping_addresses_controller.dart';
import 'package:pokoin/rebuild/controller/shipping_map_controller.dart';
import 'package:pokoin/rebuild/model/shipping_address.dart';
import 'package:pokoin/rebuild/model/shipping_map_location.dart';
import 'package:pokoin/rebuild/presentation/checkout/checkout_screen.dart';
import 'package:pokoin/rebuild/provider/shipping_map_provider.dart';
import 'package:pokoin/rebuild/service/cart_service.dart';
import 'package:pokoin/rebuild/service/shipping_addresses_service.dart';
import 'package:pokoin/rebuild/service/shipping_map_service.dart';

const home = ShippingAddress(
    id: 'home',
    label: 'Casa',
    fullName: 'Test Recipient',
    addressLine1: 'Via Esempio 1',
    addressLine2: 'Interno 2',
    postalCode: '00100',
    city: 'Roma',
    countryCode: 'IT',
    phoneNumber: '12345',
    isDefault: true);
const work = ShippingAddress(
    id: 'work',
    label: 'Ufficio',
    fullName: 'Test Recipient',
    addressLine1: 'Via Test 2',
    postalCode: '20100',
    city: 'Milano',
    countryCode: 'IT');

class _Addresses extends ShippingAddressesService {
  List<ShippingAddress> rows = [home, work];
  int writes = 0;
  bool fail = false;
  @override
  Future<List<ShippingAddress>> read(String uid) async {
    if (fail) throw StateError('offline');
    return rows;
  }

  @override
  Future<void> save(String uid, ShippingAddress address) async {
    writes++;
    rows = [...rows.where((a) => a.id != address.id), address];
  }

  @override
  Future<void> remove(String uid, String id) async {
    writes++;
    rows = rows.where((a) => a.id != id).toList();
  }
}

class _Maps extends ShippingMapProvider {
  final lookups = <Completer<ShippingMapLocation?>>[];
  Uri? opened;
  @override
  Future<bool> configured() async => false;
  @override
  Future<ShippingMapLocation?> locate(String query) {
    final pending = Completer<ShippingMapLocation?>();
    lookups.add(pending);
    return pending.future;
  }

  @override
  Future<bool> open(Uri uri) async {
    opened = uri;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Addresses api;
  late ShippingAddressesController book;
  late CartService service;
  late CartController cart;
  late CheckoutController checkout;
  setUp(() {
    api = _Addresses();
    book = ShippingAddressesController(service: api)..setUser('alice');
    service = CartService();
    cart = CartController(service: service);
    checkout = CheckoutController(cart, addresses: book);
  });
  tearDown(() {
    checkout.dispose();
    cart.dispose();
    service.dispose();
    book.dispose();
  });

  test(
      'delivery defaults to saved default; radio selection never writes the account',
      () async {
    expect(checkout.deliveryAddress, isNull);
    await book.load();
    expect(checkout.deliveryAddress?.id, 'home');
    checkout.selectDeliveryAddress('work');
    expect(checkout.deliveryAddress?.id, 'work');
    expect(api.writes, 0);
    expect(book.items.first.isDefault, isTrue);
    checkout.selectDeliveryAddress('unknown');
    expect(checkout.deliveryAddress?.id, 'work');
  });
  test('selection follows edits and falls back after removal', () async {
    await book.load();
    checkout.selectDeliveryAddress('work');
    await book.save(ShippingAddress.fromJson(
        {...work.toJson(), 'id': 'work', 'city': 'Torino'}));
    expect(checkout.deliveryAddress?.city, 'Torino');
    await book.remove('work');
    expect(checkout.deliveryAddress?.id, 'home');
    await book.remove('home');
    expect(checkout.deliveryAddress, isNull);
  });
  test('account switches clear selection even when the new account reuses IDs',
      () async {
    await book.load();
    checkout.selectDeliveryAddress('work');
    book.setUser('bob');
    expect(checkout.deliveryAddress, isNull);
    await book.load();
    expect(checkout.deliveryAddress?.id, 'home');
    book.setUser(null);
    expect(checkout.deliveryAddress, isNull);
  });
  test('failed address refresh hides stale delivery until a successful retry',
      () async {
    await book.load();
    checkout.selectDeliveryAddress('work');
    api.fail = true;
    await book.load();
    expect(checkout.deliveryAddress, isNull);
    checkout.selectDeliveryAddress('home');
    api.fail = false;
    await book.load();
    expect(checkout.deliveryAddress?.id, 'work');
  });
  test(
      'postal suggestion preserves manual personal fields and missing postal fields',
      () {
    final applied = ShippingMapController.applySuggestion(home,
        const ShippingAddress(addressLine1: 'Via Nuova 3', city: 'Milano'));
    expect(applied.addressLine1, 'Via Nuova 3');
    expect(applied.city, 'Milano');
    expect(applied.postalCode, home.postalCode);
    expect(applied.id, home.id);
    expect(applied.label, home.label);
    expect(applied.fullName, home.fullName);
    expect(applied.phoneNumber, home.phoneNumber);
    expect(applied.addressLine2, home.addressLine2);
    expect(applied.isDefault, isTrue);
    expect(applied.toJson().containsKey('latitude'), isFalse);
  });
  test(
      'Maps URLs encode postal fields and exclude recipient, phone and apartment',
      () async {
    final maps = _Maps();
    final controller =
        ShippingMapController(service: ShippingMapService(provider: maps));
    addTearDown(controller.dispose);
    await controller.initialize();
    expect(controller.configured, isFalse);
    await controller.openAddress(home);
    expect(maps.opened?.host, 'www.google.com');
    expect(maps.opened?.queryParameters,
        {'api': '1', 'query': 'Via Esempio 1, 00100, Roma, IT'});
    expect(maps.opened.toString(), isNot(contains('12345')));
    expect(maps.opened.toString(), isNot(contains('Recipient')));
    expect(maps.opened.toString(), isNot(contains('Interno')));
  });
  test('map lookups ignore stale results and finish safely after disposal',
      () async {
    final maps = _Maps();
    final controller =
        ShippingMapController(service: ShippingMapService(provider: maps));
    final first = controller.showAddress(home);
    final second = controller.showAddress(work);
    maps.lookups[1].complete(const ShippingMapLocation(45, 9));
    await second;
    maps.lookups[0].complete(const ShippingMapLocation(41, 12));
    await first;
    expect(controller.point?.latitude, 45);
    final last = controller.showAddress(home);
    controller.dispose();
    maps.lookups[2].completeError(StateError('offline'));
    await last;
  });
  testWidgets(
      'compass opens saved address radio menu and supports manual edit without Maps',
      (tester) async {
    const channel = MethodChannel('pokoin.delivery/maps');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel, (call) async => call.method == 'configured' ? false : null);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(
        MaterialApp(home: CheckoutScreen(cart: cart, addresses: book)));
    await tester.tap(find.byTooltip('Delivery & payment'));
    await tester.pumpAndSettle();
    expect(find.text('Delivery & payment'), findsWidgets);
    await tester.tap(find.text('Delivery address'));
    await tester.pumpAndSettle();
    expect(find.byType(RadioListTile<String>), findsNWidgets(2));
    await tester.tap(find.text('Ufficio'));
    await tester.pumpAndSettle();
    expect(find.text('Ufficio · Milano · IT'), findsOneWidget);
    await tester.tap(find.text('Delivery address'));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
            .groupValue,
        'work');
    expect(api.writes, 0);
    await tester.tap(find.byTooltip('Edit address').last);
    await tester.pumpAndSettle();
    final street = find.widgetWithText(TextFormField, 'Indirizzo');
    await tester.enterText(street, 'Via Modificata 7');
    await tester.pumpAndSettle();
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Salva indirizzo'));
    await tester.pumpAndSettle();
    expect(find.text('Apri Google Maps'), findsOneWidget);
    await tester.tap(find.text('Salva indirizzo'));
    await tester.pumpAndSettle();
    expect(api.writes, 1);
    expect(book.items.firstWhere((a) => a.id == 'work').addressLine1,
        'Via Modificata 7');
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}
