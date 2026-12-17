import 'package:flutter/material.dart';

class CheckoutOptionSection extends StatelessWidget {
  const CheckoutOptionSection(
      {super.key,
      required this.title,
      required this.summary,
      required this.icon,
      required this.expanded,
      required this.onToggle,
      required this.child});
  final String title, summary;
  final IconData icon;
  final bool expanded;
  final VoidCallback onToggle;
  final Widget child;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Semantics(
                button: true,
                expanded: expanded,
                child: InkWell(
                    onTap: onToggle,
                    child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(children: [
                          Icon(icon, size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(title,
                                    style:
                                        Theme.of(context).textTheme.titleSmall),
                                Text(summary,
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                    maxLines: expanded ? 3 : 2,
                                    overflow: TextOverflow.ellipsis),
                              ])),
                          Icon(
                              expanded ? Icons.expand_less : Icons.expand_more),
                        ])))),
            if (expanded)
              Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: child),
          ])));
}
