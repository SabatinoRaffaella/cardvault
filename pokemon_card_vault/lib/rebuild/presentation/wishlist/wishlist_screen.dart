import 'package:flutter/material.dart';
import '../../controller/wishlist_monitor_controller.dart';
import '../shared/atomics/marketplace_thumbnail.dart';
import '../shared/price_format.dart';

class WishlistScreen extends StatelessWidget {
  const WishlistScreen({super.key, required this.controller, this.onOpenCard});
  final WishlistMonitorController controller;
  final ValueChanged<String>? onOpenCard;
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Wishlist'), actions: [
        ListenableBuilder(
            listenable: controller,
            builder: (context, _) => IconButton(
                tooltip: 'Controlla prezzi (fino a 5 carte)',
                onPressed: controller.checking
                    ? null
                    : () => controller.check(force: true),
                icon: const Icon(Icons.refresh))),
      ]),
      body: SafeArea(
          child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                if (controller.loading) {
                  return const Center(child: CircularProgressIndicator());
                }
                return ListView(padding: const EdgeInsets.all(16), children: [
                  const Text(
                      'Il minimo viene confrontato per condizione e lingua. Cambiando i filtri inizia un nuovo monitoraggio.'),
                  const SizedBox(height: 12),
                  if (controller.checking) const LinearProgressIndicator(),
                  if (controller.error != null)
                    Text(controller.error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                  if (controller.watches.isEmpty)
                    const Padding(
                        padding: EdgeInsets.all(32),
                        child: Text(
                            'La tua wishlist è vuota. Tocca il cuore nei dettagli di una carta per aggiungerla.')),
                  for (final watch in controller.watches)
                    Card(
                        margin: const EdgeInsets.only(bottom: 16),
                        child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        InkWell(
                                            onTap: onOpenCard == null
                                                ? null
                                                : () => onOpenCard!(watch.id),
                                            child: MarketplaceThumbnail(
                                                imageUrl: watch.image,
                                                width: 76,
                                                height: 106)),
                                        const SizedBox(width: 14),
                                        Expanded(
                                            child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                              Text(
                                                  watch.name.isEmpty
                                                      ? 'Carta #${watch.id}'
                                                      : watch.name,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .titleMedium),
                                              const SizedBox(height: 8),
                                              Text(
                                                  'Minimo rilevato: ${watch.minimum == null ? '—' : pknPrice(watch.minimum! / 100)}'),
                                              Text(
                                                  'Offerta attuale: ${watch.current == null ? 'Non disponibile' : pknPrice(watch.current! / 100)}'),
                                              if (watch.checkedAt != null)
                                                Text(
                                                    'Controllato: ${_date(watch.checkedAt!)}',
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .bodySmall),
                                            ])),
                                        IconButton(
                                            tooltip: 'Rimuovi dalla wishlist',
                                            icon: const Icon(Icons.favorite),
                                            onPressed: controller.wishlist.busy
                                                ? null
                                                : () async {
                                                    final ok = await controller
                                                        .wishlist
                                                        .toggle(watch.id);
                                                    if (!ok &&
                                                        context.mounted) {
                                                      ScaffoldMessenger.of(
                                                              context)
                                                          .showSnackBar(
                                                              const SnackBar(
                                                                  content: Text(
                                                                      'Impossibile rimuovere la carta. Riprova.')));
                                                    }
                                                  }),
                                      ]),
                                  const SizedBox(height: 12),
                                  Wrap(spacing: 16, runSpacing: 8, children: [
                                    _Filter(
                                        label: 'Condizione',
                                        value: watch.condition,
                                        values: const [
                                          'PO',
                                          'PL',
                                          'MP',
                                          'SP',
                                          'NM',
                                          'M'
                                        ],
                                        onChanged: (v) => controller.select(
                                            watch.id, v, watch.language)),
                                    _Filter(
                                        label: 'Lingua',
                                        value: watch.language,
                                        values: const [
                                          'EN',
                                          'IT',
                                          'FR',
                                          'DE',
                                          'ES',
                                          'PT',
                                          'JA',
                                          'ZH',
                                          'KO'
                                        ],
                                        onChanged: (v) => controller.select(
                                            watch.id, watch.condition, v)),
                                  ]),
                                  const SizedBox(height: 16),
                                  Text(
                                      'Prezzi delle offerte rilevati su questo dispositivo',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall),
                                  if (watch.points.length < 2)
                                    const Padding(
                                        padding:
                                            EdgeInsets.symmetric(vertical: 20),
                                        child: Text(
                                            'Il grafico apparirà dopo almeno due rilevazioni disponibili.'))
                                  else
                                    Semantics(
                                        label:
                                            'Grafico di ${watch.points.length} prezzi rilevati',
                                        child: SizedBox(
                                            height: 100,
                                            child: CustomPaint(
                                                painter: _WatchChart(
                                                    watch.points
                                                        .map((p) => p.price)
                                                        .toList(),
                                                    Theme.of(context)
                                                        .colorScheme
                                                        .primary)))),
                                  if (watch.error != null)
                                    Text(watch.error!,
                                        style: TextStyle(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .error)),
                                ]))),
                ]);
              })));
  static String _date(int time) {
    final d = DateTime.fromMillisecondsSinceEpoch(time);
    return '${d.day}/${d.month}/${d.year} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }
}

class _Filter extends StatelessWidget {
  const _Filter(
      {required this.label,
      required this.value,
      required this.values,
      required this.onChanged});
  final String label, value;
  final List<String> values;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Text('$label: '),
        DropdownButton<String>(
            value: value,
            items: [
              for (final v in values) DropdownMenuItem(value: v, child: Text(v))
            ],
            onChanged: (v) {
              if (v != null) onChanged(v);
            }),
      ]);
}

class _WatchChart extends CustomPainter {
  const _WatchChart(this.values, this.color);
  final List<int> values;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final min = values.reduce((a, b) => a < b ? a : b);
    final max = values.reduce((a, b) => a > b ? a : b);
    final range = max == min ? 1 : max - min;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final y = max == min
          ? size.height / 2
          : 8 + (size.height - 16) * (1 - (values[i] - min) / range);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(_WatchChart old) =>
      old.values != values || old.color != color;
}
