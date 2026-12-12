// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import '../liste.dart' show ListenSortierung;
import 'geruest.dart';
import 'liste_ansicht.dart';

/// Eine Aktion am Ende einer Tabellenzeile ([RosenwegTabelle.aktionen]).
class TabellenAktion {
  const TabellenAktion({required this.titel, required this.symbol, required this.aufruf, this.gefaehrlich = false});
  final String titel;
  final IconData symbol;
  final VoidCallback aufruf;

  /// Rot (Loeschen, Archivieren).
  final bool gefaehrlich;
}

/// Tabelle wie `personen.html` und `isp-admin.html`: Kopfzeile, Sortierung,
/// Zeilenklick, Aktionsspalte, Summenzeile, durchgestrichene Zeilen.
///
/// * **Desktop (ab 840 px)**: Tabelle. Die Spalten sind dieselben
///   [ListenSpalte] wie bei [RosenwegListe].
/// * **Handy / schmal**: [kachel] je Eintrag - das App-Layout bleibt.
///
/// Im Gegensatz zu [RosenwegListe] (laedt seitenweise per `ListenSteuerung`)
/// bekommt sie fertige [eintraege] und sortiert selbst; fuer kleine bis
/// mittlere Mengen aus einer Abfrage. Hat die umgebende Hoehe eine Grenze,
/// scrollt die Tabelle (Kopfzeile bleibt stehen), sonst waechst sie mit.
///
/// ```dart
/// RosenwegTabelle<Person>(
///   eintraege: personen,
///   spalten: [ListenSpalte(id: 'name', titel: 'Name', text: (p) => p.name, sortierbar: true, flex: 2)],
///   kachel: (c, p) => ListTile(title: Text(p.name)),
///   antippen: bearbeiten,
///   aktionen: (p) => [TabellenAktion(titel: 'Löschen', symbol: Icons.delete_outline, gefaehrlich: true, aufruf: () => loeschen(p))],
/// )
/// ```
class RosenwegTabelle<T> extends StatefulWidget {
  const RosenwegTabelle({
    super.key,
    required this.eintraege,
    required this.spalten,
    required this.kachel,
    this.antippen,
    this.aktionen,
    this.sichtbareAktionen = 2,
    this.durchgestrichen,
    this.summenzeile,
    this.summenTitel = 'Summe',
    this.sortWert = const {},
    this.anfangsSortierung,
    this.leerText = 'Keine Einträge.',
    this.leerSymbol = Icons.inbox_outlined,
  });

  final List<T> eintraege;
  final List<ListenSpalte<T>> spalten;

  /// Darstellung auf dem Handy.
  final Widget Function(BuildContext context, T eintrag) kachel;
  final void Function(T eintrag)? antippen;

  /// Aktionsspalte; die ersten [sichtbareAktionen] als Symbole, der Rest im Menue "Mehr".
  final List<TabellenAktion> Function(T eintrag)? aktionen;
  final int sichtbareAktionen;

  /// Zeile durchgestrichen und gedaempft (Storno, archiviert).
  final bool Function(T eintrag)? durchgestrichen;

  /// Text je Spalten-Id; steht [summenTitel] in der ersten Spalte, sofern diese keinen eigenen Eintrag hat.
  final Map<String, String>? summenzeile;
  final String summenTitel;

  /// Sortierschluessel je Spalten-Id (Zahl, Datum, Text); ohne Eintrag wird der Zellentext verglichen (Zahlen als Zahlen).
  final Map<String, Comparable<Object?>? Function(T eintrag)> sortWert;
  final ListenSortierung? anfangsSortierung;
  final String leerText;
  final IconData leerSymbol;

  @override
  State<RosenwegTabelle<T>> createState() => _RosenwegTabelleState<T>();
}

class _RosenwegTabelleState<T> extends State<RosenwegTabelle<T>> {
  late ListenSortierung? _sort = widget.anfangsSortierung;

  static const _aktionBreite = 48.0;

  void _sortieren(String id) => setState(() {
        final s = _sort;
        _sort = s != null && s.spalte == id ? s.umgedreht() : ListenSortierung(id);
      });

  Comparable<Object?>? _schluessel(ListenSpalte<T> sp, T e) {
    final w = widget.sortWert[sp.id];
    if (w != null) return w(e);
    final text = sp.text?.call(e);
    if (text == null) return null;
    final z = num.tryParse(text.replaceAll("'", '').replaceAll(',', '.'));
    return z ?? text.toLowerCase();
  }

  List<T> get _sortiert {
    final s = _sort;
    if (s == null) return widget.eintraege;
    final sp = widget.spalten.where((x) => x.id == s.spalte).firstOrNull;
    if (sp == null) return widget.eintraege;
    final liste = [...widget.eintraege];
    int vergleich(T a, T b) {
      final x = _schluessel(sp, a), y = _schluessel(sp, b);
      if (x == null && y == null) return 0;
      if (x == null) return 1; // Leere immer unten
      if (y == null) return -1;
      if (x is num && y is! num) return -1;
      if (y is num && x is! num) return 1;
      return x.compareTo(y);
    }

    liste.sort((a, b) => s.aufsteigend ? vergleich(a, b) : vergleich(b, a));
    return liste;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final breit = widget.spalten.isNotEmpty && Fensterklasse.ausBreite(c.maxWidth).istBreit;
      if (widget.eintraege.isEmpty) return _Leer(symbol: widget.leerSymbol, text: widget.leerText);
      final e = _sortiert;
      if (!breit) {
        final kinder = [
          for (final x in e)
            InkWell(onTap: widget.antippen == null ? null : () => widget.antippen!(x), child: widget.kachel(context, x)),
        ];
        return c.hasBoundedHeight ? ListView(children: kinder) : Column(mainAxisSize: MainAxisSize.min, children: kinder);
      }
      final zeilen = [for (var i = 0; i < e.length; i++) _zeile(context, e[i], i)];
      final summe = widget.summenzeile == null ? null : _summe(context);
      if (c.hasBoundedHeight) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _kopf(context),
          Expanded(child: ListView(children: zeilen)),
          ?summe,
        ]);
      }
      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [_kopf(context), ...zeilen, ?summe]);
    });
  }

  int get _nAktionen => widget.aktionen == null ? 0 : widget.sichtbareAktionen + 1; // Platz fuer das Menue

  Widget _zelle(ListenSpalte<T> sp, Widget kind) {
    final innen = Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: kind);
    return sp.breite != null ? SizedBox(width: sp.breite, child: innen) : Expanded(flex: sp.flex, child: innen);
  }

  Widget _kopf(BuildContext context) {
    final f = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme.labelLarge?.copyWith(color: f.onSurfaceVariant, fontWeight: FontWeight.w700);
    return Container(
      color: f.surfaceContainerHigh,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(children: [
        for (final sp in widget.spalten)
          _zelle(
            sp,
            Semantics(
              button: sp.sortierbar,
              child: InkWell(
                onTap: sp.sortierbar ? () => _sortieren(sp.id) : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(mainAxisAlignment: sp.rechts ? MainAxisAlignment.end : MainAxisAlignment.start, children: [
                    Flexible(child: Text(sp.titel, style: t, overflow: TextOverflow.ellipsis)),
                    if (_sort?.spalte == sp.id)
                      Icon(_sort!.aufsteigend ? Icons.arrow_upward : Icons.arrow_downward,
                          size: 16, semanticLabel: _sort!.aufsteigend ? 'aufsteigend' : 'absteigend'),
                  ]),
                ),
              ),
            ),
          ),
        if (widget.aktionen != null) SizedBox(width: _aktionBreite * _nAktionen),
      ]),
    );
  }

  Widget _zeile(BuildContext context, T e, int i) {
    final f = Theme.of(context).colorScheme;
    final weg = widget.durchgestrichen?.call(e) ?? false;
    final stil = weg ? TextStyle(decoration: TextDecoration.lineThrough, color: f.onSurfaceVariant) : null;
    return InkWell(
      onTap: widget.antippen == null ? null : () => widget.antippen!(e),
      hoverColor: f.surfaceContainerHighest,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: f.outlineVariant))),
        child: DefaultTextStyle.merge(
          style: stil,
          child: Row(children: [
            for (final sp in widget.spalten)
              _zelle(
                sp,
                Align(
                  alignment: sp.rechts ? Alignment.centerRight : Alignment.centerLeft,
                  child: sp.zelle?.call(context, e) ?? Text(sp.text!(e), maxLines: 3, overflow: TextOverflow.ellipsis),
                ),
              ),
            if (widget.aktionen != null) _aktionen(context, e),
          ]),
        ),
      ),
    );
  }

  Widget _aktionen(BuildContext context, T e) {
    final f = Theme.of(context).colorScheme;
    final a = widget.aktionen!(e);
    final n = widget.sichtbareAktionen;
    final offen = a.take(n).toList();
    final mehr = a.skip(n).toList();
    return SizedBox(
      width: _aktionBreite * _nAktionen,
      child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        for (final x in offen)
          IconButton(
            tooltip: x.titel,
            onPressed: x.aufruf,
            icon: Icon(x.symbol, color: x.gefaehrlich ? f.error : null),
          ),
        if (mehr.isNotEmpty)
          PopupMenuButton<TabellenAktion>(
            tooltip: 'Mehr',
            onSelected: (x) => x.aufruf(),
            itemBuilder: (_) => [
              for (final x in mehr)
                PopupMenuItem(
                  value: x,
                  child: Row(children: [Icon(x.symbol, size: 20, color: x.gefaehrlich ? f.error : null), const SizedBox(width: 12), Text(x.titel)]),
                ),
            ],
          ),
      ]),
    );
  }

  Widget _summe(BuildContext context) {
    final f = Theme.of(context).colorScheme;
    final s = widget.summenzeile!;
    return Container(
      color: f.surfaceContainerHigh,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: FontWeight.w700),
        child: Row(children: [
          for (var i = 0; i < widget.spalten.length; i++)
            _zelle(
              widget.spalten[i],
              Align(
                alignment: widget.spalten[i].rechts ? Alignment.centerRight : Alignment.centerLeft,
                child: Text(s[widget.spalten[i].id] ?? (i == 0 ? widget.summenTitel : '')),
              ),
            ),
          if (widget.aktionen != null) SizedBox(width: _aktionBreite * _nAktionen),
        ]),
      ),
    );
  }
}

class _Leer extends StatelessWidget {
  const _Leer({required this.symbol, required this.text});
  final IconData symbol;
  final String text;
  @override
  Widget build(BuildContext context) {
    final f = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(symbol, size: 48, color: f.outline),
          const SizedBox(height: 8),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: f.onSurfaceVariant)),
        ]),
      ),
    );
  }
}
