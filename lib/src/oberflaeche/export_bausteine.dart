// SPDX-License-Identifier: GPL-3.0-or-later
/// Liste oder Tabelle weitergeben: als CSV-Datei (Excel) speichern, als PDF
/// ansehen, drucken oder speichern. Ersetzt das `RosenwegExcel` und
/// `window.print()` der Web-Seiten.
///
/// ```dart
/// final spalten = [
///   TabellenSpalte<Person>('Name', (p) => p.name),
///   TabellenSpalte<Person>('E-Mail', (p) => p.email),
/// ];
/// // Knopf in der AppBar oder ueber der Liste:
/// ExportMenue<Person>(
///   titel: 'Personen', dateiname: 'personen',
///   spalten: spalten, eintraege: () => steuerung.eintraege,
/// )
/// ```
library;

import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../netz/dateien.dart';
import '../pdf_tabelle.dart';
import '../protokoll.dart';
import '../tabelle.dart';
import 'bausteine.dart';
import 'dateien_bausteine.dart';
import 'liste_ansicht.dart';
import 'pdf_ansicht.dart';

/// Die Spalten einer [RosenwegListe] fuer Export und Druck (nur die mit
/// `text`; Spalten mit eigenem Widget haben keinen Text).
List<TabellenSpalte<T>> tabellenSpaltenAus<T>(List<ListenSpalte<T>> spalten) =>
    [for (final s in spalten) if (s.text != null) TabellenSpalte<T>(s.titel, s.text!, rechts: s.rechts, breite: s.flex)];

/// `liste` -> `liste.csv`, `liste.pdf` (Endung nur anhaengen, wenn sie fehlt).
String _mitEndung(String name, String endung) => name.toLowerCase().endsWith('.$endung') ? name : '$name.$endung';

/// Fuer Tests: ersetzt den Systemdialog des Druckens.
@visibleForTesting
Future<bool> Function(DateiDaten datei)? druckenAttrappe;

/// Fuer Tests: ersetzt "Speichern unter" bzw. das Teilen-Menue.
@visibleForTesting
Future<bool> Function(DateiDaten datei)? speichernAttrappe;

/// Die Tabelle als CSV-Datei: **UTF-8 mit BOM, Semikolon** (Excel in der
/// Schweiz). Speichern wie sonst ueberall: "Speichern unter" am Computer,
/// Teilen-Menue am Telefon.
///
/// [vorher] laeuft zuerst (z. B. Eintrag ins Protokoll); wirft es, wird
/// nicht gespeichert und die Meldung erscheint. true = gespeichert.
Future<bool> csvSpeichern<T>(
  BuildContext context, {
  required String dateiname,
  required List<TabellenSpalte<T>> spalten,
  required Iterable<T> eintraege,
  Future<void> Function()? vorher,
}) async {
  try {
    await vorher?.call();
    if (!context.mounted) return false;
    final d = DateiDaten(name: _mitEndung(dateiname, 'csv'), bytes: tabelleAlsCsv(spalten, eintraege), typ: 'text/csv');
    final a = speichernAttrappe;
    return a != null ? await a(d) : await dateiSpeichern(context, d);
  } catch (e) {
    Protokoll.schreiben('CSV speichern', e);
    if (context.mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    return false;
  }
}

/// Eine PDF ueber den Systemdialog drucken (Android, iOS, macOS, Windows,
/// Linux/GTK). An den Stationen geht es direkt auf den Hausdrucker.
Future<void> druckePdf(BuildContext context, DateiDaten d) async {
  try {
    final a = druckenAttrappe;
    final ok = a != null ? await a(d) : await Printing.layoutPdf(onLayout: (_) async => d.bytes, name: d.name);
    if (!ok && context.mounted) zeigeMeldung(context, 'Nicht gedruckt.');
  } catch (e) {
    Protokoll.schreiben('Drucken', e);
    if (context.mounted) zeigeMeldung(context, 'Drucken ging nicht: $e', fehler: true);
  }
}

/// PDF als ganze Seite mit **Drucken**, **Speichern** und **Teilen**.
class PdfVorschauSeite extends StatefulWidget {
  const PdfVorschauSeite({super.key, required this.titel, this.laden, this.datei})
      : assert(laden != null || datei != null, 'laden oder datei angeben');
  final String titel;
  final Future<DateiDaten> Function()? laden;
  final DateiDaten? datei;

  @override
  State<PdfVorschauSeite> createState() => _PdfVorschauSeiteState();
}

class _PdfVorschauSeiteState extends State<PdfVorschauSeite> {
  final _ansicht = GlobalKey<PdfAnsichtState>();
  late DateiDaten? _datei = widget.datei;

  @override
  Widget build(BuildContext context) {
    final d = _datei;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.titel),
        actions: [
          if (d != null) ...[
            IconButton(tooltip: 'Verkleinern', onPressed: () => _ansicht.currentState?.verkleinern(), icon: const Icon(Icons.zoom_out)),
            IconButton(tooltip: 'Vergrössern', onPressed: () => _ansicht.currentState?.vergroessern(), icon: const Icon(Icons.zoom_in)),
            IconButton(tooltip: 'Drucken', onPressed: () => druckePdf(context, d), icon: const Icon(Icons.print)),
            Builder(builder: (c) => IconButton(tooltip: 'Speichern', onPressed: () => dateiSpeichern(c, d), icon: const Icon(Icons.download))),
            Builder(builder: (c) => IconButton(tooltip: 'Teilen', onPressed: () => dateiTeilen(c, d), icon: const Icon(Icons.share))),
          ],
        ],
      ),
      body: PdfAnsicht(
        key: _ansicht,
        daten: widget.datei?.bytes,
        name: widget.datei?.name ?? 'dokument.pdf',
        laden: widget.datei == null ? widget.laden : null,
        geladen: (x) => setState(() => _datei = x),
      ),
    );
  }
}

/// Die Tabelle als PDF bauen und in der Vorschau zeigen (dort drucken,
/// speichern, teilen). Siehe [tabelleAlsPdf] fuer die Angaben.
Future<void> tabelleDrucken<T>(
  BuildContext context, {
  required String titel,
  required List<TabellenSpalte<T>> spalten,
  required Iterable<T> eintraege,
  String? untertitel,
  String dateiname = 'liste',
  bool? querformat,
  String? fuss,
  Future<void> Function()? vorher,
}) async {
  try {
    await vorher?.call();
    final d = await tabelleAlsPdf<T>(
      titel: titel,
      spalten: spalten,
      eintraege: eintraege,
      untertitel: untertitel,
      dateiname: _mitEndung(dateiname, 'pdf'),
      querformat: querformat,
      fuss: fuss,
    );
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PdfVorschauSeite(titel: titel, datei: d)));
  } catch (e) {
    Protokoll.schreiben('Tabelle als PDF', e);
    if (context.mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
  }
}

/// Menue "Exportieren" fuer eine Liste: CSV speichern, PDF drucken/speichern.
/// [eintraege] wird erst beim Antippen gelesen (so gilt, was gerade gesucht
/// und gefiltert ist).
class ExportMenue<T> extends StatelessWidget {
  const ExportMenue({
    super.key,
    required this.titel,
    required this.dateiname,
    required this.spalten,
    required this.eintraege,
    this.untertitel,
    this.fuss,
    this.querformat,
    this.vorher,
    this.csv = true,
    this.pdf = true,
  });

  /// Titel auf dem PDF.
  final String titel;

  /// Dateiname ohne Endung.
  final String dateiname;
  final List<TabellenSpalte<T>> spalten;
  final Iterable<T> Function() eintraege;

  /// Zeile unter dem Titel im PDF (z. B. "Filter: offen").
  final String? Function()? untertitel;
  final String? fuss;
  final bool? querformat;

  /// Laeuft vor dem Export (z. B. Protokoll); wirft es, gibt es keinen Export.
  final Future<void> Function()? vorher;
  final bool csv;
  final bool pdf;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: 'Exportieren',
        icon: const Icon(Icons.file_download_outlined),
        itemBuilder: (_) => [
          if (csv)
            const PopupMenuItem(value: 'csv', child: ListTile(leading: Icon(Icons.table_chart_outlined), title: Text('Als CSV speichern (Excel)'), dense: true)),
          if (pdf)
            const PopupMenuItem(value: 'pdf', child: ListTile(leading: Icon(Icons.print_outlined), title: Text('Als PDF drucken oder speichern'), dense: true)),
        ],
        onSelected: (w) {
          final liste = eintraege().toList();
          if (w == 'csv') {
            csvSpeichern<T>(context, dateiname: dateiname, spalten: spalten, eintraege: liste, vorher: vorher);
          } else {
            tabelleDrucken<T>(context,
                titel: titel,
                spalten: spalten,
                eintraege: liste,
                untertitel: untertitel?.call() ?? '${liste.length} ${liste.length == 1 ? 'Eintrag' : 'Einträge'}',
                dateiname: dateiname,
                querformat: querformat,
                fuss: fuss,
                vorher: vorher);
          }
        },
      );
}
