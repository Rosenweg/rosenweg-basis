// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// Wie eine App aussieht und spricht: Thema (hell, dunkel, wie das System,
/// dunkel auf Schwarz), Sprache und Schriftgrösse. Die App gibt sie
/// [rosenwegStarten] bzw. [RosenwegRahmen] als `darstellung:` (ein
/// [ValueListenable], z. B. [ValueNotifier]); jede Aenderung wirkt sofort,
/// ohne Neuaufbau der App.
///
/// Ohne Angabe gilt [RosenwegDarstellung.standard] - genau wie vor 0.16.0:
/// hell/dunkel nach dem System, Deutsch (de-CH), Schrift wie das System.
///
/// ```dart
/// final darstellung = ValueNotifier(const RosenwegDarstellung());
/// rosenwegStarten(app, inhalt, darstellung: darstellung);
/// // spaeter, z. B. in den Einstellungen:
/// darstellung.value = darstellung.value.mit(themaModus: ThemeMode.dark, schwarz: true);
/// ```
@immutable
class RosenwegDarstellung {
  const RosenwegDarstellung({
    this.themaModus = ThemeMode.system,
    this.schwarz = false,
    this.sprache = deutsch,
    this.sprachen = const [deutsch, Locale('de')],
    this.uebersetzungen = GlobalMaterialLocalizations.delegates,
    this.spracheWaehlen,
    this.schriftFaktor = 1,
  }) : assert(schriftFaktor > 0);

  /// Wie bisher in allen Apps.
  static const standard = RosenwegDarstellung();

  /// Deutsch (Schweiz), die Sprache der Rosenweg-Apps.
  static const deutsch = Locale('de', 'CH');

  /// Hell, dunkel oder wie das System ([MaterialApp.themeMode]).
  final ThemeMode themaModus;

  /// Dunkles Thema auf schwarzem Grund (OLED), Farben bleiben Rosenweg
  /// ([rosenwegSchwarz]). Wirkt, wann immer das dunkle Thema gilt.
  final bool schwarz;

  /// Sprache der App ([MaterialApp.locale]); null = wie das Geraet, aus
  /// [sprachen] (bzw. nach [spracheWaehlen]).
  final Locale? sprache;

  /// Sprachen, die die App kann ([MaterialApp.supportedLocales]).
  final List<Locale> sprachen;

  /// Texte von Flutter und der App ([MaterialApp.localizationsDelegates]).
  /// Standard: Flutters eigene Texte (Lizenzen, Datumswahl, Kopieren).
  final Iterable<LocalizationsDelegate<dynamic>> uebersetzungen;

  /// Waehlt die Sprache, wenn [sprache] null ist
  /// ([MaterialApp.localeResolutionCallback]).
  final LocaleResolutionCallback? spracheWaehlen;

  /// Schriftgrösse der App, zusaetzlich zur Schriftgrösse des Systems
  /// ([RosenwegSchriftFaktor]); 1 = wie das System.
  final double schriftFaktor;

  /// Kopie mit einzelnen geaenderten Werten. [sprache] kann nur hier nicht
  /// auf null gesetzt werden - dafuer [wieDasGeraet].
  RosenwegDarstellung mit({
    ThemeMode? themaModus,
    bool? schwarz,
    Locale? sprache,
    List<Locale>? sprachen,
    Iterable<LocalizationsDelegate<dynamic>>? uebersetzungen,
    LocaleResolutionCallback? spracheWaehlen,
    double? schriftFaktor,
  }) =>
      RosenwegDarstellung(
        themaModus: themaModus ?? this.themaModus,
        schwarz: schwarz ?? this.schwarz,
        sprache: sprache ?? this.sprache,
        sprachen: sprachen ?? this.sprachen,
        uebersetzungen: uebersetzungen ?? this.uebersetzungen,
        spracheWaehlen: spracheWaehlen ?? this.spracheWaehlen,
        schriftFaktor: schriftFaktor ?? this.schriftFaktor,
      );

  /// Kopie mit der Sprache des Geraets ([sprache] = null).
  RosenwegDarstellung wieDasGeraet() => RosenwegDarstellung(
        themaModus: themaModus,
        schwarz: schwarz,
        sprache: null,
        sprachen: sprachen,
        uebersetzungen: uebersetzungen,
        spracheWaehlen: spracheWaehlen,
        schriftFaktor: schriftFaktor,
      );

  @override
  bool operator ==(Object other) =>
      other is RosenwegDarstellung &&
      other.themaModus == themaModus &&
      other.schwarz == schwarz &&
      other.sprache == sprache &&
      listEquals(other.sprachen, sprachen) &&
      other.uebersetzungen == uebersetzungen &&
      other.spracheWaehlen == spracheWaehlen &&
      other.schriftFaktor == schriftFaktor;

  @override
  int get hashCode => Object.hash(themaModus, schwarz, sprache, Object.hashAll(sprachen), uebersetzungen, spracheWaehlen, schriftFaktor);
}

/// Dunkles Rosenweg-Thema auf schwarzem Grund (OLED).
ThemeData rosenwegSchwarz(ThemeData dunkel) => dunkel.copyWith(
      scaffoldBackgroundColor: Colors.black,
      canvasColor: Colors.black,
      colorScheme: dunkel.colorScheme.copyWith(surface: Colors.black),
    );

/// Schriftgrösse des Systems mal [faktor] der App; nichtlineare
/// Systemgroessen (Android 14) bleiben erhalten.
class RosenwegSchriftFaktor extends TextScaler {
  const RosenwegSchriftFaktor(this.system, this.faktor);
  final TextScaler system;
  final double faktor;

  @override
  double scale(double fontSize) => system.scale(fontSize) * faktor;

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => system.textScaleFactor * faktor;

  @override
  bool operator ==(Object other) => other is RosenwegSchriftFaktor && other.system == system && other.faktor == faktor;

  @override
  int get hashCode => Object.hash(system, faktor);
}
