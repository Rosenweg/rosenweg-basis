// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

const _app = RosenwegApp(
  kennung: 'ch.rosenweg4303.test',
  name: 'Rosenweg Test',
  ordner: 'rosenweg-test',
  beschreibung: 'Eine Test-App.',
  quelle: 'https://github.com/Rosenweg/rosenweg-test',
);

class _T implements Transport {
  @override
  Future<ApiAntwort> senden(String methode, String pfad, {Object? koerper}) async => (status: 200, json: {'ok': true});
}

/// Jedes Asset (Logo) ist ein 1x1-Bild.
class _Bilder extends CachingAssetBundle {
  static final _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');
  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.bin') return const StandardMessageCodec().encodeMessage(<Object?, Object?>{})!;
    return ByteData.sublistView(Uint8List.fromList(_png));
  }
}

Future<void> zeigen(WidgetTester t, Widget Function(BuildContext) knopf, {Size groesse = const Size(500, 1600)}) async {
  t.view.physicalSize = groesse;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    theme: rosenwegThema(Brightness.light),
    home: DefaultAssetBundle(bundle: _Bilder(), child: Scaffold(body: Builder(builder: knopf))),
  ));
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
        appName: 'x', packageName: 'ch.rosenweg4303.test', version: '1.2.3', buildNumber: '45', buildSignature: '');
    RosenwegAktualisierung.zuletzt = null;
  });

  group('Über-Seite', () {
    testWidgets('Seite mit Logo, Name, Fassung, Updates, Lizenz, Quelltext', (t) async {
      await zeigen(t, (c) => TextButton(onPressed: () => zeigeUeber(c, _app), child: const Text('über')));
      await t.tap(find.text('über'));
      await t.pumpAndSettle();
      expect(find.byType(RosenwegUeberSeite), findsOneWidget);
      expect(find.text('Über Rosenweg Test'), findsOneWidget); // AppBar
      expect(find.byType(RosenwegLogo), findsOneWidget);
      expect(find.text('Fassung 1.2.3 (45)'), findsOneWidget);
      expect(find.text('Eine Test-App.'), findsOneWidget);
      expect(find.byType(AktualisierungKarte), findsOneWidget);
      expect(find.textContaining('GPL-3.0-or-later'), findsOneWidget);
      expect(find.byKey(const Key('ueber-quelltext')), findsOneWidget);
      // Lizenzen der Pakete: Flutters Lizenzseite
      await t.tap(find.byKey(const Key('ueber-lizenzen')));
      await t.pumpAndSettle();
      expect(find.byType(LicensePage), findsOneWidget);
    });

    testWidgets('mit Sitzung: Logo in der Gruppenfarbe', (t) async {
      final s = RosenwegSitzung(_app, transport: _T());
      await zeigen(t, (c) => TextButton(onPressed: () => zeigeUeber(c, _app, sitzung: s), child: const Text('über')));
      await t.tap(find.text('über'));
      await t.pumpAndSettle();
      expect(find.byType(FarbLogo), findsOneWidget);
    });
  });

  group('Einstellungsseite', () {
    testWidgets('Rosenweg-Teil oben, App-Abschnitte darunter', (t) async {
      final s = RosenwegSitzung(_app, transport: _T());
      await zeigen(t, (c) => TextButton(
            onPressed: () => zeigeEinstellungen(c, _app, sitzung: s, abschnitte: [
              EinstellungsAbschnitt(titel: 'Anzeige', zeilen: [
                EinstellungsSchalter(titel: 'Dunkel', wert: false, onChanged: (_) {}),
              ]),
            ]),
            child: const Text('einstellungen'),
          ));
      await t.tap(find.text('einstellungen'));
      await t.pumpAndSettle();
      expect(find.text('Einstellungen'), findsOneWidget);
      expect(find.byType(AnmeldungKarte), findsOneWidget);
      expect(find.byType(AktualisierungKarte), findsOneWidget);
      // ohne DesktopMeldungen kein Abschnitt "Am Computer"
      expect(find.byKey(const Key('einstellungen-computer')), findsNothing);
      double oben(Finder f) => t.getTopLeft(f).dy;
      expect(oben(find.byKey(const Key('einstellungen-rosenweg'))), lessThan(oben(find.byType(AnmeldungKarte))));
      expect(oben(find.byType(AktualisierungKarte)), lessThan(oben(find.byKey(const Key('einstellungen-ueber')))));
      expect(oben(find.byKey(const Key('einstellungen-ueber'))), lessThan(oben(find.byKey(const Key('einstellungen-app')))));
      expect(oben(find.byKey(const Key('einstellungen-app'))), lessThan(oben(find.text('Anzeige'))));
      // "Über" oeffnet die Über-Seite
      await t.tap(find.byKey(const Key('einstellungen-ueber')));
      await t.pumpAndSettle();
      expect(find.byType(RosenwegUeberSeite), findsOneWidget);
    });

    testWidgets('ohne eigene Abschnitte: nur der Rosenweg-Teil', (t) async {
      await zeigen(t, (c) => TextButton(onPressed: () => zeigeEinstellungen(c, _app), child: const Text('e')));
      await t.tap(find.text('e'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('einstellungen-rosenweg')), findsOneWidget);
      expect(find.byKey(const Key('einstellungen-app')), findsNothing);
      expect(find.byType(AnmeldungKarte), findsNothing); // keine Sitzung
    });

    testWidgets('Schalter: springt um, bei Fehler zurueck mit Meldung', (t) async {
      final gesetzt = <bool>[];
      var fehler = false;
      await zeigen(t, (_) => EinstellungsAbschnitt(titel: 'A', zeilen: [
            EinstellungsSchalter(
              titel: 'Ton',
              wert: false,
              onChanged: (v) async {
                gesetzt.add(v);
                if (fehler) throw ApiFehler(400, 'Ging nicht.');
              },
            ),
          ]));
      bool wert() => t.widget<SwitchListTile>(find.byType(SwitchListTile)).value;
      await t.tap(find.text('Ton'));
      await t.pumpAndSettle();
      expect(gesetzt, [true]);
      expect(wert(), isTrue);
      fehler = true;
      await t.tap(find.text('Ton'));
      await t.pumpAndSettle();
      expect(gesetzt, [true, false]);
      expect(wert(), isTrue);
      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('Auswahl: Liste, gewaehlter Wert', (t) async {
      String? gewaehlt;
      await zeigen(t, (_) => EinstellungsAuswahl<String>(
            titel: 'Ansicht',
            wert: 'liste',
            optionen: const {'liste': 'Liste', 'kacheln': 'Kacheln'},
            onChanged: (v) => gewaehlt = v,
          ));
      expect(find.text('Liste'), findsOneWidget);
      await t.tap(find.text('Ansicht'));
      await t.pumpAndSettle();
      await t.tap(find.text('Kacheln'));
      await t.pumpAndSettle();
      expect(gewaehlt, 'kacheln');
      expect(find.text('Kacheln'), findsOneWidget);
      expect(find.text('Liste'), findsNothing);
    });

    testWidgets('Link und Wert', (t) async {
      var auf = 0;
      await zeigen(t, (_) => Column(children: [
            EinstellungsLink(titel: 'Protokoll', onTap: () => auf++),
            const EinstellungsWert(titel: 'Gerät', wert: 'r9eg-1'),
          ]));
      await t.tap(find.text('Protokoll'));
      expect(auf, 1);
      expect(find.text('r9eg-1'), findsOneWidget);
    });
  });

  group('KontoMenue', () {
    testWidgets('Einstellungen, eigene Punkte, Über, Abmelden in dieser Reihenfolge', (t) async {
      final s = RosenwegSitzung(_app, transport: _T());
      var punkt = 0;
      await zeigen(t, (_) => Align(
            alignment: Alignment.topRight,
            child: KontoMenue(
              sitzung: s,
              einstellungen: (_) => [const EinstellungsAbschnitt(titel: 'Eigenes', zeilen: [])],
              punkte: [KontoMenuePunkt(titel: 'Protokoll senden', symbol: Icons.send, aktion: (_) => punkt++)],
            ),
          ));
      await t.tap(find.byTooltip('Konto'));
      await t.pumpAndSettle();
      double oben(Finder f) => t.getTopLeft(f).dy;
      final reihe = [
        find.byKey(const Key('konto-einstellungen')),
        find.text('Protokoll senden'),
        find.byKey(const Key('konto-ueber')),
        find.byKey(const Key('konto-abmelden')),
      ];
      for (var i = 1; i < reihe.length; i++) {
        expect(oben(reihe[i - 1]), lessThan(oben(reihe[i])));
      }
      await t.tap(find.text('Protokoll senden'));
      await t.pumpAndSettle();
      expect(punkt, 1);

      // Einstellungen mit dem Abschnitt der App
      await t.tap(find.byTooltip('Konto'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('konto-einstellungen')));
      await t.pumpAndSettle();
      expect(find.byType(RosenwegEinstellungenSeite), findsOneWidget);
      expect(find.text('Eigenes'), findsOneWidget);
    });

    testWidgets('Abmelden fragt nach; Abbrechen laesst angemeldet', (t) async {
      final s = RosenwegSitzung(_app, transport: _T());
      await zeigen(t, (_) => KontoMenue(sitzung: s));
      await t.tap(find.byTooltip('Konto'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('konto-abmelden')));
      await t.pumpAndSettle();
      expect(find.text('Abmelden?'), findsOneWidget);
      await t.tap(find.text('Abbrechen'));
      await t.pumpAndSettle();
      expect(find.text('Abmelden?'), findsNothing);
    });

    testWidgets('Geruest auf dem Handy: KontoMenue in der AppBar', (t) async {
      final s = RosenwegSitzung(_app, transport: _T());
      await zeigen(t, (_) => RosenwegGeruest(titel: const Text('Seite'), sitzung: s, inhalt: const Text('INHALT')),
          groesse: const Size(400, 800));
      expect(find.byType(AppBar), findsOneWidget);
      expect(find.byType(KontoMenue), findsOneWidget);
      expect(find.byType(RosenwegKopf), findsNothing);
    });
  });
}
