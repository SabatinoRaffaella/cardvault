import 'package:flutter/material.dart';
import '../../../controller/card_price_history_controller.dart';
import '../../../controller/wishlist_monitor_controller.dart';
import '../../../model/card_price_history.dart';
import '../../shared/price_format.dart';

class WishlistPriceHistory extends StatefulWidget {
  const WishlistPriceHistory(
      {super.key,
      required this.monitor,
      required this.cardId,
      required this.condition,
      required this.language});
  final WishlistMonitorController monitor;
  final String cardId, condition, language;
  @override
  State<WishlistPriceHistory> createState() => _WishlistPriceHistoryState();
}

class _WishlistPriceHistoryState extends State<WishlistPriceHistory> {
  late CardPriceHistoryController _controller;
  @override
  void initState() {
    super.initState();
    _controller = widget.monitor.createPriceHistory();
    _load();
  }

  void _load({bool force = false}) => _controller
      .load(widget.cardId, widget.condition, widget.language, force: force);
  @override
  void didUpdateWidget(WishlistPriceHistory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.monitor != widget.monitor) {
      _controller.dispose();
      _controller = widget.monitor.createPriceHistory();
    }
    if (oldWidget.monitor != widget.monitor ||
        oldWidget.cardId != widget.cardId ||
        oldWidget.condition != widget.condition ||
        oldWidget.language != widget.language) {
      _load();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final points = _controller.points;
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                  'Storico vendite · ${widget.condition} · ${widget.language} · PKN',
                  style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              if (_controller.loading) const LinearProgressIndicator(),
              if (_controller.hasError) ...[
                const Text('Storico prezzi non disponibile.'),
                Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                        onPressed: () => _load(force: true),
                        child: const Text('Riprova storico'))),
              ] else if (!_controller.loading && points.isEmpty)
                const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                        'Nessuna vendita storica per questa condizione e lingua.')),
              if (points.isNotEmpty) ...[
                Text(
                    'Mediana giornaliera · ultima: ${pknPrice(points.last.medianPkn)}',
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 12),
                Semantics(
                    label:
                        'Storico API: ${points.length} giornate di vendite in PKN',
                    child: SizedBox(
                        height: 120,
                        child: CustomPaint(
                            painter: _SalesChart(
                                points,
                                Theme.of(context).colorScheme.primary,
                                Theme.of(context)
                                    .colorScheme
                                    .outlineVariant)))),
                const SizedBox(height: 8),
                Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_date(points.first.day)),
                      Text(_date(points.last.day))
                    ]),
              ],
              const SizedBox(height: 8),
              Text(
                  'Il minimo locale per gli avvisi è calcolato sulle offerte disponibili, separatamente dallo storico vendite.',
                  style: Theme.of(context).textTheme.bodySmall),
            ]);
      });
  static String _date(DateTime d) => '${d.day}/${d.month}/${d.year}';
}

class _SalesChart extends CustomPainter {
  const _SalesChart(this.points, this.color, this.gridColor);
  final List<CardPriceHistoryPoint> points;
  final Color color, gridColor;
  @override
  void paint(Canvas canvas, Size size) {
    final prices = points.map((p) => p.medianPkn);
    final min = prices.reduce((a, b) => a < b ? a : b),
        max = prices.reduce((a, b) => a > b ? a : b);
    final span = points.last.day.difference(points.first.day).inMilliseconds;
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = .5;
    for (var i = 0; i < 4; i++) {
      final y = 8 + (size.height - 16) * i / 3;
      canvas.drawLine(Offset.zero.translate(0, y), Offset(size.width, y), grid);
    }
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final x = span == 0
          ? size.width / 2
          : size.width *
              points[i].day.difference(points.first.day).inMilliseconds /
              span;
      final y = min == max
          ? size.height / 2
          : 8 +
              (size.height - 16) *
                  (1 - (points[i].medianPkn - min) / (max - min));
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      canvas.drawCircle(Offset(x, y), 2, Paint()..color = color);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(_SalesChart old) =>
      old.points != points || old.color != color || old.gridColor != gridColor;
}
