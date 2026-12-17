/// Preview item conversion explicitly approved by the user; never a live FX quote.
abstract final class CheckoutConstants {
  static const previewPknPerEuro = 200.0;
  // The public site's checkout also limits untracked shipping to €20 of items.
  static const untrackedMaxItemsCents = 2000;
  static const shippingDebounce = Duration(milliseconds: 280);
  static const shippingCacheAge = Duration(minutes: 5);
}
