import 'package:flutter/material.dart';

abstract final class NotificationsStyle {
  static const important = Color(0xFFBD3E47);
  static const offers = Color(0xFF16856B);
  static const offerBlue = Color(0xFF277DA8);
  static Color paper(ThemeData theme) => Color.lerp(
      theme.colorScheme.surface,
      const Color(0xFFFFF3D9),
      theme.brightness == Brightness.dark ? .08 : .65)!;
}
