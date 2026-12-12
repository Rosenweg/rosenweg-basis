// SPDX-License-Identifier: GPL-3.0-or-later
/// Mehrere Eintraege aus einer (langen) Liste waehlen, mit Suche: Gruppen
/// einer Tuer, Empfaenger, Hauswarte, Personen eines Projekts.
///
/// Zwei Wege zur Liste:
///
/// * [optionen]: alles liegt schon in der App; die Suche filtert sofort
///   (Text und Untertitel, ohne Gross/Klein).
/// * [suchen]: der Server sucht (`q=`), die Auswahl bleibt ueber mehrere
///   Suchen erhalten.
///
/// ```dart
/// MehrfachAuswahlFeld<Gruppe>(
///   name: 'gruppen', titel: 'Berechtigte Gruppen',
///   optionen: alleGruppen, text: (g) => g.name, schluessel: (g) => g.id,
///   wert: gewaehlt, geaendert: (l) => setState(() => gewaehlt = l),
/// )
/// ```
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'bausteine.dart';
import 'formular.dart';

/// Dialog: suchen, mehrere ankreuzen, "Uebernehmen". null = abgebrochen,
/// sonst die ganze Auswahl (auch leer).
Future<List<T>?> mehrfachAuswahlSuchen<T>(
  BuildContext context, {
  required String titel,
  required String Function(T) text,
  required Object Function(T) schluessel,
  List<T>? optionen,
  Future<List<T>> Function(String suche)? suchen,
  List<T> ausgewaehlt = const [],
  String? Function(T)? untertitel,
  String suchHinweis = 'Suchen',
  int? hoechstens,
  String uebernehmenText = 'Übernehmen',
}) {
  assert((optionen != null) != (suchen != null), 'entweder optionen oder suchen angeben');
  return showDialog<List<T>>(
    context: context,
    builder: (_) => MehrfachAuswahlDialog<T>(
      titel: titel,
      text: text,
      schluessel: schluessel,
      optionen: optionen,
      suchen: suchen,
      ausgewaehlt: ausgewaehlt,
      untertitel: untertitel,
      suchHinweis: suchHinweis,
      hoechstens: hoechstens,
      uebernehmenText: uebernehmenText,
    ),
  );
}

/// Der Dialog zu [mehrfachAuswahlSuchen] (auch einzeln fuer Tests).
class MehrfachAuswahlDialog<T> extends StatefulWidget {
  const MehrfachAuswahlDialog({
    super.key,
    required this.titel,
    required this.text,
    required this.schluessel,
    this.optionen,
    this.suchen,
    this.ausgewaehlt = const [],
    this.untertitel,
    this.suchHinweis = 'Suchen',
    this.hoechstens,
    this.uebernehmenText = 'Übernehmen',
  });
  final String titel;
  final String Function(T) text;
  final Object Function(T) schluessel;
  final List<T>? optionen;
  final Future<List<T>> Function(String)? suchen;
  final List<T> ausgewaehlt;
  final String? Function(T)? untertitel;
  final String suchHinweis;
  final int? hoechstens;
  final String uebernehmenText;

  @override
  State<MehrfachAuswahlDialog<T>> createState() => _MehrfachAuswahlDialogState<T>();
}

class _MehrfachAuswahlDialogState<T> extends State<MehrfachAuswahlDialog<T>> {
  // Auswahl in der Reihenfolge des Ankreuzens, ueber Suchen hinweg
  late final Map<Object, T> _gewaehlt = {for (final e in widget.ausgewaehlt) widget.schluessel(e): e};
  String _suche = '';
  List<T> _treffer = const [];
  Object? _fehler;
  bool _laedt = false;
  Timer? _uhr;
  int _runde = 0;

  @override
  void initState() {
    super.initState();
    if (widget.suchen != null) {
      _los('');
    } else {
      _treffer = widget.optionen!;
    }
  }

  @override
  void dispose() {
    _uhr?.cancel();
    super.dispose();
  }

  void _lokalFiltern(String q) {
    final s = q.trim().toLowerCase();
    setState(() {
      _suche = q.trim();
      _treffer = s.isEmpty
          ? widget.optionen!
          : [
              for (final e in widget.optionen!)
                if (widget.text(e).toLowerCase().contains(s) || (widget.untertitel?.call(e) ?? '').toLowerCase().contains(s)) e
            ];
    });
  }

  Future<void> _los(String q) async {
    final r = ++_runde;
    setState(() {
      _suche = q.trim();
      _laedt = true;
    });
    try {
      final t = await widget.suchen!(q.trim());
      if (mounted && r == _runde) {
        setState(() {
          _treffer = t;
          _fehler = null;
          _laedt = false;
        });
      }
    } catch (e) {
      if (mounted && r == _runde) {
        setState(() {
          _fehler = e;
          _laedt = false;
        });
      }
    }
  }

  void _umschalten(T e, bool an) {
    final k = widget.schluessel(e);
    if (an) {
      final h = widget.hoechstens;
      if (h != null && !_gewaehlt.containsKey(k) && _gewaehlt.length >= h) {
        zeigeMeldung(context, 'Höchstens $h möglich.', fehler: true);
        return;
      }
      _gewaehlt[k] = e;
    } else {
      _gewaehlt.remove(k);
    }
    setState(() {});
  }

  void _alleSichtbaren() {
    final h = widget.hoechstens;
    for (final e in _treffer) {
      if (h != null && _gewaehlt.length >= h && !_gewaehlt.containsKey(widget.schluessel(e))) {
        zeigeMeldung(context, 'Höchstens $h möglich.', fehler: true);
        break;
      }
      _gewaehlt[widget.schluessel(e)] = e;
    }
    setState(() {});
  }

  void _keine() => setState(_gewaehlt.clear);

  @override
  Widget build(BuildContext context) {
    final n = _gewaehlt.length;
    final alleDa = _treffer.isNotEmpty && _treffer.every((e) => _gewaehlt.containsKey(widget.schluessel(e)));
    return AlertDialog(
      title: Text(widget.titel),
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      content: SizedBox(
        width: 480,
        height: 460,
        child: Column(children: [
          TextField(
            key: const Key('mehrfach-suche'),
            autofocus: true,
            decoration: InputDecoration(hintText: widget.suchHinweis, prefixIcon: const Icon(Icons.search)),
            onChanged: (q) {
              if (widget.suchen == null) {
                _lokalFiltern(q);
              } else {
                _uhr?.cancel();
                _uhr = Timer(const Duration(milliseconds: 300), () => _los(q));
              }
            },
          ),
          const SizedBox(height: 4),
          if (_laedt) const LinearProgressIndicator(minHeight: 2) else const SizedBox(height: 2),
          Row(children: [
            Expanded(
              child: Text(widget.hoechstens == null ? '$n gewählt' : '$n von ${widget.hoechstens} gewählt', key: const Key('mehrfach-zaehler')),
            ),
            TextButton(
              key: const Key('mehrfach-alle'),
              onPressed: alleDa || _treffer.isEmpty ? null : _alleSichtbaren,
              child: Text(_suche.isEmpty ? 'Alle' : 'Alle Treffer'),
            ),
            TextButton(key: const Key('mehrfach-keine'), onPressed: n == 0 ? null : _keine, child: const Text('Keine')),
          ]),
          Expanded(
            child: _fehler != null
                ? Center(child: Text(fehlerText(_fehler!), textAlign: TextAlign.center))
                : _treffer.isEmpty && !_laedt
                    ? const Center(child: Text('Keine Treffer.'))
                    : ListView.builder(
                        itemCount: _treffer.length,
                        itemBuilder: (context, i) {
                          final t = _treffer[i];
                          final u = widget.untertitel?.call(t);
                          return CheckboxListTile(
                            dense: true,
                            controlAffinity: ListTileControlAffinity.leading,
                            value: _gewaehlt.containsKey(widget.schluessel(t)),
                            title: Text(widget.text(t)),
                            subtitle: u == null ? null : Text(u),
                            onChanged: (v) => _umschalten(t, v ?? false),
                          );
                        },
                      ),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
        FilledButton(key: const Key('mehrfach-uebernehmen'), onPressed: () => Navigator.pop(context, _gewaehlt.values.toList()), child: Text(widget.uebernehmenText)),
      ],
    );
  }
}

/// Formularfeld: zeigt die Auswahl als Chips, Antippen oeffnet den Dialog
/// [mehrfachAuswahlSuchen]. Einzelne Chips lassen sich mit dem Kreuz entfernen.
class MehrfachAuswahlFeld<T> extends FormField<List<T>> {
  MehrfachAuswahlFeld({
    super.key,
    String? name,
    required String titel,
    List<T> wert = const [],
    required String Function(T) text,
    required Object Function(T) schluessel,
    List<T>? optionen,
    Future<List<T>> Function(String suche)? suchen,
    String? Function(T)? untertitel,
    required ValueChanged<List<T>> geaendert,
    bool pflicht = false,
    int? hoechstens,
    String? hinweis,
    String suchHinweis = 'Suchen',
    String leerText = 'Nichts gewählt',
  })  : assert((optionen != null) != (suchen != null), 'entweder optionen oder suchen angeben'),
        super(
          initialValue: wert,
          validator: (v) => pflicht && (v == null || v.isEmpty) ? 'Bitte mindestens einen wählen.' : null,
          builder: (feld) {
            final context = feld.context;
            final s = formularSteuerungVon(context);
            final aus = s?.speichert ?? false;
            final v = feld.value ?? <T>[];
            void setzen(List<T> neu) {
              feld.didChange(neu);
              s?.markieren(name);
              geaendert(neu);
            }

            Future<void> tippen() async {
              final neu = await mehrfachAuswahlSuchen<T>(
                context,
                titel: titel,
                text: text,
                schluessel: schluessel,
                optionen: optionen,
                suchen: suchen,
                ausgewaehlt: v,
                untertitel: untertitel,
                suchHinweis: suchHinweis,
                hoechstens: hoechstens,
              );
              if (neu != null) setzen(neu);
            }

            return InkWell(
              onTap: aus ? null : tippen,
              borderRadius: BorderRadius.circular(4),
              child: InputDecorator(
                isEmpty: false,
                decoration: InputDecoration(
                  labelText: pflicht ? '$titel *' : titel,
                  helperText: hinweis,
                  enabled: !aus,
                  errorText: feld.errorText ?? s?.feldFehlerVon(name),
                  suffixIcon: const Icon(Icons.playlist_add_check),
                ),
                child: v.isEmpty
                    ? Text(leerText, style: TextStyle(color: Theme.of(context).hintColor))
                    : Wrap(spacing: 6, runSpacing: 4, children: [
                        for (final e in v)
                          InputChip(
                            label: Text(text(e)),
                            onDeleted: aus ? null : () => setzen([for (final x in v) if (schluessel(x) != schluessel(e)) x]),
                          ),
                      ]),
              ),
            );
          },
        );
}
