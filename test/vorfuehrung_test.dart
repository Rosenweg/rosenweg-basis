// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

const _app = RosenwegApp(kennung: 'ch.rosenweg4303.probe', name: 'Probe', ordner: 'rosenweg-probe', beschreibung: 'Eine Probe-App.');

/// Attrappe einer App: antwortet wie die Haupt-API, mit erfundenen Daten.
class _Attrappe implements Transport {
  static var erzeugt = 0;
  _Attrappe() {
    erzeugt++;
  }
  final anfragen = <String>[];

  @override
  Future<ApiAntwort> senden(String methode, String pfad, {Object? koerper}) async {
    anfragen.add('$methode $pfad');
    if (pfad == '/api/auth/me') {
      return (status: 200, json: {'user': {'id': 7, 'name': 'Erika Muster', 'permissions': {'dashboard': 'read'}}});
    }
    return (status: 404, json: {'error': 'nicht da'});
  }
}

class _Leer implements Transport {
  @override
  Future<ApiAntwort> senden(String methode, String pfad, {Object? koerper}) async => (status: 404, json: null);
}

/// Echte Sitzung ohne Anmeldung (Phase abgemeldet), ohne Plattform.
RosenwegSitzung _abgemeldet() {
  final s = RosenwegSitzung(_app, transport: _Leer());
  s.phase = Phase.abgemeldet;
  return s;
}

Widget _inhalt(RosenwegSitzung s) => Scaffold(
      appBar: AppBar(title: const Text('Inhalt')),
      body: Column(children: [
        Text('Angemeldet als ${s.festerTransport ? 'Vorführung' : 'echt'}'),
        TextButton(onPressed: s.abmelden, child: const Text('Abmelden')),
      ]),
    );

void main() {
  testWidgets('Startseite: Anmelden und Vorführung ansehen; die Vorführung zeigt die App mit der Attrappe', (t) async {
    final s = _abgemeldet();
    final v = RosenwegVorfuehrung(transport: _Attrappe.new, text: 'Beispiel-Listen mit erfundenen Personen', immer: true);
    expect(v.zeigen, isTrue);
    await t.pumpWidget(MaterialApp(home: RosenwegStartOhneAnmeldung(sitzung: s, vorfuehrung: v, inhalt: _inhalt)));
    expect(find.byKey(const Key('start-anmelden')), findsOneWidget);
    expect(find.text('Vorführung ansehen'), findsOneWidget);
    expect(find.text('Ohne Konto: Beispiel-Listen mit erfundenen Personen, nichts wird gesendet.'), findsOneWidget);

    final vorher = _Attrappe.erzeugt;
    await t.tap(find.byKey(const Key('start-vorfuehrung')));
    await t.pumpAndSettle();
    expect(_Attrappe.erzeugt, vorher + 1);
    expect(find.text('Angemeldet als Vorführung'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is Banner && w.message == 'Vorführung'), findsOneWidget);
    expect(RosenwegVorfuehrung.laeuft.value, isTrue);

    // Abmelden in der Vorfuehrung: zurueck zur Startseite, die echte Anmeldung bleibt unberuehrt
    await t.tap(find.text('Abmelden'));
    await t.pumpAndSettle();
    expect(find.text('Vorführung ansehen'), findsOneWidget);
    expect(RosenwegVorfuehrung.laeuft.value, isFalse);
    expect(s.phase, Phase.abgemeldet);
  });

  testWidgets('Eigener Inhalt der Vorführung', (t) async {
    final v = RosenwegVorfuehrung(
      transport: _Attrappe.new,
      inhalt: (s) => const Scaffold(body: Text('Nur Vorführung')),
      immer: true,
    );
    await t.pumpWidget(MaterialApp(home: RosenwegVorfuehrungSeite(app: _app, vorfuehrung: v, inhalt: _inhalt)));
    await t.pumpAndSettle();
    expect(find.text('Nur Vorführung'), findsOneWidget);
  });

  test('Ohne Play-Build und ohne immer: kein Knopf', () {
    final v = RosenwegVorfuehrung(transport: _Attrappe.new);
    expect(v.zeigen, rosenwegPlayBuild);
    expect(rosenwegAttrappeSchalter, isFalse);
  });

  test('Sitzung mit Attrappe: Abmelden fasst die echte Anmeldung nicht an', () async {
    final s = RosenwegSitzung(_app, transport: _Attrappe());
    await s.starten();
    expect(s.phase, Phase.bereit);
    expect(s.festerTransport, isTrue);
    var vorher = 0;
    s.vorAbmelden(() async => vorher++);
    await s.abmelden();
    expect(s.phase, Phase.abgemeldet);
    expect(vorher, 1);
  });
}
