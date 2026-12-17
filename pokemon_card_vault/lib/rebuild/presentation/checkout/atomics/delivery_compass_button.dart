import 'package:flutter/material.dart';

/// Vector recreation of the compass in the supplied Checkout mockup.
class DeliveryCompassButton extends StatelessWidget {
  const DeliveryCompassButton(
      {super.key, required this.onPressed, this.selected = false});
  final VoidCallback onPressed;
  final bool selected;
  @override
  Widget build(BuildContext context) => IconButton(
      tooltip: 'Delivery & payment',
      onPressed: onPressed,
      iconSize: 38,
      icon: Badge(
          isLabelVisible: selected,
          label: const Icon(Icons.check, size: 10),
          child: const SizedBox(
              width: 38,
              height: 38,
              child: CustomPaint(painter: _CompassPainter()))));
}

class _CompassPainter extends CustomPainter {
  const _CompassPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 2;
    canvas.drawCircle(center, radius, Paint()..color = const Color(0xFF92A4BC));
    canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = const Color(0xFFD8E1ED)
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke);
    final north = Offset(center.dx, center.dy - radius + 3);
    final south = Offset(center.dx, center.dy + radius - 3);
    final left = Offset(center.dx - radius * .48, center.dy);
    final right = Offset(center.dx + radius * .48, center.dy);
    canvas.drawPath(
        Path()
          ..moveTo(north.dx, north.dy)
          ..lineTo(right.dx, right.dy)
          ..lineTo(left.dx, left.dy)
          ..close(),
        Paint()..color = const Color(0xFFFFCFCD));
    canvas.drawPath(
        Path()
          ..moveTo(south.dx, south.dy)
          ..lineTo(left.dx, left.dy)
          ..lineTo(right.dx, right.dy)
          ..close(),
        Paint()..color = const Color(0xFF3B74CC));
    canvas.drawPath(
        Path()
          ..moveTo(north.dx, north.dy)
          ..lineTo(left.dx, left.dy)
          ..lineTo(center.dx, center.dy - 5)
          ..lineTo(right.dx, right.dy)
          ..close(),
        Paint()
          ..color = const Color(0xFFCF3346)
          ..strokeWidth = 1
          ..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(_CompassPainter oldDelegate) => false;
}
