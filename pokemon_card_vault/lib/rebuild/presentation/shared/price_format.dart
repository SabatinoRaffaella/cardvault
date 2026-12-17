String pknPrice(double value) =>
    '${value.toStringAsFixed(2).replaceAll('.', ',')} PKN';

/// Checkout arithmetic uses integer EUR cents throughout.
String euroPrice(int cents) => '€${(cents / 100).toStringAsFixed(2)}';
