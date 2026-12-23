// SPDX-License-Identifier: GPL-3.0-or-later
/// Push fuer jede Rosenweg-App (Entscheid Stefan 10.12.2026): Meldungen „geaendert,
/// jetzt holen“ kommen ueber Google (FCM). Geht FCM nicht (keine Google-Dienste,
/// kein Token, keine `google-services.json`, Server ohne Schluessel), schaltet die
/// App von selbst auf eine eigene MQTT-Verbindung zum Rosenweg-Broker um, und
/// zurueck, sobald FCM wieder geht (commons-rosenweg Modul `zustellung`, dieselben
/// Regeln wie [Zustellweg]). Ohne beides bleibt die Abfrage alle 15 Minuten
/// ([HintergrundAbfrage]).
///
/// Einschalten, eine Zeile in main.dart:
///
/// ```dart
/// rosenwegStarten(appAngaben, …, push: RosenwegPush());
/// ```
///
/// Jede Meldung stoesst die [HintergrundAbfrage] der App sofort an (Android:
/// WorkManager, auch bei geschlossener App). Ist die App offen, ruft die Basis
/// zusaetzlich [RosenwegPush.beiNachricht] (z. B. die Seite neu laden).
///
/// | Plattform | Weg |
/// |---|---|
/// | Android mit Google-Diensten und `google-services.json` | FCM |
/// | Android ohne (oder FCM kaputt, Netz ohne Internet, Krise) | eigene MQTT-Verbindung (Vordergrund-Dienst) |
/// | iOS | FCM, solange die App laeuft; sonst Abfrage (BGAppRefresh) |
/// | Web, macOS, Windows, Linux | Abfrage, solange die App laeuft |
///
/// Server: `POST/DELETE /api/me/push-geraete {app, token, geraet?}` (Website
/// `api/routes/push-geraete.js`), Rueckfall `POST /api/me/zustellung {app}`
/// (`api/lib/zustellung.js`), Doku `docs/push.md`.
library;

import 'dart:async';
import 'dart:ui' show DartPluginRegistrant;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'aktualisierung.dart' show rosenwegPlayBuild;
import 'netz/fehler.dart';
import 'plattform.dart';
import 'protokoll.dart';
import 'sitzung.dart';
import 'zustellweg.dart';

/// Wie Meldungen gerade ankommen.
enum PushWeg {
  /// Ueber Google (FCM).
  fcm('Google (FCM)'),

  /// Eigene Verbindung zum Rosenweg-Broker (Android, Vordergrund-Dienst).
  eigeneVerbindung('eigene Verbindung'),

  /// Kein Push: die App fragt selbst nach (alle 15 min bzw. solange sie laeuft).
  abfrage('Abfrage alle 15 Minuten');

  const PushWeg(this.text);
  final String text;
}

/// Stand fuer Einstellungen und Tests.
@immutable
class PushStand {
  const PushStand({this.weg = PushWeg.abfrage, this.grund, this.fcmOk = false, this.eingeschaltet = false});

  final PushWeg weg;

  /// Warum die eigene Verbindung gilt (nur bei [PushWeg.eigeneVerbindung]).
  final ZustellGrund? grund;

  /// Token geholt und am Server angemeldet.
  final bool fcmOk;

  /// Angemeldet und eingeschaltet (sonst laeuft nichts).
  final bool eingeschaltet;

  static const aus = PushStand();

  /// „Meldungen: Google (FCM)“ / „Meldungen: eigene Verbindung (offline)“.
  String get text => switch (weg) {
        PushWeg.eigeneVerbindung => 'Meldungen: eigene Verbindung (${grund?.text ?? 'an'})',
        _ => 'Meldungen: ${weg.text}',
      };

  PushStand mit({PushWeg? weg, ZustellGrund? grund, bool grundLeer = false, bool? fcmOk, bool? eingeschaltet}) => PushStand(
        weg: weg ?? this.weg,
        grund: grundLeer ? null : (grund ?? this.grund),
        fcmOk: fcmOk ?? this.fcmOk,
        eingeschaltet: eingeschaltet ?? this.eingeschaltet,
      );

  @override
  bool operator ==(Object other) =>
      other is PushStand && other.weg == weg && other.grund == grund && other.fcmOk == fcmOk && other.eingeschaltet == eingeschaltet;

  @override
  int get hashCode => Object.hash(weg, grund, fcmOk, eingeschaltet);

  @override
  String toString() => 'PushStand($text, fcmOk: $fcmOk)';
}

/// Einwilligung in die eigene Verbindung (nur Fassung aus Google Play, Android).
enum PushEinwilligung {
  /// Noch nicht gefragt: die eigene Verbindung startet nicht.
  offen,

  /// Erlaubt: eigene Verbindung, solange FCM nicht geht – danach wieder aus.
  ja,

  /// Abgelehnt: nie eine eigene Verbindung; ohne FCM bleibt die Abfrage alle 15 Minuten.
  nein,
}

/// Stand aus Kotlin (`stand`: `einwilligungNoetig`, `einwilligung` = "ja" | "nein" | null).
/// null: hier braucht es keine Einwilligung.
PushEinwilligung? einwilligungAusKotlin(Map<Object?, Object?> m) {
  if (m['einwilligungNoetig'] != true) return null;
  return switch (m['einwilligung']) { 'ja' => PushEinwilligung.ja, 'nein' => PushEinwilligung.nein, _ => PushEinwilligung.offen };
}

/// Antwort des Servers auf das Anmelden des Tokens → FCM geht (true), geht
/// nicht (false) oder unbekannt (null: Netz weg, Server nicht erreichbar,
/// Anmeldung abgelaufen – der bisherige Stand bleibt). Wie der Messenger
/// (`FcmZustellung._anmelden`) und die Uhr (`UhrPush.sicherstellen`): nur eine
/// Antwort des Servers zaehlt.
///
/// * 2xx → true, ausser der Server sagt `{fcm: false}`
/// * 503 mit `code: fcm_not_configured` (bzw. `error: fcm not configured`) → false
/// * andere Ablehnung (4xx, 5xx mit JSON-Fehlertext) → false
/// * [NichtAngemeldet], [ServerNichtErreichbar], [GeraetFehler], sonstiges → null
bool? fcmAusAntwort({Object? json, Object? fehler}) {
  if (fehler == null) return !(json is Map && json['fcm'] == false);
  if (fehler is NichtAngemeldet) return null;
  if (fehler is ApiFehler) return false;
  return null;
}

/// Server ohne FCM-Schluessel (wie `nichtEingerichtet` im Messenger).
bool fcmNichtEingerichtet(Object? json) =>
    json is Map && (json['code'] == 'fcm_not_configured' || json['error'] == 'fcm not configured');

/// Was die Basis mit einer Datennachricht tut (FCM oder eigene Verbindung).
/// Rein, fuer Tests: `abfrage` = HintergrundAbfrage anstossen, `katalog` =
/// Rosenweg Updater (nicht im Play-Build), null = nichts.
String? pushAktion(Map<String, Object?> daten, {required String paket, bool play = rosenwegPlayBuild}) {
  final app = daten['app'];
  switch (daten['art']) {
    case 'katalog':
      return play ? null : 'katalog';
    case 'app-daten':
    case null:
      return app == null || app == paket ? 'abfrage' : null;
    default:
      // Neue Arten (z. B. Mitteilungen, Rechnungen): jede Meldung fuer diese App heisst „holen“
      return app == null || app == paket ? 'abfrage' : null;
  }
}

/// Push fuer eine App. An [rosenwegStarten] uebergeben (`push: RosenwegPush()`),
/// sonst nie selbst anlegen.
class RosenwegPush {
  RosenwegPush({this.beiNachricht, this.katalog = true, @visibleForTesting this.firebase});

  /// Nachricht, waehrend die App offen ist (die HintergrundAbfrage laeuft ohnehin).
  final void Function(Map<String, Object?> daten)? beiNachricht;

  /// Thema `apps-katalog` abonnieren (neue Versionen sofort an den Rosenweg
  /// Updater). Im Play-Build immer aus.
  final bool katalog;

  /// Austauschbar fuer Tests ([PushFirebase]).
  final PushFirebase? firebase;

  static const kanal = MethodChannel('ch.rosenweg4303.basis/push');

  /// Aktueller Stand (Einstellungen: `ValueListenableBuilder`).
  static final stand = ValueNotifier<PushStand>(PushStand.aus);

  /// Der zuletzt angebundene (fuer Einstellungen, [wunsch]).
  static RosenwegPush? aktiv;

  RosenwegSitzung? _sitzung;
  late final PushFirebase _fb = firebase ?? PushFirebase();
  String? _token;
  String? _gemeldet; // "<person>|<token>" zuletzt am Server angemeldet
  var _bereit = false;
  StreamSubscription<String>? _neu;
  StreamSubscription<Map<String, Object?>>? _vorn;
  void Function()? _vorAbmeldenAus;

  static bool get _android => RosenwegPlattform.istAndroid;

  /// FCM gibt es hier ueberhaupt (Android, iOS).
  static bool get fcmMoeglich => RosenwegPlattform.istAndroid || RosenwegPlattform.istIos;

  /// Vor runApp (rosenwegStarten): Hintergrund-Empfang von FCM anmelden.
  static void vorbereiten() {
    if (!fcmMoeglich) return;
    try {
      FirebaseMessaging.onBackgroundMessage(rosenwegPushImHintergrund);
    } catch (e) {
      Protokoll.schreiben('Push: Hintergrund-Empfang', e);
    }
  }

  /// rosenwegStarten: an die Sitzung haengen. Angemeldet → einschalten, abgemeldet → aus.
  void anbinden(RosenwegSitzung sitzung) {
    _sitzung = sitzung;
    aktiv = this;
    kanal.setMethodCallHandler(_vonKotlin);
    sitzung.addListener(_phase);
    sitzung.personStand.addListener(_personGewechselt);
    _vorAbmeldenAus = sitzung.vorAbmelden(_beimServerAbmelden);
    _phase();
  }

  /// Fuer Tests.
  void loesen() {
    _sitzung?.removeListener(_phase);
    _sitzung?.personStand.removeListener(_personGewechselt);
    _vorAbmeldenAus?.call();
    unawaited(_neu?.cancel());
    unawaited(_vorn?.cancel());
    _neu = null;
    _vorn = null;
    if (identical(aktiv, this)) aktiv = null;
  }

  void _phase() {
    final s = _sitzung;
    if (s == null) return;
    final jetzt = s.phase == Phase.bereit;
    if (jetzt == _bereit) return;
    _bereit = jetzt;
    unawaited(jetzt ? einschalten() : _ausschalten());
  }

  void _personGewechselt() {
    // Geteiltes Telefon: das Token gehoert ab jetzt der neuen Person
    _gemeldet = null;
    if (_bereit) unawaited(einschalten());
  }

  /// Angemeldet: eigene Verbindung vorbereiten (Android), Token holen und melden.
  Future<void> einschalten() async {
    final s = _sitzung;
    if (s == null) return;
    stand.value = stand.value.mit(eingeschaltet: true, weg: fcmMoeglich ? null : PushWeg.abfrage);
    await _rufen('einschalten', {
      'app': s.app.kennung,
      'api': s.app.konfig.api,
      'geteilt': s.geteiltesTelefon,
      // Fassung aus Google Play: eigene Verbindung nur mit Einwilligung (siehe [einwilligung])
      if (einwilligungNoetig) 'einwilligungNoetig': true,
    });
    if (einwilligungNoetig) await standAbfragen();
    if (!fcmMoeglich) return;
    if (!await _fb.bereit()) {
      Protokoll.schreiben('Push: Firebase nicht eingerichtet (google-services.json?) - eigene Verbindung');
      return _fcm(false);
    }
    final t = await _fb.token();
    if (t == null) return _fcm(false);
    _token = t;
    await _melden(t);
    _neu ??= _fb.tokenNeu().listen((t) {
      _token = t;
      unawaited(_melden(t));
    });
    _vorn ??= _fb.vorne().listen(_nachrichtVorne);
    if (katalog && !rosenwegPlayBuild && _android) await _fb.themaAbonnieren('apps-katalog');
  }

  Future<void> _melden(String token) async {
    final s = _sitzung;
    if (s == null || !_bereit) return;
    final wer = '${s.stand.email ?? s.stand.name ?? ''}|${s.personStand.value}|$token';
    if (_gemeldet == wer) return _fcm(true);
    Object? json;
    Object? fehler;
    try {
      json = await s.api.post('/api/me/push-geraete', {'app': s.app.kennung, 'token': token, 'geraet': await _fb.geraet()});
    } catch (e) {
      fehler = e;
      if (e is ApiFehler && fcmNichtEingerichtet(e.json)) {
        Protokoll.schreiben('Push: am Server kein FCM-Schluessel fuer ${s.app.kennung} - eigene Verbindung');
      } else {
        Protokoll.schreiben('Push: Token anmelden', e);
      }
    }
    final ok = fcmAusAntwort(json: json, fehler: fehler);
    if (ok == true) _gemeldet = wer;
    if (ok != null) await _fcm(ok);
  }

  Future<void> _fcm(bool ok) async {
    stand.value = stand.value.mit(fcmOk: ok, weg: ok ? PushWeg.fcm : (_android ? null : PushWeg.abfrage));
    await _rufen('fcm', {'ok': ok});
    await standAbfragen();
  }

  /// Abmelden (solange die Anmeldung noch gilt): Token beim Server austragen.
  Future<void> _beimServerAbmelden() async {
    final s = _sitzung;
    final t = _token;
    _gemeldet = null;
    if (s == null || t == null) return;
    try {
      await s.api.delete('/api/me/push-geraete', {'app': s.app.kennung, 'token': t});
    } catch (e) {
      Protokoll.schreiben('Push: Token austragen', e);
    }
  }

  Future<void> _ausschalten() async {
    _gemeldet = null;
    stand.value = PushStand.aus;
    await _rufen('ausschalten');
  }

  void _nachrichtVorne(Map<String, Object?> daten) {
    unawaited(nachricht(daten));
  }

  /// Datennachricht (FCM bei offener App): HintergrundAbfrage anstossen, App benachrichtigen.
  Future<void> nachricht(Map<String, Object?> daten) async {
    try {
      beiNachricht?.call(daten);
    } catch (e) {
      Protokoll.schreiben('Push: beiNachricht', e);
    }
    await _rufen('nachricht', {'daten': daten.map((k, v) => MapEntry(k, v?.toString()))});
  }

  /// Braucht die eigene Verbindung hier eine Einwilligung? Nur die Fassung aus Google Play
  /// auf Android (Entscheid Stefan 22.12.2026); die APK-Fassung wechselt weiter von selbst.
  static bool get einwilligungNoetig => (einwilligungNoetigFuerTests ?? rosenwegPlayBuild) && _android;

  @visibleForTesting
  static bool? einwilligungNoetigFuerTests;

  /// Antwort auf die Frage „eigene Verbindung, wenn Google ausfällt?“: null, solange sie hier
  /// nicht noetig oder der Stand noch nicht gelesen ist; sonst offen, ja oder nein.
  static final einwilligung = ValueNotifier<PushEinwilligung?>(null);

  /// Antwort speichern (Frage beim ersten Start oder Schalter in den Einstellungen). Bei Nein
  /// startet die eigene Verbindung nie; bei Ja nur, solange FCM nicht geht.
  static Future<void> einwilligungSetzen(bool erlaubt) async {
    await _rufen('einwilligung', {'erlaubt': erlaubt});
    einwilligung.value = erlaubt ? PushEinwilligung.ja : PushEinwilligung.nein;
    await standAbfragen();
  }

  /// Einstellung „Immer eigene Verbindung“ (Android).
  static Future<void> wunsch(bool an) async {
    await _rufen('wunsch', {'an': an});
    await standAbfragen();
  }

  /// Stand aus Kotlin (eigene Verbindung oder FCM).
  static Future<PushStand> standAbfragen() async {
    if (!_android) return stand.value;
    try {
      final m = await kanal.invokeMapMethod<Object?, Object?>('stand');
      if (m != null) {
        stand.value = _ausKotlin(m);
        einwilligung.value = einwilligungAusKotlin(m);
      }
    } on MissingPluginException {
      // Tests
    } catch (e) {
      Protokoll.schreiben('Push: stand', e);
    }
    return stand.value;
  }

  static PushStand _ausKotlin(Map<Object?, Object?> m) {
    final grund = ZustellGrund.aus(m['grund']);
    final s = stand.value;
    if (grund != null) return s.mit(weg: PushWeg.eigeneVerbindung, grund: grund);
    return s.mit(weg: s.fcmOk ? PushWeg.fcm : PushWeg.abfrage, grundLeer: true);
  }

  Future<Object?> _vonKotlin(MethodCall c) async {
    if (c.method == 'gewechselt') await standAbfragen();
    return null;
  }

  static Future<void> _rufen(String m, [Object? a]) async {
    if (!_android) return;
    try {
      await kanal.invokeMethod<Object?>(m, a);
    } on MissingPluginException {
      // Tests, Desktop
    } catch (e) {
      Protokoll.schreiben('Push: $m', e);
    }
  }
}

/// Der Teil von Firebase, den [RosenwegPush] braucht (austauschbar fuer Tests).
class PushFirebase {
  Future<bool>? _bereit;

  /// Firebase einmal starten; false = FCM aus (keine google-services.json, Fehler).
  Future<bool> bereit() => _bereit ??= () async {
        if (!RosenwegPush.fcmMoeglich) return false;
        try {
          if (Firebase.apps.isEmpty) await Firebase.initializeApp();
          return true;
        } catch (e) {
          Protokoll.schreiben('Push: Firebase', e);
          return false;
        }
      }();

  /// Klassisches Registrierungs-Token (der Server sendet ueber HTTP v1 an `token`).
  Future<String?> token() async {
    try {
      final fm = FirebaseMessaging.instance;
      await fm.requestPermission();
      // ignore: deprecated_member_use
      return await fm.getToken().timeout(const Duration(seconds: 20));
    } catch (e) {
      Protokoll.schreiben('Push: kein Token', e);
      return null;
    }
  }

  // ignore: deprecated_member_use
  Stream<String> tokenNeu() => FirebaseMessaging.instance.onTokenRefresh;

  Stream<Map<String, Object?>> vorne() => FirebaseMessaging.onMessage.map((m) => Map<String, Object?>.of(m.data));

  Future<void> themaAbonnieren(String thema) async {
    try {
      await FirebaseMessaging.instance.subscribeToTopic(thema);
    } catch (e) {
      Protokoll.schreiben('Push: Thema $thema', e);
    }
  }

  /// Name des Geraets fuer die Liste am Server (Android: Modell).
  Future<String?> geraet() async {
    try {
      return await RosenwegPush.kanal.invokeMethod<String>('geraet');
    } catch (_) {
      return null;
    }
  }
}

/// FCM-Datennachricht bei geschlossener App (eigener Isolate von
/// firebase_messaging): an Kotlin, das die HintergrundAbfrage anstoesst.
@pragma('vm:entry-point')
Future<void> rosenwegPushImHintergrund(RemoteMessage m) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  try {
    await RosenwegPush.kanal.invokeMethod<Object?>('nachricht', {'daten': m.data.map((k, v) => MapEntry(k, v?.toString()))});
  } catch (e) {
    Protokoll.schreiben('Push: Nachricht im Hintergrund', e);
  }
}
