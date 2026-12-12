# Meldungen am Computer bei geschlossener App

Auf Android und iOS fragt das System im Hintergrund nach
([`HintergrundAbfrage`](../lib/src/hintergrund.dart), WorkManager bzw.
BGAppRefreshTask). Windows, Linux und macOS haben nichts Vergleichbares: die
App meldete nur, solange sie offen war. `DesktopMeldungen` schliesst die
Lücke für **alle Apps mit Hintergrund-Abfrage** (Waschküche, Termine, ZEV,
Energie, Reparatur, Mail-Freigabe, Unterlagen, Vollmachten, STWEG, Projekte).

## Wie es sich für die Person anfühlt

1. In den Einstellungen der App: **„Meldungen auch bei geschlossener App“**
   (`DesktopMeldungenSchalter`). **Standard: aus.**
2. Eingeschaltet startet die App beim Anmelden von selbst, **ohne Fenster**, und
   zeigt ein Symbol im Infobereich (Taskleiste). Menü: *Öffnen*, *Jetzt prüfen*, *Beenden*.
3. Das Fenster schliessen versteckt es nur. *Beenden* im Menü beendet die App ganz.
4. Solange das Fenster zu ist, fragt die App alle 15 Minuten nach Neuem und zeigt es
   als Benachrichtigung – dieselbe Abfrage wie im Hintergrund auf Android. Ist das
   Fenster offen, fragt die App wie bisher selbst (`BeimOeffnen`), nichts doppelt.
5. Ausschalten räumt alles wieder weg (Autostart-Eintrag, Symbol).

Nicht aktiv auf Telefonen, im Browser und an **Stationen** (gemeinsame
Linux-Rechner): dort soll nichts dauerhaft im Hintergrund laufen.

## Einbau in eine App

```dart
Future<void> main(List<String> args) async {        // args neu
  WidgetsFlutterBinding.ensureInitialized();
  await DesktopMeldungen.einrichten(appAngaben, meineAbfrage, args: args);   // dieselbe Abfrage wie HintergrundAbfrage
  HintergrundAbfrage.anmelden(appAngaben, hintergrund);
  rosenwegStarten(appAngaben, (sitzung) => …);
}

// in den Einstellungen:
const DesktopMeldungenSchalter()      // zeigt sich nur, wo es geht
```

`meineAbfrage` ist die `Abfrage`, die die App schon für `HintergrundAbfrage.ausfuehren`
hat. Die App braucht dazu keine weitere Logik. Die Bilder `assets/logo/<ordner>-klein.png`
(Baukasten) dienen als Symbol; fehlt es, setzt die App kein eigenes Bild (wie es dann aussieht,
entscheidet nativeapi bzw. das System).

## Wie es gebaut ist

| Teil | Wie |
|---|---|
| Symbol, Menü | [`tray_manager`](https://pub.dev/packages/tray_manager) 0.9.x (MIT), native API (`TrayIcon`, `Menu`, `MenuItem`) |
| Fenster verstecken, Schliessen abfangen | [`window_manager`](https://pub.dev/packages/window_manager) 0.7.x (MIT), native API (`WindowManager.instance.getCurrent()`, `WindowCloseRequestedEvent`) |
| Start beim Anmelden | **ohne Plugin** (`Autostart`): Linux `~/.config/autostart/<kennung>.desktop`, Windows `HKCU\…\Run` über `reg.exe`; Argument `--hintergrund` |
| Abfrage | `HintergrundAbfrage.einmal`, Zeitgeber alle 15 Minuten, nur bei verstecktem Fenster |

Beide Plugins (und nativeapi darunter) sind MIT-lizenziert, also mit GPL-3.0 verträglich.

### Warum diese Pakete und diese Versionen

- `launch_at_startup` ist **nicht** verwendbar: die Version, die zur CI passt, kennt
  weder Linux noch eine aktuelle Windows-Bibliothek; die neueren Versionen
  stehen im Konflikt mit `package_info_plus` der Basis (`win32`). Der Autostart ist
  darum eigener Code (50 Zeilen, getestet).
- `system_tray` ist nicht verwendbar: letzte Fassung April 2023, verlangt Dart < 3.
- `tray_manager` 0.9 und `window_manager` 0.7 bauen auf [nativeapi](https://pub.dev/packages/nativeapi)
  und brauchen Flutter 3.50/Dart 3.14. Ihre alte 0.5-Schnittstelle (`trayManager`, `windowManager`,
  `TrayListener`, `WindowListener`) liegt nur noch als veraltete Brücke in `legacy.dart`; die Basis
  nutzt sie **nicht**, sondern die native API. `desktop_tray_io.dart` ist die einzige Stelle, die
  davon weiss (`TrayDienst`).

### Was sich dadurch ändert

- **Linux:** Das Symbol ist ein StatusNotifierItem (nativeapi, ohne AppIndicator-Bibliothek).
  Zum Bauen braucht es GTK 3, X11 und Xi (`libgtk-3-dev`, `libxi-dev`; `app.yml` und
  `beispiel.yml` installieren sie). Unter **GNOME** erscheint das Symbol erst
  mit der Erweiterung „AppIndicator“ (Ubuntu hat sie an, Debian-GNOME nicht). Ohne sichtbares
  Symbol würde man die App nicht mehr finden: Klappt das Einrichten des Symbols
  nicht, versteckt die App das Fenster nie.
- **Linux, -Werror:** Die Zeile `target_compile_options(${TARGET} PRIVATE -Wno-error=deprecated-declarations)`
  in `linux/CMakeLists.txt` (und ihre Ergänzung durch `app.yml`) stammt aus der Zeit von
  `tray_manager` 0.5 (`app_indicator_new`). Sie schadet nicht und bleibt, bis ein Linux-Build
  ohne sie bestätigt ist.
- Das Menü öffnet sich mit Rechtsklick (`ContextMenuTrigger.rightClicked`, unter Linux nötig,
  damit der Panel es überhaupt bekommt); Linksklick zeigt das Fenster (Windows, macOS).
- Linux meldet keine Klicks auf das Symbol, nur das Menü geht.
- **Windows:** Die App macht das Symbol zur Laufzeit als ICO aus `…-klein.png` (`icoAusPng`);
  nativeapi nähme auch PNG. Richtlinien, die `HKCU\…\Run` sperren, führen zu einer Meldung am Schalter;
  die App bleibt dann nur bei offenem Programm im Infobereich.
- **macOS:** Die Apps laufen in der Sandbox und dürfen kein LaunchAgent schreiben. Der
  Schalter zeigt darum den Hinweis und einen Knopf „Anmeldeobjekte öffnen“ (Systemeinstellungen >
  Allgemein > Anmeldeobjekte); die Person fügt die App dort selbst hinzu.
- Beim ersten Start mit `--hintergrund` blitzt das Fenster kurz auf, bis die App es versteckt
  (sauber ginge es nur mit einer kleinen Änderung am Runner jeder App).

## Grenzen

- Es ist keine Push-Nachricht: die Meldung kommt bis zu 15 Minuten später (wie auf Android).
- Meldet sich jemand am Computer ab, ist die App weg; sie startet beim nächsten Anmelden wieder.
- Die App muss angemeldet sein (stille Anmeldung wie im Hintergrund auf Android); sonst
  protokolliert die Abfrage „nicht angemeldet“ und tut nichts.
- Nicht auf Rosenweg-Stationen (gemeinsame Rechner) und nicht auf geteilten Telefonen.
