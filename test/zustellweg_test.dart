// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Regel 3: Reihenfolge der automatischen Gruende', () {
    ZustellGrund? g({bool play = true, bool fcm = true, bool offline = false, bool broker = false}) =>
        zustellGrundAutomatisch(playDienste: play, fcmOk: fcm, netzOhneInternet: offline, brokerErreichbar: broker);
    expect(g(), isNull);
    expect(g(play: false, fcm: false, offline: true, broker: true), ZustellGrund.keinePlayDienste);
    expect(g(fcm: false, offline: true, broker: true), ZustellGrund.fcmFehlt);
    expect(g(offline: true, broker: true), ZustellGrund.ohneInternet);
    // ohne Internet und ohne Broker: die eigene Verbindung hilft nichts
    expect(g(offline: true), isNull);
  });

  test('Regel 1/2: Krise vor automatisch vor Wunsch, nichts ohne Anmeldung', () {
    expect(zustellGrund(angemeldet: false, wunsch: true, krise: true), isNull);
    expect(zustellGrund(angemeldet: true, wunsch: true, krise: true, automatisch: ZustellGrund.fcmFehlt), ZustellGrund.krise);
    expect(zustellGrund(angemeldet: true, wunsch: true, krise: false, automatisch: ZustellGrund.ohneInternet), ZustellGrund.ohneInternet);
    expect(zustellGrund(angemeldet: true, wunsch: true, krise: false), ZustellGrund.wunsch);
    expect(zustellGrund(angemeldet: true, wunsch: false, krise: false), isNull);
  });

  test('Stand aus Kotlin und Text fuer die Einstellungen', () {
    expect(ZustellStand.fcm.text, 'Zustellung: FCM');
    final s = ZustellStand.aus({'eigen': true, 'grund': 'ohne-internet', 'laeuft': true});
    expect(s.grund, ZustellGrund.ohneInternet);
    expect(s.text, 'Zustellung: eigene Verbindung (offline)');
    expect(ZustellStand.aus({'eigen': false, 'grund': null}), ZustellStand.fcm);
  });

  test('Kanal: Aufrufe gehen an Kotlin, ohne Plugin still', () async {
    final rufe = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('ch.rosenweg4303.basis/zustellweg'),
      (c) async {
        rufe.add(c);
        return c.method == 'stand' ? {'eigen': true, 'grund': 'wunsch', 'laeuft': false} : true;
      },
    );
    await Zustellweg.wunsch(true);
    await Zustellweg.fcm(false);
    final s = await Zustellweg.abfragen();
    expect(rufe.map((c) => c.method), ['wunsch', 'fcm', 'stand']);
    expect(rufe.first.arguments, {'an': true});
    expect(s.grund, ZustellGrund.wunsch);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('ch.rosenweg4303.basis/zustellweg'), null);
    await Zustellweg.krise(true); // MissingPluginException wird geschluckt
  });
}
