// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

const app = RosenwegApp(kennung: 'ch.rosenweg4303.test', name: 'Rosenweg Test', ordner: 'rosenweg-test', beschreibung: 'Test.');

class _Leer implements Transport {
  @override
  Future<ApiAntwort> senden(String methode, String pfad, {Object? koerper}) async => throw UnimplementedError();
}

/// "Zurueck" auf der Startseite (Meldung 09.12.2026: je nach Telefon abgemeldet).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> gerufen;
  late bool hintergrundGeht;
  late int beendet;

  setUp(() {
    gerufen = [];
    hintergrundGeht = true;
    beendet = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(RosenwegPlattform.kanal,
        (c) async {
      gerufen.add(c.method);
      return c.method == 'inDenHintergrund' ? hintergrundGeht : null;
    });
  });

  tearDown(() {
    RosenwegPlattform.plattformFuerTests = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(RosenwegPlattform.kanal, null);
  });

  Future<RosenwegSitzung> aufbauen(WidgetTester t, {bool ohneAnmeldung = false, TargetPlatform? plattform}) async {
    RosenwegPlattform.plattformFuerTests = plattform;
    final s = RosenwegSitzung(app, transport: _Leer())..ohneAnmeldungNutzbar = ohneAnmeldung;
    await t.pumpWidget(MaterialApp(
      home: ZurueckAufDerStartseite(
        sitzung: s,
        beenden: () async => beendet++,
        child: const Scaffold(body: Text('START')),
      ),
    ));
    return s;
  }

  testWidgets('Android: Zurueck auf der Startseite schickt die App in den Hintergrund statt sie zu beenden', (t) async {
    await aufbauen(t, plattform: TargetPlatform.android);
    await t.binding.handlePopRoute();
    await t.pump();
    expect(gerufen, ['inDenHintergrund']);
    expect(beendet, 0);
    expect(find.text('START'), findsOneWidget);
  });

  testWidgets('Android: geht der Hintergrund nicht, wird wie bisher beendet', (t) async {
    hintergrundGeht = false;
    await aufbauen(t, plattform: TargetPlatform.android);
    await t.binding.handlePopRoute();
    await t.pump();
    expect(gerufen, ['inDenHintergrund']);
    expect(beendet, 1);
  });

  testWidgets('Android: geoeffnete Seiten schliessen sich wie gewohnt', (t) async {
    await aufbauen(t, plattform: TargetPlatform.android);
    final nav = t.state<NavigatorState>(find.byType(Navigator));
    nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('SEITE'))));
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('START'), findsOneWidget);
    expect(gerufen, isEmpty);
    await t.binding.handlePopRoute();
    await t.pump();
    expect(gerufen, ['inDenHintergrund']);
  });

  // Android zeigt dafuer den nativen Schirm (commons-rosenweg); der Dart-Schirm kommt auf iOS/Desktop
  testWidgets('iOS: Anmeldeschirm aus dem Teil ohne Anmeldung: Zurueck geht in diesen Teil', (t) async {
    final s = await aufbauen(t, ohneAnmeldung: true, plattform: TargetPlatform.iOS);
    s.phase = Phase.abgemeldet;
    await s.anmeldungZeigen();
    await t.pump();
    await t.binding.handlePopRoute();
    await t.pump();
    expect(s.anmeldungGewuenscht, isFalse);
    expect(gerufen, isEmpty);
  });

  testWidgets('Desktop: Startseite wie bisher (kein Kanal-Aufruf)', (t) async {
    await aufbauen(t, plattform: TargetPlatform.linux);
    await t.binding.handlePopRoute();
    await t.pump();
    expect(gerufen, isEmpty);
    expect(beendet, 0);
  });
}
