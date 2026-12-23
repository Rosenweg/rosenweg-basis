// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

const _app = RosenwegApp(kennung: 'ch.rosenweg4303.probe', name: 'Probe', ordner: 'rosenweg-probe', beschreibung: 'Probe.');
const _kanal = MethodChannel('ch.rosenweg4303.basis/push');

/// Haupt-API mit festen Antworten fuer /api/me/push-geraete.
class _Server implements Transport {
  final anfragen = <String>[];
  final koerper = <Object?>[];
  ApiAntwort anmelden = (status: 200, json: {'ok': true});
  Object? werfen;

  @override
  Future<ApiAntwort> senden(String methode, String pfad, {Object? koerper}) async {
    anfragen.add('$methode $pfad');
    this.koerper.add(koerper);
    if (pfad == '/api/auth/me') return (status: 200, json: {'user': {'id': 7, 'name': 'Erika', 'email': 'e@example.org'}});
    if (pfad == '/api/me/push-geraete') {
      final w = werfen;
      if (w != null) throw w;
      return methode == 'POST' ? anmelden : (status: 200, json: {'ok': true, 'entfernt': 1});
    }
    return (status: 404, json: {'error': 'nicht da'});
  }
}

class _Firebase extends PushFirebase {
  _Firebase({this.geht = true, this.tok = 'token-aaaaaaaaaaaaaaaaaaaaa'});
  final bool geht;
  final String? tok;
  final neu = StreamController<String>.broadcast();
  final vorn = StreamController<Map<String, Object?>>.broadcast();
  final themen = <String>[];

  @override
  Future<bool> bereit() async => geht;
  @override
  Future<String?> token() async => tok;
  @override
  Stream<String> tokenNeu() => neu.stream;
  @override
  Stream<Map<String, Object?>> vorne() => vorn.stream;
  @override
  Future<void> themaAbonnieren(String thema) async => themen.add(thema);
  @override
  Future<String?> geraet() async => 'Pixel Probe';
}

Future<void> _warten() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Regeln', () {
    test('Antwort des Servers: nur eine Antwort zaehlt', () {
      expect(fcmAusAntwort(json: {'ok': true}), isTrue);
      expect(fcmAusAntwort(json: {'ok': true, 'fcm': false}), isFalse);
      expect(fcmAusAntwort(fehler: ApiFehler(503, 'fcm not configured', {'code': 'fcm_not_configured'})), isFalse);
      expect(fcmAusAntwort(fehler: ApiFehler(400, 'Token ungültig')), isFalse);
      expect(fcmAusAntwort(fehler: KeineBerechtigung('nein')), isFalse);
      // Netz, Gateway, abgelaufene Anmeldung: Stand bleibt
      expect(fcmAusAntwort(fehler: ServerNichtErreichbar()), isNull);
      expect(fcmAusAntwort(fehler: NichtAngemeldet('weg')), isNull);
      expect(fcmAusAntwort(fehler: GeraetFehler('Gerät')), isNull);
      expect(fcmNichtEingerichtet({'code': 'fcm_not_configured'}), isTrue);
      expect(fcmNichtEingerichtet({'error': 'fcm not configured'}), isTrue);
      expect(fcmNichtEingerichtet({'error': 'Interner Fehler'}), isFalse);
    });

    test('Meldung: Abfrage, Katalog oder nichts', () {
      const p = 'ch.rosenweg4303.probe';
      expect(pushAktion({'art': 'app-daten', 'app': p, 'version': '4'}, paket: p), 'abfrage');
      expect(pushAktion({'art': 'app-daten', 'app': 'ch.rosenweg4303.clock'}, paket: p), isNull);
      expect(pushAktion({'art': 'rechnungen'}, paket: p), 'abfrage');
      expect(pushAktion({}, paket: p), 'abfrage');
      expect(pushAktion({'art': 'katalog', 'apps': '{}'}, paket: p, play: false), 'katalog');
      expect(pushAktion({'art': 'katalog', 'apps': '{}'}, paket: p, play: true), isNull);
    });

    test('Text fuer die Einstellungen', () {
      expect(PushStand.aus.text, 'Meldungen: Abfrage alle 15 Minuten');
      expect(const PushStand(weg: PushWeg.fcm).text, 'Meldungen: Google (FCM)');
      expect(const PushStand(weg: PushWeg.eigeneVerbindung, grund: ZustellGrund.ohneInternet).text,
          'Meldungen: eigene Verbindung (offline)');
    });
  });

  group('Android', () {
    late List<MethodCall> rufe;
    late Map<Object?, Object?> kotlinStand;

    setUp(() {
      rufe = [];
      kotlinStand = {'grund': null, 'eigen': false};
      RosenwegPush.stand.value = PushStand.aus;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_kanal, (c) async {
        rufe.add(c);
        if (c.method == 'stand') return kotlinStand;
        if (c.method == 'fcm' && c.arguments['ok'] == false) kotlinStand = {'grund': 'fcm-fehlt', 'eigen': true};
        return true;
      });
    });

    tearDown(() {
      RosenwegPlattform.plattformFuerTests = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_kanal, null);
    });

    Future<(RosenwegSitzung, RosenwegPush)> start(_Server server, _Firebase fb, {void Function(Map<String, Object?>)? bei}) async {
      // Sitzung vor dem Umschalten der Plattform: sonst haengt sie am Kanal von commons-rosenweg
      final s = RosenwegSitzung(_app, transport: server);
      RosenwegPlattform.plattformFuerTests = TargetPlatform.android;
      final p = RosenwegPush(firebase: fb, beiNachricht: bei);
      p.anbinden(s);
      await s.starten();
      await _warten();
      return (s, p);
    }

    test('FCM geht: Token beim Server, Kotlin erfaehrt fcm ok, Katalog abonniert', () async {
      final server = _Server();
      final fb = _Firebase();
      final (_, p) = await start(server, fb);
      expect(server.anfragen, contains('POST /api/me/push-geraete'));
      final k = server.koerper[server.anfragen.indexOf('POST /api/me/push-geraete')]! as Map;
      expect(k['app'], 'ch.rosenweg4303.probe');
      expect(k['token'], 'token-aaaaaaaaaaaaaaaaaaaaa');
      expect(k['geraet'], 'Pixel Probe');
      expect(rufe.first.method, 'einschalten');
      expect(rufe.first.arguments, {'app': 'ch.rosenweg4303.probe', 'api': 'https://rosenweg4303.ch', 'geteilt': false});
      final fcm = rufe.where((c) => c.method == 'fcm').toList();
      expect(fcm.single.arguments, {'ok': true});
      expect(RosenwegPush.stand.value.weg, PushWeg.fcm);
      expect(fb.themen, ['apps-katalog']);
      p.loesen();
    });

    test('Server ohne FCM-Schluessel (503 fcm_not_configured): eigene Verbindung', () async {
      final server = _Server()..anmelden = (status: 503, json: {'error': 'fcm not configured', 'code': 'fcm_not_configured'});
      final (_, p) = await start(server, _Firebase());
      expect(rufe.where((c) => c.method == 'fcm').single.arguments, {'ok': false});
      expect(RosenwegPush.stand.value.weg, PushWeg.eigeneVerbindung);
      expect(RosenwegPush.stand.value.grund, ZustellGrund.fcmFehlt);
      expect(RosenwegPush.stand.value.text, 'Meldungen: eigene Verbindung (Google-Meldungen gehen nicht)');
      p.loesen();
    });

    test('Ohne google-services.json bzw. ohne Token: eigene Verbindung, kein Aufruf am Server', () async {
      for (final fb in [_Firebase(geht: false), _Firebase(tok: null)]) {
        rufe.clear();
        final server = _Server();
        final (_, p) = await start(server, fb);
        expect(server.anfragen, isNot(contains('POST /api/me/push-geraete')));
        expect(rufe.where((c) => c.method == 'fcm').single.arguments, {'ok': false});
        p.loesen();
      }
    });

    test('Netz weg beim Anmelden: Stand bleibt (kein fcm false)', () async {
      final server = _Server()..werfen = ServerNichtErreichbar();
      final (_, p) = await start(server, _Firebase());
      expect(rufe.where((c) => c.method == 'fcm'), isEmpty);
      p.loesen();
    });

    test('Zurueck auf FCM: neues Token gelingt, fcm ok', () async {
      final server = _Server()..anmelden = (status: 503, json: {'error': 'x', 'code': 'fcm_not_configured'});
      final fb = _Firebase();
      final (_, p) = await start(server, fb);
      server.anmelden = (status: 200, json: {'ok': true});
      kotlinStand = {'grund': null, 'eigen': false};
      fb.neu.add('token-bbbbbbbbbbbbbbbbbbbbbbb');
      await _warten();
      expect(rufe.where((c) => c.method == 'fcm').map((c) => c.arguments['ok']), [false, true]);
      expect(RosenwegPush.stand.value.weg, PushWeg.fcm);
      p.loesen();
    });

    test('Nachricht bei offener App: App-Rueckruf und Kotlin (Abfrage)', () async {
      final gesehen = <Map<String, Object?>>[];
      final fb = _Firebase();
      final (_, p) = await start(_Server(), fb, bei: gesehen.add);
      fb.vorn.add({'art': 'app-daten', 'app': 'ch.rosenweg4303.probe', 'version': '9'});
      await _warten();
      expect(gesehen.single['version'], '9');
      final n = rufe.where((c) => c.method == 'nachricht').single;
      expect(n.arguments, {
        'daten': {'art': 'app-daten', 'app': 'ch.rosenweg4303.probe', 'version': '9'}
      });
      p.loesen();
    });

    test('Abmelden: Token beim Server austragen, dann aus', () async {
      final server = _Server();
      final (s, p) = await start(server, _Firebase());
      await s.abmelden();
      await _warten();
      expect(server.anfragen, contains('DELETE /api/me/push-geraete'));
      expect(rufe.last.method, 'ausschalten');
      expect(RosenwegPush.stand.value, PushStand.aus);
      p.loesen();
    });
  });

  group('Einwilligung in die eigene Verbindung (Fassung aus Google Play)', () {
    late List<MethodCall> rufe;
    late Map<String, Object?> kotlinStand;

    setUp(() {
      rufe = [];
      kotlinStand = {'grund': null, 'eigen': false, 'einwilligungNoetig': true, 'einwilligung': null};
      RosenwegPush.stand.value = PushStand.aus;
      RosenwegPush.einwilligung.value = null;
      RosenwegPush.einwilligungNoetigFuerTests = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_kanal, (c) async {
        rufe.add(c);
        if (c.method == 'stand') return kotlinStand;
        if (c.method == 'einwilligung') kotlinStand = {...kotlinStand, 'einwilligung': c.arguments['erlaubt'] == true ? 'ja' : 'nein'};
        return true;
      });
    });

    tearDown(() {
      RosenwegPush.einwilligungNoetigFuerTests = null;
      RosenwegPush.einwilligung.value = null;
      RosenwegPlattform.plattformFuerTests = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_kanal, null);
    });

    test('Stand aus Kotlin lesen', () {
      expect(einwilligungAusKotlin({'einwilligungNoetig': false, 'einwilligung': 'ja'}), isNull);
      expect(einwilligungAusKotlin({}), isNull);
      expect(einwilligungAusKotlin({'einwilligungNoetig': true}), PushEinwilligung.offen);
      expect(einwilligungAusKotlin({'einwilligungNoetig': true, 'einwilligung': 'ja'}), PushEinwilligung.ja);
      expect(einwilligungAusKotlin({'einwilligungNoetig': true, 'einwilligung': 'nein'}), PushEinwilligung.nein);
      expect(einwilligungAusKotlin({'einwilligungNoetig': true, 'einwilligung': 'unsinn'}), PushEinwilligung.offen);
    });

    test('Play: einschalten meldet Kotlin, dass es eine Einwilligung braucht; Antwort wird gespeichert', () async {
      // Sitzung vor dem Umschalten der Plattform (wie oben in start)
      final s = RosenwegSitzung(_app, transport: _Server());
      RosenwegPlattform.plattformFuerTests = TargetPlatform.android;
      final p = RosenwegPush(firebase: _Firebase());
      p.anbinden(s);
      await s.starten();
      await _warten();
      final ein = rufe.firstWhere((c) => c.method == 'einschalten');
      expect(ein.arguments['einwilligungNoetig'], true);
      expect(RosenwegPush.einwilligung.value, PushEinwilligung.offen);
      await RosenwegPush.einwilligungSetzen(false);
      expect(rufe.lastWhere((c) => c.method == 'einwilligung').arguments, {'erlaubt': false});
      expect(RosenwegPush.einwilligung.value, PushEinwilligung.nein);
      await RosenwegPush.einwilligungSetzen(true);
      expect(RosenwegPush.einwilligung.value, PushEinwilligung.ja);
      p.loesen();
    });

    test('APK-Fassung: keine Einwilligung noetig, Aufruf wie bisher', () async {
      RosenwegPush.einwilligungNoetigFuerTests = false;
      kotlinStand = {'grund': null, 'eigen': false};
      // Sitzung vor dem Umschalten der Plattform (wie oben in start)
      final s = RosenwegSitzung(_app, transport: _Server());
      RosenwegPlattform.plattformFuerTests = TargetPlatform.android;
      final p = RosenwegPush(firebase: _Firebase());
      p.anbinden(s);
      await s.starten();
      await _warten();
      expect(rufe.firstWhere((c) => c.method == 'einschalten').arguments, {'app': 'ch.rosenweg4303.probe', 'api': 'https://rosenweg4303.ch', 'geteilt': false});
      expect(RosenwegPush.einwilligung.value, isNull);
      p.loesen();
    });

    testWidgets('Frage erscheint einmal, solange die Antwort offen ist; Ja wird gespeichert', (t) async {
      RosenwegPlattform.plattformFuerTests = TargetPlatform.android;
      await t.pumpWidget(const MaterialApp(home: PushEinwilligungFrage(kind: Scaffold(body: Text('Inhalt')))));
      expect(find.text(pushEinwilligungTitel), findsNothing);
      RosenwegPush.einwilligung.value = PushEinwilligung.offen;
      await t.pumpAndSettle();
      expect(find.text(pushEinwilligungTitel), findsOneWidget);
      expect(find.text('Nein'), findsOneWidget);
      await t.tap(find.text('Ja, erlauben'));
      await t.pumpAndSettle();
      expect(find.text(pushEinwilligungTitel), findsNothing);
      expect(rufe.where((c) => c.method == 'einwilligung').single.arguments, {'erlaubt': true});
      expect(RosenwegPush.einwilligung.value, PushEinwilligung.ja);
      // kein zweites Mal, auch wenn der Stand nochmals «offen» meldet
      RosenwegPush.einwilligung.value = PushEinwilligung.offen;
      await t.pumpAndSettle();
      expect(find.text(pushEinwilligungTitel), findsNothing);
    });

    testWidgets('Frage mit Nein: gespeichert, nie eigene Verbindung; Schalter zeigt den Stand', (t) async {
      RosenwegPlattform.plattformFuerTests = TargetPlatform.android;
      RosenwegPush.einwilligung.value = PushEinwilligung.offen;
      await t.pumpWidget(const MaterialApp(home: PushEinwilligungFrage(kind: Scaffold(body: PushEinwilligungSchalter()))));
      await t.pumpAndSettle();
      await t.tap(find.text('Nein'));
      await t.pumpAndSettle();
      expect(rufe.where((c) => c.method == 'einwilligung').single.arguments, {'erlaubt': false});
      expect(t.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isFalse);
      await t.tap(find.byType(SwitchListTile));
      await t.pumpAndSettle();
      expect(RosenwegPush.einwilligung.value, PushEinwilligung.ja);
      // wo es keine Einwilligung braucht, ist der Schalter weg
      RosenwegPush.einwilligung.value = null;
      await t.pumpAndSettle();
      expect(find.byType(SwitchListTile), findsNothing);
    });
  });

  test('Desktop und Web: nur Abfrage, nie Firebase, kein Absturz', () async {
    final server = _Server();
    final s = RosenwegSitzung(_app, transport: server);
    RosenwegPlattform.plattformFuerTests = TargetPlatform.linux;
    final p = RosenwegPush(firebase: _Firebase());
    p.anbinden(s);
    await s.starten();
    await _warten();
    expect(server.anfragen, isNot(contains('POST /api/me/push-geraete')));
    expect(RosenwegPush.stand.value.weg, PushWeg.abfrage);
    expect(RosenwegPush.stand.value.eingeschaltet, isTrue);
    RosenwegPush.vorbereiten(); // ohne FCM: nichts
    p.loesen();
    RosenwegPlattform.plattformFuerTests = null;
  });
}
