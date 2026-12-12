import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../style/notifications_style.dart';
import '../../model/app_notification.dart';
import 'notification_center.dart';
import '../../controller/wishlist_monitor_controller.dart';

/// Apre il diario immediatamente sotto la campanella.
Future<void> showNotificationsSheet(
  BuildContext context, {
  List<AppNotification> notifications = const [],
  ValueChanged<String>? onDismiss,
  WishlistMonitorController? monitor,
}) async {
  await monitor?.refresh();
  if (!context.mounted) return;
  final box = context.findRenderObject();
  final anchor = box is RenderBox
      ? box.localToGlobal(Offset(0, box.size.height)).dy
      : null;
  await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Chiudi notifiche',
      barrierColor: Colors.black26,
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (context, animation, secondary, child) =>
          FadeTransition(
              opacity: animation,
              child: SlideTransition(
                  position:
                      Tween(begin: const Offset(0, -.06), end: Offset.zero)
                          .animate(CurvedAnimation(
                              parent: animation, curve: Curves.easeOutCubic)),
                  child: child)),
      pageBuilder: (context, _, secondary) => ListenableBuilder(
          listenable: monitor ?? Listenable.merge(const []),
          builder: (_, child) => _NotificationDrawer(
              anchor: anchor,
              notifications: monitor?.notifications ?? notifications,
              onDismiss: monitor == null
                  ? onDismiss
                  : (id) {
                      monitor.dismiss(id);
                    },
              monitor: monitor)));
}

class _NotificationDrawer extends StatelessWidget {
  const _NotificationDrawer(
      {required this.anchor,
      required this.notifications,
      this.onDismiss,
      this.monitor});
  final WishlistMonitorController? monitor;
  final double? anchor;
  final List<AppNotification> notifications;
  final ValueChanged<String>? onDismiss;
  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final top = math.min(anchor ?? media.padding.top + kToolbarHeight,
            media.size.height * .35) +
        8;
    return SafeArea(
        top: false,
        child: Padding(
            padding: EdgeInsets.fromLTRB(12, top, 12, 12),
            child: Align(
                alignment: Alignment.topRight,
                child: SizedBox(
                    width: 430,
                    height: math.min(
                        490,
                        math.max(
                            0,
                            media.size.height -
                                top -
                                media.padding.bottom -
                                24)),
                    child: NotificationJournal(
                        notifications: notifications,
                        onDismiss: onDismiss,
                        monitor: monitor)))));
  }
}

class Notifications extends StatelessWidget {
  const Notifications(
      {super.key,
      this.initialCategory = NotificationCategory.important,
      this.notifications = const [],
      this.onDismiss,
      this.monitor});
  final WishlistMonitorController? monitor;
  final NotificationCategory initialCategory;
  final List<AppNotification> notifications;
  final ValueChanged<String>? onDismiss;
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Diario delle notifiche')),
      body: SafeArea(
          child: Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: ListenableBuilder(
                          listenable: monitor ?? Listenable.merge(const []),
                          builder: (_, child) => NotificationJournal(
                              initialCategory: initialCategory,
                              fullPage: true,
                              notifications:
                                  monitor?.notifications ?? notifications,
                              monitor: monitor,
                              onDismiss: onDismiss)))))));
}

class NotificationJournal extends StatefulWidget {
  const NotificationJournal(
      {super.key,
      this.initialCategory = NotificationCategory.important,
      this.fullPage = false,
      this.notifications = const [],
      this.onDismiss,
      this.monitor});
  final WishlistMonitorController? monitor;
  final NotificationCategory initialCategory;
  final bool fullPage;
  final List<AppNotification> notifications;
  final ValueChanged<String>? onDismiss;
  @override
  State<NotificationJournal> createState() => _NotificationJournalState();
}

class _NotificationJournalState extends State<NotificationJournal> {
  late NotificationCategory _category = widget.initialCategory;
  final _dismissed = <String>{};
  void _dismiss(String id) {
    setState(() => _dismissed.add(id));
    widget.onDismiss?.call(id);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final offers = _category == NotificationCategory.offers;
    final accent =
        offers ? NotificationsStyle.offers : NotificationsStyle.important;
    final visible = widget.notifications
        .where((n) => n.category == _category && !_dismissed.contains(n.id))
        .toList();
    return Material(
        color: NotificationsStyle.paper(theme),
        elevation: widget.fullPage ? 1 : 16,
        shadowColor: Colors.black38,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          Positioned.fill(
              child: CustomPaint(
                  painter: _PaperLines(
                      color:
                          theme.colorScheme.onSurface.withValues(alpha: .07)))),
          Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 10,
              child: ColoredBox(
                  color: theme.colorScheme.primary.withValues(alpha: .35))),
          Padding(
              padding: const EdgeInsets.fromLTRB(26, 16, 12, 12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      Icon(Icons.auto_stories_outlined,
                          size: 22, color: accent),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text('Notifiche',
                              style: theme.textTheme.titleLarge?.copyWith(
                                  fontFamily: 'serif',
                                  fontWeight: FontWeight.w700))),
                      IconButton(
                          tooltip: 'Notification Center',
                          onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                  builder: (_) => NotificationCenter(
                                      monitor: widget.monitor))),
                          icon: const Icon(Icons.settings_outlined, size: 22)),
                      if (!widget.fullPage)
                        IconButton(
                            tooltip: 'Chiudi notifiche',
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close, size: 20)),
                    ]),
                    const SizedBox(height: 8),
                    Expanded(
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Expanded(
                              child: visible.isNotEmpty
                                  ? ListView(children: [
                                      Align(
                                          alignment: Alignment.centerRight,
                                          child: TextButton(
                                              onPressed: () {
                                                for (final n in visible) {
                                                  _dismiss(n.id);
                                                }
                                              },
                                              child: const Text('Svuota'))),
                                      for (final notice in visible)
                                        Container(
                                            margin: const EdgeInsets.only(
                                                right: 12, bottom: 12),
                                            padding: const EdgeInsets.only(
                                                left: 12, top: 8, bottom: 8),
                                            decoration: BoxDecoration(
                                                color: accent.withValues(
                                                    alpha: .06),
                                                border: Border(
                                                    left: BorderSide(
                                                        color: accent,
                                                        width: 3))),
                                            child: Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Expanded(
                                                      child: Column(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                        Text(
                                                            offers
                                                                ? 'OFFERTA'
                                                                : 'IMPORTANTE',
                                                            style: TextStyle(
                                                                color: accent,
                                                                fontSize: 10,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800)),
                                                        const SizedBox(
                                                            height: 4),
                                                        Text(notice.title,
                                                            style: const TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700)),
                                                        const SizedBox(
                                                            height: 4),
                                                        Text(notice.message),
                                                      ])),
                                                  IconButton(
                                                      tooltip:
                                                          'Rimuovi notifica',
                                                      onPressed: () =>
                                                          _dismiss(notice.id),
                                                      icon: Icon(Icons.close,
                                                          size: 18,
                                                          color: accent)),
                                                ])),
                                    ])
                                  : SingleChildScrollView(
                                      child: Padding(
                                          padding:
                                              const EdgeInsets.only(right: 12),
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                    offers
                                                        ? 'Le tue offerte'
                                                        : 'Avvisi importanti',
                                                    style: theme
                                                        .textTheme.titleSmall
                                                        ?.copyWith(
                                                            color: accent)),
                                                const SizedBox(height: 36),
                                                Icon(
                                                    offers
                                                        ? Icons
                                                            .local_offer_outlined
                                                        : Icons
                                                            .mark_email_read_outlined,
                                                    size: 34,
                                                    color: accent),
                                                const SizedBox(height: 16),
                                                Text(
                                                    offers
                                                        ? 'Nessuna offerta da leggere'
                                                        : 'Nessun avviso importante',
                                                    style: theme
                                                        .textTheme.titleMedium
                                                        ?.copyWith(
                                                            fontFamily:
                                                                'serif')),
                                                const SizedBox(height: 8),
                                                Text(
                                                    offers
                                                        ? 'Le notifiche sulle offerte compariranno in questa pagina.'
                                                        : 'Qui troverai gli annunci e gli aggiornamenti importanti.',
                                                    style: theme
                                                        .textTheme.bodyMedium
                                                        ?.copyWith(
                                                            height: 1.6)),
                                              ])))),
                          Column(children: [
                            _Bookmark(
                                label: 'Importanti',
                                icon: Icons.priority_high_rounded,
                                color: NotificationsStyle.important,
                                selected: !offers,
                                onTap: () => setState(() => _category =
                                    NotificationCategory.important)),
                            const SizedBox(height: 10),
                            _Bookmark(
                                label: 'Offerte',
                                icon: Icons.local_offer_outlined,
                                color: NotificationsStyle.offers,
                                selected: offers,
                                onTap: () => setState(() =>
                                    _category = NotificationCategory.offers)),
                          ]),
                        ])),
                    if (!widget.fullPage) ...[
                      const Divider(height: 16),
                      TextButton.icon(
                          icon: const Icon(Icons.open_in_new, size: 16),
                          label: const Text('Apri diario'),
                          onPressed: () {
                            final navigator = Navigator.of(context);
                            navigator.pop();
                            navigator.push(MaterialPageRoute<void>(
                                builder: (_) => Notifications(
                                    monitor: widget.monitor,
                                    initialCategory: _category,
                                    notifications: widget.notifications
                                        .where(
                                            (n) => !_dismissed.contains(n.id))
                                        .toList(),
                                    onDismiss: widget.onDismiss)));
                          }),
                    ],
                  ])),
        ]));
  }
}

class _Bookmark extends StatelessWidget {
  const _Bookmark(
      {required this.label,
      required this.icon,
      required this.color,
      required this.selected,
      required this.onTap});
  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
      selected: selected,
      button: true,
      child: Material(
          color: selected ? color : color.withValues(alpha: .08),
          borderRadius:
              const BorderRadius.horizontal(left: Radius.circular(10)),
          child: InkWell(
              onTap: onTap,
              child: Container(
                  width: 84,
                  padding:
                      const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
                  decoration: BoxDecoration(
                      border: Border(
                          right: BorderSide(
                              color: label == 'Offerte'
                                  ? NotificationsStyle.offerBlue
                                  : color,
                              width: 4))),
                  child: Column(children: [
                    Icon(icon,
                        color: selected ? Colors.white : color, size: 21),
                    const SizedBox(height: 6),
                    Text(label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: selected ? Colors.white : color,
                            fontSize: 11,
                            fontWeight: FontWeight.w700))
                  ])))));
}

class _PaperLines extends CustomPainter {
  const _PaperLines({required this.color});
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..strokeWidth = .7;
    for (double y = 104; y < size.height; y += 28) {
      canvas.drawLine(Offset(20, y), Offset(size.width, y), pen);
    }
  }

  @override
  bool shouldRepaint(_PaperLines oldDelegate) => oldDelegate.color != color;
}
