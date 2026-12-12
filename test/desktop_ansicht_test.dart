// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

const _app = RosenwegApp(
  kennung: 'ch.rosenweg4303.test',
  name: 'Rosenweg Test',
  ordner: 'rosenweg-test',
  beschreibung: 'Eine Test-App.',
);

class _T implements Transport {
  @override
  Future<ApiAntwort> senden(String methode, String pfad, {Object? koerper}) async => (status: 200, json: {'ok': true});
}

/// Jedes Asset (Logo) ist ein 1x1-Bild, damit der Kopf ohne echte Dateien laeuft.
class _Bilder extends CachingAssetBundle {
  static final _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');
  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.bin') return const StandardMessageCodec().encodeMessage(<Object?, Object?>{})!;
    return ByteData.sublistView(Uint8List.fromList(_png));
  }
}

Future<void> zeigen(WidgetTester t, Size groesse, Widget w, {bool scaffold = true}) async {
  t.view.physicalSize = groesse;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: rosenwegThema(Brightness.light), home: DefaultAssetBundle(bundle: _Bilder(), child: scaffold ? Scaffold(body: w) : w)));
  await t.pumpAndSettle();
}

const breit = Size(1200, 800);
const handy = Size(400, 800);

class _P {
  const _P(this.name, this.zahl, {this.storno = false});
  final String name;
  final int zahl;
  final bool storno;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  group('StatusSchild', () {
    testWidgets('Farbe je Art aus dem Theme', (t) async {
      await zeigen(t, handy, const Column(children: [
        StatusSchild('Gut', art: StatusArt.gut),
        StatusSchild('Schlecht', art: StatusArt.schlecht),
        StatusSchild('Eigen', farbe: Colors.purple),
      ]));
      Color text(String s) => (t.widget<Text>(find.text(s)).style!).color!;
      final f = rosenwegThema(Brightness.light).colorScheme;
      expect(text('Gut'), RosenwegFarben.gut);
      expect(text('Schlecht'), f.error);
      expect(text('Eigen'), Colors.purple);
    });
  });

  group('WarnKarte', () {
    testWidgets('Titel, Text, Aktion, Schliessen', (t) async {
      var zu = false, tipp = false;
      await zeigen(t, breit, WarnKarte(
        titel: 'Notfall', text: 'Etwas ist kaputt', art: HinweisArt.fehler,
        aktion: TextButton(onPressed: () => tipp = true, child: const Text('Öffnen')),
        schliessen: () => zu = true,
      ));
      expect(find.text('Notfall'), findsOneWidget);
      expect(find.text('Etwas ist kaputt'), findsOneWidget);
      await t.tap(find.text('Öffnen'));
      await t.tap(find.byTooltip('Schliessen'));
      expect(tipp && zu, isTrue);
    });
  });

  group('RosenwegTabelle', () {
    final daten = [const _P('Cäsar', 10), const _P('anna', 2), const _P('Berta', 33, storno: true)];
    Widget tabelle({Map<String, String>? summe, void Function(_P)? tipp, List<_P>? e}) => RosenwegTabelle<_P>(
          eintraege: e ?? daten,
          spalten: [
            ListenSpalte<_P>(id: 'name', titel: 'Name', text: (p) => p.name, sortierbar: true, flex: 2),
            ListenSpalte<_P>(id: 'zahl', titel: 'Zahl', text: (p) => '${p.zahl}', sortierbar: true, rechts: true),
          ],
          kachel: (c, p) => ListTile(title: Text('K ${p.name}')),
          antippen: tipp,
          durchgestrichen: (p) => p.storno,
          summenzeile: summe,
          aktionen: (p) => [
            TabellenAktion(titel: 'Bearbeiten ${p.name}', symbol: Icons.edit, aufruf: () {}),
            TabellenAktion(titel: 'Löschen ${p.name}', symbol: Icons.delete, gefaehrlich: true, aufruf: () {}),
            TabellenAktion(titel: 'Mehr ${p.name}', symbol: Icons.more, aufruf: () {}),
          ],
        );

    testWidgets('Desktop: Kopfzeile, Zeilen, Sortierung (Zahlen als Zahlen), Klick', (t) async {
      _P? getippt;
      await zeigen(t, breit, tabelle(tipp: (p) => getippt = p, summe: {'zahl': '45'}));
      expect(find.text('Name'), findsOneWidget);
      expect(find.text('K Cäsar'), findsNothing);
      double y(String s) => t.getTopLeft(find.text(s)).dy;
      await t.tap(find.text('Zahl'));
      await t.pumpAndSettle();
      expect(y('anna') < y('Cäsar') && y('Cäsar') < y('Berta'), isTrue); // 2, 10, 33
      await t.tap(find.text('Zahl'));
      await t.pumpAndSettle();
      expect(y('Berta') < y('Cäsar') && y('Cäsar') < y('anna'), isTrue);
      await t.tap(find.text('Name'));
      await t.pumpAndSettle();
      expect(y('anna') < y('Berta') && y('Berta') < y('Cäsar'), isTrue); // ohne Gross/Klein
      expect(find.text('Summe'), findsOneWidget);
      expect(find.text('45'), findsOneWidget);
      await t.tap(find.text('Cäsar'));
      expect(getippt?.name, 'Cäsar');
    });

    testWidgets('durchgestrichen und Aktionsspalte mit Menue', (t) async {
      await zeigen(t, breit, tabelle());
      expect(t.widget<DefaultTextStyle>(find.ancestor(of: find.text('Berta'), matching: find.byType(DefaultTextStyle)).first).style.decoration, TextDecoration.lineThrough);
      expect(find.byTooltip('Bearbeiten anna'), findsOneWidget);
      expect(find.byTooltip('Löschen anna'), findsOneWidget);
      expect(find.byTooltip('Mehr anna'), findsNothing); // im Menue
      await t.tap(find.byTooltip('Mehr').first);
      await t.pumpAndSettle();
      expect(find.text('Mehr Cäsar'), findsOneWidget);
    });

    testWidgets('Handy: Kacheln statt Tabelle; leer', (t) async {
      await zeigen(t, handy, tabelle());
      expect(find.text('K anna'), findsOneWidget);
      expect(find.text('Zahl'), findsNothing);
      await zeigen(t, breit, tabelle(e: const []));
      expect(find.text('Keine Einträge.'), findsOneWidget);
    });
  });

  group('FilterLeiste', () {
    testWidgets('Suche, Auswahl, Chips, Zaehler, Neu laden', (t) async {
      String? suche, status, chip;
      var neu = 0;
      await zeigen(t, breit, FilterLeiste(
        onSuche: (s) => suche = s,
        auswahlen: [FilterAuswahl(label: 'Status', wert: 'alle', optionen: const {'alle': 'Alle', 'offen': 'Offen'}, onChanged: (v) => status = v)],
        chips: const [FilterChipEintrag(id: 'a', titel: 'Aktiv', zaehler: 3)],
        gewaehlteChips: const {'a'},
        onChip: (c) => chip = c,
        zaehler: '3 von 9',
        onNeuLaden: () => neu++,
        export: const Text('EXPORT'),
      ));
      await t.enterText(find.byType(TextField), 'abc');
      expect(suche, 'abc');
      await t.tap(find.text('Alle'));
      await t.pumpAndSettle();
      await t.tap(find.text('Offen').last);
      await t.pumpAndSettle();
      expect(status, 'offen');
      await t.tap(find.text('Aktiv (3)'));
      expect(chip, 'a');
      await t.tap(find.byTooltip('Neu laden'));
      expect(neu, 1);
      expect(find.text('3 von 9'), findsOneWidget);
      expect(find.text('EXPORT'), findsOneWidget);
    });
  });

  group('Reiter', () {
    testWidgets('Badge, ausgeblendeter Reiter, Wechsel', (t) async {
      await zeigen(t, breit, SizedBox(
        height: 400,
        child: ReiterBereich(seiten: [
          ReiterSeite(reiter: const ReiterEintrag(id: 'a', titel: 'Anträge', zaehler: 4), seite: (_) => const Text('SEITE A')),
          ReiterSeite(reiter: const ReiterEintrag(id: 'b', titel: 'DNS'), seite: (_) => const Text('SEITE B')),
          ReiterSeite(reiter: const ReiterEintrag(id: 'c', titel: 'Geheim', sichtbar: false), seite: (_) => const Text('SEITE C')),
        ]),
      ));
      expect(find.text('4'), findsOneWidget);
      expect(find.text('Geheim'), findsNothing);
      expect(find.text('SEITE A'), findsOneWidget);
      await t.tap(find.text('DNS'));
      await t.pumpAndSettle();
      expect(find.text('SEITE B'), findsOneWidget);
      expect(find.text('SEITE A'), findsNothing);
    });
  });

  group('Formular-Dialog', () {
    Future<void> oeffnen(WidgetTester t, Size g, Future<void> Function() speichern, {Future<void> Function()? loeschen, GlobalKey<FormState>? key}) async {
      await zeigen(t, g, Builder(builder: (c) => TextButton(
            onPressed: () => zeigeFormularDialog(c, titel: 'Meldung', onSpeichern: speichern, onLoeschen: loeschen, formKey: key, child: const FormularRaster(children: [TextField(), TextField(), RasterZelle(spanne: 2, child: TextField())])),
            child: const Text('AUF'),
          )));
      await t.tap(find.text('AUF'));
      await t.pumpAndSettle();
    }

    testWidgets('Speichern schliesst; Fehler bleibt offen; Fehler im Dialog', (t) async {
      var n = 0;
      await oeffnen(t, breit, () async {
        n++;
        if (n == 1) throw ApiFehler(500, 'Server kaputt', null);
      });
      expect(find.text('Meldung'), findsOneWidget);
      final b = t.getSize(find.byType(Scrollbar)).width;
      expect(b <= 560, isTrue);
      await t.tap(find.text('Speichern'));
      await t.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget); // Fehler: offen
      expect(find.byType(Hinweis), findsOneWidget);
      await t.tap(find.text('Speichern'));
      await t.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(n, 2);
    });

    testWidgets('Loeschen, Abbrechen', (t) async {
      var weg = false;
      await oeffnen(t, breit, () async {}, loeschen: () async => weg = true);
      await t.tap(find.text('Löschen'));
      await t.pumpAndSettle();
      expect(weg, isTrue);
      expect(find.byType(Dialog), findsNothing);
      await oeffnen(t, breit, () async {});
      await t.tap(find.text('Abbrechen'));
      await t.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
    });

    testWidgets('Handy: Vollbild; Raster einspaltig', (t) async {
      await oeffnen(t, handy, () async {});
      expect(t.getSize(find.byType(Dialog)).width, 400);
      final felder = find.byType(TextField);
      expect(t.getSize(felder.first).width, t.getSize(felder.last).width);
    });

    testWidgets('Desktop: Raster zweispaltig, Spanne 2 voll', (t) async {
      await oeffnen(t, breit, () async {});
      final felder = find.byType(TextField);
      expect(t.getTopLeft(felder.at(0)).dy, t.getTopLeft(felder.at(1)).dy);
      expect(t.getSize(felder.at(2)).width > t.getSize(felder.at(0)).width * 1.9, isTrue);
    });
  });

  group('Kennzahl', () {
    testWidgets('Karte mit Balken; Raster passt Spalten an', (t) async {
      await zeigen(t, breit, const KennzahlRaster(children: [
        KennzahlKarte(titel: 'Solar', wert: '4.2', einheit: 'kW', anteil: 0.5, untertitel: 'von 8 kW'),
        KennzahlKarte(titel: 'Budget', wert: '95', einheit: '%', anteil: 0.95, warnAb: 0.9),
      ]));
      expect(find.text('Solar'), findsOneWidget);
      expect(find.text('von 8 kW'), findsOneWidget);
      expect(t.getTopLeft(find.text('Solar')).dy, t.getTopLeft(find.text('Budget')).dy); // nebeneinander
      await zeigen(t, handy, const KennzahlRaster(children: [KennzahlKarte(titel: 'A', wert: '1'), KennzahlKarte(titel: 'B', wert: '2')]));
      expect(t.getTopLeft(find.text('B')).dy > t.getTopLeft(find.text('A')).dy, isTrue);
    });

    testWidgets('Balken: Primaer, Warnfarbe, ueber 100 % rot', (t) async {
      Color fuellung() {
        final box = t.widgetList<ColoredBox>(find.descendant(of: find.byType(AnteilsBalken), matching: find.byType(ColoredBox))).toList();
        return box.last.color;
      }
      final f = rosenwegThema(Brightness.light).colorScheme;
      await zeigen(t, breit, const AnteilsBalken(anteil: 0.5, warnAb: 0.9));
      expect(fuellung(), f.primary);
      await zeigen(t, breit, const AnteilsBalken(anteil: 0.95, warnAb: 0.9));
      expect(fuellung(), RosenwegFarben.warnung);
      await zeigen(t, breit, const AnteilsBalken(anteil: 1.2, warnAb: 0.9));
      expect(fuellung(), f.error);
    });
  });

  group('MasterDetail', () {
    Widget md() => RosenwegMasterDetail<String>(
          liste: (c, g, w) => ListView(children: [for (final s in ['eins', 'zwei']) ListTile(title: Text(s), selected: s == g, onTap: () => w(s))]),
          detail: (c, s) => Text('DETAIL $s'),
          detailTitel: (s) => 'Titel $s',
        );

    testWidgets('Desktop: zwei Spalten', (t) async {
      await zeigen(t, breit, md());
      expect(find.text('Eintrag auswählen'), findsOneWidget);
      await t.tap(find.text('zwei'));
      await t.pumpAndSettle();
      expect(find.text('DETAIL zwei'), findsOneWidget);
      expect(find.text('eins'), findsOneWidget);
    });

    testWidgets('Handy: Detail als eigene Seite', (t) async {
      await zeigen(t, handy, md());
      expect(find.text('Eintrag auswählen'), findsNothing);
      await t.tap(find.text('eins'));
      await t.pumpAndSettle();
      expect(find.text('DETAIL eins'), findsOneWidget);
      expect(find.text('Titel eins'), findsOneWidget);
    });
  });

  group('Heikle Aktion', () {
    testWidgets('Folgen, Pflicht-Grund, Ablauf', (t) async {
      String? grund;
      late Future<HeikleAktionErgebnis<int>> f;
      await zeigen(t, breit, Builder(builder: (c) => TextButton(
            onPressed: () => f = heikleAktion<int>(c,
                titel: 'Löschen', zusammenfassung: 'Wirklich?', folgen: const ['Weg ist weg.'], grundLabel: 'Grund', grundPflicht: true, ja: 'Löschen',
                aktion: (g) async {
                  grund = g;
                  return 7;
                }),
            child: const Text('AUF'),
          )));
      await t.tap(find.text('AUF'));
      await t.pumpAndSettle();
      expect(find.text('Weg ist weg.'), findsOneWidget);
      expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Löschen')).onPressed, isNull);
      await t.enterText(find.byType(TextField), ' Doppelt ');
      await t.pump();
      await t.tap(find.widgetWithText(FilledButton, 'Löschen'));
      await t.pumpAndSettle();
      final r = await f;
      expect(grund, 'Doppelt');
      expect(r.erledigt && r.wert == 7, isTrue);
    });

    testWidgets('202: E-Mail-Hinweis statt Fehler; Abbrechen', (t) async {
      late Future<HeikleAktionErgebnis<void>> f;
      await zeigen(t, breit, Builder(builder: (c) => TextButton(
            onPressed: () => f = heikleAktion<void>(c, titel: 'Frei', zusammenfassung: 'Sicher?', aktion: (_) async => throw BestaetigungPerEmail({'bestaetigung': 'email'})),
            child: const Text('AUF'),
          )));
      await t.tap(find.text('AUF'));
      await t.pumpAndSettle();
      await t.tap(find.text('Bestätigen'));
      await t.pumpAndSettle();
      expect(find.text('Bestätigung per E-Mail nötig'), findsOneWidget);
      await t.tap(find.text('Verstanden'));
      await t.pumpAndSettle();
      final r = await f;
      expect(r.wartetAufEmail && !r.erledigt, isTrue);

      await t.tap(find.text('AUF'));
      await t.pumpAndSettle();
      await t.tap(find.text('Abbrechen'));
      await t.pumpAndSettle();
      expect((await f).abgebrochen, isTrue);
    });

    testWidgets('Band: Anzahl, bei 0 unsichtbar', (t) async {
      await zeigen(t, breit, const BestaetigungsBand(anzahl: 2));
      expect(find.textContaining('2 Aktionen warten'), findsOneWidget);
      await zeigen(t, breit, const BestaetigungsBand(anzahl: 0));
      expect(find.byType(Text), findsNothing);
    });
  });

  group('Kopf im Geruest', () {
    testWidgets('Desktop: Kopf mit Name und Konto, Band; Handy: AppBar', (t) async {
      final s = RosenwegSitzung(_app, transport: _T());
      await zeigen(t, breit, RosenwegGeruest(titel: const Text('Meine Seite'), sitzung: s, band: const BestaetigungsBand(anzahl: 1), inhalt: const Text('INHALT')), scaffold: false);
      expect(find.byType(RosenwegKopf), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);
      expect(find.text('Meine Seite'), findsOneWidget);
      expect(find.textContaining('1 Aktion wartet'), findsOneWidget);
      expect(find.text('INHALT'), findsOneWidget);
      await t.tap(find.byTooltip('Konto'));
      await t.pumpAndSettle();
      expect(find.text('Über Rosenweg Test'), findsOneWidget);
      expect(find.text('Abmelden'), findsOneWidget);

      await zeigen(t, handy, RosenwegGeruest(titel: const Text('Meine Seite'), sitzung: s, inhalt: const Text('INHALT')), scaffold: false);
      expect(find.byType(RosenwegKopf), findsNothing);
      expect(find.byType(AppBar), findsOneWidget);
    });
  });
}
