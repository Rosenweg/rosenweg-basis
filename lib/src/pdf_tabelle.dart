// SPDX-License-Identifier: GPL-3.0-or-later
/// Liste oder Tabelle als PDF (A4, Kopfzeile auf jeder Seite, Seitenzahl).
/// Reines Dart ([package:pdf]); Drucken und Vorschau stehen in
/// `oberflaeche/pdf_druck.dart`.
library;

import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'netz/dateien.dart';
import 'tabelle.dart';

/// Die eingebauten PDF-Schriften kennen nur Latin-1/WinAnsi. Haeufige
/// Satzzeichen werden ersetzt, alles andere Unbekannte wird `?`.
String pdfText(String s) {
  const ersatz = {
    '–': '-', '—': '-', '−': '-', '‘': "'", '’': "'", '‚': ',', '“': '"', '”': '"',
    '„': '"', '•': '*', '…': '...', ' ': ' ', ' ': ' ', ' ': ' ', '→': '->', '✓': 'ja',
    '✔': 'ja', '✕': 'nein', '✖': 'nein',
  };
  final b = StringBuffer();
  for (final r in s.runes) {
    final z = String.fromCharCode(r);
    if (r == 10 || r == 13 || r == 9) {
      b.write(r == 9 ? ' ' : z);
    } else if (r < 32 || r == 127) {
      continue;
    } else if (r <= 0xFF) {
      b.write(z);
    } else if (r == 0x20AC) {
      b.write('EUR');
    } else {
      b.write(ersatz[z] ?? '?');
    }
  }
  return b.toString();
}

/// Tabelle als PDF-Datei.
///
/// * [titel] gross oben auf der ersten Seite, [untertitel] darunter
///   (Filter, Zeitraum, "42 Eintraege").
/// * [querformat]: null = automatisch (ab fuenf Spalten quer).
/// * [stand]: Datum im Fuss (Standard: jetzt); [fuss]: Text links im Fuss
///   (z. B. der App-Name).
/// * Die Kopfzeile der Tabelle wiederholt sich auf jeder Seite.
Future<DateiDaten> tabelleAlsPdf<T>({
  required String titel,
  required List<TabellenSpalte<T>> spalten,
  required Iterable<T> eintraege,
  String? untertitel,
  String dateiname = 'liste.pdf',
  bool? querformat,
  DateTime? stand,
  String? fuss,
}) async {
  if (spalten.isEmpty) throw ArgumentError('Mindestens eine Spalte');
  final quer = querformat ?? spalten.length >= 5;
  final format = quer ? PdfPageFormat.a4.landscape : PdfPageFormat.a4;
  final wann = stand ?? DateTime.now();
  final datum = '${wann.day.toString().padLeft(2, '0')}.${wann.month.toString().padLeft(2, '0')}.${wann.year}';
  final doc = pw.Document(title: pdfText(titel), creator: pdfText(fuss ?? 'Rosenweg'));
  final kopf = [for (final s in spalten) pdfText(s.titel)];
  final daten = [
    for (final e in eintraege) [for (final s in spalten) pdfText(s.wert(e))],
  ];
  doc.addPage(pw.MultiPage(
    pageFormat: format,
    margin: const pw.EdgeInsets.fromLTRB(32, 32, 32, 36),
    header: (c) => c.pageNumber == 1
        ? pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(pdfText(titel), style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
            if (untertitel != null && untertitel.isNotEmpty)
              pw.Padding(padding: const pw.EdgeInsets.only(top: 2), child: pw.Text(pdfText(untertitel), style: const pw.TextStyle(fontSize: 9))),
            pw.SizedBox(height: 10),
          ])
        : pw.Container(),
    footer: (c) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 8),
      child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Text(pdfText([?fuss, datum].join(' - ')), style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
        pw.Text('Seite ${c.pageNumber} von ${c.pagesCount}', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
      ]),
    ),
    build: (c) => [
      if (daten.isEmpty)
        pw.Text('Keine Eintraege.', style: const pw.TextStyle(fontSize: 10))
      else
        pw.TableHelper.fromTextArray(
          headers: kopf,
          data: daten,
          headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          cellStyle: const pw.TextStyle(fontSize: 9),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
          oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
          border: const pw.TableBorder(bottom: pw.BorderSide(color: PdfColors.grey500, width: 0.5), horizontalInside: pw.BorderSide(color: PdfColors.grey300, width: 0.3)),
          cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          headerAlignments: {for (final (i, s) in spalten.indexed) i: s.rechts ? pw.Alignment.centerRight : pw.Alignment.centerLeft},
          cellAlignments: {for (final (i, s) in spalten.indexed) i: s.rechts ? pw.Alignment.centerRight : pw.Alignment.centerLeft},
          columnWidths: {for (final (i, s) in spalten.indexed) i: pw.FlexColumnWidth(s.breite.toDouble())},
        ),
    ],
  ));
  final bytes = Uint8List.fromList(await doc.save());
  return DateiDaten(name: dateiname, bytes: bytes, typ: 'application/pdf');
}
