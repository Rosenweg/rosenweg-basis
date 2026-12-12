// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import 'bausteine.dart';
import 'farben.dart';

/// Hinweisband mit Randstreifen links, optionalem Titel und Aktionsknopf:
/// die Warnkarten der Web-Seiten (`#alerts-bar`, `#notfall-banner`,
/// "Vertraulich" mit `border-l-4`). Farben je [HinweisArt] aus dem Theme.
///
/// Der schlichte [Hinweis] bleibt fuer kurze Meldungen in Formularen.
class WarnKarte extends StatelessWidget {
  const WarnKarte({super.key, required this.text, this.titel, this.art = HinweisArt.warnung, this.aktion, this.symbol, this.schliessen});
  final String text;
  final String? titel;
  final HinweisArt art;

  /// Knopf rechts (schmal: unter dem Text), z. B. `TextButton(...)`.
  final Widget? aktion;
  final IconData? symbol;

  /// Zeigt ein "x"; null = nicht schliessbar.
  final VoidCallback? schliessen;

  @override
  Widget build(BuildContext context) {
    final f = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final (streifen, grund, schrift, sym) = switch (art) {
      HinweisArt.info => (f.primary, f.primaryContainer, f.onPrimaryContainer, Icons.info_outline),
      HinweisArt.gut => (RosenwegFarben.gut, RosenwegFarben.gut.withValues(alpha: 0.12), f.onSurface, Icons.check_circle_outline),
      HinweisArt.warnung => (RosenwegFarben.warnung, RosenwegFarben.warnung.withValues(alpha: 0.14), f.onSurface, Icons.warning_amber),
      HinweisArt.fehler => (f.error, f.errorContainer, f.onErrorContainer, Icons.error_outline),
    };
    final inhalt = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (titel != null) Text(titel!, style: t.titleSmall?.copyWith(color: schrift, fontWeight: FontWeight.w700)),
      Text(text, style: t.bodyMedium?.copyWith(color: schrift)),
    ]);
    return Container(
      decoration: BoxDecoration(
        color: grund,
        borderRadius: BorderRadius.circular(6),
        border: Border(left: BorderSide(color: streifen, width: 4)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      child: LayoutBuilder(builder: (context, c) {
        final schmal = c.maxWidth < 480;
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(symbol ?? sym, color: streifen, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: schmal && aktion != null
                ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [inhalt, const SizedBox(height: 6), aktion!])
                : inhalt,
          ),
          if (!schmal && aktion != null) ...[const SizedBox(width: 8), aktion!],
          if (schliessen != null) IconButton(tooltip: 'Schliessen', visualDensity: VisualDensity.compact, onPressed: schliessen, icon: Icon(Icons.close, color: schrift)),
        ]);
      }),
    );
  }
}
