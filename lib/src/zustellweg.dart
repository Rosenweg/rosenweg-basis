// SPDX-License-Identifier: GPL-3.0-or-later
/// Zustellweg (Android): kommen Meldungen ueber Google (FCM) oder braucht die
/// App ihre eigene Verbindung (z. B. MQTT in einem Vordergrund-Dienst)? Die
/// Basis entscheidet nach festen Regeln (README "Zustellweg", gleich in den
/// Kotlin-Apps) und startet/stoppt den Dienst der App; die Verbindung selbst
/// baut die App. Entschieden wird in Kotlin (`Zustellweg.kt`), damit es auch
/// bei geschlossener App geht (Netz-Rueckruf, Wecker, Neustart).
///
/// Auf allen anderen Plattformen tun die Methoden nichts.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'protokoll.dart';

/// Warum die eigene Verbindung laeuft (oder null = FCM).
enum ZustellGrund {
  /// Die Person will sie (Einstellung).
  wunsch('wunsch'),

  /// Krisenmodus der Anlage (`sys/crisis`).
  krise('krise'),

  /// Keine Google-Play-Dienste auf dem Geraet.
  keinePlayDienste('keine-play-dienste'),

  /// FCM-Token nicht zu bekommen oder am Server nicht anzumelden.
  fcmFehlt('fcm-fehlt'),

  /// Netz ohne bestaetigtes Internet, aber der Broker antwortet (WLAN Rosenweg in der Krise).
  ohneInternet('ohne-internet');

  const ZustellGrund(this.kennung);
  final String kennung;

  static ZustellGrund? aus(Object? k) {
    for (final g in values) {
      if (g.kennung == k) return g;
    }
    return null;
  }

  /// Satz fuer die Einstellungen.
  String get text => switch (this) {
        ZustellGrund.wunsch => 'eingeschaltet',
        ZustellGrund.krise => 'Krisenmodus',
        ZustellGrund.keinePlayDienste => 'keine Google-Dienste auf dem Gerät',
        ZustellGrund.fcmFehlt => 'Google-Meldungen gehen nicht',
        ZustellGrund.ohneInternet => 'offline',
      };
}

/// Stand des Zustellwegs.
@immutable
class ZustellStand {
  const ZustellStand({this.eigen = false, this.grund, this.laeuft = false, this.playDienste = true, this.fcmOk = true});

  /// FCM, nichts eingerichtet (auch alle Nicht-Android-Plattformen).
  static const fcm = ZustellStand();

  /// Die eigene Verbindung soll laufen.
  final bool eigen;
  final ZustellGrund? grund;

  /// Der Dienst der App laeuft gerade (kann kurz von [eigen] abweichen).
  final bool laeuft;
  final bool playDienste;
  final bool fcmOk;

  factory ZustellStand.aus(Map<Object?, Object?> m) => ZustellStand(
        eigen: m['eigen'] == true,
        grund: ZustellGrund.aus(m['grund']),
        laeuft: m['laeuft'] == true,
        playDienste: m['playDienste'] != false,
        fcmOk: m['fcmOk'] != false,
      );

  /// „Zustellung: FCM“ / „Zustellung: eigene Verbindung (offline)“.
  String get text => eigen ? 'Zustellung: eigene Verbindung (${grund?.text ?? 'an'})' : 'Zustellung: FCM';

  @override
  bool operator ==(Object other) =>
      other is ZustellStand &&
      other.eigen == eigen &&
      other.grund == grund &&
      other.laeuft == laeuft &&
      other.playDienste == playDienste &&
      other.fcmOk == fcmOk;

  @override
  int get hashCode => Object.hash(eigen, grund, laeuft, playDienste, fcmOk);
}

/// Die Regeln als reine Funktion (dieselben wie in `Zustellweg.kt`, README
/// "Zustellweg"); fuer Tests und als Vorlage fuer andere Umsetzungen.
/// [netzOhneInternet]: aktives Netz hat INTERNET, aber nicht VALIDATED;
/// [brokerErreichbar]: der Broker antwortet in diesem Netz.
ZustellGrund? zustellGrundAutomatisch({
  required bool playDienste,
  required bool fcmOk,
  required bool netzOhneInternet,
  required bool brokerErreichbar,
}) {
  if (!playDienste) return ZustellGrund.keinePlayDienste;
  if (!fcmOk) return ZustellGrund.fcmFehlt;
  if (netzOhneInternet && brokerErreichbar) return ZustellGrund.ohneInternet;
  return null;
}

/// Gesamtregel: Wunsch und Krise sofort, sonst der (entprellte) automatische Grund.
ZustellGrund? zustellGrund({required bool angemeldet, required bool wunsch, required bool krise, ZustellGrund? automatisch}) {
  if (!angemeldet) return null;
  if (krise) return ZustellGrund.krise;
  if (automatisch != null) return automatisch;
  if (wunsch) return ZustellGrund.wunsch;
  return null;
}

/// Haltezeiten der Entprellung (Regel 4).
const zustellHaltenEigen = Duration(seconds: 30);
const zustellHaltenFcm = Duration(minutes: 3);

class Zustellweg {
  Zustellweg._();

  static const _kanal = MethodChannel('ch.rosenweg4303.basis/zustellweg');
  static const _ereignisse = EventChannel('ch.rosenweg4303.basis/zustellweg_stand');

  static bool get moeglich => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Aktueller Stand (aendert sich auch bei geschlossener Oberflaeche nur im Kotlin-Teil;
  /// hier nachgefuehrt, solange [einrichten] gelaufen ist).
  static final stand = ValueNotifier<ZustellStand>(ZustellStand.fcm);
  static StreamSubscription<Object?>? _abo;

  /// Die App meldet ihren Dienst an: voller Klassenname des Android-Dienstes
  /// (z. B. `ch.rosenweg4303.messenger.MessengerDienst`), den die Basis bei
  /// Bedarf mit `startForegroundService` startet und mit `stopService` stoppt,
  /// und den Broker fuer die Erreichbarkeits-Pruefung. Nach jeder Anmeldung rufen.
  static Future<void> einrichten({required String dienst, String broker = 'mqtt.rosenweg4303.ch', int port = 443}) async {
    if (!moeglich) return;
    _abo ??= _ereignisse.receiveBroadcastStream().listen(
      (e) {
        if (e is Map) stand.value = ZustellStand.aus(e);
      },
      onError: (Object e) => Protokoll.schreiben('Zustellweg: Stand', e),
    );
    await _rufen('einrichten', {'dienst': dienst, 'broker': broker, 'port': port});
  }

  /// Die Person will die eigene Verbindung immer (Einstellung).
  static Future<void> wunsch(bool an) => _rufen('wunsch', {'an': an});

  /// Krisenmodus an/aus (die App hoert `sys/crisis`).
  static Future<void> krise(bool aktiv) => _rufen('krise', {'aktiv': aktiv});

  /// FCM-Token geholt und am Server angemeldet (true) oder nicht (false).
  static Future<void> fcm(bool ok) => _rufen('fcm', {'ok': ok});

  /// Abmelden: Dienst aus, nichts mehr automatisch.
  static Future<void> abmelden() => _rufen('abmelden');

  /// Jetzt pruefen (z. B. App wieder im Vordergrund).
  static Future<void> pruefen() => _rufen('pruefen');

  /// Der Dienst der App lief an oder hoerte auf (aus dem Dienst-Isolate rufen).
  static Future<void> dienstGeaendert() => _rufen('dienstGeaendert');

  /// Stand einmal abfragen.
  static Future<ZustellStand> abfragen() async {
    if (!moeglich) return ZustellStand.fcm;
    try {
      final m = await _kanal.invokeMapMethod<Object?, Object?>('stand');
      if (m != null) stand.value = ZustellStand.aus(m);
    } on MissingPluginException {
      // Tests, alte Basis
    } catch (e) {
      Protokoll.schreiben('Zustellweg: stand', e);
    }
    return stand.value;
  }

  static Future<void> _rufen(String m, [Object? a]) async {
    if (!moeglich) return;
    try {
      await _kanal.invokeMethod<Object?>(m, a);
    } on MissingPluginException {
      // Tests
    } catch (e) {
      Protokoll.schreiben('Zustellweg: $m', e);
    }
  }
}
