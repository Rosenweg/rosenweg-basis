// SPDX-License-Identifier: GPL-3.0-or-later
/// Farbe der App nach der angemeldeten Person (Stefan 28.11.2026): Technik
/// und Praesident gruen, Ausschuss und Verwaltung blau, sonst rot – aber nur,
/// soweit die App fuer sie etwas freischaltet ([RosenwegApp.farbGruppen]).
///
/// * Nach der Anmeldung aus den Rechten (`/api/auth/me`, [RosenwegRechte]).
/// * Abmelden: zurueck auf die Standardfarbe ([RosenwegApp.gruppe]).
/// * Geteilte Telefone: folgt der Person am Telefon (die Rechte laden nach
///   jedem Personenwechsel neu).
/// * Die letzte Farbe wird gemerkt ([AppSpeicher]); der Start zeigt sie
///   sofort, ohne Flackern.
/// * Zuverlaessig: scheitert das Laden der Rechte (kein Netz, Server kurz weg,
///   Anmeldung noch nicht ganz fertig - besonders beim Start auf Desktop), laedt
///   die Basis mit wachsendem Abstand neu, und wieder, sobald die App in den
///   Vordergrund zurueckkehrt (Fenster-Fokus unter Windows). Auch geaenderte
///   Rechte holt sie dann nach.
/// * Startsymbol: Android (activity-alias je Farbe) und iOS (alternate icons)
///   wechseln nur, wenn sich die Farbe wirklich aendert. Desktop: nur in der
///   App.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import 'konfig.dart';
import 'plattform.dart';
import 'protokoll.dart';
import 'rechte.dart';
import 'sitzung.dart';
import 'speicher.dart';

/// Gruppen, die Blau bekommen, wenn die App keine [RosenwegApp.farbRechte]
/// nennt: alle Ausschuesse und Verwaltungen (je STWEG und die alte globale).
bool istAusschussOderVerwaltung(String gruppe) {
  final g = gruppe.toLowerCase();
  return g == 'verwaltung' || g == 'ausschuss' || RegExp(r'^(stweg\d+|meg)-(ausschuss|verwaltung)$').hasMatch(g);
}

/// Farbe fuer [rechte] in [app]; null-Rechte = Standardfarbe.
RosenwegGruppe gruppeAusRechten(RosenwegApp app, Rechte? rechte) {
  final standard = app.standardGruppe;
  final r = rechte;
  if (r == null) return standard;
  final f = app.farbGruppen;
  final gruen = r.verwalter || r.darfEine(app.farbRechteTechnik);
  if (f.contains(RosenwegGruppe.technik) && gruen) return standard.max(RosenwegGruppe.technik);
  if (f.contains(RosenwegGruppe.verwaltung) && !app.farbNurPruefer) {
    // Nennt die App Gruen nicht (Technik hat dort nur den groesseren Umfang), zaehlt
    // Technik/Praesident/Admin wie Ausschuss/Verwaltung: blau.
    final blau = r.verwalter ||
        (app.farbRechte.isEmpty ? r.gruppen.any(istAusschussOderVerwaltung) : r.darfEine(app.farbRechte));
    if (blau) return standard.max(RosenwegGruppe.verwaltung);
  }
  return standard;
}

/// Die aktuelle Farbe einer Sitzung ([RosenwegSitzung.farbe]); Widgets
/// lauschen mit `ValueListenableBuilder`.
class GruppenFarbe extends ValueNotifier<RosenwegGruppe> with WidgetsBindingObserver {
  GruppenFarbe(
    this.sitzung, {
    AppSpeicher? speicher,
    Future<bool> Function(RosenwegGruppe neu)? symbolSetzen,
    this.neuVersuche = standardNeuVersuche,
    this.auffrischenNach = const Duration(minutes: 5),
    DateTime Function()? jetzt,
  }) : _speicher = speicher, // ignore: prefer_initializing_formals
       _symbolSetzen = symbolSetzen, // ignore: prefer_initializing_formals
       _jetzt = jetzt ?? DateTime.now,
       super(sitzung.app.standardGruppe) {
    sitzung.addListener(_pruefen);
    sitzung.rechte.addListener(_pruefen);
  }

  final RosenwegSitzung sitzung;
  AppSpeicher? _speicher;
  final Future<bool> Function(RosenwegGruppe neu)? _symbolSetzen;
  final DateTime Function() _jetzt;

  /// Abstaende der Neuversuche, wenn das Laden der Rechte scheitert; der
  /// letzte Abstand wiederholt sich, bis es klappt (oder die Person
  /// abgemeldet ist).
  final List<Duration> neuVersuche;

  static const standardNeuVersuche = [
    Duration(seconds: 2),
    Duration(seconds: 5),
    Duration(seconds: 15),
    Duration(seconds: 30),
    Duration(seconds: 60),
  ];

  /// Beim Zurueckkehren in den Vordergrund: Rechte neu holen, wenn der letzte
  /// Stand aelter ist (geaenderte Rechte, lange offene Desktop-Fenster).
  final Duration auffrischenNach;

  Timer? _uhr;
  Rechte? _prueferFuer; // Stand, zu dem [_prueferFarbe] gehoert
  RosenwegGruppe? _prueferFarbe;
  bool _prueferLaeuft = false;
  int _versuch = 0;
  Rechte? _gesehen;
  DateTime? _geladenUm;
  bool _beobachtet = false;

  /// Farbe, fuer die das Startsymbol in dieser Sitzung zuletzt abgeglichen wurde.
  RosenwegGruppe? _symbolFuer;

  static const _schluessel = 'gruppenfarbe';

  RosenwegApp get _app => sitzung.app;

  /// Vergibt die App ueberhaupt andere Farben als die Standardfarbe?
  bool get wechselt => _app.farbGruppen.any((g) => g.index > _app.standardGruppe.index);

  /// Zuletzt gemerkte Farbe uebernehmen (vor dem ersten Bild,
  /// [rosenwegStarten]): kein Aufblitzen der Standardfarbe beim Start.
  Future<void> erinnern() async {
    if (!wechselt) return;
    _beobachten();
    try {
      final s = _speicher ??= await AppSpeicher.app();
      final g = RosenwegGruppe.ausName('${await s.lesen(_schluessel) ?? ''}');
      if (g != null && _app.farbGruppen.contains(g) && sitzung.phase == Phase.pruefen) value = g;
    } catch (e) {
      Protokoll.schreiben('Gruppenfarbe: gemerkte Farbe nicht lesbar', e);
    }
  }

  void _beobachten() {
    if (_beobachtet) return;
    try {
      WidgetsBinding.instance.addObserver(this);
      _beobachtet = true;
    } catch (_) {
      // Ohne Flutter-Binding (reine Dart-Tests): kein Lebenszyklus
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) auffrischen();
  }

  /// Rechte neu holen, wenn sie fehlen (frueherer Fehler) oder aelter sind
  /// als [auffrischenNach]; sonst nichts. Die App ruft das beim Zurueckkehren
  /// in den Vordergrund, auch von Hand moeglich.
  void auffrischen() {
    if (!wechselt || sitzung.phase != Phase.bereit) return;
    final r = sitzung.rechte;
    if (r.laedt) return;
    final um = _geladenUm;
    final alt = um == null || _jetzt().difference(um) >= auffrischenNach;
    if (r.stand == null || alt) _laden(neu: true);
  }

  void _laden({bool neu = false}) {
    final r = sitzung.rechte;
    if (r.laedt) return;
    unawaited(r.laden(neu: neu).then((_) {}, onError: (_) {})); // Fehler: _pruefen plant den Neuversuch
  }

  void _neuVersuchPlanen() {
    if (_uhr != null) return;
    final liste = neuVersuche;
    if (liste.isEmpty) return;
    final abstand = liste[_versuch < liste.length ? _versuch : liste.length - 1];
    _versuch++;
    Protokoll.schreiben('Gruppenfarbe: Rechte nicht geladen, neuer Versuch in ${abstand.inSeconds} s');
    _uhr = Timer(abstand, () {
      _uhr = null;
      final r = sitzung.rechte;
      if (sitzung.phase != Phase.bereit) return;
      if (r.stand == null) {
        if (!r.laedt) _laden();
      } else {
        _pruefen();
      }
    });
  }

  /// App-eigene Pruefung ([RosenwegApp.farbPruefer]) zu [stand]; bis sie
  /// antwortet, bleibt die bisherige (gemerkte) Farbe stehen.
  void _prueferStarten(Future<RosenwegGruppe?> Function(RosenwegSitzung) p, Rechte stand) {
    _prueferLaeuft = true;
    () async {
      try {
        final x = await p(sitzung);
        if (identical(sitzung.rechte.stand, stand)) {
          _prueferFuer = stand;
          _prueferFarbe = x;
        }
      } catch (e) {
        Protokoll.schreiben('Gruppenfarbe: App-Pruefung fehlgeschlagen', e);
        if (sitzung.phase == Phase.bereit) _neuVersuchPlanen();
        return;
      } finally {
        _prueferLaeuft = false;
      }
      _pruefen();
    }();
  }

  void _uhrStoppen() {
    _uhr?.cancel();
    _uhr = null;
  }

  void _pruefen() {
    if (!wechselt) return;
    switch (sitzung.phase) {
      case Phase.abgemeldet || Phase.anmelden:
        _prueferFuer = _prueferFarbe = null;
        _uhrStoppen();
        _versuch = 0;
        _setzen(_app.standardGruppe);
      case Phase.bereit:
        final r = sitzung.rechte;
        final stand = r.stand;
        if (stand != null) {
          if (!identical(stand, _gesehen)) {
            _gesehen = stand;
            _geladenUm = _jetzt();
          }
          final basis = gruppeAusRechten(_app, stand);
          final p = _app.farbPruefer;
          if (p == null || basis == RosenwegGruppe.technik) {
            _uhrStoppen();
            _versuch = 0;
            _setzen(basis);
          } else if (identical(_prueferFuer, stand)) {
            _uhrStoppen();
            _versuch = 0;
            final x = _prueferFarbe;
            _setzen(x != null && _app.farbGruppen.contains(x) ? basis.max(x) : basis);
          } else if (!_prueferLaeuft) {
            _prueferStarten(p, stand);
          }
        } else if (!r.laedt) {
          if (r.fehler == null) {
            // Die App laedt die Rechte vielleicht erst spaeter (oder nie): die
            // Farbe braucht sie jetzt. Bis sie da sind, bleibt die bisherige.
            scheduleMicrotask(() {
              if (sitzung.phase == Phase.bereit && !r.geladen && !r.laedt) _laden();
            });
          } else {
            // Laden ist gescheitert: spaeter nochmals, nie dauerhaft Standardfarbe
            _neuVersuchPlanen();
          }
        }
      case Phase.pruefen || Phase.fehler:
        _uhrStoppen();
        _gesehen = null;
    }
  }

  void _setzen(RosenwegGruppe g) {
    if (g != value) {
      Protokoll.schreiben('Gruppenfarbe ${value.name} -> ${g.name}');
      value = g;
      unawaited(_merken(g));
    }
    // Startsymbol bei jeder (neu) ermittelten Farbe mit dem Ist-Zustand abgleichen, nicht nur
    // bei einem Wechsel der gemerkten Farbe: die gemerkte Farbe kann schon stimmen, das Symbol
    // aber nicht (Alias erst mit einer spaeteren Fassung der App dazugekommen, "Daten loeschen",
    // anderer Launcher). Die Plattform schaltet nur um, wenn wirklich etwas abweicht.
    if (_symbolFuer != g) {
      _symbolFuer = g;
      unawaited(_symbolAbgleichen(g));
    }
  }

  Future<void> _symbolAbgleichen(RosenwegGruppe g) async {
    try {
      await (_symbolSetzen ?? _standardSymbol)(g);
    } catch (e) {
      Protokoll.schreiben('Gruppenfarbe: Startsymbol ging nicht', e);
    }
  }

  Future<void> _merken(RosenwegGruppe g) async {
    try {
      final s = _speicher ??= await AppSpeicher.app();
      await s.schreiben(_schluessel, g.name);
    } catch (e) {
      Protokoll.schreiben('Gruppenfarbe: merken/Startsymbol ging nicht', e);
    }
  }

  Future<bool> _standardSymbol(RosenwegGruppe g) =>
      RosenwegPlattform.startsymbolSetzen(g.name, standard: _app.standardGruppe.name);

  @override
  void dispose() {
    _uhrStoppen();
    if (_beobachtet) WidgetsBinding.instance.removeObserver(this);
    sitzung.removeListener(_pruefen);
    sitzung.rechte.removeListener(_pruefen);
    super.dispose();
  }
}
