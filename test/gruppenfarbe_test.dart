import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

Map<String, dynamic> _me({Map<String, String> p = const {}, List<String> g = const []}) => {
  'user': {'email': 'a@b.ch', 'name': 'Anna', 'groups': g, 'permissions': p},
};

Rechte _r({Map<String, String> p = const {}, List<String> g = const []}) => Rechte.ausAuthMe(_me(p: p, g: g));

class _Fest implements Transport {
  _Fest(this.antwort);
  final Map<String, dynamic> Function() antwort;
  @override
  Future<ApiAntwort> senden(String methode, String pfad, {Object? koerper}) async => (status: 200, json: antwort());
}

const _immerRot = RosenwegApp(
  kennung: 'ch.rosenweg4303.a',
  name: 'A',
  ordner: 'a',
  beschreibung: '',
  gruppe: RosenwegGruppe.bewohner,
);
const _dreiFarben = RosenwegApp(
  kennung: 'ch.rosenweg4303.b',
  name: 'B',
  ordner: 'rosenweg-b',
  beschreibung: '',
  gruppe: RosenwegGruppe.bewohner,
  farbGruppen: {RosenwegGruppe.verwaltung, RosenwegGruppe.technik},
);
const _mitRecht = RosenwegApp(
  kennung: 'ch.rosenweg4303.c',
  name: 'C',
  ordner: 'c',
  beschreibung: '',
  gruppe: RosenwegGruppe.bewohner,
  farbGruppen: {RosenwegGruppe.verwaltung, RosenwegGruppe.technik},
  farbRechte: {'waschküche-admin'},
);
/// Rechte-Abfrage scheitert die ersten [fehler] Male (Netz weg, Anmeldung noch nicht fertig).
class _Wackelig implements Transport {
  _Wackelig(this.antwort, {this.fehler = 1});
  final Map<String, dynamic> Function() antwort;
  int fehler;
  int aufrufe = 0;
  @override
  Future<ApiAntwort> senden(String methode, String pfad, {Object? koerper}) async {
    aufrufe++;
    if (fehler > 0) {
      fehler--;
      throw const SocketException('Netz weg');
    }
    return (status: 200, json: antwort());
  }
}

/// Rosenweg Salz, wie in rosenweg-salz lib/salz_app.dart.
const _salz = RosenwegApp(
  kennung: 'ch.rosenweg4303.salz',
  name: 'Rosenweg Salz',
  ordner: 'rosenweg-salz',
  beschreibung: '',
  gruppe: RosenwegGruppe.bewohner,
  farbGruppen: {RosenwegGruppe.technik},
);

Future<void> _bis(bool Function() bedingung) async {
  for (var i = 0; i < 200 && !bedingung(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

/// Salz mit App-eigenem Pruefer (Hauswart aus /api/salz/ich = blau).
RosenwegApp _salzMit(Future<RosenwegGruppe?> Function(RosenwegSitzung) p) => RosenwegApp(
  kennung: 'ch.rosenweg4303.salz',
  name: 'Rosenweg Salz',
  ordner: 'rosenweg-salz',
  beschreibung: '',
  gruppe: RosenwegGruppe.bewohner,
  farbGruppen: const {RosenwegGruppe.technik, RosenwegGruppe.verwaltung},
  farbNurPruefer: true,
  farbPruefer: p,
);

const _schnell = [Duration(milliseconds: 20), Duration(milliseconds: 40)];

const _nurTechnik = RosenwegApp(
  kennung: 'ch.rosenweg4303.d',
  name: 'D',
  ordner: 'd',
  beschreibung: '',
  gruppe: RosenwegGruppe.bewohner,
  farbGruppen: {RosenwegGruppe.technik},
);

void main() {
  setUpAll(() => Protokoll.nurKonsole = true);

  group('Farbe nach freigeschalteter Funktion', () {
    test('ohne farbGruppen immer die Standardfarbe', () {
      expect(gruppeAusRechten(_immerRot, _r(g: ['technik'])), RosenwegGruppe.bewohner);
      expect(gruppeAusRechten(_immerRot, _r(g: ['stweg3-ausschuss'])), RosenwegGruppe.bewohner);
    });

    test('Technik und Praesident gruen, Ausschuss und Verwaltung blau, sonst rot', () {
      expect(gruppeAusRechten(_dreiFarben, _r(g: ['technik'])), RosenwegGruppe.technik);
      expect(gruppeAusRechten(_dreiFarben, _r(g: ['Präsident'])), RosenwegGruppe.technik);
      expect(gruppeAusRechten(_dreiFarben, _r(g: ['r9-eigentuemer', 'stweg3-ausschuss'])), RosenwegGruppe.verwaltung);
      expect(gruppeAusRechten(_dreiFarben, _r(g: ['meg-ausschuss'])), RosenwegGruppe.verwaltung);
      expect(gruppeAusRechten(_dreiFarben, _r(g: ['stweg6-verwaltung'])), RosenwegGruppe.verwaltung);
      expect(gruppeAusRechten(_dreiFarben, _r(g: ['meg-verwaltung'])), RosenwegGruppe.verwaltung);
      expect(gruppeAusRechten(_dreiFarben, _r(g: ['r9-bewohner', 'stweg3-eigentuemer'])), RosenwegGruppe.bewohner);
      expect(gruppeAusRechten(_dreiFarben, null), RosenwegGruppe.bewohner);
    });

    test('mit farbRechte zaehlt das Seitenrecht, nicht die Gruppe', () {
      expect(gruppeAusRechten(_mitRecht, _r(g: ['stweg3-ausschuss'])), RosenwegGruppe.bewohner);
      expect(
        gruppeAusRechten(_mitRecht, _r(g: ['stweg3-verwaltung'], p: {'waschküche-admin': 'read'})),
        RosenwegGruppe.verwaltung,
      );
      expect(gruppeAusRechten(_mitRecht, _r(g: ['x'], p: {'waschküche-admin': 'none'})), RosenwegGruppe.bewohner);
      expect(gruppeAusRechten(_mitRecht, _r(g: ['technik'])), RosenwegGruppe.technik);
    });

    test('nur Technik: Ausschuss bleibt rot', () {
      expect(gruppeAusRechten(_nurTechnik, _r(g: ['stweg3-ausschuss'])), RosenwegGruppe.bewohner);
      expect(gruppeAusRechten(_nurTechnik, _r(g: ['technik'])), RosenwegGruppe.technik);
    });

    test('mit farbRechteTechnik gruen nach Seitenrecht (Rosenweg Energie)', () {
      const energie = RosenwegApp(
        kennung: 'e',
        name: 'E',
        ordner: 'e',
        beschreibung: '',
        gruppe: RosenwegGruppe.bewohner,
        farbGruppen: {RosenwegGruppe.verwaltung, RosenwegGruppe.technik},
        farbRechte: {'energie-stweg'},
        farbRechteTechnik: {'energie-config'},
      );
      // energie-config lesen genuegt fuer Gruen
      expect(gruppeAusRechten(energie, _r(g: ['x'], p: {'energie-config': 'read'})), RosenwegGruppe.technik);
      // gruen schlaegt blau
      expect(
        gruppeAusRechten(energie, _r(g: ['stweg3-verwaltung'], p: {'energie-stweg': 'read', 'energie-config': 'read'})),
        RosenwegGruppe.technik,
      );
      expect(
        gruppeAusRechten(energie, _r(g: ['stweg3-verwaltung'], p: {'energie-stweg': 'read'})),
        RosenwegGruppe.verwaltung,
      );
      // automatisches energie-monitor (jeder mit Zaehler) bleibt rot, ebenso Zaehler-Technik
      expect(
        gruppeAusRechten(energie, _r(g: ['r9-eigentuemer'], p: {'energie-monitor': 'read', 'zaehler-technik': 'read'})),
        RosenwegGruppe.bewohner,
      );
      expect(gruppeAusRechten(energie, _r(g: ['technik'])), RosenwegGruppe.technik);
      // ohne farbGruppen technik nuetzt das Recht nichts
      expect(gruppeAusRechten(_mitRecht, _r(g: ['x'], p: {'energie-config': 'read'})), RosenwegGruppe.bewohner);
    });

    test('nie unter die Mindestfarbe', () {
      const gruen = RosenwegApp(
        kennung: 'x',
        name: 'X',
        ordner: 'x',
        beschreibung: '',
        gruppe: RosenwegGruppe.technik,
        farbGruppen: {RosenwegGruppe.verwaltung},
      );
      expect(gruppeAusRechten(gruen, _r(g: ['stweg3-ausschuss'])), RosenwegGruppe.technik);
    });

    test('Logo je Farbe', () {
      expect(
        (_dreiFarben.logoFuer(RosenwegGruppe.technik, klein: true) as AssetImage).assetName,
        'assets/logo/rosenweg-b-technik-klein.png',
      );
      expect(
        (_dreiFarben.logoFuer(RosenwegGruppe.verwaltung) as AssetImage).assetName,
        'assets/logo/rosenweg-b-verwaltung-512.png',
      );
      expect(
        (_dreiFarben.logoFuer(RosenwegGruppe.bewohner, klein: true) as AssetImage).assetName,
        'assets/logo/rosenweg-b-klein.png',
      );
    });
  });

  testWidgets('Sitzung: Farbe nach Anmeldung, Personenwechsel, zurueck beim Abmelden', (t) async {
    RosenwegPlattform.plattformFuerTests = TargetPlatform.linux;
    addTearDown(() => RosenwegPlattform.plattformFuerTests = null);
    var gruppen = ['technik'];
    final s = RosenwegSitzung(_dreiFarben, transport: _Fest(() => _me(g: gruppen)));
    await t.pumpWidget(
      RosenwegRahmen(
        sitzung: s,
        inhalt: (_) => const Scaffold(body: Text('drin')),
      ),
    );
    expect(s.farbe.value, RosenwegGruppe.bewohner);
    await t.runAsync(s.starten);
    await t.pumpAndSettle();
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pumpAndSettle();
    expect(s.phase, Phase.bereit);
    expect(s.farbe.value, RosenwegGruppe.technik);
    final thema = Theme.of(t.element(find.text('drin')));
    expect(
      thema.colorScheme.primary,
      isNot(rosenwegThema(Brightness.light, RosenwegGruppe.bewohner).colorScheme.primary),
    );

    gruppen = ['stweg3-ausschuss'];
    s.personStand.value++;
    await t.pumpAndSettle();
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pumpAndSettle();
    expect(s.farbe.value, RosenwegGruppe.verwaltung);

    await t.runAsync(s.abmelden);
    await t.pumpAndSettle();
    expect(s.farbe.value, RosenwegGruppe.bewohner);
  });

  group('Salz-Konfiguration', () {
    test('Technik und Praesident gruen, Ausschuss, Verwaltung und Bewohner rot', () {
      expect(gruppeAusRechten(_salz, _r(g: ['technik'])), RosenwegGruppe.technik);
      expect(gruppeAusRechten(_salz, _r(g: ['Präsident'])), RosenwegGruppe.technik);
      expect(gruppeAusRechten(_salz, _r(g: ['praesident'])), RosenwegGruppe.technik);
      expect(gruppeAusRechten(_salz, _r(g: ['stweg3-ausschuss'])), RosenwegGruppe.bewohner);
      expect(gruppeAusRechten(_salz, _r(g: ['verwaltung', 'r9-bewohner'])), RosenwegGruppe.bewohner);
      expect(gruppeAusRechten(_salz, null), RosenwegGruppe.bewohner);
    });

    test('Rolle admin zaehlt wie der Server (istVerwalter) als gruen, ohne mehr Seitenrechte', () {
      final r = Rechte.ausAuthMe({
        'user': {'groups': <String>[], 'permissions': <String, String>{}, 'role': 'admin', 'isAdmin': true},
      });
      expect(r.alles, isFalse);
      expect(r.verwalter, isTrue);
      expect(r.darf('reklamationen'), isFalse);
      expect(gruppeAusRechten(_salz, r), RosenwegGruppe.technik);
      expect(gruppeAusRechten(_salz, _r()), RosenwegGruppe.bewohner);
    });

    test('Gruppen gross/klein und mit Obergruppen-Namen aendern nichts', () {
      expect(gruppeAusRechten(_salz, _r(g: ['TECHNIK'])), RosenwegGruppe.technik);
      expect(gruppeAusRechten(_salz, _r(g: ['technik-extern'])), RosenwegGruppe.bewohner);
    });
  });

  group('Rechte laden scheitert, spaeter klappt es', () {
    test('Fehler beim ersten Laden: Neuversuch setzt die richtige Farbe', () async {
      Protokoll.nurKonsole = true;
      final t = _Wackelig(() => _me(g: ['technik']), fehler: 2);
      final s = RosenwegSitzung(_salz, transport: t);
      final f = GruppenFarbe(s, speicher: AppSpeicher.imSpeicher(), neuVersuche: _schnell);
      addTearDown(f.dispose);
      await s.starten();
      expect(s.phase, Phase.bereit);
      await _bis(() => f.value == RosenwegGruppe.technik);
      expect(f.value, RosenwegGruppe.technik);
      expect(t.aufrufe, greaterThanOrEqualTo(3));
      expect(s.rechte.fehler, isNull);
    });

    test('Dauerfehler: es bleibt beim Versuchen, nach Abmelden ist Ruhe', () async {
      final t = _Wackelig(() => _me(g: ['technik']), fehler: 1000);
      final s = RosenwegSitzung(_salz, transport: t);
      final f = GruppenFarbe(s, speicher: AppSpeicher.imSpeicher(), neuVersuche: _schnell);
      addTearDown(f.dispose);
      await s.starten();
      await _bis(() => t.aufrufe >= 4);
      expect(t.aufrufe, greaterThanOrEqualTo(4));
      expect(f.value, RosenwegGruppe.bewohner);
      t.fehler = 0;
      await _bis(() => f.value == RosenwegGruppe.technik);
      expect(f.value, RosenwegGruppe.technik);
    });

    test('auffrischen: holt fehlende Rechte sofort und aeltere Rechte nach auffrischenNach', () async {
      var jetzt = DateTime(2026, 12, 1, 8);
      var gruppen = ['stweg3-r9-bewohner'];
      final t = _Wackelig(() => _me(g: gruppen), fehler: 1);
      final s = RosenwegSitzung(_salz, transport: t);
      final f = GruppenFarbe(s,
          speicher: AppSpeicher.imSpeicher(), neuVersuche: [const Duration(hours: 1)], jetzt: () => jetzt);
      addTearDown(f.dispose);
      await s.starten();
      await _bis(() => s.rechte.fehler != null);
      expect(f.value, RosenwegGruppe.bewohner);
      f.auffrischen(); // Fenster wieder im Vordergrund
      await _bis(() => s.rechte.geladen);
      expect(s.rechte.geladen, isTrue);

      // Rechte auf dem Server geaendert; zu frueh: nichts, spaeter: neu geladen
      gruppen = ['technik'];
      jetzt = jetzt.add(const Duration(minutes: 1));
      f.auffrischen();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(f.value, RosenwegGruppe.bewohner);
      jetzt = jetzt.add(const Duration(minutes: 10));
      f.auffrischen();
      await _bis(() => f.value == RosenwegGruppe.technik);
      expect(f.value, RosenwegGruppe.technik);
    });

    test('Abmelden waehrend der Neuversuche: Standardfarbe, kein Neuversuch mehr', () async {
      final t = _Wackelig(() => _me(g: ['technik']), fehler: 1000);
      final s = RosenwegSitzung(_salz, transport: t);
      final f = GruppenFarbe(s, speicher: AppSpeicher.imSpeicher(), neuVersuche: _schnell);
      addTearDown(f.dispose);
      await s.starten();
      await _bis(() => t.aufrufe >= 2);
      TestWidgetsFlutterBinding.ensureInitialized();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(RosenwegPlattform.kanal, (_) async => null);
      addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(RosenwegPlattform.kanal, null));
      await s.abmelden();
      final n = t.aufrufe;
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(t.aufrufe, n);
      expect(f.value, RosenwegGruppe.bewohner);
    });
  });

  group('Windows (simulierte Plattform)', () {
    setUp(() => RosenwegPlattform.plattformFuerTests = TargetPlatform.windows);
    tearDown(() => RosenwegPlattform.plattformFuerTests = null);

    test('Farbe wechselt und wird gemerkt, das Startsymbol bleibt ruhig (Desktop: nur in der App)', () async {
      final speicher = AppSpeicher.imSpeicher();
      final t = _Wackelig(() => _me(g: ['technik']), fehler: 1);
      final s = RosenwegSitzung(_salz, transport: t);
      var symbolAufrufe = 0;
      final f = GruppenFarbe(s, speicher: speicher, neuVersuche: _schnell, symbolSetzen: (g) async {
        symbolAufrufe++;
        return RosenwegPlattform.startsymbolSetzen(g.name, standard: 'bewohner');
      });
      addTearDown(f.dispose);
      await s.starten();
      await _bis(() => f.value == RosenwegGruppe.technik);
      expect(f.value, RosenwegGruppe.technik);
      await _bis(() => symbolAufrufe > 0);
      expect(await speicher.lesen('gruppenfarbe'), 'technik');
      expect(await RosenwegPlattform.startsymbolSetzen('technik', standard: 'bewohner'), isFalse);
    });

    test('Startsymbol wird bei jeder ermittelten Farbe abgeglichen, auch wenn die gemerkte Farbe schon stimmt', () async {
      final speicher = AppSpeicher.imSpeicher();
      await speicher.schreiben('gruppenfarbe', 'technik'); // z. B. aus einer Fassung ohne Alias
      final s = RosenwegSitzung(_salz, transport: _Wackelig(() => _me(g: ['technik']), fehler: 0));
      final gesetzt = <RosenwegGruppe>[];
      final f = GruppenFarbe(s, speicher: speicher, neuVersuche: _schnell, symbolSetzen: (g) async {
        gesetzt.add(g);
        return false;
      });
      addTearDown(f.dispose);
      await f.erinnern();
      await s.starten();
      await _bis(() => gesetzt.isNotEmpty);
      expect(gesetzt, [RosenwegGruppe.technik]);
    });

    test('Neustart: gemerkte Farbe steht sofort, falsche gemerkte Farbe wird korrigiert', () async {
      final speicher = AppSpeicher.imSpeicher();
      await speicher.schreiben('gruppenfarbe', 'technik');
      final s = RosenwegSitzung(_salz, transport: _Wackelig(() => _me(g: ['r9-bewohner']), fehler: 1));
      final f = GruppenFarbe(s, speicher: speicher, neuVersuche: _schnell, symbolSetzen: (_) async => false);
      addTearDown(f.dispose);
      await f.erinnern();
      expect(f.value, RosenwegGruppe.technik);
      await s.starten();
      await _bis(() => f.value == RosenwegGruppe.bewohner);
      expect(f.value, RosenwegGruppe.bewohner);
      await _bis(() => speicher.lesen('gruppenfarbe').toString().isNotEmpty);
    });
  });

  group('Zwei Stufen ohne Gruen (Technik hat nur den groesseren Umfang)', () {
    const blauApp = RosenwegApp(
      kennung: 'ch.rosenweg4303.d', name: 'D', ordner: 'd', beschreibung: '',
      gruppe: RosenwegGruppe.bewohner, farbGruppen: {RosenwegGruppe.verwaltung},
    );
    const blauRecht = RosenwegApp(
      kennung: 'ch.rosenweg4303.e', name: 'E', ordner: 'e', beschreibung: '',
      gruppe: RosenwegGruppe.bewohner, farbGruppen: {RosenwegGruppe.verwaltung}, farbRechte: {'termine'},
    );
    test('Technik, Praesident und Admin sind dort blau wie Ausschuss/Verwaltung', () {
      for (final app in [blauApp, blauRecht]) {
        expect(gruppeAusRechten(app, _r(g: ['technik'])), RosenwegGruppe.verwaltung);
        expect(gruppeAusRechten(app, _r(g: ['praesident'])), RosenwegGruppe.verwaltung);
        expect(gruppeAusRechten(app, Rechte.ausAuthMe({'role': 'admin', 'groups': <String>[]})), RosenwegGruppe.verwaltung);
        expect(gruppeAusRechten(app, _r(g: ['r9-bewohner'])), RosenwegGruppe.bewohner);
      }
      expect(gruppeAusRechten(blauApp, _r(g: ['stweg3-ausschuss'])), RosenwegGruppe.verwaltung);
      expect(gruppeAusRechten(blauRecht, _r(p: {'termine': 'write'})), RosenwegGruppe.verwaltung);
    });
  });

  group('App-eigener Farb-Pruefer (Salz: Hauswart blau)', () {
    test('Ausschuss und Verwaltung bleiben rot, Technik gruen, ohne den Pruefer zu fragen', () {
      final app = _salzMit((_) async => null);
      expect(gruppeAusRechten(app, _r(g: ['stweg3-ausschuss'])), RosenwegGruppe.bewohner);
      expect(gruppeAusRechten(app, _r(g: ['verwaltung'])), RosenwegGruppe.bewohner);
      expect(gruppeAusRechten(app, _r(g: ['technik'])), RosenwegGruppe.technik);
    });

    test('Pruefer sagt verwaltung: blau; sagt null: rot; Technik gruen ohne Aufruf', () async {
      var aufrufe = 0;
      var antwort = RosenwegGruppe.verwaltung;
      final gruppen = ['r9-bewohner'];
      final s = RosenwegSitzung(_salzMit((_) async {
        aufrufe++;
        return antwort;
      }), transport: _Fest(() => _me(g: gruppen)));
      final f = GruppenFarbe(s, speicher: AppSpeicher.imSpeicher(), neuVersuche: _schnell);
      addTearDown(f.dispose);
      await s.starten();
      await _bis(() => f.value == RosenwegGruppe.verwaltung);
      expect(f.value, RosenwegGruppe.verwaltung);
      expect(aufrufe, 1);

      gruppen
        ..clear()
        ..add('technik');
      await s.rechte.laden(neu: true);
      await _bis(() => f.value == RosenwegGruppe.technik);
      expect(f.value, RosenwegGruppe.technik);
      expect(aufrufe, 1);
    });

    test('Pruefer wirft: Neuversuch, danach die richtige Farbe', () async {
      var aufrufe = 0;
      final s = RosenwegSitzung(_salzMit((_) async {
        if (++aufrufe < 3) throw const SocketException('Netz weg');
        return RosenwegGruppe.verwaltung;
      }), transport: _Fest(() => _me(g: ['r9-bewohner'])));
      final f = GruppenFarbe(s, speicher: AppSpeicher.imSpeicher(), neuVersuche: _schnell);
      addTearDown(f.dispose);
      await s.starten();
      await _bis(() => f.value == RosenwegGruppe.verwaltung);
      expect(f.value, RosenwegGruppe.verwaltung);
      expect(aufrufe, 3);
    });

    test('Pruefer-Farbe ausserhalb farbGruppen zaehlt nicht', () async {
      final s = RosenwegSitzung(_salz, transport: _Fest(() => _me()));
      final app = RosenwegApp(
        kennung: 'x', name: 'X', ordner: 'x', beschreibung: '', gruppe: RosenwegGruppe.bewohner,
        farbGruppen: const {RosenwegGruppe.technik}, farbPruefer: (_) async => RosenwegGruppe.verwaltung,
      );
      final s2 = RosenwegSitzung(app, transport: _Fest(() => _me()));
      final f = GruppenFarbe(s2, speicher: AppSpeicher.imSpeicher(), neuVersuche: _schnell);
      addTearDown(f.dispose);
      addTearDown(s.dispose);
      await s2.starten();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(f.value, RosenwegGruppe.bewohner);
    });
  });
}
