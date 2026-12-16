import 'package:flutter/material.dart';
import '../../controller/wishlist_monitor_controller.dart';
import '../../constants/wishlist_constants.dart';
import '../shared/atomics/marketplace_thumbnail.dart';
import '../shared/price_format.dart';
import 'component/wishlist_price_history.dart';

class WishlistScreen extends StatefulWidget {
  const WishlistScreen({super.key, required this.controller, this.onOpenCard});
  final WishlistMonitorController controller;
  final ValueChanged<String>? onOpenCard;
  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends State<WishlistScreen> {
  WishlistMonitorController get controller => widget.controller;
  ValueChanged<String>? get onOpenCard => widget.onOpenCard;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) controller.setWishlistVisible(true);
    });
  }

  @override
  void dispose() {
    controller.setWishlistVisible(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Wishlist'), actions: [
        ListenableBuilder(
            listenable: controller,
            builder: (context, _) => IconButton(
                tooltip: 'Ricarica wishlist e controlla i prezzi',
                onPressed: controller.checking ? null : controller.retry,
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
                  if (controller.error != null) ...[
                    Text(controller.error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                    Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                            onPressed:
                                controller.checking ? null : controller.retry,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Riprova caricamento'))),
                  ],
                  if (controller.watches.isEmpty && controller.error == null)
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
                                                surface:
                                                    ArtworkSurface.wishlist,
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
                                        values: wishlistConditions,
                                        onChanged: (v) => controller.select(
                                            watch.id, v, watch.language)),
                                    _Filter(
                                        label: 'Lingua',
                                        value: watch.language,
                                        values: wishlistLanguages,
                                        onChanged: (v) => controller.select(
                                            watch.id, watch.condition, v)),
                                  ]),
                                  const SizedBox(height: 16),
                                  WishlistPriceHistory(
                                      key: ValueKey(watch.id),
                                      monitor: controller,
                                      cardId: watch.id,
                                      condition: watch.condition,
                                      language: watch.language),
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
