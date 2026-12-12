// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

const app = RosenwegApp(
  kennung: 'ch.rosenweg4303.test',
  name: 'Rosenweg Test',
  ordner: 'rosenweg-test',
  beschreibung: 'Eine Test-App.',
  quelle: 'https://github.com/Rosenweg/rosenweg-test',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    Protokoll.nurKonsole = true;
    RosenwegPlattform.plattformFuerTests = TargetPlatform.linux;
  });
  tearDownAll(() => RosenwegPlattform.plattformFuerTests = null);
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  // Teil ohne Anmeldung: Inhalt ohne Anmeldung sichtbar, daran wird geprueft.
  Future<RosenwegSitzung> starten(WidgetTester t, Widget Function(RosenwegSitzung s) rahmen) async {
    final s = RosenwegSitzung(app, geraetDa: () async => false)..ohneAnmeldungNutzbar = true;
    await t.pumpWidget(rahmen(s));
    await t.runAsync(s.starten);
    await t.pump();
    expect(find.text('OFFEN', skipOffstage: false), findsOneWidget);
    return s;
  }

  WidgetBuilder offen() => (_) => const Scaffold(body: Text('OFFEN'));
  BuildContext drin(WidgetTester t) => t.element(find.text('OFFEN'));

  testWidgets('ohne Angabe wie bisher: System-Thema, de-CH, Schrift wie das System, kein builder', (t) async {
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    await starten(t, (s) => RosenwegRahmen(sitzung: s, inhalt: (_) => const SizedBox(), ohneAnmeldung: offen()));
    final m = t.widget<MaterialApp>(find.byType(MaterialApp));
    expect(m.themeMode, ThemeMode.system);
    expect(m.locale, const Locale('de', 'CH'));
    expect(m.supportedLocales, const [Locale('de', 'CH'), Locale('de')]);
    expect(m.builder, isNull);
    final c = drin(t);
    expect(Theme.of(c).brightness, Brightness.dark);
    expect(Theme.of(c).scaffoldBackgroundColor, isNot(Colors.black));
    expect(Localizations.localeOf(c), const Locale('de', 'CH'));
    
    expect(MaterialLocalizations.of(c).cancelButtonLabel.toLowerCase(), 'abbrechen');
    expect(MediaQuery.textScalerOf(c).scale(10), 10);
    expect(MediaQuery.textScalerOf(c), isNot(isA<RosenwegSchriftFaktor>()));
  });

  testWidgets('Darstellung zur Laufzeit: Thema, schwarz, Sprache, Schrift', (t) async {
    final d = ValueNotifier(const RosenwegDarstellung(themaModus: ThemeMode.light));
    addTearDown(d.dispose);
    final s = await starten(
      t,
      (s) => RosenwegRahmen(sitzung: s, inhalt: (_) => const SizedBox(), ohneAnmeldung: offen(), darstellung: d),
    );
    expect(Theme.of(drin(t)).brightness, Brightness.light);

    d.value = d.value.mit(themaModus: ThemeMode.dark, schwarz: true);
    await t.pumpAndSettle();
    expect(Theme.of(drin(t)).brightness, Brightness.dark);
    expect(Theme.of(drin(t)).scaffoldBackgroundColor, Colors.black);
    expect(Theme.of(drin(t)).colorScheme.surface, Colors.black);
    // Rosenweg-Farben bleiben
    expect(Theme.of(drin(t)).colorScheme.primary, rosenwegThema(Brightness.dark, s.farbe.value).colorScheme.primary);

    d.value = d.value.mit(sprache: const Locale('en'), sprachen: const [Locale('de', 'CH'), Locale('en')], schriftFaktor: 1.3);
    await t.pumpAndSettle();
    expect(Localizations.localeOf(drin(t)), const Locale('en'));
    expect(MaterialLocalizations.of(drin(t)).cancelButtonLabel.toLowerCase(), 'cancel');
    expect(MediaQuery.textScalerOf(drin(t)).scale(10), closeTo(13, 1e-9));
    // Zustand bleibt: dieselbe Sitzung, Inhalt noch da
    expect(find.text('OFFEN'), findsOneWidget);
    expect(s.phase, Phase.abgemeldet);
  });

  testWidgets('Sprache wie das Geraet: spracheWaehlen entscheidet', (t) async {
    t.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    final d = ValueNotifier(
      const RosenwegDarstellung(sprachen: [Locale('de', 'CH'), Locale('en')]).wieDasGeraet().mit(
            spracheWaehlen: (l, _) => l?.languageCode == 'en' ? const Locale('en') : RosenwegDarstellung.deutsch,
          ),
    );
    addTearDown(d.dispose);
    await starten(t, (s) => RosenwegRahmen(sitzung: s, inhalt: (_) => const SizedBox(), ohneAnmeldung: offen(), darstellung: d));
    expect(d.value.sprache, isNull);
    expect(Localizations.localeOf(drin(t)), const Locale('en'));
  });

  testWidgets('Huelle liegt ueber allem, auch ueber Dialogen, mit Thema der App', (t) async {
    final zu = ValueNotifier(true);
    addTearDown(zu.dispose);
    late Brightness helligkeit;
    await starten(
      t,
      (s) => RosenwegRahmen(
        sitzung: s,
        inhalt: (_) => const SizedBox(),
        ohneAnmeldung: offen(),
        darstellung: ValueNotifier(const RosenwegDarstellung(themaModus: ThemeMode.dark)),
        huelle: (context, kind) {
          helligkeit = Theme.of(context).brightness;
          return ValueListenableBuilder<bool>(
            valueListenable: zu,
            builder: (context, gesperrt, _) => Stack(children: [
              Offstage(offstage: gesperrt, child: kind),
              if (gesperrt) const Material(child: Center(child: Text('GESPERRT'))),
            ]),
          );
        },
      ),
    );
    expect(helligkeit, Brightness.dark);
    expect(find.text('GESPERRT'), findsOneWidget);
    expect(find.text('OFFEN'), findsNothing); // Offstage: nicht sichtbar
    expect(find.text('OFFEN', skipOffstage: false), findsOneWidget); // laeuft weiter
    zu.value = false;
    await t.pump();
    expect(find.text('OFFEN'), findsOneWidget);
    showDialog<void>(context: drin(t), builder: (_) => const AlertDialog(content: Text('DIALOG')));
    await t.pumpAndSettle();
    zu.value = true;
    await t.pump();
    expect(find.text('DIALOG'), findsNothing);
    expect(find.text('GESPERRT'), findsOneWidget);
  });

  test('RosenwegDarstellung: Gleichheit, mit, wieDasGeraet', () {
    const a = RosenwegDarstellung();
    expect(a, RosenwegDarstellung.standard);
    expect(a.mit(schwarz: true), isNot(a));
    expect(a.mit(schwarz: true).mit(schwarz: false), a);
    expect(a.wieDasGeraet().sprache, isNull);
    expect(a.wieDasGeraet().mit(sprache: RosenwegDarstellung.deutsch), a);
  });

  test('RosenwegSchriftFaktor multipliziert die Systemschrift', () {
    const f = RosenwegSchriftFaktor(TextScaler.linear(2), 1.5);
    expect(f.scale(10), 30);
    expect(f, const RosenwegSchriftFaktor(TextScaler.linear(2), 1.5));
  });
}
