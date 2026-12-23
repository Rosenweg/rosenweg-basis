// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../aktualisierung.dart';
import '../konfig.dart';
import '../plattform.dart';
import '../protokoll.dart';
import '../push.dart';
import '../sitzung.dart';
import 'aktualisierung_leiste.dart';
import 'anmeldeschirm.dart';
import 'bausteine.dart';
import 'darstellung.dart';
import 'farben.dart';
import 'push_einwilligung.dart';
import 'rechte_bausteine.dart';
import 'vorfuehrung.dart';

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
///
/// Optional: [darstellung] (Thema, Sprache, Schriftgrösse, zur Laufzeit
/// aenderbar) und [huelle] (z. B. eine App-Sperre ueber allem). Ohne Angabe
/// wie bisher.
class RosenwegRahmen extends StatelessWidget {
  const RosenwegRahmen({
    super.key,
    required this.sitzung,
    required this.inhalt,
    this.aktualisierung,
    this.ohneAnmeldung,
    this.darstellung,
    this.huelle,
  });
  final RosenwegSitzung sitzung;
  final WidgetBuilder inhalt;

  /// Teil der App ohne Anmeldung ([AnmeldeTor.ohneAnmeldung]).
  final WidgetBuilder? ohneAnmeldung;
  final RosenwegAktualisierung? aktualisierung;

  /// Thema, Sprache und Schriftgrösse; jede Aenderung wirkt sofort. Ohne
  /// Angabe [RosenwegDarstellung.standard].
  final ValueListenable<RosenwegDarstellung>? darstellung;

  /// Legt sich um die ganze App, ueber alle Seiten und Dialoge (im
  /// `builder` der MaterialApp, ausserhalb der Leiste "Neue Fassung"): z. B.
  /// ein Sperrschirm. Hat Thema, Sprache und Schriftgrösse der App, aber
  /// keinen Navigator (eigene Dialoge darin brauchen einen eigenen).
  final TransitionBuilder? huelle;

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
        builder: (context, farbe, _) => darstellung == null
            ? _material(stand, farbe, RosenwegDarstellung.standard)
            : ValueListenableBuilder<RosenwegDarstellung>(
                valueListenable: darstellung!,
                builder: (context, d, _) => _material(stand, farbe, d),
              ),
      );

  Widget _material(int stand, RosenwegGruppe farbe, RosenwegDarstellung d) {
    final dunkel = rosenwegThema(Brightness.dark, farbe);
    final leiste = aktualisierung != null && aktualisierung!.aktiv;
    final ohneBuilder = !leiste && huelle == null && d.schriftFaktor == 1;
    return MaterialApp(
      key: ValueKey(stand),
      title: sitzung.app.name,
      debugShowCheckedModeBanner: false,
      theme: rosenwegThema(Brightness.light, farbe),
      darkTheme: d.schwarz ? rosenwegSchwarz(dunkel) : dunkel,
      themeMode: d.themaModus,
      locale: d.sprache,
      supportedLocales: d.sprachen,
      localeResolutionCallback: d.spracheWaehlen,
      // Deutsche Texte auch in Flutters eigenen Dialogen (Lizenzen,
      // Datumswahl, Kopieren/Einfuegen).
      localizationsDelegates: d.uebersetzungen,
      builder: ohneBuilder
          ? null
          : (context, kind) {
              var k = kind ?? const SizedBox();
              if (leiste) k = AktualisierungsLeiste(aktualisierung: aktualisierung!, child: k);
              if (huelle != null) k = huelle!(context, k);
              if (d.schriftFaktor == 1) return k;
              final mq = MediaQuery.of(context);
              return MediaQuery(data: mq.copyWith(textScaler: RosenwegSchriftFaktor(mq.textScaler, d.schriftFaktor)), child: k);
            },
      home: ZurueckAufDerStartseite(
        sitzung: sitzung,
        child: AnmeldeTor(sitzung: sitzung, inhalt: inhalt, ohneAnmeldung: ohneAnmeldung),
      ),
    );
  }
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
///
/// [push]: Meldungen ueber FCM, sonst eigene Verbindung ([RosenwegPush],
/// docs/push.md); eine Zeile `push: RosenwegPush()`.
///
/// [vorfuehrung]: Vorfuehrdaten der App ([RosenwegVorfuehrung]): im Play-Build
/// erscheint vor der Anmeldung „Vorführung ansehen“; mit
/// `--dart-define=RW_ATTRAPPE=1` startet gleich die Vorfuehrung.
///
/// [darstellung], [huelle]: siehe [RosenwegRahmen]. [vorbereiten] laeuft vor
/// dem ersten Bild (nach dem Fehlerfang, vor dem Start der Anmeldung), z. B.
/// um gespeicherte Einstellungen zu laden: kein Aufblitzen des falschen
/// Themas, eine App-Sperre liegt schon beim ersten Bild.
void rosenwegStarten(RosenwegApp app, Widget Function(RosenwegSitzung sitzung) inhalt,
    {RosenwegSitzung? sitzung,
    RosenwegAktualisierung? aktualisierung,
    Widget Function(RosenwegSitzung sitzung)? ohneAnmeldung,
    ValueListenable<RosenwegDarstellung>? darstellung,
    Widget Function(RosenwegSitzung sitzung, BuildContext context, Widget kind)? huelle,
    Future<void> Function(RosenwegSitzung sitzung)? vorbereiten,
    RosenwegPush? push,
    RosenwegVorfuehrung? vorfuehrung}) {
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
      // RW_ATTRAPPE=1: gleich die Vorfuehrung (wie bisher der Build-Schalter der Apps)
      final nurVorfuehrung = sitzung == null && vorfuehrung != null && rosenwegAttrappeSchalter;
      s = sitzung ?? (nurVorfuehrung ? vorfuehrung.sitzung(app) : RosenwegSitzung(app));
      // Play-Build: Startseite mit "Anmelden" und "Vorführung ansehen" (ohne Konto)
      final ohne = ohneAnmeldung ??
          (vorfuehrung != null && vorfuehrung.zeigen && !nurVorfuehrung
              ? (RosenwegSitzung s) => RosenwegStartOhneAnmeldung(sitzung: s, vorfuehrung: vorfuehrung, inhalt: inhalt)
              : null);
      s!.ohneAnmeldungNutzbar = ohne != null;
      // Push (FCM, sonst eigene Verbindung): nie mit Attrappe
      if (push != null && !s!.festerTransport) {
        RosenwegPush.vorbereiten();
        push.anbinden(s!);
      }
      // Letzte Gruppenfarbe vor dem ersten Bild: kein Aufblitzen der Standardfarbe
      await s!.farbe.erinnern();
      if (vorbereiten != null) await vorbereiten(s!);
      s!.starten();
      final a = aktualisierung ?? RosenwegAktualisierung(app);
      a.starten();
      runApp(RosenwegRahmen(
        sitzung: s!,
        // Play-Fassung: einmal nach der eigenen Verbindung fragen (push_einwilligung.dart); sonst unsichtbar
        inhalt: (_) => push != null && !s!.festerTransport ? PushEinwilligungFrage(kind: inhalt(s!)) : inhalt(s!),
        aktualisierung: a,
        ohneAnmeldung: ohne == null ? null : (_) => ohne(s!),
        darstellung: darstellung,
        huelle: huelle == null ? null : (context, kind) => huelle(s!, context, kind ?? const SizedBox()),
      ));
    },
    (e, st) {
      Protokoll.schreiben('Unerwarteter Fehler', e, st);
      s?.unerwartet(e);
    },
  );
}
