# Push: FCM, sonst eigene Verbindung

Stand 10.12.2026, seit 0.17.0. Entscheid Stefan 10.12.2026: **jede** Rosenweg-Flutter-App, die die
Play-Richtlinien erfüllen kann, bekommt FCM. Ist FCM aus oder nicht verfügbar, wechselt die App von
selbst auf eine **eigene MQTT-Verbindung** zum Rosenweg-Broker und zurück, sobald FCM wieder geht.
Das gilt auch für reine Abfrage-Apps.

Code: `lib/src/push.dart` (Dart), `android/src/main/kotlin/ch/rosenweg4303/basis/Push.kt` (Android).
Übernommen, nicht neu erfunden:

| Teil | Vorlage |
|---|---|
| Token holen, beim Server anmelden, Antwort deuten (nur eine Antwort des Servers zählt) | Messenger `lib/plattform/fcm.dart` (`FcmZustellung`), Uhr `UhrPush.kt` |
| `fcm_not_configured` = Antwort, kein Ausfall | Messenger `server-notfall`, `store_api.dart` (`nichtEingerichtet`) |
| eigene Verbindung (Regeln, Vordergrund-Dienst, MQTT) | commons-rosenweg Modul `zustellung` 0.1.0, unverändert, wie in der Uhr (`UhrZustellung.kt`) |
| Startseite mit „Vorführung ansehen“ | Messenger `lib/seiten/vorfuehrung.dart` → [vorfuehrung.md](vorfuehrung.md) |

## Einschalten: eine Zeile

```dart
void main() {
  HintergrundAbfrage.anmelden(appAngaben, hintergrund);   // wie bisher
  rosenwegStarten(appAngaben, (s) => Haupt(sitzung: s), push: RosenwegPush());
}
```

Optional: `RosenwegPush(beiNachricht: (daten) => …)` – Rückruf, solange die App offen ist (z. B. Liste
neu laden). `katalog: false` – kein Thema `apps-katalog`.

Dazu einmal je App (Android):

1. `android/settings.gradle.kts`: `id("com.google.gms.google-services") version "4.6.0" apply false`
2. `android/app/build.gradle.kts` (wie der Messenger: ohne Datei baut die App trotzdem):
   ```kotlin
   plugins { id("com.google.gms.google-services") apply false }
   if (file("google-services.json").exists()) apply(plugin = "com.google.gms.google-services")
   ```
3. `android/app/google-services.json` (siehe „Firebase“ unten).
4. Play-Konsole: Erklärung für den Vordergrund-Dienst `specialUse` (Vorlage: clock-rosenweg
   `docs/play-richtlinien.md`), weil die Basis jetzt den Dienst `ZustellungDienst` mitbringt.

## Fassung aus Google Play: Einwilligung

Seit 0.21.0 (Entscheid Stefan 22.12.2026). In der Play-Fassung (`ROSENWEG_PLAY`, Android) läuft
die eigene Verbindung nur mit Einwilligung der Person:

- Nach der ersten Anmeldung fragt die App **einmal** „Meldungen auch ohne Google?“
  (`PushEinwilligungFrage`, von `rosenwegStarten` eingehängt). Die Antwort liegt in den
  Einstellungen des Android-Plugins (`einwilligung` = `ja`/`nein`).
- Ohne Antwort oder bei „Nein“: `Anbindung.angemeldet()` meldet dem Modul `zustellung` „nicht
  angemeldet“ – es gibt keinen Vordergrund-Dienst und keine MQTT-Verbindung. FCM ist davon
  unberührt; fällt es aus, bleibt die Abfrage alle 15 Minuten.
- Bei „Ja“: wie unten beschrieben – eigene Verbindung nur, solange FCM nicht geht, und wieder
  aus, sobald FCM geht.
- Später ändern: `PushEinwilligungSchalter` in die Einstellungen der App setzen.
- APK-Fassung, iOS, Desktop: keine Frage, Verhalten wie bisher.

## Was passiert

```
angemeldet ──► einschalten (Kotlin: Zustellung einrichten)
           ──► Firebase da? ──nein──► fcm(false) ──► eigene Verbindung
           ──► Token? ───────nein──► fcm(false) ──► eigene Verbindung
           ──► POST /api/me/push-geraete {app, token, geraet}
                  200 ────────────────► fcm(true)  ──► FCM (eigene Verbindung aus, entprellt 3 min)
                  503 fcm_not_configured, 4xx ─► fcm(false) ──► eigene Verbindung (nach 30 s)
                  Netz weg, 502–504, 401 ──► nichts (Stand bleibt)
neues Token ──► nochmals anmelden (so geht es zurück auf FCM)
abmelden    ──► DELETE /api/me/push-geraete (solange die Anmeldung gilt) ──► Kotlin aus
```

Meldung (FCM bei offener oder geschlossener App, oder über die eigene Verbindung):

| `art` | was die Basis tut |
|---|---|
| `app-daten` (bzw. jede andere Art) für diese App | **HintergrundAbfrage sofort** (WorkManager-Aufgabe `<kennung>.push`, ohne Netz-Bedingung) und, bei offener App, `beiNachricht` |
| `app-daten` einer anderen App | nichts |
| `katalog` (Thema `apps-katalog`) | Rosenweg Updater (`katalogGemeldet`); im Play-Build nichts |

Die eigene Verbindung bekommt retained Meldungen bei jeder Verbindung; die Basis merkt sich je Thema
die letzte `version` und stösst nur bei Neuem an.

Der Stand steht in `RosenwegPush.stand` (`PushStand.text`, z. B. „Meldungen: Google (FCM)“,
„Meldungen: eigene Verbindung (offline)“). `RosenwegPush.wunsch(true)` = Einstellung „Immer eigene
Verbindung“.

### Abräumen, was nicht mehr gilt

Der Server stösst auch bei **Erledigung** an (gleiche `art`, an alle, die die Meldung bekommen
haben konnten – auch an Personen, die nicht mehr zuständig sind). Die App fragt ab, und
`AktiveMeldungen.abgleichen` entfernt die Benachrichtigung still. Der Weg ist für FCM und die eigene
Verbindung derselbe. Grenzen je Plattform: `lib/src/aktive_meldungen.dart`.

## Plattformen

| Plattform | Weg |
|---|---|
| Android, Google-Dienste, `google-services.json`, Server mit Schlüssel | FCM |
| Android ohne eines davon, Netz ohne Internet (Broker erreichbar), Krise | eigene Verbindung (`ZustellungDienst`, Benachrichtigung „Eigene Verbindung“) |
| Android ohne `google-services.json` | kein Absturz: Firebase startet nicht → eigene Verbindung |
| iOS | FCM nur bei offener App (`beiNachricht`); geschlossen weiter BGAppRefresh. APNs-Schlüssel und `GoogleService-Info.plist` fehlen noch |
| Web, macOS, Windows, Linux | kein Push: Abfrage, solange die App läuft (`PushWeg.abfrage`) |
| geteiltes Telefon | wie Android; Token je Person (nach dem Personenwechsel neu gemeldet), Zugang zur eigenen Verbindung über Rosenweg Gerät (`portal_anfrage`) |
| Vorführung / `RW_ATTRAPPE` | nie Push |

Die eigene Verbindung braucht eine Anmeldung, die die API erreicht (`POST /api/me/zustellung`):
eigenes Handy über commons-rosenweg (`RosenwegAnmeldung.zugangsToken`), geteiltes Telefon über
Rosenweg Gerät.

## Server

Vorhanden (Website):

- `POST/DELETE /api/me/push-geraete {app, token, geraet?}` – `api/routes/push-geraete.js`
- `benachrichtigen({userId, app, daten})` – Datennachricht an alle Geräte der Person für eine App
- `POST /api/me/zustellung {app}` und `zustellung.melden({userId, app, version})` – `api/lib/zustellung.js`
- Thema `apps-katalog` je Firebase-Projekt

Noch nötig:

1. **Sende-Haken je Fachbereich.** Heute sendet nur `PUT /api/me/app-daten` (Uhr). Für jede App, die
   heute selbst abfragt, muss der Server dort, wo sich ihre Daten für eine Person ändern,
   `pushGeraete.benachrichtigen(...)` **und** `zustellung.melden(...)` rufen, z. B. mit
   `{art: '<bereich>', app: '<paket>', version: <zahl oder Zeit>}`:
   Mitteilungen (neue Mitteilung → alle Empfänger), Rechnungen (neue/geänderte Rechnung → Eigentümer),
   Meldungen/Reklamationen (neuer Eintrag, Statuswechsel → Meldende und Zuständige), Waschküche
   (Reservation geändert), Salz, Energie-Warnungen, Vollmachten. Am besten ein Helfer
   `melden({userIds, app, art})`, der beides tut und die `version` als Zeitstempel setzt, damit die
   eigene Verbindung (retained) alte Stände erkennt.
2. **`fcm_not_configured`** auch bei `POST /api/me/push-geraete`: heute antwortet der Server 200, auch
   wenn für die App kein Schlüssel da ist (`fcm.aktiv(app)` false). Dann glaubt die App, FCM gehe.
   Vorschlag: 503 `{error: 'fcm not configured', code: 'fcm_not_configured'}` (wie der message-store)
   oder 200 `{ok: true, fcm: false}` – die Basis versteht beides.
3. Paketnamen im gemeinsamen Firebase-Projekt eintragen (siehe unten).

## Firebase: `google-services.json` je App

Gemeinsames Projekt laut Website `docs/push-fcm.md`: **`rosenweg-4303`** („Rosenweg“), Schlüssel
`/run/secrets/fcm/rosenweg-4303.json`. Je App eine Android-App mit dem Paketnamen (und `.debug`)
eintragen, dann:

```sh
firebase apps:sdkconfig ANDROID <appId> --project rosenweg-4303 > android/app/google-services.json
```

**Datei im Repo** (wie Messenger und Uhr): Die Datei enthält nur öffentliche Client-Angaben (API-Key
mit Paket-Beschränkung, Projekt-Nummer), kein Geheimnis. Der Bau braucht dann kein Secret, Forks bauen
ohne Datei weiter (Push aus, eigene Verbindung). Empfohlen.

Alternative CI-Secret (`GOOGLE_SERVICES_JSON` je Repo, im Workflow vor dem Bau nach
`android/app/` schreiben): nur nötig, wenn die Angaben nicht öffentlich sein sollen. Der
wiederverwendbare `app.yml` kennt das heute nicht.
