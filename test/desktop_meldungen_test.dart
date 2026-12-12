// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

const _app = RosenwegApp(
  kennung: 'ch.rosenweg4303.test',
  name: 'Rosenweg Test',
  ordner: 'rosenweg-test',
  beschreibung: 'Eine Test-App.',
  quelle: 'https://example.org',
);

class _Tray implements TrayDienst {
  final aufrufe = <String>[];
  bool sichtbar = true;
  bool einrichtenGeht = true;
  late VoidCallback oeffnen, pruefen, beenden;
  String? symbol;

  @override
  Future<void> einrichten({
    required String name,
    required String? symbol,
    required VoidCallback oeffnen,
    required VoidCallback jetztPruefen,
    required VoidCallback beenden,
    String oeffnenText = 'Öffnen',
    String pruefenText = 'Jetzt prüfen',
    String beendenText = 'Beenden',
  }) async {
    if (!einrichtenGeht) throw StateError('kein Infobereich');
    aufrufe.add('einrichten:$name');
    this.symbol = symbol;
    this.oeffnen = oeffnen;
    pruefen = jetztPruefen;
    this.beenden = beenden;
  }

  @override
  Future<void> beimSchliessenVerstecken(bool an) async => aufrufe.add('schliessen:$an');
  @override
  Future<void> fensterZeigen() async {
    sichtbar = true;
    aufrufe.add('zeigen');
  }

  @override
  Future<void> fensterVerstecken() async {
    sichtbar = false;
    aufrufe.add('verstecken');
  }

  @override
  Future<bool> fensterSichtbar() async => sichtbar;
  @override
  Future<void> entfernen() async => aufrufe.add('entfernen');
}

class _Befehle {
  final gerufen = <List<String>>[];
  int exitCode = 0;
  Future<ProcessResult> call(String p, List<String> a) async {
    gerufen.add([p, ...a]);
    return ProcessResult(0, exitCode, '', exitCode == 0 ? '' : 'Zugriff verweigert');
  }
}

void main() {
  setUpAll(() => Protokoll.nurKonsole = true);
  tearDown(() => DesktopMeldungen.abfrageErsatz = null);

  group('Autostart', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('autostart'));
    tearDown(() => tmp.deleteSync(recursive: true));

    test('Linux: .desktop-Datei mit --hintergrund anlegen und entfernen', () async {
      final a = Autostart(_app, programm: '/opt/rosenweg test/app', konfigOrdner: tmp, plattform: TargetPlatform.linux);
      expect(a.unterstuetzt, isTrue);
      expect(await a.istAn(), isFalse);
      await a.setzen(true);
      final d = File('${tmp.path}/autostart/ch.rosenweg4303.test.desktop');
      expect(d.existsSync(), isTrue);
      final t = d.readAsStringSync();
      expect(t, contains('[Desktop Entry]'));
      expect(t, contains('Name=Rosenweg Test'));
      expect(t, contains('Exec="/opt/rosenweg test/app" --hintergrund'), reason: 'Leerzeichen im Pfad: in Anfuehrungszeichen');
      expect(await a.istAn(), isTrue);
      await a.setzen(false);
      expect(d.existsSync(), isFalse);
      await a.setzen(false); // nochmals: kein Fehler
    });

    test('Linux: Pfad ohne Leerzeichen bleibt ohne Anfuehrungszeichen', () {
      expect(Autostart(_app, programm: '/usr/lib/rosenweg-test/app', plattform: TargetPlatform.linux).desktopDatei(), contains('Exec=/usr/lib/rosenweg-test/app --hintergrund\n'));
    });

    test('Windows: reg add / delete / query im Benutzerzweig', () async {
      final b = _Befehle();
      final a = Autostart(_app, programm: r'C:\Program Files\Test\app.exe', befehl: b.call, plattform: TargetPlatform.windows);
      expect(a.unterstuetzt, isTrue);
      await a.setzen(true);
      expect(b.gerufen.single, [
        'reg', 'add', r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run', '/v', 'ch.rosenweg4303.test', '/t', 'REG_SZ', '/d',
        r'"C:\Program Files\Test\app.exe" --hintergrund', '/f'
      ]);
      expect(await a.istAn(), isTrue);
      await a.setzen(false);
      expect(b.gerufen.last.take(2), ['reg', 'delete']);
    });

    test('Windows: reg schlaegt fehl -> AutostartFehler; Entfernen ohne Eintrag ist kein Fehler', () async {
      final b = _Befehle()..exitCode = 1;
      final a = Autostart(_app, programm: r'C:\x\app.exe', befehl: b.call, plattform: TargetPlatform.windows);
      await expectLater(a.setzen(true), throwsA(isA<AutostartFehler>()));
      await a.setzen(false); // reg delete: 1, query: 1 -> es gab nichts zu entfernen
    });

    test('macOS und Android: nicht moeglich', () async {
      for (final p in [TargetPlatform.macOS, TargetPlatform.android]) {
        final a = Autostart(_app, plattform: p);
        expect(a.unterstuetzt, isFalse);
        expect(await a.istAn(), isFalse);
        await expectLater(a.setzen(true), throwsA(isA<AutostartFehler>()));
      }
    });
  });

  group('ICO fuer Windows', () {
    Uint8List png(int b, int h) => (ByteData(24)
          ..setUint8(0, 0x89)
          ..setUint8(1, 0x50)
          ..setUint8(2, 0x4E)
          ..setUint8(3, 0x47)
          ..setUint8(4, 0x0D)
          ..setUint8(5, 0x0A)
          ..setUint8(6, 0x1A)
          ..setUint8(7, 0x0A)
          ..setUint32(16, b)
          ..setUint32(20, h))
        .buffer
        .asUint8List();

    test('Kopf, Groesse und PNG-Daten', () {
      final p = png(32, 32);
      final ico = icoAusPng(p);
      final d = ByteData.sublistView(ico);
      expect([d.getUint16(0, Endian.little), d.getUint16(2, Endian.little), d.getUint16(4, Endian.little)], [0, 1, 1]);
      expect([ico[6], ico[7]], [32, 32]);
      expect(d.getUint32(14, Endian.little), p.length);
      expect(d.getUint32(18, Endian.little), 22);
      expect(ico.sublist(22), p);
    });

    test('256 wird 0; groesser oder kein PNG: Fehler', () {
      final ico = icoAusPng(png(256, 256));
      expect([ico[6], ico[7]], [0, 0]);
      expect(() => icoAusPng(png(512, 512)), throwsFormatException);
      expect(() => icoAusPng(Uint8List(40)), throwsFormatException);
    });
  });

  group('DesktopMeldungen', () {
    Future<(DesktopMeldungen, _Tray, AppSpeicher)> start({bool vorher = false, List<String> args = const [], _Tray? tray, Duration alle = const Duration(minutes: 15)}) async {
      final t = tray ?? _Tray();
      final sp = AppSpeicher.imSpeicher();
      if (vorher) await sp.schreiben(DesktopMeldungen.speicherSchluessel, true);
      final d = await DesktopMeldungen.einrichten(_app, (k) async {},
          args: args,
          speicher: sp,
          tray: t,
          alle: alle,
          erzwingen: true,
          autostart: Autostart(_app, programm: '/x/app', konfigOrdner: Directory.systemTemp.createTempSync('as'), plattform: TargetPlatform.linux));
      addTearDown(() async => d?.beenden());
      return (d!, t, sp);
    }

    test('Standard ist aus: kein Symbol, kein Zeitgeber', () async {
      final (d, t, _) = await start();
      expect(d.an.value, isFalse);
      expect(t.aufrufe, isEmpty);
    });

    test('moeglich nur am Computer und nicht an Stationen', () {
      addTearDown(() {
        RosenwegPlattform.plattformFuerTests = null;
        RosenwegStation.vergessen();
      });
      RosenwegPlattform.plattformFuerTests = TargetPlatform.windows;
      expect(DesktopMeldungen.moeglich, isTrue);
      RosenwegPlattform.plattformFuerTests = TargetPlatform.android;
      expect(DesktopMeldungen.moeglich, isFalse, reason: 'Telefon');
    });

    test('--hintergrund wird erkannt', () {
      expect(DesktopMeldungen.imHintergrundGestartet(['--hintergrund']), isTrue);
      expect(DesktopMeldungen.imHintergrundGestartet(const []), isFalse);
    });

    test('Einschalten: Autostart, Symbol, Schliessen versteckt; Ausschalten raeumt alles weg', () async {
      final (d, t, sp) = await start();
      await d.setzen(true);
      expect(d.an.value, isTrue);
      expect(await sp.lesen(DesktopMeldungen.speicherSchluessel), isTrue);
      expect(t.aufrufe, ['einrichten:Rosenweg Test', 'schliessen:true']);
      expect(t.symbol, isNull, reason: 'ohne das Bild im Bundle: Standardsymbol, kein Fehler');
      await d.setzen(false);
      expect(d.an.value, isFalse);
      expect(await sp.lesen(DesktopMeldungen.speicherSchluessel), isFalse);
      expect(t.aufrufe.last, 'entfernen');
    });

    test('war eingeschaltet: beim Start sofort aktiv; mit --hintergrund ist das Fenster weg', () async {
      final (d, t, _) = await start(vorher: true, args: ['--hintergrund']);
      expect(d.an.value, isTrue);
      expect(t.aufrufe, ['einrichten:Rosenweg Test', 'schliessen:true', 'verstecken']);
      expect(t.sichtbar, isFalse);
    });

    test('war eingeschaltet, ohne --hintergrund: Fenster bleibt', () async {
      final (_, t, _) = await start(vorher: true);
      expect(t.aufrufe, isNot(contains('verstecken')));
    });

    test('ohne Infobereich: nichts versteckt, Schalter bleibt aus', () async {
      final (d, t, _) = await start(vorher: true, args: ['--hintergrund'], tray: _Tray()..einrichtenGeht = false);
      expect(d.an.value, isFalse);
      expect(t.aufrufe, isNot(contains('verstecken')), reason: 'sonst kaeme man nie mehr an die App');
    });

    testWidgets('Zeitgeber fragt nur bei verstecktem Fenster, nie doppelt', (t) async {
      final tray = _Tray();
      final sp = AppSpeicher.imSpeicher();
      await sp.schreiben(DesktopMeldungen.speicherSchluessel, true);
      var n = 0;
      DesktopMeldungen.abfrageErsatz = (_, _) async {
        n++;
        return true;
      };
      final d = (await DesktopMeldungen.einrichten(_app, (k) async {},
          speicher: sp, tray: tray, erzwingen: true, alle: const Duration(minutes: 15), autostart: Autostart(_app, plattform: TargetPlatform.macOS)))!;
      await t.pump(const Duration(minutes: 16));
      expect(n, 0, reason: 'Fenster offen: die App fragt selbst');
      tray.sichtbar = false;
      await t.pump(const Duration(minutes: 15));
      expect(n, 1);
      await t.pump(const Duration(minutes: 15));
      expect(n, 2);
      // "Jetzt pruefen" im Menue fragt auch bei offenem Fenster
      tray.sichtbar = true;
      tray.pruefen();
      await t.pump();
      expect(n, 3);
      tray.oeffnen();
      await t.pump();
      expect(tray.aufrufe, contains('zeigen'));
      await d.beenden();
      await t.pump(const Duration(minutes: 30));
      expect(n, 3, reason: 'nach dem Beenden kein Zeitgeber mehr');
    });
  });

  group('Schalter', () {
    Future<void> zeigen(WidgetTester t, DesktopMeldungen? d) async {
      t.view.physicalSize = const Size(800, 600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(home: Scaffold(body: DesktopMeldungenSchalter(dienst: d))));
      await t.pumpAndSettle();
    }

    testWidgets('ohne Dienst: nichts', (t) async {
      DesktopMeldungen.aktuell = null;
      await zeigen(t, null);
      expect(find.byType(SwitchListTile), findsNothing);
    });

    testWidgets('schaltet ein und aus; Fehler des Autostarts als Meldung', (t) async {
      final tray = _Tray();
      final b = _Befehle();
      final d = (await DesktopMeldungen.einrichten(_app, (k) async {},
          speicher: AppSpeicher.imSpeicher(), tray: tray, erzwingen: true, autostart: Autostart(_app, programm: r'C:\a.exe', befehl: b.call, plattform: TargetPlatform.windows)))!;
      await zeigen(t, d);
      expect(tester(t).value, isFalse, reason: 'Standard aus');
      await t.tap(find.byKey(const Key('desktop-meldungen')));
      await t.pumpAndSettle();
      expect(tester(t).value, isTrue);
      expect(b.gerufen.single[1], 'add');

      await t.tap(find.byKey(const Key('desktop-meldungen')));
      await t.pumpAndSettle();
      expect(tester(t).value, isFalse);

      b.exitCode = 1; // z. B. Richtlinie verbietet den Eintrag
      await t.tap(find.byKey(const Key('desktop-meldungen')));
      await t.pumpAndSettle();
      expect(tester(t).value, isTrue, reason: 'Symbol und Zeitgeber laufen trotzdem, solange die App offen ist');
      expect(find.textContaining('Eintrag'), findsOneWidget, reason: 'Hinweis, dass der Start beim Anmelden nicht ging');
      // Zeitgeber abraeumen (sonst bleibt er am Testende offen)
      await t.pumpWidget(const SizedBox());
      await d.beenden();
    });
  });
}

SwitchListTile tester(WidgetTester t) => t.widget<SwitchListTile>(find.byKey(const Key('desktop-meldungen')));
