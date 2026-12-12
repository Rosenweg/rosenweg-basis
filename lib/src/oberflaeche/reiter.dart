// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

/// Ein Reiter ([ReiterLeiste]).
class ReiterEintrag {
  const ReiterEintrag({required this.id, required this.titel, this.symbol, this.zaehler, this.sichtbar = true});
  final String id;
  final String titel;
  final IconData? symbol;

  /// Zaehl-Badge (z. B. offene Antraege); null oder 0 = kein Badge.
  final int? zaehler;

  /// false blendet den Reiter aus (rollenabhaengig, z. B. `sitzung.darf(...)`).
  final bool sichtbar;
}

/// Reiterleiste mit Unterstreichung wie `isp-admin.html` (`tab-btn`) und
/// `waschkueche-admin`: gewaehlter Reiter mit Linie in der Primaerfarbe,
/// Zaehl-Badge, bei wenig Platz waagrecht scrollbar.
class ReiterLeiste extends StatelessWidget {
  const ReiterLeiste({super.key, required this.reiter, required this.gewaehlt, required this.onWechsel});
  final List<ReiterEintrag> reiter;
  final String gewaehlt;
  final ValueChanged<String> onWechsel;

  @override
  Widget build(BuildContext context) {
    final f = Theme.of(context).colorScheme;
    final sichtbar = reiter.where((r) => r.sichtbar).toList();
    return Container(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: f.outlineVariant))),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final r in sichtbar)
            Semantics(
              selected: r.id == gewaehlt,
              button: true,
              child: InkWell(
                onTap: () => onWechsel(r.id),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: r.id == gewaehlt ? f.primary : Colors.transparent, width: 2)),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (r.symbol != null) ...[Icon(r.symbol, size: 18, color: r.id == gewaehlt ? f.primary : f.onSurfaceVariant), const SizedBox(width: 6)],
                    Text(
                      r.titel,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: r.id == gewaehlt ? f.primary : f.onSurfaceVariant,
                      ),
                    ),
                    if ((r.zaehler ?? 0) > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                        decoration: BoxDecoration(color: f.secondaryContainer, borderRadius: BorderRadius.circular(10)),
                        child: Text('${r.zaehler}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: f.onSecondaryContainer)),
                      ),
                    ],
                  ]),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Seite eines [ReiterBereich].
class ReiterSeite {
  const ReiterSeite({required this.reiter, required this.seite});
  final ReiterEintrag reiter;
  final WidgetBuilder seite;
}

/// [ReiterLeiste] mit den Seiten darunter; gebaut wird nur die gewaehlte.
/// Ist der gewaehlte Reiter ausgeblendet (Rolle gewechselt), gilt der erste
/// sichtbare.
class ReiterBereich extends StatefulWidget {
  const ReiterBereich({super.key, required this.seiten, this.anfang, this.onWechsel});
  final List<ReiterSeite> seiten;
  final String? anfang;
  final ValueChanged<String>? onWechsel;

  @override
  State<ReiterBereich> createState() => _ReiterBereichState();
}

class _ReiterBereichState extends State<ReiterBereich> {
  String? _id;

  @override
  Widget build(BuildContext context) {
    final sichtbar = widget.seiten.where((s) => s.reiter.sichtbar).toList();
    if (sichtbar.isEmpty) return const SizedBox.shrink();
    final id = _id ?? widget.anfang;
    final s = sichtbar.firstWhere((x) => x.reiter.id == id, orElse: () => sichtbar.first);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ReiterLeiste(
        reiter: [for (final x in widget.seiten) x.reiter],
        gewaehlt: s.reiter.id,
        onWechsel: (n) {
          setState(() => _id = n);
          widget.onWechsel?.call(n);
        },
      ),
      Expanded(child: Builder(key: ValueKey(s.reiter.id), builder: s.seite)),
    ]);
  }
}
