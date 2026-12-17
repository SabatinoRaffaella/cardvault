import 'package:flutter/material.dart';

abstract final class ShippingAddressStyle {
  static const fieldGap = 12.0;
  static const pairMinWidth = 280.0;

  static InputDecoration field(String label, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        isDense: true,
        counterText: '',
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      );
}
