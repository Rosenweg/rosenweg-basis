// SPDX-License-Identifier: GPL-3.0-or-later
/// Tabellen und Listen als Datei: CSV fuer Excel (Schweiz) und PDF zum
/// Drucken. Dieser Teil ist reines Dart; die Knoepfe dazu stehen in
/// `oberflaeche/export_bausteine.dart`, das PDF in `pdf_tabelle.dart`.
library;

import 'dart:convert';
import 'dart:typed_data';

/// Eine Spalte einer Tabelle, die exportiert oder gedruckt wird.
///
/// ```dart
/// TabellenSpalte<Person>('Name', (p) => p.name)
/// ```
class TabellenSpalte<T> {
  const TabellenSpalte(this.titel, this.wert, {this.rechts = false, this.breite = 1});

  /// Kopfzeile.
  final String titel;

  /// Der Text der Zelle (so, wie er in der Datei stehen soll).
  final String Function(T eintrag) wert;

  /// Rechtsbuendig (Betraege, Zahlen) – nur im PDF.
  final bool rechts;

  /// Relative Breite im PDF.
  final int breite;
}

/// Zeichen, die eine Zelle in Anfuehrungszeichen zwingen (Trenner `;`).
final _brauchtAnfuehrung = RegExp('[;"\r\n]');

/// Schutz vor Formeln: Excel rechnet Zellen, die mit `=`, `@`, `+` oder `-`
/// beginnen. Ein Text wie `=HYPERLINK(...)` aus einer Eingabe waere sonst ein
/// Einfallstor. Zahlen (`-5`, `+41 79 ...` bleibt Text) werden nicht angefasst.
String _gegenFormeln(String s) {
  if (s.isEmpty) return s;
  final c = s[0];
  if (c == '=' || c == '@' || c == '\t') return "'$s";
  if (c == '+' || c == '-') {
    // reine Zahl mit Vorzeichen (auch 1'234.50 / 1234,50) bleibt
    if (RegExp(r"^[+-]\d[\d'.,]*$").hasMatch(s)) return s;
    return "'$s";
  }
  return s;
}

/// Eine Zelle fuer CSV (Semikolon-getrennt).
String csvZelle(String? s, {bool formelSchutz = true}) {
  var t = s ?? '';
  if (formelSchutz) t = _gegenFormeln(t);
  if (_brauchtAnfuehrung.hasMatch(t)) return '"${t.replaceAll('"', '""')}"';
  return t;
}

/// CSV-Text: **Semikolon** als Trenner (wie Excel in der Schweiz erwartet),
/// Zeilenende CRLF. Ohne BOM; fuer die Datei [csvBytes] nehmen.
String csvText(List<String> kopf, Iterable<List<String>> zeilen, {bool formelSchutz = true}) {
  final b = StringBuffer();
  void zeile(Iterable<String?> z) => b
    ..write(z.map((s) => csvZelle(s, formelSchutz: formelSchutz)).join(';'))
    ..write('\r\n');
  zeile(kopf);
  for (final z in zeilen) {
    zeile(z);
  }
  return b.toString();
}

/// Die Bytes einer CSV-Datei: **UTF-8 mit BOM**, damit Excel Umlaute
/// richtig liest.
Uint8List csvBytes(String text) => Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(text)]);

/// Eine Liste von Eintraegen als CSV-Bytes (UTF-8 mit BOM, Semikolon).
Uint8List tabelleAlsCsv<T>(List<TabellenSpalte<T>> spalten, Iterable<T> eintraege, {bool formelSchutz = true}) =>
    csvBytes(csvText(
      [for (final s in spalten) s.titel],
      [for (final e in eintraege) [for (final s in spalten) s.wert(e)]],
      formelSchutz: formelSchutz,
    ));
