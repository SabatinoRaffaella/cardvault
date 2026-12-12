import 'package:flutter/material.dart';
import '../../controller/notification_preferences_controller.dart';
import '../../model/notification_preferences.dart';
import '../../style/notifications_style.dart';
import '../../controller/wishlist_monitor_controller.dart';
import '../wishlist/wishlist_screen.dart';

class NotificationCenter extends StatefulWidget {
  const NotificationCenter({super.key, this.monitor});
  final WishlistMonitorController? monitor;
  @override
  State<NotificationCenter> createState() => _NotificationCenterState();
}

class _NotificationCenterState extends State<NotificationCenter> {
  final _controller = NotificationPreferencesController();
  @override
  void initState() {
    super.initState();
    _controller.load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Notification Center')),
      body: SafeArea(
          child: ListenableBuilder(
              listenable: _controller,
              builder: (context, _) {
                if (_controller.loading) {
                  return const Center(child: CircularProgressIndicator());
                }
                final prefs = _controller.preferences;
                final enabled = !_controller.saving && _controller.loaded;
                const weekdays = [
                  'Lunedì',
                  'Martedì',
                  'Mercoledì',
                  'Giovedì',
                  'Venerdì',
                  'Sabato',
                  'Domenica'
                ];
                return Center(
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 680),
                        child: ListView(
                            padding: const EdgeInsets.all(20),
                            children: [
                              Text('Le tue notifiche',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(fontFamily: 'serif')),
                              const SizedBox(height: 8),
                              const Text(
                                  'Scegli dove ricevere gli avvisi e quando controllare i prezzi della wishlist.'),
                              const SizedBox(height: 20),
                              SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  secondary:
                                      const Icon(Icons.auto_stories_outlined),
                                  title: const Text('Avvisi nel diario'),
                                  subtitle: const Text(
                                      'Preferenza per le notifiche dentro l’app'),
                                  value: prefs.inApp,
                                  onChanged: enabled
                                      ? (v) => _controller
                                          .save(prefs.copyWith(inApp: v))
                                      : null),
                              SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  secondary: const Icon(
                                      Icons.notifications_active_outlined),
                                  title: const Text('Notifiche sul telefono'),
                                  subtitle: const Text(
                                      'Avvisi locali Android anche con app chiusa. È richiesto il permesso notifiche.'),
                                  value: prefs.phone,
                                  onChanged: enabled
                                      ? (v) => _controller
                                          .save(prefs.copyWith(phone: v))
                                      : null),
                              const Divider(height: 32),
                              Text('Controllo prezzi',
                                  style:
                                      Theme.of(context).textTheme.titleLarge),
                              const SizedBox(height: 16),
                              DropdownButtonFormField<PriceCheckFrequency>(
                                  key: ValueKey(
                                      'frequency-${prefs.frequency}-${_controller.saving}'),
                                  initialValue: prefs.frequency,
                                  decoration: const InputDecoration(
                                      labelText: 'Frequenza'),
                                  items: const [
                                    DropdownMenuItem(
                                        value: PriceCheckFrequency.daily,
                                        child: Text('Giornaliera')),
                                    DropdownMenuItem(
                                        value: PriceCheckFrequency.weekly,
                                        child: Text('Settimanale')),
                                    DropdownMenuItem(
                                        value: PriceCheckFrequency.monthly,
                                        child: Text('Mensile')),
                                  ],
                                  onChanged: enabled
                                      ? (v) {
                                          if (v != null) {
                                            _controller.save(
                                                prefs.copyWith(frequency: v));
                                          }
                                        }
                                      : null),
                              if (prefs.frequency ==
                                  PriceCheckFrequency.weekly) ...[
                                const SizedBox(height: 16),
                                DropdownButtonFormField<int>(
                                    key: ValueKey(
                                        'weekday-${prefs.weekday}-${_controller.saving}'),
                                    initialValue: prefs.weekday,
                                    decoration: const InputDecoration(
                                        labelText: 'Giorno della settimana'),
                                    items: [
                                      for (var i = 0; i < weekdays.length; i++)
                                        DropdownMenuItem(
                                            value: i + 1,
                                            child: Text(weekdays[i]))
                                    ],
                                    onChanged: enabled
                                        ? (v) {
                                            if (v != null) {
                                              _controller.save(
                                                  prefs.copyWith(weekday: v));
                                            }
                                          }
                                        : null),
                              ],
                              if (prefs.frequency ==
                                  PriceCheckFrequency.monthly) ...[
                                const SizedBox(height: 16),
                                DropdownButtonFormField<int>(
                                    key: ValueKey(
                                        'monthDay-${prefs.monthDay}-${_controller.saving}'),
                                    initialValue: prefs.monthDay,
                                    decoration: const InputDecoration(
                                        labelText: 'Giorno del mese (1–28)'),
                                    items: [
                                      for (var i = 1; i <= 28; i++)
                                        DropdownMenuItem(
                                            value: i, child: Text('$i'))
                                    ],
                                    onChanged: enabled
                                        ? (v) {
                                            if (v != null) {
                                              _controller.save(
                                                  prefs.copyWith(monthDay: v));
                                            }
                                          }
                                        : null),
                              ],
                              const SizedBox(height: 12),
                              ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(Icons.schedule),
                                  title: const Text('Orario locale'),
                                  subtitle: Text(TimeOfDay(
                                          hour: prefs.hour,
                                          minute: prefs.minute)
                                      .format(context)),
                                  trailing: const Icon(Icons.edit_outlined),
                                  onTap: enabled
                                      ? () async {
                                          final time = await showTimePicker(
                                              context: context,
                                              initialTime: TimeOfDay(
                                                  hour: prefs.hour,
                                                  minute: prefs.minute));
                                          if (!mounted || time == null) return;
                                          await _controller.save(prefs.copyWith(
                                              hour: time.hour,
                                              minute: time.minute));
                                        }
                                      : null),
                              const SizedBox(height: 16),
                              Card(
                                  color: NotificationsStyle.offers
                                      .withValues(alpha: .08),
                                  child: const Padding(
                                      padding: EdgeInsets.all(16),
                                      child: Text(
                                          'Un avviso solo per un nuovo minimo\n\nIl primo controllo registra il prezzo di riferimento. '
                                          'Riceverai un avviso soltanto quando il prezzo scende sotto il minimo già rilevato '
                                          'per la stessa carta, condizione e lingua.'))),
                              const SizedBox(height: 12),
                              const Text(
                                  'Su Android i controlli funzionano anche senza app aperta. L’orario è indicativo: risparmio energetico, rete e arresto forzato possono ritardare o sospendere i controlli. Su iOS il monitoraggio in background non è attivo.'),
                              if (widget.monitor != null)
                                ListTile(
                                    leading: const Icon(Icons.favorite_outline),
                                    title: const Text(
                                        'Carte monitorate nella Wishlist'),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () => Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                            builder: (_) => WishlistScreen(
                                                controller: widget.monitor!)))),
                              if (_controller.saving)
                                const Padding(
                                    padding: EdgeInsets.only(top: 12),
                                    child: LinearProgressIndicator()),
                              if (_controller.error != null) ...[
                                const SizedBox(height: 12),
                                Text(_controller.error!,
                                    style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .error)),
                                TextButton(
                                    onPressed: !_controller.saving
                                        ? _controller.load
                                        : null,
                                    child: const Text('Ricarica preferenze')),
                              ],
                            ])));
              })));
}
