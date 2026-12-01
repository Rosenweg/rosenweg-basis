// SPDX-License-Identifier: GPL-3.0-or-later
/// Meldungen am Computer auch bei geschlossener App.
///
/// Auf Android und iOS fragt das System die API im Hintergrund ab
/// ([HintergrundAbfrage]). Am Computer gibt es das nicht. Dieser Baustein
/// ersetzt es so:
///
/// * Die Person schaltet in den Einstellungen **"Meldungen auch bei
///   geschlossener App"** ein ([DesktopMeldungenSchalter]; **Standard aus**).
/// * Dann startet die App beim Anmelden von selbst (`--hintergrund`, kein
///   Fenster; Linux und Windows – auf macOS fuegt die Person sie selbst den
///   Anmeldeobjekten hinzu, siehe [Autostart]).
/// * Ein Symbol im Infobereich zeigt, dass sie laeuft (Menue: Oeffnen,
///   Jetzt pruefen, Beenden). Das Fenster schliessen versteckt es nur.
/// * Solange das Fenster versteckt ist, ruft ein Zeitgeber alle 15 Minuten
///   dieselbe [Abfrage] wie der Hintergrund auf Android (`HintergrundAbfrage.einmal`).
///   Ist das Fenster offen, fragt die App wie bisher selbst (BeimOeffnen).
///
/// Einbau (main.dart der App):
///
/// ```dart
/// Future<void> main(List<String> args) async {
///   WidgetsFlutterBinding.ensureInitialized();
///   await DesktopMeldungen.einrichten(appAngaben, meineAbfrage, args: args);
///   HintergrundAbfrage.anmelden(appAngaben, hintergrund);
///   rosenwegStarten(appAngaben, …);
/// }
/// ```
///
/// Auf Stationen (gemeinsame Linux-Rechner, [RosenwegStation]), Telefonen und
/// im Browser ist der Baustein aus.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart' show AssetImage;

import 'desktop_autostart.dart';
import 'desktop_symbol.dart';
import 'desktop_tray.dart';
import 'desktop_tray_stub.dart' if (dart.library.ffi) 'desktop_tray_io.dart' as tray_umsetzung;
import 'hintergrund.dart';
import 'konfig.dart';
import 'plattform.dart';
import 'protokoll.dart';
import 'speicher.dart';
import 'station.dart';

export 'desktop_autostart.dart' show Autostart, AutostartFehler;
export 'desktop_symbol.dart' show icoAusPng;
export 'desktop_tray.dart' show TrayDienst;

class DesktopMeldungen {
  DesktopMeldungen._(this.app, this._abfrage, this._tray, this._autostart, this._speicher, this._alle);

  /// Schluessel im Speicher `desktop` (Standard: aus).
  static const speicherSchluessel = 'meldungen_bei_geschlossener_app';

  /// Die laufende Einrichtung (null = noch nicht [einrichten]-t oder nicht moeglich).
  static DesktopMeldungen? aktuell;

  /// Fuer Tests: Plugin-Ersatz fuer das Infobereich-Symbol.
  @visibleForTesting
  static TrayDienst Function()? trayErsatz;

  /// Fuer Tests: ersetzt [HintergrundAbfrage.einmal].
  @visibleForTesting
  static Future<bool> Function(RosenwegApp app, Abfrage abfrage)? abfrageErsatz;

  final RosenwegApp app;
  final Abfrage _abfrage;
  final TrayDienst _tray;
  final Autostart _autostart;
  final AppSpeicher _speicher;
  final Duration _alle;
  Timer? _uhr;
  bool _laeuft = false;
  bool _eingerichtet = false;

  /// Ist die Funktion eingeschaltet? (fuer den Schalter)
  final ValueNotifier<bool> an = ValueNotifier(false);

  /// Gibt es den Baustein auf diesem Geraet? Nur Computer mit Desktop-Fenster,
  /// nicht an Stationen.
  static bool get moeglich => !kIsWeb && RosenwegPlattform.istDesktop && !RosenwegStation.erkannt;

  /// Wurde die App mit `--hintergrund` gestartet (Start beim Anmelden)?
  static bool imHintergrundGestartet(List<String> args) => args.contains(Autostart.argument);

  /// Kann die App den Start beim Anmelden selbst einrichten?
  bool get autostartMoeglich => _autostart.unterstuetzt;

  /// Beim Start der App aufrufen (vor `rosenwegStarten`). Ist die Funktion
  /// eingeschaltet, kommt das Symbol in den Infobereich und der Zeitgeber
  /// laeuft; bei `--hintergrund` wird das Fenster versteckt. Ist sie aus (oder
  /// kein Desktop), passiert nichts. Fehler werden nur protokolliert.
  static Future<DesktopMeldungen?> einrichten(
    RosenwegApp app,
    Abfrage abfrage, {
    List<String> args = const [],
    Duration alle = const Duration(minutes: 15),
    AppSpeicher? speicher,
    Autostart? autostart,
    TrayDienst? tray,
    bool? erzwingen,
  }) async {
    if (erzwingen != true && !moeglich) return null;
    try {
      final d = DesktopMeldungen._(
        app,
        abfrage,
        tray ?? trayErsatz?.call() ?? tray_umsetzung.trayDienstErzeugen(),
        autostart ?? Autostart(app),
        speicher ?? await AppSpeicher.app('desktop'),
        alle,
      );
      aktuell = d;
      final war = (await d._speicher.lesen(speicherSchluessel)) == true;
      if (war) await d._starten(versteckt: imHintergrundGestartet(args));
      d.an.value = d._eingerichtet;
      return d;
    } catch (e) {
      Protokoll.schreiben('Desktop-Meldungen: einrichten', e);
      return null;
    }
  }

  /// Einschalten oder ausschalten (Schalter in den Einstellungen).
  ///
  /// Ein: Start beim Anmelden einrichten (wo es geht), Symbol und Zeitgeber
  /// starten. Aus: alles wieder entfernen. Wirft [AutostartFehler], wenn der
  /// Start beim Anmelden nicht geht; Symbol und Zeitgeber laufen dann trotzdem
  /// (solange die App offen ist).
  Future<void> setzen(bool ein) async {
    await _speicher.schreiben(speicherSchluessel, ein);
    AutostartFehler? fehler;
    if (_autostart.unterstuetzt) {
      try {
        await _autostart.setzen(ein);
      } on AutostartFehler catch (e) {
        fehler = e;
      }
    }
    if (ein) {
      await _starten(versteckt: false);
    } else {
      await _stoppen();
    }
    an.value = _eingerichtet;
    if (fehler != null) throw fehler;
  }

  Future<void> _starten({required bool versteckt}) async {
    if (!_eingerichtet) {
      try {
        await _tray.einrichten(
          name: app.name,
          symbol: await _symbol(),
          oeffnen: () => _tray.fensterZeigen(),
          jetztPruefen: () => pruefen(),
          beenden: () => exit(0),
        );
        await _tray.beimSchliessenVerstecken(true);
        _eingerichtet = true;
      } catch (e) {
        // Ohne Infobereich (z. B. GNOME ohne Erweiterung) nicht das Fenster
        // verstecken: sonst kaeme man nie mehr an die App.
        Protokoll.schreiben('Desktop-Meldungen: kein Infobereich', e);
        await _stoppen();
        return;
      }
      _uhr?.cancel();
      _uhr = Timer.periodic(_alle, (_) => pruefen(nurVersteckt: true));
    }
    if (versteckt) await _tray.fensterVerstecken();
  }

  Future<void> _stoppen() async {
    _uhr?.cancel();
    _uhr = null;
    _eingerichtet = false;
    try {
      await _tray.entfernen();
    } catch (e) {
      Protokoll.schreiben('Desktop-Meldungen: entfernen', e);
    }
  }

  /// Das Symbol der App im Infobereich: `assets/logo/<ordner>-klein.png`, als
  /// Datei im Temp-Ordner (das Plugin liest Dateien; Windows braucht ICO).
  /// Fehlt das Bild, null: dann das Standardsymbol des Plugins.
  Future<String?> _symbol() async {
    try {
      final p = app.logoFuer(null, klein: true);
      if (p is! AssetImage) return null;
      final png = (await rootBundle.load(p.assetName)).buffer.asUint8List();
      final windows = defaultTargetPlatform == TargetPlatform.windows;
      final datei = File('${Directory.systemTemp.path}${Platform.pathSeparator}${app.kennung}-infobereich.${windows ? 'ico' : 'png'}');
      await datei.writeAsBytes(windows ? icoAusPng(png) : png, flush: true);
      return datei.path;
    } catch (e) {
      Protokoll.schreiben('Desktop-Meldungen: Symbol', e);
      return null;
    }
  }

  /// Eine Abfrage jetzt. [nurVersteckt]: nur wenn das Fenster zu ist (offen
  /// fragt die App selbst). true = die Abfrage lief.
  Future<bool> pruefen({bool nurVersteckt = false}) async {
    if (_laeuft) return false;
    _laeuft = true;
    try {
      if (nurVersteckt && await _tray.fensterSichtbar()) return false;
      final e = abfrageErsatz;
      return e != null ? await e(app, _abfrage) : await HintergrundAbfrage.einmal(app, _abfrage, imHintergrund: true);
    } catch (e) {
      Protokoll.schreiben('Desktop-Meldungen: Abfrage', e);
      return false;
    } finally {
      _laeuft = false;
    }
  }

  /// Aufraeumen (Tests, Abmelden).
  Future<void> beenden() async {
    await _stoppen();
    an.dispose();
    if (aktuell == this) aktuell = null;
  }
}
