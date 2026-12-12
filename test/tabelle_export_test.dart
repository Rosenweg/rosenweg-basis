// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

class _P {
  const _P(this.name, this.ort, [this.betrag = '0.00']);
  final String name;
  final String ort;
  final String betrag;
}

final _spalten = [
  TabellenSpalte<_P>('Name', (p) => p.name, breite: 2),
  TabellenSpalte<_P>('Ort', (p) => p.ort),
  TabellenSpalte<_P>('Betrag', (p) => p.betrag, rechts: true),
];

Future<void> _zeigen(WidgetTester t, Widget w) async {
  t.view.physicalSize = const Size(800, 1000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: rosenwegThema(Brightness.light), home: Scaffold(appBar: AppBar(actions: [w]))));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() => Protokoll.nurKonsole = true);
  tearDown(() {
    speichernAttrappe = null;
    druckenAttrappe = null;
  });

  group('CSV', () {
    test('Semikolon, CRLF, Anfuehrungszeichen nur wo noetig', () {
      expect(csvZelle('Muster'), 'Muster');
      expect(csvZelle('a;b'), '"a;b"');
      expect(csvZelle('sie sagte "ja"'), '"sie sagte ""ja"""');
      expect(csvZelle('zwei\nZeilen'), '"zwei\nZeilen"');
      expect(csvZelle('Komma, ok'), 'Komma, ok', reason: 'Komma ist kein Trenner');
      expect(csvZelle(null), '');
      expect(csvText(['A', 'B'], [['1', 'x;y'], ['2', '']]), 'A;B\r\n1;"x;y"\r\n2;\r\n');
    });

    test('Formeln werden entschaerft, Zahlen nicht', () {
      expect(csvZelle('=HYPERLINK("http://x")'), '"\'=HYPERLINK(""http://x"")"');
      expect(csvZelle('@SUM(A1)'), "'@SUM(A1)");
      expect(csvZelle('-cmd'), "'-cmd");
      expect(csvZelle('+41 79 123 45 67'), "'+41 79 123 45 67");
      expect(csvZelle('-12.50'), '-12.50');
      expect(csvZelle("-1'234,50"), "-1'234,50");
      expect(csvZelle('=1+1', formelSchutz: false), '=1+1');
    });

    test('Bytes: UTF-8 mit BOM, Umlaute bleiben', () {
      final b = tabelleAlsCsv(_spalten, [const _P('Müller Zoë', 'Rheinfelden', '12.50'), const _P('Ärztin; Dr.', 'Möhlin')]);
      expect(b.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
      final text = utf8.decode(b.sublist(3));
      expect(text, 'Name;Ort;Betrag\r\nMüller Zoë;Rheinfelden;12.50\r\n"Ärztin; Dr.";Möhlin;0.00\r\n');
    });

    test('tabellenSpaltenAus: nur Spalten mit Text', () {
      final s = tabellenSpaltenAus<_P>([
        ListenSpalte<_P>(id: 'n', titel: 'Name', text: (p) => p.name, flex: 3),
        ListenSpalte<_P>(id: 'b', titel: 'Bild', zelle: (c, p) => const SizedBox()),
        ListenSpalte<_P>(id: 'x', titel: 'Betrag', text: (p) => p.betrag, rechts: true),
      ]);
      expect(s.map((e) => e.titel), ['Name', 'Betrag']);
      expect(s.first.breite, 3);
      expect(s.last.rechts, isTrue);
    });
  });

  group('PDF', () {
    test('pdfText: Latin-1 bleibt, Satzzeichen werden ersetzt', () {
      expect(pdfText('Müller – „Zoë“ 5 €'), 'Müller - "Zoë" 5 EUR');
      expect(pdfText('日本'), '??');
      expect(pdfText('a\tb\u0001'), 'a b');
    });

    test('Tabelle wird ein PDF, mehrere Seiten bei langen Listen', () async {
      final viele = [for (var i = 0; i < 160; i++) _P('Person $i – Zoë', 'Ort $i', '$i.00')];
      final d = await tabelleAlsPdf<_P>(titel: 'Personen', untertitel: '160 Einträge', spalten: _spalten, eintraege: viele, dateiname: 'personen.pdf', fuss: 'Rosenweg Test');
      expect(d.name, 'personen.pdf');
      expect(d.typ, 'application/pdf');
      final kopf = latin1.decode(d.bytes.sublist(0, 8));
      expect(kopf, startsWith('%PDF-1.'));
      final seiten = RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(d.bytes)).length;
      expect(seiten, greaterThan(1), reason: '160 Zeilen passen nicht auf eine Seite');
    });

    test('leere Liste und Querformat', () async {
      final leer = await tabelleAlsPdf<_P>(titel: 'Leer', spalten: _spalten, eintraege: const []);
      expect(leer.bytes, isNotEmpty);
      final quer = await tabelleAlsPdf<_P>(titel: 'Quer', spalten: _spalten, eintraege: const [_P('a', 'b')], querformat: true);
      expect(latin1.decode(quer.bytes), contains('841.88'), reason: 'A4 quer: 841.89 x 595.28');
      expect(() => tabelleAlsPdf<_P>(titel: 'x', spalten: const [], eintraege: const []), throwsArgumentError);
    });
  });

  group('ExportMenue', () {
    final liste = [const _P('Zoë', 'Möhlin'), const _P('Max', 'Rheinfelden')];

    testWidgets('CSV: speichert die Liste, wie sie gerade ist', (t) async {
      DateiDaten? gespeichert;
      speichernAttrappe = (d) async {
        gespeichert = d;
        return true;
      };
      await _zeigen(t, ExportMenue<_P>(titel: 'Personen', dateiname: 'personen', spalten: _spalten, eintraege: () => liste.take(1)));
      await t.tap(find.byTooltip('Exportieren'));
      await t.pumpAndSettle();
      expect(find.text('Als PDF drucken oder speichern'), findsOneWidget);
      await t.tap(find.text('Als CSV speichern (Excel)'));
      await t.pumpAndSettle();
      expect(gespeichert!.name, 'personen.csv');
      expect(gespeichert!.typ, 'text/csv');
      expect(utf8.decode(gespeichert!.bytes.sublist(3)), 'Name;Ort;Betrag\r\nZoë;Möhlin;0.00\r\n');
    });

    testWidgets('vorher wirft: nichts wird gespeichert, Meldung erscheint', (t) async {
      var gespeichert = false;
      speichernAttrappe = (d) async => gespeichert = true;
      await _zeigen(
        t,
        ExportMenue<_P>(
            titel: 'Personen', dateiname: 'personen', spalten: _spalten, eintraege: () => liste, vorher: () async => throw ApiFehler(403, 'Export nicht erlaubt.')),
      );
      await t.tap(find.byTooltip('Exportieren'));
      await t.pumpAndSettle();
      await t.tap(find.text('Als CSV speichern (Excel)'));
      await t.pumpAndSettle();
      expect(gespeichert, isFalse);
      expect(find.textContaining('Export nicht erlaubt'), findsOneWidget);
    });

    testWidgets('nur CSV: kein PDF-Eintrag', (t) async {
      await _zeigen(t, ExportMenue<_P>(titel: 'x', dateiname: 'x', spalten: _spalten, eintraege: () => liste, pdf: false));
      await t.tap(find.byTooltip('Exportieren'));
      await t.pumpAndSettle();
      expect(find.text('Als CSV speichern (Excel)'), findsOneWidget);
      expect(find.text('Als PDF drucken oder speichern'), findsNothing);
    });

    testWidgets('druckePdf ruft den Druck, "Nicht gedruckt" bei Abbruch', (t) async {
      DateiDaten? gedruckt;
      druckenAttrappe = (d) async {
        gedruckt = d;
        return false;
      };
      await _zeigen(
          t,
          Builder(
              builder: (c) => TextButton(
                  onPressed: () => druckePdf(c, DateiDaten(name: 'a.pdf', bytes: Uint8List.fromList(utf8.encode('%PDF-1.4')))), child: const Text('los'))));
      await t.tap(find.text('los'));
      await t.pumpAndSettle();
      expect(gedruckt!.name, 'a.pdf');
      expect(find.text('Nicht gedruckt.'), findsOneWidget);
    });
  });
}
