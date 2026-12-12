// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

/// Auswahlliste in der [FilterLeiste] (Status, Kategorie, STWEG ...).
class FilterAuswahl {
  const FilterAuswahl({required this.label, required this.wert, required this.optionen, required this.onChanged});
  final String label;

  /// Schluessel der gewaehlten Option (muss in [optionen] stehen).
  final String wert;

  /// Schluessel -> Anzeigetext, in dieser Reihenfolge.
  final Map<String, String> optionen;
  final ValueChanged<String> onChanged;
}

/// Ein Knopf/Chip der [FilterLeiste] (`.filter-btn`, Termin-Chips).
class FilterChipEintrag {
  const FilterChipEintrag({required this.id, required this.titel, this.zaehler});
  final String id;
  final String titel;

  /// Anzahl dahinter, z. B. "Offen (3)".
  final int? zaehler;
}

/// Filterleiste ueber Tabellen wie `mail-empfaenger-admin.html` und
/// `verwaltung-mail-outbox.html`: Suchfeld, Auswahllisten, Chips, Zaehler,
/// "Neu laden" und Platz fuer den Export (z. B. `ExportMenue`) - alles in
/// einer Karte. Schmal stapeln sich die Teile.
///
/// Die Leiste haelt keinen Zustand ausser dem Suchtext; Auswahl und Chips
/// kommen von der App.
class FilterLeiste extends StatefulWidget {
  const FilterLeiste({
    super.key,
    this.suche,
    this.onSuche,
    this.suchHinweis = 'Suchen',
    this.auswahlen = const [],
    this.chips = const [],
    this.gewaehlteChips = const {},
    this.onChip,
    this.zaehler,
    this.onNeuLaden,
    this.export,
    this.aktionen = const [],
  });

  /// Anfangstext der Suche; `onSuche == null` blendet das Feld aus.
  final String? suche;
  final ValueChanged<String>? onSuche;
  final String suchHinweis;
  final List<FilterAuswahl> auswahlen;
  final List<FilterChipEintrag> chips;
  final Set<String> gewaehlteChips;
  final ValueChanged<String>? onChip;

  /// z. B. "12 von 40 Einträgen".
  final String? zaehler;
  final VoidCallback? onNeuLaden;

  /// Exportknopf rechts (`ExportMenue`).
  final Widget? export;

  /// Weitere Knoepfe rechts ("Neu", "Auto-Zuweisung").
  final List<Widget> aktionen;

  @override
  State<FilterLeiste> createState() => _FilterLeisteState();
}

class _FilterLeisteState extends State<FilterLeiste> {
  late final _suche = TextEditingController(text: widget.suche ?? '');

  @override
  void dispose() {
    _suche.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Card(
      color: f.surfaceContainerLow,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: f.outlineVariant)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: LayoutBuilder(builder: (context, c) {
          final schmal = c.maxWidth < 560;
          final suchfeld = widget.onSuche == null
              ? null
              : SizedBox(
                  width: schmal ? c.maxWidth : 280,
                  child: TextField(
                    controller: _suche,
                    onChanged: widget.onSuche,
                    decoration: InputDecoration(
                      hintText: widget.suchHinweis,
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: ListenableBuilder(
                        listenable: _suche,
                        builder: (_, _) => _suche.text.isEmpty
                            ? const SizedBox.shrink()
                            : IconButton(
                                tooltip: 'Suche leeren',
                                icon: const Icon(Icons.close),
                                onPressed: () {
                                  _suche.clear();
                                  widget.onSuche!('');
                                },
                              ),
                      ),
                    ),
                  ),
                );
          return Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            ?suchfeld,
            for (final a in widget.auswahlen)
              SizedBox(
                width: schmal ? c.maxWidth : 200,
                child: InputDecorator(
                  decoration: InputDecoration(labelText: a.label),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      isDense: true,
                      value: a.optionen.containsKey(a.wert) ? a.wert : null,
                      items: [for (final e in a.optionen.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
                      onChanged: (v) => v == null ? null : a.onChanged(v),
                    ),
                  ),
                ),
              ),
            for (final ch in widget.chips)
              FilterChip(
                label: Text(ch.zaehler == null ? ch.titel : '${ch.titel} (${ch.zaehler})'),
                selected: widget.gewaehlteChips.contains(ch.id),
                selectedColor: f.secondaryContainer,
                side: BorderSide(color: widget.gewaehlteChips.contains(ch.id) ? f.primary : f.outlineVariant),
                onSelected: widget.onChip == null ? null : (_) => widget.onChip!(ch.id),
              ),
            if (widget.zaehler != null) Text(widget.zaehler!, style: t.bodySmall?.copyWith(color: f.onSurfaceVariant)),
            if (widget.onNeuLaden != null) IconButton(tooltip: 'Neu laden', onPressed: widget.onNeuLaden, icon: const Icon(Icons.refresh)),
            ?widget.export,
            ...widget.aktionen,
          ]);
        }),
      ),
    );
  }
}
