// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

class _G {
  const _G(this.id, this.name, [this.info]);
  final int id;
  final String name;
  final String? info;
}

const _gruppen = [
  _G(1, 'r9-bewohner', 'Bewohner Rosenweg 9'),
  _G(2, 'r9-verwaltung', 'Hausverwaltung'),
  _G(3, 'stweg3-ausschuss'),
  _G(4, 'stweg3-technik', 'Technik und Hauswart'),
  _G(5, 'stweg5-ausschuss'),
];

Future<void> _zeigen(WidgetTester t, Widget w, {Size groesse = const Size(800, 1000)}) async {
  t.view.physicalSize = groesse;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: rosenwegThema(Brightness.light), home: Scaffold(body: w)));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() => Protokoll.nurKonsole = true);

  group('Mehrfachauswahl mit Suche', () {
    Widget knopf(void Function(List<_G>?) fertig, {List<_G> vorher = const [], int? hoechstens, Future<List<_G>> Function(String)? suchen}) => Builder(
          builder: (c) => TextButton(
            onPressed: () async => fertig(await mehrfachAuswahlSuchen<_G>(
              c,
              titel: 'Gruppen',
              text: (g) => g.name,
              untertitel: (g) => g.info,
              schluessel: (g) => g.id,
              optionen: suchen == null ? _gruppen : null,
              suchen: suchen,
              ausgewaehlt: vorher,
              hoechstens: hoechstens,
            )),
            child: const Text('auf'),
          ),
        );

    testWidgets('ankreuzen, suchen (Text und Untertitel), Auswahl bleibt, uebernehmen', (t) async {
      List<_G>? ergebnis;
      await _zeigen(t, knopf((l) => ergebnis = l, vorher: [_gruppen[4]]));
      await t.tap(find.text('auf'));
      await t.pumpAndSettle();
      expect(find.text('1 gewählt'), findsOneWidget);
      expect(find.byType(CheckboxListTile), findsNWidgets(5));

      await t.tap(find.text('r9-bewohner'));
      await t.pumpAndSettle();
      expect(find.text('2 gewählt'), findsOneWidget);

      await t.enterText(find.byKey(const Key('mehrfach-suche')), 'HAUSWART'); // Untertitel, ohne Gross/Klein
      await t.pumpAndSettle();
      expect(find.byType(CheckboxListTile), findsOneWidget);
      await t.tap(find.text('stweg3-technik'));
      await t.pumpAndSettle();
      expect(find.text('3 gewählt'), findsOneWidget, reason: 'die ausgeblendeten bleiben gewaehlt');

      await t.enterText(find.byKey(const Key('mehrfach-suche')), 'gibtesnicht');
      await t.pumpAndSettle();
      expect(find.text('Keine Treffer.'), findsOneWidget);

      await t.enterText(find.byKey(const Key('mehrfach-suche')), '');
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('mehrfach-uebernehmen')));
      await t.pumpAndSettle();
      expect(ergebnis!.map((g) => g.id).toSet(), {1, 4, 5});
    });

    testWidgets('Alle Treffer / Keine, Abbrechen gibt null', (t) async {
      List<_G>? ergebnis = const [];
      var fertig = false;
      await _zeigen(t, knopf((l) {
        ergebnis = l;
        fertig = true;
      }));
      await t.tap(find.text('auf'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('mehrfach-suche')), 'ausschuss');
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('mehrfach-alle')));
      await t.pumpAndSettle();
      expect(find.text('2 gewählt'), findsOneWidget);
      await t.tap(find.byKey(const Key('mehrfach-keine')));
      await t.pumpAndSettle();
      expect(find.text('0 gewählt'), findsOneWidget);
      await t.tap(find.text('Abbrechen'));
      await t.pumpAndSettle();
      expect(fertig, isTrue);
      expect(ergebnis, isNull);
    });

    testWidgets('Hoechstens: darüber geht es nicht', (t) async {
      await _zeigen(t, knopf((_) {}, hoechstens: 2));
      await t.tap(find.text('auf'));
      await t.pumpAndSettle();
      expect(find.text('0 von 2 gewählt'), findsOneWidget);
      await t.tap(find.text('r9-bewohner'));
      await t.tap(find.text('r9-verwaltung'));
      await t.pumpAndSettle();
      await t.tap(find.text('stweg3-ausschuss'));
      await t.pumpAndSettle();
      expect(find.text('2 von 2 gewählt'), findsOneWidget);
      expect(find.text('Höchstens 2 möglich.'), findsOneWidget);
    });

    testWidgets('Server-Suche: Auswahl bleibt ueber mehrere Suchen', (t) async {
      final fragen = <String>[];
      List<_G>? ergebnis;
      await _zeigen(t, knopf((l) => ergebnis = l, suchen: (q) async {
        fragen.add(q);
        return [for (final g in _gruppen) if (g.name.contains(q)) g];
      }));
      await t.tap(find.text('auf'));
      await t.pumpAndSettle();
      expect(fragen, ['']);
      await t.tap(find.text('r9-bewohner'));
      await t.enterText(find.byKey(const Key('mehrfach-suche')), 'stweg5');
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      expect(fragen, ['', 'stweg5']);
      await t.tap(find.text('stweg5-ausschuss'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('mehrfach-uebernehmen')));
      await t.pumpAndSettle();
      expect(ergebnis!.map((g) => g.id).toSet(), {1, 5});
    });

    testWidgets('Feld: Chips, Entfernen, Pflicht im Formular', (t) async {
      var gewaehlt = <_G>[];
      await _zeigen(
        t,
        StatefulBuilder(
          builder: (c, setState) => RosenwegFormular(
            speichern: () async {},
            felder: [
              MehrfachAuswahlFeld<_G>(
                name: 'gruppen',
                titel: 'Gruppen',
                pflicht: true,
                optionen: _gruppen,
                text: (g) => g.name,
                schluessel: (g) => g.id,
                wert: gewaehlt,
                geaendert: (l) => setState(() => gewaehlt = l),
              ),
            ],
          ),
        ),
      );
      expect(find.text('Nichts gewählt'), findsOneWidget);
      await t.tap(find.text('Speichern'));
      await t.pumpAndSettle();
      expect(find.text('Bitte mindestens einen wählen.'), findsOneWidget);

      await t.tap(find.text('Nichts gewählt'));
      await t.pumpAndSettle();
      await t.tap(find.text('r9-bewohner'));
      await t.tap(find.text('stweg3-technik'));
      await t.tap(find.byKey(const Key('mehrfach-uebernehmen')));
      await t.pumpAndSettle();
      expect(gewaehlt.map((g) => g.id), [1, 4]);
      expect(find.widgetWithText(InputChip, 'r9-bewohner'), findsOneWidget);
      expect(find.widgetWithText(InputChip, 'stweg3-technik'), findsOneWidget);

      await t.tap(find.descendant(of: find.widgetWithText(InputChip, 'r9-bewohner'), matching: find.byType(InkWell)).last);
      await t.pumpAndSettle();
      expect(gewaehlt.map((g) => g.id), [4]);
      expect(find.widgetWithText(InputChip, 'r9-bewohner'), findsNothing);
    });
  });

  group('Antragsformular mit Statusliste', () {
    final antraege = <Map<String, Object?>>[
      {'id': 1, 'name': 'VLAN Werkstatt', 'status': 'offen', 'grund': 'Bastelraum', 'antwort': null},
      {'id': 2, 'name': 'VLAN Gast', 'status': 'ok', 'grund': 'Besuch', 'antwort': 'Läuft ab Montag.'},
      {'id': 3, 'name': 'VLAN Test', 'status': 'nein', 'grund': 'Test', 'antwort': 'Kein Platz mehr.'},
    ];

    AntragEintrag anzeige(Map<String, Object?> a) => AntragEintrag(
          id: a['id']!,
          titel: a['name'] as String,
          untertitel: a['grund'] as String?,
          detail: a['antwort'] as String?,
          status: switch (a['status']) {
            'ok' => const AntragStatus.genehmigt('Bewilligt'),
            'nein' => const AntragStatus.abgelehnt(),
            'zurueck' => const AntragStatus.zurueckgezogen(),
            _ => const AntragStatus.offen('In Prüfung'),
          },
          zurueckziehbar: a['status'] == 'offen',
        );

    Widget bereich(TextEditingController name, {List<String>? gesendet, Future<void> Function()? senden, List<int>? zurueck, int? ladeZaehler}) =>
        AntragBereich<Map<String, Object?>>(
          laden: () async => [...antraege],
          anzeige: anzeige,
          formularTitel: 'VLAN beantragen',
          listenTitel: 'Meine VLAN-Anträge',
          sendenText: 'Beantragen',
          felder: (_) => [TextFeld(name: 'name', titel: 'Name', controller: name, pflicht: true)],
          senden: senden ??
              () async {
                gesendet?.add(name.text);
                antraege.insert(0, {'id': 9, 'name': name.text, 'status': 'offen', 'grund': '', 'antwort': null});
              },
          nachSenden: name.clear,
          zurueckziehen: (a) async {
            zurueck?.add(a['id']! as int);
            a['status'] = 'zurueck';
          },
        );

    testWidgets('breit: Formular links, Statusliste rechts, Status farbig beschriftet', (t) async {
      final name = TextEditingController();
      await _zeigen(t, bereich(name), groesse: const Size(1200, 900));
      expect(find.text('VLAN beantragen'), findsOneWidget);
      expect(find.text('Meine VLAN-Anträge'), findsOneWidget);
      expect(find.text('VLAN Werkstatt'), findsOneWidget);
      expect(find.text('In Prüfung'), findsOneWidget);
      expect(find.text('Bewilligt'), findsOneWidget);
      expect(find.text('Abgelehnt'), findsOneWidget);
      expect(find.byKey(const Key('antrag-neu')), findsNothing, reason: 'breit: Formular immer da');
    });

    testWidgets('schmal: Formular erst nach "Beantragen"-Knopf; Senden laedt die Liste neu', (t) async {
      antraege.removeWhere((a) => a['id'] == 9);
      final name = TextEditingController();
      final gesendet = <String>[];
      await _zeigen(t, bereich(name, gesendet: gesendet), groesse: const Size(420, 900));
      expect(find.byType(TextField), findsNothing);
      await t.tap(find.byKey(const Key('antrag-neu')));
      await t.pumpAndSettle();
      await t.tap(find.text('Beantragen')); // leer -> Pflichtfeld
      await t.pumpAndSettle();
      expect(gesendet, isEmpty);
      await t.enterText(find.byType(TextField), 'VLAN Garten');
      await t.tap(find.text('Beantragen'));
      await t.pumpAndSettle();
      expect(gesendet, ['VLAN Garten']);
      expect(name.text, '', reason: 'nachSenden leert');
      expect(find.text('VLAN Garten'), findsOneWidget, reason: 'Liste neu geladen');
      expect(find.byType(TextField), findsNothing, reason: 'Formular wieder zu');
    });

    testWidgets('Aufklappen zeigt die Antwort; Zurueckziehen nur beim offenen, mit Rueckfrage', (t) async {
      antraege.removeWhere((a) => a['id'] == 9);
      antraege.first['status'] = 'offen';
      final zurueck = <int>[];
      await _zeigen(t, bereich(TextEditingController(), zurueck: zurueck), groesse: const Size(1200, 900));
      expect(find.text('Läuft ab Montag.'), findsNothing);
      await t.tap(find.text('VLAN Gast'));
      await t.pumpAndSettle();
      expect(find.text('Läuft ab Montag.'), findsOneWidget);
      expect(find.text('Zurückziehen'), findsNothing, reason: 'bewilligt: nicht mehr zurueckziehbar');

      await t.tap(find.text('VLAN Werkstatt'));
      await t.pumpAndSettle();
      await t.tap(find.text('Zurückziehen'));
      await t.pumpAndSettle();
      expect(find.text('Antrag zurückziehen?'), findsOneWidget);
      await t.tap(find.widgetWithText(FilledButton, 'Zurückziehen'));
      await t.pumpAndSettle();
      expect(zurueck, [1]);
      expect(find.text('Zurückgezogen'), findsOneWidget, reason: 'Status nach dem Neuladen');
    });

    testWidgets('Fehler beim Laden: Anzeige mit "Nochmals"; leer: Leer-Satz', (t) async {
      var klappt = false;
      await _zeigen(
        t,
        AntragBereich<int>(
          laden: () async => klappt ? <int>[] : throw ApiFehler(500, 'Kaputt.'),
          anzeige: (i) => AntragEintrag(id: i, titel: 'x', status: const AntragStatus.offen()),
          felder: (_) => const [],
          senden: () async {},
          leerText: 'Noch nichts beantragt.',
        ),
        groesse: const Size(1200, 900),
      );
      expect(find.textContaining('Kaputt'), findsWidgets);
      klappt = true;
      await t.tap(find.text('Neu laden'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('antrag-leer')), findsOneWidget);
      expect(find.text('Noch nichts beantragt.'), findsOneWidget);
    });
  });
}
