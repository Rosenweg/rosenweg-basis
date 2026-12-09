// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../aktualisierung.dart';
import '../konfig.dart';
import '../plattform.dart';
import '../protokoll.dart';
import '../sitzung.dart';
import 'aktualisierung_leiste.dart';
import 'anmeldeschirm.dart';
import 'bausteine.dart';
import 'farben.dart';
import 'rechte_bausteine.dart';

/// Zeigt je nach Phase der Sitzung Warten, Anmeldeschirm, Fehler — oder,
/// sobald angemeldet, den Inhalt der App ([inhalt]).
///
/// Mit [ohneAnmeldung] ist die App auch ohne Anmeldung nutzbar: statt des
/// Anmeldeschirms kommt dieser Teil; er ruft [RosenwegSitzung.anmeldungZeigen]
/// fuer den Anmeldeschirm (mit "Zurück").
class AnmeldeTor extends StatelessWidget {
  const AnmeldeTor({super.key, required this.sitzung, required this.inhalt, this.ohneAnmeldung});
  final RosenwegSitzung sitzung;
  final WidgetBuilder inhalt;
  final WidgetBuilder? ohneAnmeldung;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: sitzung,
        builder: (context, _) => switch (sitzung.phase) {
          Phase.pruefen => const Scaffold(body: LadeAnzeige()),
          Phase.abgemeldet when ohneAnmeldung != null && !sitzung.anmeldungGewuenscht => Builder(builder: ohneAnmeldung!),
          // Browser: die Anmeldung der Website uebernimmt (Weiterleitung), kein eigener Schirm
          Phase.anmelden when sitzung.web != null => const Scaffold(body: LadeAnzeige()),
          Phase.abgemeldet || Phase.anmelden => Scaffold(
              appBar: ohneAnmeldung == null
                  ? null
                  : AppBar(leading: BackButton(onPressed: sitzung.ohneAnmeldungWeiter), title: const Text('Anmelden')),
              body: RosenwegAnmeldeSchirm(sitzung: sitzung),
            ),
          Phase.fehler => Scaffold(body: FehlerAnzeige(text: sitzung.fehler ?? '', details: sitzung.fehlerDetails, nochmals: sitzung.starten)),
          Phase.bereit => RechteBereich(rechte: sitzung.rechte, child: Builder(builder: inhalt)),
        },
      );
}

/// MaterialApp mit Rosenweg-Thema (hell/dunkel nach System), Anmeldetor und
/// - wenn [aktualisierung] gesetzt ist - der Leiste "Neue Fassung verfügbar"
/// ([AktualisierungsLeiste], nur Linux ausserhalb der Stationen, macOS,
/// Windows; siehe [RosenwegAktualisierung]).
class RosenwegRahmen extends StatelessWidget {
  const RosenwegRahmen({super.key, required this.sitzung, required this.inhalt, this.aktualisierung, this.ohneAnmeldung});
  final RosenwegSitzung sitzung;
  final WidgetBuilder inhalt;

  /// Teil der App ohne Anmeldung ([AnmeldeTor.ohneAnmeldung]).
  final WidgetBuilder? ohneAnmeldung;
  final RosenwegAktualisierung? aktualisierung;

  // Personenwechsel am geteilten Telefon: neuer Schluessel = neue App (auch
  // geoeffnete Seiten und ihr Zustand sind weg), die Daten kommen neu.
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: sitzung.personStand,
        builder: (context, stand, _) => _app(stand),
      );

  // Thema in der Gruppenfarbe der Person ([GruppenFarbe]); ein Wechsel
  // blendet weich ueber (AnimatedTheme der MaterialApp), ohne Neuaufbau.
  Widget _app(int stand) => ValueListenableBuilder<RosenwegGruppe>(
        valueListenable: sitzung.farbe,
        builder: (context, farbe, _) => _material(stand, farbe),
      );

  Widget _material(int stand, RosenwegGruppe farbe) => MaterialApp(
        key: ValueKey(stand),
        title: sitzung.app.name,
        debugShowCheckedModeBanner: false,
        theme: rosenwegThema(Brightness.light, farbe),
        darkTheme: rosenwegThema(Brightness.dark, farbe),
        locale: const Locale('de', 'CH'),
        supportedLocales: const [Locale('de', 'CH'), Locale('de')],
        // Deutsche Texte auch in Flutters eigenen Dialogen (Lizenzen,
        // Datumswahl, Kopieren/Einfuegen).
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: aktualisierung == null || !aktualisierung!.aktiv
            ? null
            : (context, kind) => AktualisierungsLeiste(aktualisierung: aktualisierung!, child: kind ?? const SizedBox()),
        home: ZurueckAufDerStartseite(
          sitzung: sitzung,
          child: AnmeldeTor(sitzung: sitzung, inhalt: inhalt, ohneAnmeldung: ohneAnmeldung),
        ),
      );
}

/// "Zurueck" auf der Startseite (nichts mehr zu schliessen):
///
/// * Anmeldeschirm aus dem Teil ohne Anmeldung: zurueck in diesen Teil (wie
///   der Pfeil oben links).
/// * Android: die App in den Hintergrund ([RosenwegPlattform.inDenHintergrund],
///   wie "Home"), statt sie zu beenden. Flutter ruft sonst `finish()` auf der
///   Activity auf; je nach Telefon (Android bis 15, Hersteller) endet danach
///   auch der Prozess, und beim naechsten Oeffnen startet die App kalt (Meldung
///   Stefan 09.12.2026: "mit der Zuruecktaste wird man je nach Telefon
///   abgemeldet"). Android 12+ macht das fuer Start-Activities selbst so, nur
///   nicht fuer Flutter-Apps.
/// * Sonst (Web, Desktop, iOS) wie bisher.
///
/// Geoeffnete Seiten, Dialoge und Formulare darueber schliessen sich wie
/// gewohnt; dies greift nur auf der untersten Seite.
class ZurueckAufDerStartseite extends StatelessWidget {
  const ZurueckAufDerStartseite({super.key, required this.sitzung, required this.child, this.beenden});
  final RosenwegSitzung sitzung;
  final Widget child;

  /// Wie die App beendet wird, wenn der Hintergrund nicht geht (Tests).
  final Future<void> Function()? beenden;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: sitzung,
        builder: (context, kind) {
          final zurueckZumTeilOhneAnmeldung = sitzung.ohneAnmeldungNutzbar &&
              sitzung.anmeldungGewuenscht &&
              (sitzung.phase == Phase.abgemeldet || sitzung.phase == Phase.anmelden);
          return PopScope<Object?>(
            canPop: !zurueckZumTeilOhneAnmeldung && !(RosenwegPlattform.istAndroid && !kIsWeb),
            onPopInvokedWithResult: (didPop, _) async {
              if (didPop) return;
              if (zurueckZumTeilOhneAnmeldung) {
                sitzung.ohneAnmeldungWeiter();
                return;
              }
              if (await RosenwegPlattform.inDenHintergrund()) return;
              await (beenden ?? () => SystemNavigator.pop())();
            },
            child: kind!,
          );
        },
        child: child,
      );
}

/// Einstieg jeder App:
///
/// ```dart
/// void main() => rosenwegStarten(profilApp, (sitzung) => ProfilSeite(sitzung: sitzung));
/// ```
///
/// Richtet die Logdatei ein, faengt alle nicht aufgefangenen Fehler (Logdatei
/// und sichtbar in der App, nie still beenden), prueft die Anmeldung, startet
/// den Updater ([RosenwegAktualisierung]; aus auf Stationen, Android, iOS)
/// und zeigt den Rahmen.
///
/// [ohneAnmeldung]: Teil der App, den man ohne Anmeldung sieht (z. B. offene
/// Daten wie die Solaranlage in Rosenweg Energie); ohne Angabe muss man sich
/// zuerst anmelden.
void rosenwegStarten(RosenwegApp app, Widget Function(RosenwegSitzung sitzung) inhalt,
    {RosenwegSitzung? sitzung,
    RosenwegAktualisierung? aktualisierung,
    Widget Function(RosenwegSitzung sitzung)? ohneAnmeldung}) {
  Protokoll.einrichten(app.ordner);
  RosenwegSitzung? s;
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      Protokoll.schreiben('Start ${app.name} (${kDebugMode ? 'Debug' : 'Release'})');
      FlutterError.onError = (d) {
        FlutterError.presentError(d);
        Protokoll.schreiben('Flutter-Fehler', d.exception, d.stack);
      };
      PlatformDispatcher.instance.onError = (e, st) {
        Protokoll.schreiben('Unerwarteter Fehler', e, st);
        s?.unerwartet(e);
        return true;
      };
      s = sitzung ?? RosenwegSitzung(app);
      s!.ohneAnmeldungNutzbar = ohneAnmeldung != null;
      // Letzte Gruppenfarbe vor dem ersten Bild: kein Aufblitzen der Standardfarbe
      await s!.farbe.erinnern();
      s!.starten();
      final a = aktualisierung ?? RosenwegAktualisierung(app);
      a.starten();
      runApp(RosenwegRahmen(
        sitzung: s!,
        inhalt: (_) => inhalt(s!),
        aktualisierung: a,
        ohneAnmeldung: ohneAnmeldung == null ? null : (_) => ohneAnmeldung(s!),
      ));
    },
    (e, st) {
      Protokoll.schreiben('Unerwarteter Fehler', e, st);
      s?.unerwartet(e);
    },
  );
}
