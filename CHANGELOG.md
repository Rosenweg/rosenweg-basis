## 0.22.0 – Überholte Benachrichtigungen verschwinden

- **`AktiveMeldungen`** (`HintergrundKontext.meldungen(bereich)`): merkt sich gezeigte
  Benachrichtigungen und entfernt still, was nach einer gelungenen Abfrage nicht mehr gilt
  (Entscheid Stefan 27.12.2026). Nur Erweiterung, bestehende Apps laufen unverändert.
  Windows: Entfernen geht nur bei MSIX-Installation (Grenze von `flutter_local_notifications`).

## 0.21.1 – Anrede «Sie»

Entscheid Stefan 26.12.2026: Alle Rosenweg-Apps sprechen Nutzer per «Sie» an. Die gemeinsamen
Texte der Basis sind umgestellt (17 Texte): Anmeldeschirm (QR-Hinweise, Karte am iPhone,
App-Anmeldung), «Berechtigung fehlt», Bestätigung heikler Aktionen per E-Mail, «Änderungen
verwerfen?», Schalter «Im Infobereich bleiben», Fehlertexte der Karten-Anmeldung.

- Reine Textänderung, keine neue API. Apps brauchen nur die Basis-Version zu heben.
- Bis eine App ihre eigenen Texte umgestellt hat, ist die Anrede dort gemischt.
- Neue Texte in der Sie-Form schreiben.

## 0.21.0 – Fassung aus Google Play: eigene Verbindung nur mit Einwilligung

Entscheid Stefan 22.12.2026 (Store-Entscheid 5): Die Fassung aus Google Play fragt beim ersten
Start **einmal**, ob die App bei Ausfall von Google (FCM) eine eigene Verbindung zum
Rosenweg-Server offen halten darf.

- **Play-Fassung, Android** (`ROSENWEG_PLAY`): ohne Antwort oder bei „Nein“ startet die eigene
  Verbindung nie (ohne FCM bleibt die Abfrage alle 15 Minuten). Bei „Ja“ gilt die bisherige
  Automatik: nur solange FCM nicht geht, danach wieder aus.
- **APK-Fassung** (Rosenweg /apps, geteilte Telefone, Stationen), iOS, Desktop: unverändert, keine Frage.
- `RosenwegPush.einwilligung` (`PushEinwilligung` offen/ja/nein, `null` wo nicht nötig),
  `RosenwegPush.einwilligungSetzen(bool)`; `rosenwegStarten` zeigt die Frage von selbst, wenn
  `push:` gesetzt ist (`PushEinwilligungFrage`). Für die Einstellungen der Apps:
  `PushEinwilligungSchalter` (unsichtbar, wo es keine Einwilligung braucht).
- **Android-Plugin:** `Push.kt` – `einschalten` nimmt `einwilligungNoetig`, neuer Aufruf
  `einwilligung`; ohne Einwilligung gilt die App für das Modul `zustellung` wie abgemeldet
  (derselbe Weg, über den „Abmelden“ die eigene Verbindung beendet).
- Apps brauchen nichts zu ändern außer der Basis-Version. Apps mit eigenem Zustellweg
  (`Zustellweg.kt`, z. B. der Messenger) sind davon nicht erfasst.

## 0.20.1 – Logo-Rot statt Altrosa

- **Farben:** Grundton der Apps ohne Gruppenfarbe ist jetzt das Logo-Rot `#D32F2F` mit
  `fidelity` (wie die Gruppenfarben). Vorher ergab `#8B1E3F` mit `tonalSpot` ein fast violettes
  Altrosa (`#8E4958`). Hell: primary `#AF101A`, primaryContainer `#D32F2F`; dunkel: primary
  `#FFB3AC` (Stefan 20.12.2026). `test/farben_test.dart` prüft das und gibt die Werte für
  commons-rosenweg `RosenwegStil` aus (`RW_FARBEN=1`).
- **Android-Plugin:** cloud 0.18.2 – native Anmeldeseiten im Rosenweg-Design (seit 0.18.1) und
  ebenfalls in Logo-Rot.

## 0.20.0 – Anmeldung über die Begleit-App „Rosenweg Anmeldung“ (Android)

Welle 4 des Plans `rosenweg-anmeldung-sso` (Website `docs/plans/`): einmal in der Begleit-App
„Rosenweg Anmeldung“ anmelden, dann sind alle Rosenweg-Apps auf dem privaten Handy angemeldet.

- **Android-Plugin:** cloud 0.18.0. Rangfolge Rosenweg Gerät > Rosenweg Anmeldung > eigene
  Anmeldung (in commons-rosenweg); ist die Begleit-App angemeldet, kommt das Zugangs-Token als
  Kind-Token (5 Minuten, nur für diese App) von dort statt aus dem eigenen Refresh-Token, ohne
  eigenen Anmeldeschirm. Eine eigene Anmeldung übernimmt die Begleit-App automatisch (Plan 5.3).
- **`kontoStand`** meldet `ueberBegleitApp`; `AndroidKonto.ueberBegleitApp` (neu, Attrappen in
  Tests müssen es ergänzen), `AnmeldeArt.begleitApp` („Über Rosenweg Anmeldung“).
- **Einstellungen/Kopf:** „Angemeldet über Rosenweg Anmeldung – für alle Rosenweg-Apps auf diesem
  Handy“, kein „Abmelden“ (das geht nur in der Begleit-App); `RosenwegSitzung.abmelden` tut dann nichts.
- **An-/Abmelden in der Begleit-App** kommt über den Personen-Kanal (`begleit_angemeldet` /
  `begleit_abgemeldet`): andere Person oder abgemeldet räumt auf wie am geteilten Telefon
  (`personStand`), abgemeldet führt zum Anmeldeschirm (bzw. „abgemeldet“ bei `ohneAnmeldung`).
- Der native Anmeldeschirm bietet bei installierter, nicht angemeldeter Begleit-App „Mit Rosenweg
  Anmeldung anmelden“ oder „Nur in dieser App anmelden“, sonst einen Hinweis mit Link auf /apps.
- Apps brauchen nichts zu ändern außer der Basis-Version (Berechtigung und `<queries>` kommen aus cloud).

## 0.19.0 – Java 25 (Android)

Entscheid Stefan 12.12.2026: neueste LTS. commons-rosenweg baut ab cloud 0.17.0, updater 0.2.0,
zustellung 0.2.0 mit JVM-Target 25 (commons-rosenweg #37).

- **Android-Plugin:** JVM-Target 25, compileSdk 37.2, cloud 0.17.0, updater 0.2.0, zustellung 0.2.0.
- **Vorlage und Beispiel:** JVM-Target 25 und compileSdk 37.2 (statt `flutter.compileSdkVersion` = 36;
  androidx core 1.19 / Compose 1.13 aus commons verlangen mindestens 37.1).
- **CI (`app.yml`, `beispiel.yml`):** Temurin 25.0.5.1+2 statt 21 (Gradle 9.x läuft darauf).
- **Apps müssen beim Wechsel auf 0.19.0** in `android/app/build.gradle.kts` dasselbe eintragen:
  `JavaVersion.VERSION_25`, `JvmTarget.JVM_25`, compileSdk 37.2 (Block wie in der Vorlage); sonst
  scheitert der Bau an Inline-Funktionen aus commons bzw. an der AAR-Prüfung (minCompileSdk).

## 0.18.0 – Material aus `package:material_ui` statt `package:flutter/material.dart`

Flutter hat Material ab 3.47 in das Paket `material_ui` ausgelagert; `package:flutter/material.dart`
ist veraltet (deprecated). rosenweg_basis importiert jetzt überall `package:material_ui/material_ui.dart`
(lib, test, example). Setzt Flutter >= 3.47 voraus (material_ui 1.13 verlangt das).

- **Neue Abhängigkeit `material_ui: ^1.13.0`.**
- `RosenwegDarstellung.uebersetzungen` nimmt `GlobalMaterialLocalizations.delegates` jetzt aus
  `material_ui` (enthält weiterhin Cupertino- und Widgets-Übersetzungen).
- **Apps müssen beim Wechsel auf 0.18.0 ebenfalls auf `material_ui` umstellen**: `material_ui: ^1.13.0`
  ins pubspec, `package:flutter/material.dart` → `package:material_ui/material_ui.dart`, und
  `GlobalMaterialLocalizations` aus `material_ui` statt aus `flutter_localizations` (sonst
  zweideutiger Import bzw. zwei verschiedene `ThemeData`/`MaterialApp`-Typen).
- Abhängigkeiten auf neueste passende Fassungen angehoben (u. a. pdfrx 3.7, http 1.7, ffi 2.2).
  Nicht angehoben: `flutter_local_notifications` (bleibt < 23, compileSdk 37), `desktop_drop` 0.9
  (verlangt cross_file 0.4, unverträglich mit share_plus 13).
- **`tray_manager` 0.9 und `window_manager` 0.7** (auf nativeapi): Infobereich und Fenster laufen über
  deren native API (`TrayIcon`, `Menu`/`MenuItem`, `WindowManager.instance.getCurrent()`,
  `WindowCloseRequestedEvent`), nicht über die veraltete `legacy.dart`-Brücke. Funktion unverändert
  (Symbol, Menü Öffnen/Jetzt prüfen/Beenden, Klick öffnet, Schliessen versteckt). Setzt
  **Flutter >= 3.50 / Dart 3.14** voraus. Linux baut ohne `libayatana-appindicator3-dev`, braucht dafür
  `libxi-dev` (in `app.yml`/`beispiel.yml` getauscht).

## 0.17.0 – Push für jede App (FCM, sonst eigene Verbindung) und „Vorführung ansehen“

Entscheid Stefan 10.12.2026: jede Rosenweg-Flutter-App bekommt FCM; ist FCM aus oder nicht verfügbar,
wechselt sie von selbst auf eine eigene MQTT-Verbindung und zurück. Setzt auf 0.16.0 (#97) auf.
Bestehende Apps bauen und verhalten sich unverändert, solange sie `push:`/`vorfuehrung:` nicht setzen
(Android bringt aber den Dienst `ZustellungDienst` ins Manifest, siehe unten). Siehe `docs/push.md`,
`docs/vorfuehrung.md`.

- **`RosenwegPush`** (`rosenwegStarten(…, push: RosenwegPush())`): FCM-Token holen und bei
  `POST /api/me/push-geraete` anmelden (beim Abmelden `DELETE`), neues Token nachmelden; Antwort wie im
  Messenger/in der Uhr gedeutet (`fcmAusAntwort`, `fcmNichtEingerichtet` für `fcm_not_configured`).
  Jede Meldung stösst die `HintergrundAbfrage` sofort an (Android: WorkManager `<kennung>.push`),
  bei offener App zusätzlich `beiNachricht`. Katalog-Meldungen an den Rosenweg Updater (nicht im
  Play-Build). Stand: `RosenwegPush.stand` (`PushStand`, `PushWeg`), `RosenwegPush.wunsch`.
- **Android:** Modul `ch.rosenweg4303:zustellung:0.1.0` (commons-rosenweg, wie die Uhr) für den Rückfall:
  `Push.kt` (Anbindung: Zugang über `POST /api/me/zustellung`, eigenes Handy mit commons-rosenweg,
  geteiltes Telefon über Rosenweg Gerät; Meldungen → Abfrage), `PushStart` richtet beim Prozessstart
  ein. Neue Abhängigkeiten `firebase_core` 5.2, `firebase_messaging` 17.1, `androidx.work`.
  Ohne `google-services.json`, auf Web und Desktop: kein Absturz, nur eigene Verbindung bzw. Abfrage.
- **`RosenwegVorfuehrung`** (`rosenwegStarten(…, vorfuehrung: RosenwegVorfuehrung(transport: Attrappe.new))`):
  im Play-Build Startseite `RosenwegStartOhneAnmeldung` mit „Anmelden“ und „Vorführung ansehen“
  (`RosenwegVorfuehrungSeite`, `VorfuehrungKnopf`), wie im Messenger; `RW_ATTRAPPE=1` startet gleich die
  Vorführung (`rosenwegAttrappeSchalter`).
- `RosenwegSitzung.festerTransport`; Abmelden einer Sitzung mit festem Transport (Vorführung, Tests)
  fasst die echte Anmeldung des Geräts nicht mehr an.

## 0.16.0 – Darstellung: Thema, Sprache, Schriftgrösse, Hülle

Entscheid Stefan 10.12.2026: gehoert in die Basis, damit der Messenger seine Kopie des Rahmens
(`lib/seiten/rahmen.dart`) loswird. Bestehende Apps bauen und verhalten sich unveraendert.
Siehe `docs/darstellung.md`.

- **`RosenwegDarstellung`**: `themaModus`, `schwarz` (dunkel auf Schwarz, `rosenwegSchwarz`), `sprache`
  (null = wie das Geraet, `wieDasGeraet()`), `sprachen`, `uebersetzungen`, `spracheWaehlen`, `schriftFaktor`
  (`RosenwegSchriftFaktor`, mal die Systemschrift); `mit(...)`, `standard` = wie bisher.
- **`RosenwegRahmen`**: `darstellung:` (`ValueListenable<RosenwegDarstellung>`, wirkt sofort, Seiten und
  Zustand bleiben) und `huelle:` (um die ganze App, ueber Seiten und Dialogen, z. B. App-Sperre).
- **`rosenwegStarten`**: `darstellung:`, `huelle:` (mit Sitzung) und `vorbereiten:` (vor dem ersten Bild,
  z. B. gespeicherte Darstellung laden).

## 0.15.0 – Play-Build ohne Rosenweg Updater (Android)

Entscheid Stefan 10.12.2026: Play-Build ohne Updater (`REQUEST_INSTALL_PACKAGES`), das APK behaelt ihn.
Bestehende Apps bauen unveraendert (APK wie bisher).

- cloud 0.15.2. Gradle-Eigenschaft `rosenwegPlay`: schliesst `ch.rosenweg4303:updater` in der ganzen App aus; das Plugin
  ruft den Updater nur noch per Name auf. Braucht cloud 0.15.2 (ruft ihn ebenfalls per Name auf).
- `rosenwegPlayBuild` (`--dart-define=ROSENWEG_PLAY=true`): Karte "Updates" zeigt den Hinweis auf Google Play.
- `app.yml`: Eingaben `play`, `play_spur`, `play_status`, Secret `PLAY_DIENSTKONTO_JSON`; beim Release AAB
  bauen, pruefen und hochladen (Job `play`). README "Google Play".

## 0.14.1 – Abhaengigkeiten: cloud 0.15.1, updater 0.1.10 (Android)

Fasst die Bot-PRs #85, #88 und #91 zusammen, die nach 0.14.0 nicht mehr sauber passten.
Bestehende Apps bauen unveraendert.

## 0.14.0 – Zustellweg: FCM oder eigene Verbindung (Android)

Wunsch Stefan 09.12.2026: "die Rosenweg Apps stellen auf MQTT", wenn FCM nicht geht. Bestehende Apps bauen
unveraendert; ohne `Zustellweg.einrichten` tut der neue Teil nichts.

- **`Zustellweg`** (Dart) + `Zustellweg.kt`/`ZustellwegKanal.kt` (Kotlin): entscheidet, ob eine App ihre eigene
  Verbindung braucht (keine Play-Dienste, FCM kaputt, Netz ohne bestaetigtes Internet mit erreichbarem Broker,
  Krise, Wunsch), entprellt (30 s / 3 min) und startet/stoppt den Dienst der App. Regeln im README
  "Zustellweg" - dieselben fuer die Kotlin-Apps.
- Netz-Rueckruf als PendingIntent, ungenauer Wecker alle 15 min, `ZustellwegEmpfang` (Neustart, Update).
- `ZustellStand.text` fuer die Einstellungen: "Zustellung: FCM" / "Zustellung: eigene Verbindung (offline)".

## 0.13.1 – Zurueck auf der Startseite: Hintergrund statt Beenden (Android)

Meldung Stefan 09.12.2026: "mit der Zuruecktaste wird man je nach Telefon abgemeldet".

- **`RosenwegRahmen`:** "Zurueck" auf der untersten Seite schickt die App auf Android in den Hintergrund
  (`RosenwegPlattform.inDenHintergrund`, Kotlin `moveTaskToBack`) statt `finish()`. Bisher beendete Flutter
  die Activity; je nach Telefon (Android bis 15, Hersteller) endete danach auch der Prozess samt dem
  Zugang im Speicher, und die App startete beim naechsten Oeffnen kalt. Geht der Hintergrund nicht,
  wird wie bisher beendet. Geoeffnete Seiten, Dialoge und Formulare schliessen sich wie gewohnt.
- Anmeldeschirm aus dem Teil ohne Anmeldung (iOS, Desktop): "Zurueck" fuehrt in diesen Teil zurueck wie
  der Pfeil oben links, statt die App zu schliessen.
- Neu exportiert: `ZurueckAufDerStartseite`. Bestehende Apps bauen unveraendert.

## 0.13.0 – Über und Einstellungen gleich in allen Apps

Siehe `docs/ueber-und-einstellungen.md` (Entscheid Stefan 09.12.2026). Bestehende Apps bauen unveraendert.

- **`zeigeUeber`:** jetzt eine eigene Seite (`RosenwegUeberSeite`) statt des nackten Dialogs: Logo,
  App-Name, Fassung, Beschreibung, Updates (`AktualisierungKarte`), Lizenz GPL, Quelltext, Lizenzen der
  Pakete. Signatur unveraendert, neu optional `sitzung:` fuer das Logo in der Gruppenfarbe. Alle Apps
  bekommen die Seite ohne Aenderung.
- **Einstellungsseite** (`zeigeEinstellungen`, `RosenwegEinstellungenSeite`): oben der Rosenweg-Teil
  (Anmeldung, Updates, „Am Computer“ mit `DesktopMeldungenSchalter` wo moeglich, Über), darunter die
  Abschnitte der App. Bausteine `EinstellungsAbschnitt`, `EinstellungsSchalter`, `EinstellungsAuswahl`,
  `EinstellungsLink`, `EinstellungsWert`, `EinstellungsUeberschrift`; Typ `EinstellungsBauer`.
- **`KontoMenue`:** „Einstellungen“, eigene Punkte der App (`KontoMenuePunkt`), „Über“, „Abmelden“ neu mit
  Rueckfrage (`abmeldenText:`); `kompakt:` fuer die Handy-AppBar.
- **`RosenwegGeruest`**/**`RosenwegKopf`:** `einstellungen:` und `menue:` fuer das Konto-Menue. Mit
  `sitzung:` steht das Konto-Menue auch auf dem Handy rechts in der AppBar (bisher nutzte keine App
  `sitzung:` im Geruest; wer umstellt, entfernt sein eigenes Menue aus `aktionen`).
- **Vorlage:** Konto-Menue der Basis mit Beispiel-Abschnitt `EinstellungenVorlage` statt eigenem Menue;
  `werkzeug/neue-app.sh` bricht ab, wenn `--basis-ref` aelter als v0.13.0 ist.

## 0.12.3 – Anmeldung haelt ueber einen Neustart

- **`KartenSitzung`:** Nur noch eine Erneuerung des Zugangs gleichzeitig. Beim Start holten
  mehrere Abfragen zugleich eine Herausforderung, die zweite ersetzte am Server die erste, die
  erste Unterschrift scheiterte und die App meldete sich ab. Betroffen waren alle Flutter-Apps mit
  Handy- oder QR-Anmeldung (Rosenweg TV, VM auf macOS).

## 0.12.2 – „Im Haus?“ am selben Anker wie Laptops und geteilte Telefone

- **`HausErkennung`:** Gefragt wird neu der TXT-Eintrag der lokalen TLD `location.` (vorher
  `location.rosenweg4303.ch`), Wert unveraendert „Rosenweg GBT“. Eine TLD, die es oeffentlich nicht
  gibt, kann niemand versehentlich veroeffentlichen; die Laptops (os-stationen) pruefen seit August
  2026 so, die geteilten Telefone seit Dezember 2026.
- **Linux:** Steht in `/etc/resolv.conf` nur der Stub von systemd-resolved, fragt `systemDnsServer`
  die Server aus `/run/systemd/resolve/resolv.conf` – der Stub reicht einlabelige Namen per Vorgabe
  nicht weiter.

## 0.12.1 – Startsymbol wird immer abgeglichen

- **`GruppenFarbe`:** Das Startsymbol (Android-Alias, iOS alternate icon) wird bei jeder ermittelten
  Farbe mit dem Ist-Zustand abgeglichen, nicht mehr nur bei einem Wechsel der gemerkten Farbe. Vorher
  blieb das Symbol falsch (z. B. rot bei Technik), wenn die gemerkte Farbe schon stimmte, die Alias aber
  erst mit einer spaeteren App-Fassung dazukam (Rosenweg Salz). Die Plattform schaltet nur um, wenn etwas
  abweicht; kein zusaetzliches Flackern.

## 0.12.0 – Desktop-Ansicht wie die Webseiten

Siehe `docs/desktop-ansicht.md`. Nur Erweiterungen, bestehende Apps laufen unveraendert.

- **`RosenwegKopf`**, **`KontoMenue`**: Kopf mit Logo, App-Name, Konto, ohne Querlinks;
  `RosenwegGeruest` bekommt `sitzung`, `untertitel`, `band` (Kopf nur ab 840 px, Handy bleibt AppBar).
- **`RosenwegTabelle`** (`TabellenAktion`): Tabelle mit Sortierung, Zeilenklick, Aktionsspalte,
  Summenzeile, durchgestrichenen Zeilen; auf dem Handy Kacheln.
- **`StatusSchild`** (`StatusArt`): ersetzt die fuenf Kopien in den Apps.
- **`WarnKarte`**: Hinweisband mit Randstreifen, Titel, Aktion.
- **`frageHeikel`**, **`heikleAktion`**, **`BestaetigungsBand`**: Rueckfrage mit Folgen und Grund,
  202-Bestaetigung per E-Mail, Band "n Aktionen warten".
- **`FilterLeiste`**: Suche, Auswahllisten, Chips, Zaehler, Neu laden, Export.
- **`ReiterLeiste`**, **`ReiterBereich`**: Reiter mit Unterstreichung, Zaehl-Badge, rollenabhaengig.
- **`RosenwegFormularDialog`**, **`zeigeFormularDialog`**, **`FormularRaster`**: Formular als Dialog (560 px,
  fester Kopf und Fuss), Handy Vollbild.
- **`KennzahlKarte`**, **`KennzahlRaster`**, **`AnteilsBalken`**.
- **`RosenwegMasterDetail`**: zwei Spalten ab 840 px, sonst Detailseite.
- Beispiel-App: Seite "Desktop".

## 0.11.1 – Linux/Windows-Bau: pdfium-Download von printing wiederholen

- Behoben: `flutter build linux` scheiterte auf dem eigenen Runner (rosenweg-runner-3, Container debian:13)
  mit `CMake Error ... printing/windows/DownloadProject.cmake:179: Build step for pdfium failed: 1`.
  `printing` laedt beim Konfigurieren eine eigene pdfium (chromium/5200) von github.com; schlaegt der
  Download fehl, bleibt eine leere `.tgz` und CMake meldet nur diese Zeile. Die Windows-Jobs waren nicht betroffen.
- `app.yml` und `beispiel.yml`: `flutter build linux|windows` bis zu 3 Versuche, dazwischen wird der
  Zwischenstand `pdfium-*` geloescht. Die Apps muessen nichts aendern (kein Eingriff in `windows/CMakeLists.txt`).
- API und Funktionen (`tabelleAlsPdf`, `PdfVorschauSeite`, `druckePdf`) unveraendert.

## 0.11.0 – Meldungen am Computer bei geschlossener App

Siehe `docs/desktop-meldungen.md`.

- **`DesktopMeldungen`**: Schalter in den Einstellungen (`DesktopMeldungenSchalter`, Standard aus),
  Start beim Anmelden (`Autostart`: Linux `.desktop`, Windows `HKCU\…\Run`; macOS: Hinweis),
  Symbol im Infobereich (`tray_manager`), Fenster nur verstecken (`window_manager`),
  Abfrage alle 15 Minuten bei verstecktem Fenster mit der vorhandenen `HintergrundAbfrage`.
  Aus auf Telefonen, im Browser und an Stationen.
- Linux braucht `libayatana-appindicator3-dev` (in `app.yml` und `beispiel.yml` ergaenzt).
- `main(List<String> args)` und `DesktopMeldungen.einrichten(...)` in den Apps.
- Beispiel-App: Seite „Meldungen“.

## 0.10.0 – Bausteine fuer den Desktop (Export, Druck, Mehrfachauswahl, Antrag)

Siehe `docs/desktop-bausteine.md`.

- **CSV-Export**: `TabellenSpalte`, `tabelleAlsCsv`, `csvText`, `csvSpeichern`,
  Menue `ExportMenue`. UTF-8 mit BOM, Semikolon, CRLF (Excel Schweiz), Formelschutz.
  `tabellenSpaltenAus` uebernimmt die Spalten einer `RosenwegListe`.
- **PDF und Druck**: `tabelleAlsPdf` (A4, Kopfzeile je Seite, Seitenzahl),
  `tabelleDrucken`, `PdfVorschauSeite`, `druckePdf`. Neu in der Basis: `pdf`, `printing`
  (wie rosenweg-vollmachten; deren eigene Namen bleiben unberuehrt).
- **Mehrfachauswahl mit Suche**: `MehrfachAuswahlFeld`, `mehrfachAuswahlSuchen`
  (lokal oder Server-Suche, Auswahl bleibt ueber Suchen, Hoechstzahl, Pflicht).
- **Antragsformular mit Statusliste**: `AntragBereich`, `AntragEintrag`,
  `AntragStatus`, `AntragStatusEtikett` (Formular links, Liste rechts, Handy untereinander).
- Beispiel-App: Export in der Liste, Seite „Antrag“.

## 0.9.3 – Geteilte Telefone: Hochladen, 64 MB

- `RosenwegDateien.hochladen` geht auch am geteilten Telefon: die Datei in Stuecken zu
  180 KB (`GeraetTransport.sendenTeil`, Rosenweg Geraet ab .85), die Telefonanlage setzt
  zusammen und stellt eine Anfrage an die Haupt-API (Rosenweg/Website#255). Bei 429 wartet
  die Basis kurz und sendet nochmals.
- Grenze am geteilten Telefon 64 MB (`geteiltHoechstens`, wie `PORTAL_BINAER_MAX`).

## 0.9.2 – Web: Schriften ohne Google

- `app.yml` (Job `web`): `fontFallbackBaseUrl: "fonts/"`; die App liefert Roboto
  selbst unter `web/fonts/` (Vorlage, `werkzeug/web-einrichten.sh`). Der Browser
  holt nichts mehr von `fonts.gstatic.com`. Der Job bricht ab, wenn
  `web/fonts/roboto/v32/…woff2` fehlt. Siehe `docs/web.md`.

## 0.9.1 – Geteilte Telefone: Hintergrund, Erinnerungen, Dateien laden

- **Hintergrund-Abfrage und Erinnerungen gehen auch auf geteilten Telefonen**
  (`HintergrundAbfrage`, `Erinnerungen.abgleichen`). `hintergrundStarten` richtet dort
  den Weg ueber Rosenweg Geraet ein (die Person am Telefon). Beim Personenwechsel und
  Abmelden raeumt `RosenwegSitzung.personGewechselt` weg: Hintergrund-Aufgabe,
  geplante Erinnerungen, alle Benachrichtigungen (neu: `Benachrichtigung.alleEntfernen`);
  `GeraetPerson.kt` loescht die gezeigten sofort. Danach loescht Rosenweg Geraet die
  App-Daten (Katalog `persoenlich`). `Erinnerungen.abgleichen(geteilt:)` ohne Wirkung.
- **Dateien herunterladen am geteilten Telefon**: `RosenwegDateien.herunterladen`
  holt sie stueckweise ueber `portal_bereich` (`RosenwegDateien.stueckweise`, bis
  `geteiltHoechstens` = 20 MB, gleicher Wert wie `PORTAL_BINAER_MAX` der Anlage).
  Hochladen geht dort weiter nicht (`GeraetFehler`). Apps koennen ihre eigene
  Stueck-Logik (Unterlagen) streichen.

## 0.9.0 – Web-Version der Apps

- Alle Apps gibt es auch als Seite: `flutter build web` unter
  `rosenweg4303.ch/app/<kurzname>/`, **mit der Anmeldung der Website** (eine
  Anmeldung für alles, Abmelden gilt für die ganze Website). `WebKonto` ruft
  `js/authentik-auth.js` der Website auf; `RosenwegSitzung` nimmt im Browser
  diesen Weg und hat keinen eigenen Anmeldeschirm. Siehe `docs/web.md`.
- Web-fähig: Kerberos, PC/SC und Windows-Registry hinter bedingten Importen
  , MQTT über `MqttBrowserClient`, `kIsWeb`-Weichen in
  Station, Schlüsselbund, Protokoll, Konto. Der Updater ist im Web aus.
- `app.yml`: Eingaben `web` und `web_name`, Job `web` (läuft wie Linux),
  Archiv `<app>-web.tar.gz` am Release.
- Vorlage: `web/`, `web: true`; `werkzeug/web-einrichten.sh` stellt bestehende
  Apps um.

## 0.8.8 – Eingang systempakete für den Linux-Bau

- Workflow `app.yml`: neuer Eingang `systempakete` (Leerzeichen-getrennte
  Debian-Pakete, Standard leer) für den Linux-Bau. Apps mit `media_kit`
  (Rosenweg TV) brauchen `libmpv-dev`. Ohne Angabe ändert sich nichts.
- Logo-Liste: Rosenweg Vollmachten in der Gruppe `bewohner`, Farben
  `verwaltung,technik`.
- Logo-Liste: Zeichen Rosenweg Unterlagen (Ordner mit Dokument), Unterlagen
  und STWEG mit den Farben `verwaltung,technik`.
- CI (`app.yml`, schon auf main seit #45): macOS und iOS werden nur noch bei
  einem Release gebaut (neue Version), mit `alle_plattformen: true` oder von
  Hand mit der Eingabe `mac: true` (`workflow_dispatch`). PR-Läufe bauen nur
  Linux, Android, Windows. Grund: GitHub Free erlaubt nur 5 gleichzeitige
  macOS-Jobs je Organisation. Die Vorlage hat die Eingabe `mac`.
- CI der Basis (`beispiel.yml`): Job `macos-ios` nur noch beim Release-Tag
  `beispiel-v*` oder von Hand (`workflow_dispatch`).

## 0.8.7 – Ohne Anmeldung nutzbar, vorAbmelden, MQTT widerrufen

Für Rosenweg Energie (allgemein nutzbar):

- **Ohne Anmeldung nutzbar:** `rosenwegStarten(…, ohneAnmeldung: (s) => …)`
  zeigt ohne Anmeldung diesen Teil statt des Anmeldeschirms;
  `sitzung.anmeldungZeigen()` öffnet den Anmeldeschirm (mit „Zurück“,
  `ohneAnmeldungWeiter`). Android öffnet den Kotlin-Schirm dann nicht von
  selbst, Abmelden führt zurück in den offenen Teil.
- **`sitzung.vorAbmelden(aufgabe)`:** läuft beim Abmelden, solange die
  Anmeldung noch gilt (höchstens 5 s, Fehler nur im Protokoll).
- **MQTT-Zugang widerrufen:** `MqttZugang.widerrufen()`; über die API
  `DELETE /api/mqtt/token` mit dem zuletzt geholten Token. Die Laufzeit
  kommt aus `expires_in` (Karte/geteiltes Telefon kürzer), erneuert wird
  nach 90 %.

## 0.8.6 – Gruppenfarbe: farbRechteTechnik

- Gruppenfarbe: `RosenwegApp.farbRechteTechnik` – Grün auch nach
  Seitenrecht (mindestens lesen), nicht nur für Technik/Präsident
  (`Rechte.alles`). Rosenweg Energie: `{'energie-config'}`.

## 0.8.5 – Stationen-PR nach jedem Release

Entscheid Stefan 28.11.2026.

- **`app.yml`, Job `stationen`**: neue Eingabe `stationen_seite` (Web-Seite,
  die die App auf den Stationen ersetzt). Gesetzt, öffnet jedes Release einen
  PR in Rosenweg/os-stationen mit `pakete/<app>/paket.conf`: VERSION,
  SHA256_amd64 (gegen `SHA256SUMS` des Release geprüft), STARTER aus dem
  .deb; neu angelegt aus `linux/paket/paket.conf` der App mit SEITE und
  Verweis `hochladen.sh`. Bestehende SEITE bleibt (Abweichung = Warnung im
  PR). Schreibt über die GitHub App „Rosenweg Pakete“ (Org-Secrets
  `PAKETE_APP_ID`, `PAKETE_APP_KEY`, nur os-stationen); fehlen sie, nur
  eine Warnung. Label `paket-update`: os-stationen lädt das .deb auf den
  PXE-Server. Gemergt wird von Hand.
- **`SHA256SUMS`**: ist Linux gebaut, muss das .deb drinstehen, sonst
  scheitert der Schritt.
- **Vorlage**: `stationen_seite: ""` und die beiden Secrets in
  `vorlage/.github/workflows/app.yml`.

## 0.8.4 – Gruppenfarbe nach der angemeldeten Person

- **Gruppenfarbe nach der angemeldeten Person** (Entscheid Stefan
  28.11.2026, docs/gruppenfarbe.md): `RosenwegApp.gruppe` ist jetzt die
  Mindestfarbe. Mit `farbGruppen` (und optional `farbRechte`) nennt die App,
  wo sie mehr freischaltet: Technik/Präsident grün, Ausschuss/Verwaltung blau.
  `sitzung.farbe` (`GruppenFarbe`) setzt die Farbe aus `/api/auth/me`; Thema,
  Anmeldeschirm und das neue `FarbLogo` folgen live. Abmelden setzt auf die
  Mindestfarbe zurück, geteilte Telefone folgen der Person, die letzte Farbe
  wird gemerkt (kein Flackern beim Start).
- Thema in der Gruppenfarbe (`rosenwegThema(helligkeit, gruppe)`, Material 3
  `fidelity`) statt des festen Grundtons #8B1E3F.
- Startsymbol je Farbe: Android `activity-alias` `.Symbol<Farbe>`, umgeschaltet
  per `setComponentEnabledSetting` nur bei Wechsel (`Startsymbol.kt`); iOS
  alternate icons (`setAlternateIconName`); Desktop nur in der App.
- Logo-Baukasten: `FARBEN="verwaltung technik"` in `erzeugen.sh` /
  `app-symbole.sh` erzeugt Logos, Android- und iOS-Symbole je Farbe;
  `farben-einbauen.py` baut Aliasse und Xcode-Einstellung ein;
  `neue-app.sh --farben`, `flutter-apps.txt` Spalte 6; Android-Apps:
  `android-apps.txt` Spalte 7 (Messenger: Symbole fuer die Fossify-Aliasse
  `.Blue`/`.Teal`, commons `RosenwegGruppenFarbe`).

## 0.8.3 – Kalenderdatei, Erinnerungen, dateiOeffnen

Für Rosenweg Termine; allgemein für jede App mit Terminen (Waschküche,
Projekte, Handwerker). Baut auf 0.8.0 (Benachrichtigungen) auf.

- **`Kalenderdatei`** / **`KalenderTermin`**: Termine als .ics (RFC 5545)
  zum Teilen oder Öffnen in jedem Kalender – UTC, ganztags, Maskierung,
  Faltung nach 75 Bytes, `VALARM`; `dateinameAus(titel)`.
- **`Erinnerungen`**: `abgleichen(sitzung, [Erinnerung …])` plant kommende,
  ersetzt geänderte, entfernt weggefallene geplante Benachrichtigungen;
  `alleEntfernen()`. Nie auf geteilten Telefonen (entfernt dort alles).
- **`Benachrichtigung.geplant()`**: Ids der geplanten Benachrichtigungen;
  die Attrappe ersetzt jetzt wie das System eine gleiche Id.
- **`dateiOeffnen(context, datei)`**: mit der passenden App öffnen
  (Android ACTION_VIEW über einen FileProvider der Basis,
  `<applicationId>.rosenweg.dateien`, nur `cache/rosenweg-oeffnen/`;
  Desktop Standard-App; iOS Teilen). Android: `androidx.core` im Plugin.

## 0.8.2 – Diagramme und Echtzeit (MQTT)

Bausteine Diagramme und Echtzeit (Flutter-Plan Welle 2, Priorität B; Pilot
Rosenweg Wetter, danach Energie, ZEV, NOC, Anzeigen):

- **Diagramme** (`fl_chart`): `Verlaufsdiagramm` als Linie oder Balken mit
  Zeitachse (bis 36 h Uhrzeit, sonst Datum), runden Schritten auf der
  Wertachse, Lücken bei fehlenden Werten, Antippen = Zeit und Wert, Satz
  statt leerem Raster bei zu wenig Werten; `Kleinverlauf` für Kacheln;
  `ZeitraumWahl` mit `Zeitraum.kurz` (1 h … 7 T) und `Zeitraum.kalender`
  (Tag/Monat/Jahr); `Messreihe`/`Messpunkt`, `diagrammFarben`.
- **Echtzeit über MQTT** (`mqtt_client`): `RosenwegMqtt` über den Broker der
  Anlage wie die Web-Seiten (`wss://mqtt.rosenweg4303.ch`, wahlweise 8883),
  Zugang fest (öffentlicher Lese-Benutzer) oder über `POST /api/mqtt/token`,
  Wiederverbinden mit Rückoff und Neu-Abonnieren, retained-Werte sofort,
  aber nicht als „live“ gezählt; `EchtzeitAnzeige` (live / wartet / veraltet
  / getrennt / kein Zugriff); `EchtzeitAttrappe` für Tests. Kein ntfy.
- Beispiel-App: Seite „Diagramm“.

## 0.8.1

- Wochenraster: `RasterArt.gesperrt` neutral grau mit Rand (vorher blass im
  Thema-Ton, kaum von fremden Terminen zu unterscheiden) – für die Sperrzeiten
  der Waschküche.
- Logo-Liste (`werkzeug/logo/flutter-apps.txt`): Repo der Mail-Freigabe heisst
  `rosenweg-mailfreigabe` (wie auf GitHub).

## 0.8.0 – Benachrichtigungen, Hintergrund, App-Links

Entscheid Stefan 27.11.2026: echte Benachrichtigungen, auch im Hintergrund,
ohne ntfy.

- **`Benachrichtigung`** (flutter_local_notifications): `einrichten`,
  `erlaubnisFragen`, `zeigen`, `planen` (Erinnerung zu einer Zeit, z. B.
  Waschküche 15 Minuten vor dem Start), `entfernen`, `angetippt`/`startZiel`
  (Antippen → Ziel in der App). Android, iOS, macOS, Windows; Linux sofort,
  geplant nur solange die App läuft.
- **`HintergrundAbfrage`** (workmanager): Android WorkManager etwa alle
  15 Minuten mit Netz, iOS BGAppRefreshTask `<kennung>.abfrage` (iOS
  entscheidet selbst, wann); Desktop nur in der laufenden App
  (`HintergrundAbfrage.einmal` aus `BeimOeffnen`). Meldet nur mit
  bestehender Anmeldung still an (`RosenwegSitzung.hintergrundStarten`), nie
  auf geteilten Telefonen (wechselnde Personen). Eigener Speicher
  `hintergrund.json` (`AppSpeicher.app('hintergrund')`).
- **`AppVerweise.strom`** (app_links): Android App Links / iOS Universal
  Links / Desktop-Verweise an die App.
- Android-Manifest der Basis: Empfänger für geplante Benachrichtigungen,
  `RECEIVE_BOOT_COMPLETED` (POST_NOTIFICATIONS bringt das Plugin).

**Jede App muss beim Wechsel auf diese Fassung** in
`android/app/build.gradle.kts` Core Library Desugaring einschalten
(`isCoreLibraryDesugaringEnabled = true` und
`coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")`), sonst
bricht der Android-Bau ab. Vorlage und Beispiel haben es. Apps mit
`HintergrundAbfrage` auf iOS: AppDelegate und Info.plist wie im README.

## 0.7.1

- **macOS-Update über den Browser** (Test 27.11.2026 auf dem Mac): Ein
  Disk-Image, das die App in ihrer Sandbox lädt, bekommt die Quarantäne
  „created by an AppSandbox“; die daraus nach „Programme“ kopierte App liess
  sich danach nicht mehr öffnen (`exec/open not allowed`, Fehler -10810).
  Jetzt öffnet „Aktualisieren“ bzw. „Installieren“ auf dem Mac den Download
  im Browser (wie /apps); macOS prüft und fragt wie bei der ersten
  Installation.
- Geräte-Kennung fürs NOC: Rückfall auf eine zufällige Kennung im Ordner
  der App, wenn es keine Maschinen-ID gibt (z. B. macOS-Sandbox ohne
  `ioreg`).
- Abschnitt „Updates“ im Stil der neuen Update-Seite des Android-Updaters:
  Karte mit Logo, Fassung „alt → neu“, Statuszeile mit Ladebalken, grosser
  Knopf in der Gruppenfarbe.
- Android: updater 0.1.8 / cloud 0.13.8 – neue Update-Seite (Gruppenfarbe,
  je App eine Karte, hell/dunkel, Ränder), Recht „Unbekannte Apps
  installieren“ vorher prüfen (auch nach Prozess-Ende zurück zur Seite),
  Play-Protect-Ablehnung mit Anleitung und „Nochmals versuchen“,
  Benachrichtigung „wartet auf Bestätigung“, Installationen über die
  Session-ID (Befunde A37).

## 0.7.0

- **Wochenraster** (Kalender-Raster für Belegungen; zuerst für Rosenweg
  Waschküche, gebaut nach dem Kalender von `waschkueche.html`):
  `Wochenraster<T>` zeigt eine Woche mit Stunden (Standard 06–22 Uhr) und
  Blöcken (`RasterEintrag`: von, bis, Titel, Art `eigen`/`fremd`/`gesperrt`,
  `daten`). Breiter als 600 px alle sieben Tage, schmaler ein Tag mit den
  sieben Tagen zum Antippen darüber. Tippen in eine freie Stelle liefert den
  Zeitpunkt (abgerundet auf 15 Minuten), Tippen auf einen Block den Eintrag.
  Rote Linie = jetzt (jede Minute nachgeführt), vergangene Tage grau, ein
  laufender Termin grün umrandet; beim Öffnen steht die aktuelle Stunde
  oben. Bildschirmleser hören je Block „Titel, Tag, Zeit“.
- `WochenKopf`: „‹ KW 48 · 23.11.–29.11.2026 › Heute“.
- Hilfen: `montagVon`, `kalenderwoche` (ISO 8601), `uhrText`, `tagLangText`,
  `wochentageKurz`, `wochentageLang`.

## 0.6.3

Bausteine aus Rosenweg Reparatur (Flutter-Plan: Kamera, Upload, Benachrichtigungen):

- **`FotoFeld`** (`foto_feld.dart`): Foto als Formularfeld – Telefon „Foto
  aufnehmen“ und „Aus Galerie“, Computer „Bild wählen“ oder hineinziehen;
  Vorschau, Grösse, „Entfernen“; vor dem Hochladen verkleinert (1600 px,
  JPEG 75 %). Arbeitet mit `RosenwegFormular` (Pflicht, Fehler am Feld,
  „Änderungen verwerfen?“). Neu `formularSteuerungVon(context)` für eigene
  Felder.
- **`GeladenesBild`**, **`bildZeigen`**: Bild mit der Anmeldung laden,
  Antippen = Vollbild mit Zoom; Fehler mit „Nochmals“.
- **Abfrage beim Öffnen** (Push ohne ntfy, Entscheid Stefan 27.11.2026):
  `BeimOeffnen` fragt beim Start, nach der Rückkehr in den Vordergrund und
  auf Wunsch regelmässig; `AppSpeicher` (nicht geheime Werte als JSON im
  Ordner für App-Daten, sonst nur im Speicher) und `Neuigkeiten` (was ist
  seit dem letzten Blick neu oder anders).
- `path_provider` als direkte Abhängigkeit (war schon über pdfrx da).
- Vorlage bleibt auf `ref: v0.6.2`, bis der Tag v0.6.3 steht.

## 0.6.2

- **„Nach Updates suchen“** (Stefan 27.11.2026: Updater nie durchgetestet):
  Abschnitt `AktualisierungKarte` auf der Seite „Anmeldung“
  (`zeigeAnmeldung`, Konto-Menü jeder App) – ohne Änderung in den Apps.
  - Android: `RosenwegPlattform.updaterPruefen()` → `RosenwegUpdater.jetztPruefen`
    aus commons-rosenweg (eigene Seite: „Aktuell“, „Neue Fassung X –
    Installieren“, Fehler im Klartext).
  - Linux, macOS, Windows: `RosenwegAktualisierung.jetztPruefen()` →
    `PruefErgebnis` (aktuell / neu / fehler / aus) mit Satz für die Person
    (`RosenwegAktualisierung.klartext`), bei neuer Fassung „Installieren“.
  - Stationen, verwaltete Installationen, iOS, Entwicklungsbau: nur der
    Hinweis, wer aktualisiert (`ausGrund`), kein Knopf.
  - `RosenwegAktualisierung.zuletzt`: der Updater der laufenden App.
- **Versionsstand ans NOC**: bei jeder Prüfung (und auf Stationen bzw.
  verwalteten PCs einmal nach dem Start) `POST
  https://pbx.rosenweg4303.ch/api/apps/stand` mit Gerät (SHA-256 der
  Maschinen-ID), Paket, Version, Plattform – keine Personendaten.
- Android: cloud 0.13.6 (Anmeldeschirm in Gruppenfarbe wirkt damit), updater
  0.1.6 (eigene Meldungsnummer statt 4303, WorkManager-Start nach den
  ContentProvidern aus 0.1.5).

## 0.6.1

- **Anmeldeschirm in der Gruppenfarbe der App** (Stefan 27.11.2026): Grund
  wie der Logo-Grund (`baukasten.py --gruppe`) – Bewohner rot `#D62828`,
  Ausschuss/Verwaltung blau `#1E3A8A`, Technik grün `#2E6B4F`. Neu
  `RosenwegGruppe` und `RosenwegApp.gruppe` (null = blau wie bisher);
  `AnmeldePalette` (blau/rot/grün) und `AnmeldeFarben.fuer(gruppe)`. Helle
  Schrift, Meldungen und die weisse Schrift auf den Knöpfen erreichen auf
  allen drei Gründen mindestens 4.5:1 (WCAG AA, Test
  `anmelde_farben_test.dart`); auf Rot und Grün sind die Knöpfe dunkler als
  der Grund. Logo, Texte, Knöpfe und Aufbau bleiben gleich.
  - Android: die Gruppe geht als Argument `gruppe` an den nativen Schirm von
    commons-rosenweg (Extra `ch.rosenweg4303.cloud.GRUPPE`, wirkt ab cloud
    0.13.6; mit älterer cloud bleibt er blau).
  - Vorlage: `gruppe: RosenwegGruppe.bewohner` in `lib/app.dart`;
    `neue-app.sh` setzt sie aus `werkzeug/logo/flutter-apps.txt` bzw.
    `--gruppe`. Vorlage auf `ref: v0.6.1`.
  - Knöpfe des Schirms nehmen die Schriftfamilie des Themas.
  - Bildschirmfotos: `RW_BILDER=<ordner> flutter test test/anmelde_farben_test.dart`.

## 0.6.0 (unveröffentlicht)

Welle 0 des Flutter-Plans: Bausteine, die fast jede Portal-App braucht
(Prio A), mit Beispiel-App `example/` für alle fünf Plattformen.

- **Rechte** (`rechte.dart`, `rechte_bausteine.dart`): `sitzung.rechte`
  lädt `GET /api/auth/me` (`permissions`, `groups`), Technik/Präsident
  dürfen alles wie `requirePermission`; `sitzung.darf(seite, zugriff)`,
  Widget `NurMit` (recht / eines / stufe, unsichtbar oder einheitlicher
  Hinweis „Keine Berechtigung“), `RechteBereich` legt `RosenwegRahmen` selbst
  an. Neu geladen nach Abmelden, Personenwechsel, Bestätigen.
  - **Stufe der Anmeldung** `karte` < `konto` < `konto-frisch` aus
    `user.anmeldung.stufe` (+ `frisch_bis`) – Feld liefert die API künftig
    (Plan 4.2.1); bis dahin Schätzung aus der eigenen Anmeldung.
    `StufeNoetigAnzeige` mit „Mit Rosenweg-Konto anmelden“.
  - `mitBestaetigung`: 403 mit `reauth` oder `stufe` → fragen, frisch
    anmelden, einmal nochmals. `KeineBerechtigung.stufeNoetig`.
  - `RosenwegSitzung.bestaetigtUm`.
- **Listen** (`liste.dart`, `liste_ansicht.dart`): `ListenSteuerung`
  (Cursor `nach`/`naechster` nach Plan 4.2.4, `Blaettern.offset`, oder
  `.lokal`), `apiListe`, `RosenwegListe`: Suche, Filter-Chips, Sortierung,
  Ziehen zum Neuladen, automatisch weiterladen, Mehrfachauswahl;
  Handy-Kacheln, ab 840 px Tabelle mit Kopfzeile; F5/Strg+R.
- **Formulare** (`formular.dart`): `RosenwegFormular` (Prüfen,
  Speichern-Zustand, Fehler der API am Feld über `feld`/`felder`, sonst oben;
  „Änderungen verwerfen?“, Strg/Cmd+S), Felder `TextFeld`, `BetragFeld`
  (Rappen), `DatumFeld`, `ZeitFeld`, `AuswahlFeld`, `SchalterFeld`,
  `SuchAuswahlFeld`; `Pruefen`, `loeschenBestaetigen`.
  `ApiFehler.feldFehler`.
- **Scannen** (`scanner.dart`): `codeScannen` – Kamera auf Android, iOS,
  macOS (`mobile_scanner`), sonst Feld für Hand-Scanner/Tastatur; überall
  „QR-Code aus Bild lesen“ (`qrAusBild`, zxing2, reines Dart). Muster aus
  rosenweg-salz.
- **Dateien** (`netz/dateien.dart`, `dateien_bausteine.dart`):
  `sitzung.dateien` (`RosenwegDateien`) lädt roh oder multipart hoch und
  herunter, Bearer-Token, 401 → einmal erneuern, Fortschritt; geteilte
  Telefone: verständlicher Fehler. `dateienWaehlen` (file_selector, Linux
  ohne zenity), `fotoAufnehmen` + `bildVerkleinern`, `dateiSpeichern`
  („Speichern unter“ bzw. Teilen), `dateiTeilen`, `DateiAblage` (Drag & Drop
  am Computer), `mitFortschritt`, `TransferAnzeige`.
- **PDF** (`pdf_ansicht.dart`): `PdfAnsicht`, `PdfSeite`, `pdfOeffnen`
  (pdfrx 3, alle fünf Plattformen; Seiten, Zoom, Tastatur, Speichern/Teilen).
- **Schlüsselbund unter Linux:** fragt vor dem ersten Zugriff den Secret
  Service (`busctl … ReadAlias default`); ohne Standard-Sammlung gleich
  „nur im Speicher“, statt dass libsecret „Neuen Schlüsselbund anlegen“
  öffnet. Aus rosenweg-vm (`PruefenderSpeicher`), jetzt für alle Apps.
- `apiAntwortPruefen` (gemeinsam für API und Dateien).
- **Karte lesen in der App** (`karte_lesen.dart`, Android `NfcKarte.kt`):
  `karteLesen`, `KartenleserBereich` (liest laufend, solange sichtbar),
  `Kartenleser.fuerApp()` – Android NFC im Reader-Modus mit dem `Kartenleser`
  aus commons-rosenweg `anmeldeschirm` (neu `AndroidKartenleser`), iOS Core
  NFC, Desktop PC/SC (USB-Leser wie ACR122U). Klare Sätze, wenn es nicht geht
  (`kartenleserHindernis`: kein NFC, NFC aus mit Knopf zu den Einstellungen,
  kein PC/SC, kein Leser, Web). `karteUidNormal`, `uidEintippen`.
  Android-Manifest der Basis: `NFC`, `uses-feature nfc required=false`.
- **Karte wie Schlüssel:** antwortet die API mit 202 `{bestaetigung: 'email'}`
  (heikle Admin-Aktion mit Karte, QR oder Handy; api/lib/kartenadmin.js),
  wirft `apiAntwortPruefen` jetzt `BestaetigungPerEmail` (Hinweis, Ablauf,
  maskierte Adresse) statt still „Erfolg“ zu melden; `zeigeEmailBestaetigung`
  zeigt es, `RosenwegFormular` tut das selbst.
- Formular: `gespeichert: () => Navigator.pop(…)` fragte „Änderungen
  verwerfen?“, weil `canPop` erst nach dem nächsten Bau stimmte – jetzt geht
  die Seite ohne Frage zu.
- **Vorlage** (`vorlage/`): Bereich „Einträge“ aus Liste, Formular und Rechte
  (`lib/seiten/eintraege.dart`, Attrappe dazu, Test); Berechtigungen für
  Kamera und Dateien (Android, iOS, macOS); `rosenweg_basis` `ref: v0.6.0`.
- CI: `example/` wird mitgeprüft; `beispiel.yml` baut die Beispiel-App auf
  Linux (Container debian:13), Android, macOS, iOS und Windows – alles auf
  GitHub-Runnern (öffentliches Repo), Android ohne `continue-on-error`.
- Neue Abhängigkeiten: mobile_scanner, file_selector, image_picker,
  share_plus, pdfrx, desktop_drop, zxing2, image,
  http_parser. Apps brauchen Kamera-/Datei-Berechtigungen (README).

## 0.5.2

- Android: `ch.rosenweg4303:cloud` 0.9.0 → **0.13.4** (commons-rosenweg). Der
  native Anmeldeschirm hat jetzt wie in den Kotlin-Apps „QR-Code scannen“
  (Karte – Konto – QR, wie der Sperrbildschirm von Rosenweg Gerät; QR von
  `rosenweg4303.ch/smartphones` → „App auf eigenem Handy“). Das Modul bringt
  `android.permission.CAMERA` und `uses-feature camera` (`required=false`) ins
  Manifest der App; gefragt wird erst beim Tippen, der Knopf erscheint nur mit
  Kamera. Schnittstelle für das Plugin unverändert (`RosenwegAnmeldung`,
  `RosenwegAnmeldeSchirm` mit `startActivityForResult`, `RESULT_OK` =
  angemeldet). Dart-Seite unverändert.
- `ch.rosenweg4303:updater` bleibt 0.1.4 (kommt jetzt auch über cloud mit).

## 0.5.1

Mängel aus dem Test auf win11-1 (Windows 11, Domänen-PC):

- `Protokoll.schreiben`: Windows-App ohne Konsole (Start übers Startmenü)
  schrieb nach einem ungültigen stderr; der Fehler kam asynchron
  (`FileSystemException: writeFrom failed`) am try/catch vorbei und setzte
  die App kurz auf „Fehler“. Jetzt: auf Windows nur mit Konsole, Pipe oder
  Datei; Fehler des Sinks werden überall abgefangen, danach schweigt stderr.
- Kartenleser: ins Protokoll nur noch ein Zustandswechsel (kein PC/SC,
  kein Leser, n Leser, Fehler) statt alle 3 s „Kartenleser: kein PC/SC“.
- Verständliche Fehler: `fehlerFuerPerson(e)` liefert einen deutschen Satz
  und die Technik getrennt; `FehlerAnzeige(details:)` bzw.
  `FehlerAnzeige.aus(e)` zeigt die Technik zugeklappt unter „Details“.
  `RosenwegSitzung.fehlerDetails`, `fehlerText` ohne rohe Ausnahmen.
  `BrowserNichtGeoeffnet` statt `StateError('Browser liess sich nicht oeffnen')`.
- Updater aus bei verwalteter Installation (`RosenwegVerwaltet`): .exe unter
  Program Files/Windows (Installation mit `/ALLUSERS`) oder GPO-Schalter
  `HKLM\Software\(Policies\)Rosenweg\Verwaltet` = 1. Sonst gilt die Regel
  unverändert.

## 0.5.0 (unveröffentlicht)

- **Updater für alle Flutter-Apps** (Regel Stefan: jede Rosenweg-App
  aktualisiert sich selbst; aus nur, wo andere aktualisieren).
  - Computer: `RosenwegAktualisierung` liest den Katalog
    `pbx.rosenweg4303.ch/api/apps/index.json` (`karten`, `paket` = Kennung),
    vergleicht mit der installierten Fassung, lädt nach einem Klick, prüft
    Grösse und SHA-256 und installiert: Windows Installer starten (App endet),
    macOS Disk-Image öffnen, Linux `pkexec apt-get install` (sonst .deb in
    „Downloads“ mit Anleitung). `AktualisierungsLeiste` oben in der App
    („Neue Fassung … verfügbar“ · Später · Aktualisieren); `rosenwegStarten`
    und `RosenwegRahmen(aktualisierung:)` binden sie ein.
  - Aus auf Rosenweg-Stationen (os-stationen bringt die Pakete), ohne
    Hinweis: `RosenwegStation.erkannt` (`/etc/rosenweg-station/station-id`
    und `station.json`; NICHT „Linux“/„Debian“ – eigene Debian-Rechner
    bekommen Updates). Aus auf iOS und in Entwicklungsbauten.
  - Android: `ch.rosenweg4303:updater` 0.1.4 direkt im Android-Teil (kennt
    VM, Salz, Profil; aus mit Rosenweg Gerät). Braucht commons-rosenweg mit
    Updater 0.1.4 (veröffentlicht mit dem nächsten Tag).
- `RosenwegSitzung.zugang` und `.nichtMehrAngemeldet()`: Token der aktiven
  Anmeldung für eigene Dienste einer App (rosenweg-vm: vm-gateway), mit
  demselben Verhalten bei 401 wie die Haupt-API.

## 0.4.0

- Gerüst für Handy und Desktop: `RosenwegGeruest` (AppBar; mit zwei oder
  mehr `GeruestZiel` unten eine NavigationBar, ab 840 px eine
  NavigationRail links, ab 1200 px beschriftet; Inhalt am Desktop mittig
  mit begrenzter Breite), `RosenwegSpalten` (ab 840 px zwei Spalten, sonst
  unverändert das Handy-Layout), `RosenwegInhalt` und `Fensterklasse`
  (600/840/1200 px nach Material 3). Unter 840 px ändert sich nichts.
- `rosenwegThema`: Dialoge höchstens 560 px breit.

## 0.3.0

- **Anmeldeschirm wie auf Android** (`RosenwegAnmeldeSchirm`, ersetzt den
  alten `AnmeldeSchirm`; der Name bleibt als Alias): blau, Rosenweg-Siegel,
  „<App> · zum Benutzen anmelden“, „Die Anmeldung gilt nur für <App>.“
  - iOS: Rosenweg-Karte per Core NFC (Knopf), QR-Code per VisionKit,
    Rosenweg-Konto im Browserfenster der App. Neuer iOS-Teil des Plugins
    (CocoaPods und Swift Package Manager).
  - Desktop: Karte über USB-NFC-Leser (PC/SC per FFI; ohne Leser
    ausgeblendet), Rosenweg-Konto, „Mit dem Handy anmelden“ (Computer zeigt
    QR, Handy bestätigt im Portal; Website `/app-anmelden`).
  - Android unverändert: nativer Schirm aus commons-rosenweg.
- `KartenSitzung`: Karten-, QR- und Handy-Sitzung für Desktop und iOS
  (Gerätschlüssel EC P-256, Erneuern mit Unterschrift), gleicher Server wie
  commons-rosenweg. `RosenwegSitzung.karte`, `.stand` (`Anmeldestand`,
  `AnmeldeArt`), `.ohneBrowserAngemeldet()`.
- `AnmeldungKarte` / `zeigeAnmeldung`: Anmeldung in den Einstellungen mit
  echtem Stand (angemeldet als, womit, gilt nur für diese App, Abmelden).
- `RosenwegApp(ohneBrowser: false)` für Apps, die ein Authentik-Token
  brauchen (Rosenweg VM): nur Rosenweg-Konto.
- Konto und Karte teilen sich EINEN Schlüsselbund-Eintrag.
- Neue Abhängigkeiten: `pointycastle`, `qr_flutter`.

## 0.2.0 (unveröffentlicht)

- Android ohne Rosenweg Gerät: Anmeldung über commons-rosenweg (`cloud`
  0.9.0) statt in Dart. `AndroidKonto`/`AndroidKontoKanal` zeigen
  den gemeinsamen Anmeldeschirm `RosenwegAnmeldeSchirm`, derselbe wie der
  Sperrbildschirm der geteilten Telefone: Rosenweg-Karte oder
  Rosenweg-Konto, die Karte allein ohne PIN. Token und Karten-Sitzung liegen
  in Kotlin; jede App meldet sich selbst an. Die Sitzung öffnet den Schirm
  beim Start und nach „Abmelden“ selbst.
  - Das Plugin braucht `ch.rosenweg4303:cloud` aus mavenLocal und **minSdk 26**.
  - Den Rücksprung `<applicationId>:/anmeldung` nimmt jetzt
    `RosenwegAnmeldungActivity` aus commons an; die eigene `RuecksprungActivity`
    ist weg.
  - Wer in einer Flutter-App unter Android schon angemeldet war, meldet sich
    einmal neu an.
  - Auf dem Desktop bleibt alles wie bisher.

- Stille Anmeldung mit dem Kerberos-Ticket der Sitzung (Linux-Stationen,
  Windows-Domäne): `RosenwegKonto.stillAnmelden()`, `StilleAnmeldung`,
  `KerberosTicket` (GSS-API / SSPI per FFI). Die Sitzung versucht sie beim
  Start, beim Knopf und nach widerrufenem Refresh-Token; sonst Browser wie
  bisher. Neue Abhängigkeit `ffi`; Linux-Paket braucht `libgssapi-krb5-2`.
- Geteilte Telefone: `portal_anfrage` ist in Rosenweg Gerät gebaut (ab v236,
  über die Telefonanlage). `GeraetTransport` liest die Sitzungsmarke; bei
  einem Personenwechsel (Marke oder Broadcast `ANGEMELDET`/`ABGEMELDET` von
  Gerät) baut `RosenwegRahmen` die ganze App neu (`personStand`).

## 0.1.0 (26.11.2026)

- Erste Fassung: Anmeldung (Authentik rosenweg-apps, PKCE; Desktop über
  localhost, Android über `<applicationId>:/anmeldung`), Schlüsselbund mit
  Rückfall ohne Secret Service, API-Client (JSON, 502/HTML, 429, 401 mit
  einmaligem Erneuern), Haus-Erkennung (TXT), Sitzung und Anmeldetor,
  Thema/Farben, Bausteine (Anmeldeschirm, Fehler, Über mit GPL, Abschnitt,
  Hinweis), Logo-Baukasten (Turm + Weg + Rose, App-Zeichen als Plakette).
- Schnittstelle zu Rosenweg Gerät für geteilte Telefone (Vorschlag
  `portal_anfrage`, dort noch nicht gebaut).
