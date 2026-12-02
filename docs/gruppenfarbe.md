# Gruppenfarbe nach der angemeldeten Person

**Drei feste Stufen in allen Apps** (Entscheid Stefan 02.12.2026): Rot = Grundstufe (normal nutzen, ansehen),
Blau = erweitert (mehr als normal, aber keine Verwaltung: Hauswart, Salz-Gruppen, Ausschuss/Verwaltung der
eigenen STWEG), Gruen = Verwaltung (Technik, Praesident, Admin). Im Code `RosenwegGruppe.bewohner` /
`verwaltung` / `technik`. Jede App ordnet nur ihre echten Rollen zu (`farbGruppen`, `farbRechte`,
`farbRechteTechnik`, `farbPruefer`); gibt es nur zwei echte Stufen, nennt sie nur die zwei passenden Farben,
hat Technik nur den groesseren Umfang (alle STWEGs) und keine Zusatzfunktion, nennt die App nur `verwaltung`: Technik/Praesident/Admin sind dort blau wie Ausschuss/Verwaltung (ab 0.12.1). Ohne Unterschiede bleibt sie rot (kein `farbGruppen`, keine Alias). Das Symbol faerbt die Berechtigungsstufe
*in dieser App*, nicht die Gruppe der Person allgemein.

Entscheid Stefan, 28.11.2026: Die Farbe einer App (Thema, Anmeldeschirm, Logo
in der App, Startsymbol) richtet sich nach der Person, **soweit die App für sie
etwas freischaltet**. Massgebend ist also die freigeschaltete Funktion, nicht die
Gruppe allein.

| Farbe | Wer | Bedingung in der App |
|---|---|---|
| Grün #2E6B4F | Technik, Präsident | `farbGruppen` enthält `technik` und `Rechte.alles`, oder eines der `farbRechteTechnik` (mind. lesen) |
| Blau #1E3A8A | Ausschuss, Verwaltung | `farbGruppen` enthält `verwaltung`, dazu: mit `farbRechte` eines dieser Seitenrechte (mind. lesen), ohne `farbRechte` eine Gruppe `stwegN-`/`meg-ausschuss`, `stwegN-`/`meg-verwaltung` oder `verwaltung` |
| Rot #D62828 | alle anderen | – |

Die höhere Farbe gilt. Nie unter die Mindestfarbe `gruppe`. Quelle sind die
echten Rechte aus `GET /api/auth/me` ([`RosenwegRechte`](../lib/src/rechte.dart)).

## In der App

```dart
const appAngaben = RosenwegApp(
  …
  gruppe: RosenwegGruppe.bewohner,                                     // Mindestfarbe
  farbGruppen: {RosenwegGruppe.verwaltung, RosenwegGruppe.technik},   // wo die App mehr freischaltet
  farbRechte: {'reklamationen'},                                       // optional: Blau nach Seitenrecht
  farbRechteTechnik: {'energie-config'},                               // optional: Grün nach Seitenrecht
);

RosenwegGeruest(logo: FarbLogo(sitzung: sitzung, klein: true), …)     // Logo wechselt live
```

Den Rest macht die Basis ([`GruppenFarbe`](../lib/src/gruppenfarbe.dart),
`sitzung.farbe`):

- **Nach der Anmeldung** lädt sie die Rechte, falls die App das nicht schon
  selbst tut, und setzt die Farbe. Thema (`rosenwegThema(…, gruppe)`),
  Anmeldeschirm und `FarbLogo` folgen live. Das Thema blendet weich über.
- **Abmelden:** zurück auf die Mindestfarbe. Der Anmeldeschirm steht also
  immer in der Standardfarbe der App.
- **Geteilte Telefone:** Nach jedem Personenwechsel laden die Rechte neu, die
  Farbe folgt der Person am Telefon.
- **Kein Flackern:** Die letzte Farbe steht in `speicher.json` (`AppSpeicher`).
  `rosenwegStarten` liest sie vor dem ersten Bild. Bis die Rechte geladen sind,
  bleibt sie stehen.
- **Zuverlässig:** Scheitert das Laden der Rechte (kein Netz, Anmeldung beim
  Start noch nicht fertig, besonders auf Desktop), lädt die Basis nach 2, 5,
  15, 30 und dann alle 60 Sekunden neu, und beim Zurückkehren in den
  Vordergrund (Fenster-Fokus unter Windows) sofort. Rechte, die älter als 5
  Minuten sind, holt sie dann ebenfalls neu (geänderte Berechtigung).
- **Rolle `admin`:** zählt wie Technik/Präsident (`Rechte.verwalter`), so wie
  der Server „darf alles verwalten“ prüft. Seitenrechte bleiben bei `alles`.
- **Eigener Prüfer** (`farbPruefer`, optional): Für Fälle, die `auth/me` nicht
  zeigt. Er liefert die Farbe der Person oder null; es gilt die höhere Farbe
  aus Rechten und Prüfer, sie muss in `farbGruppen` stehen. Wirft er, folgen
  Neuversuche wie oben. `farbNurPruefer: true`: Blau kommt nur vom Prüfer,
  Ausschuss/Verwaltung werden nicht automatisch blau. Beispiel Rosenweg Salz:
  `GET /api/salz/ich` mit `darf_sorten_erfassen` (Hauswart, `SALZ_GRUPPEN`)
  gibt `verwaltung` (blau); Technik/Präsident/Admin sind grün über die Rechte.
- **Startsymbol:** wird bei jeder ermittelten Farbe abgeglichen (0.12.1); die Plattform schaltet nur um, wenn das Symbol nicht schon stimmt.

## Logos und Startsymbole

`assets/logo/erzeugen.sh` der App:

```sh
GRUPPE=bewohner
FARBEN="verwaltung technik"
FARBEN="$FARBEN" sh "$BASIS/werkzeug/logo/app-symbole.sh" . rosenweg-x "Rosenweg X" assets/logo/zeichen/x.svg "$GRUPPE"
python3 "$BASIS/werkzeug/logo/farben-einbauen.py" . --standard "$GRUPPE" --farben $FARBEN
```

Je weitere Farbe entstehen:

- `assets/logo/<app>-<farbe>-512.png` und `-klein.png`. Beide gehören in
  `pubspec.yaml` unter `assets`.
- Android: `ic_launcher_<farbe>` (Mipmaps, adaptive mit eigener Grundfarbe
  `rosenweg_icon_<farbe>`).
- iOS: `Assets.xcassets/AppIcon-<farbe>.appiconset` (eine Grösse, 1024).

`farben-einbauen.py` (läuft beliebig oft):

- **Android:** MAIN/LAUNCHER wandert von `.MainActivity` auf je eine
  `activity-alias` `.SymbolBewohner`, `.SymbolVerwaltung` und `.SymbolTechnik`.
  Nur die Mindestfarbe ist im Manifest eingeschaltet. Zur Laufzeit schaltet
  `Startsymbol.kt` per `PackageManager.setComponentEnabledSetting(…,
  DONT_KILL_APP)` um: zuerst die neue ein, dann die anderen aus.
- **iOS:** `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES` im Xcode-Projekt.
  Zur Laufzeit `setAlternateIconName` (die Mindestfarbe ist das Haupt-Symbol).
- **Desktop** (Linux, macOS, Windows): nur in der App; das Symbol bleibt.

`werkzeug/neue-app.sh --farben "verwaltung technik"` erledigt alles für neue
Apps. Der Standard kommt aus `werkzeug/logo/flutter-apps.txt`, Spalte 6.

### Bekannte Eigenheiten

- **Android-Launcher:** Ein Alias-Wechsel lässt manche Launcher kurz neu laden
  (Symbol verschwindet und kommt in der neuen Farbe wieder). Eine
  **Verknüpfung auf dem Startbildschirm kann dabei verschwinden**, weil sie auf
  die alte Alias zeigte. In der App-Liste bleibt die App immer. Darum schaltet
  die Basis nur bei einem echten Wechsel um, nicht bei jedem Start.
- **iOS:** Das System zeigt bei jedem Symbolwechsel selbst kurz den Hinweis
  „Das Symbol für … wurde geändert“. Das lässt sich nicht abschalten.
- Auf geteilten Telefonen wechselt das Startsymbol mit jeder Person, deren
  Farbe sich unterscheidet.

## Welche App welche Farben vergibt

Stand 28.11.2026 (Liste und Entscheid: Stefan):

| App | Mindestfarbe | farbGruppen | farbRechte |
|---|---|---|---|
| Rosenweg Reparatur | bewohner | verwaltung (Technik nur mehr Umfang) | reklamationen |
| Rosenweg Termine | bewohner | verwaltung | stweg-termine |
| Rosenweg Unterlagen | bewohner | verwaltung | dokumente (abgeleitet: wer irgendwo in der Ablage schreibt) |
| Rosenweg ZEV | bewohner | verwaltung | – (Ausschuss/Verwaltung einer STWEG mit ZEV) |
| Rosenweg Waschküche | bewohner | verwaltung (Technik nur mehr Umfang) | waschküche-admin |
| Rosenweg Energie | bewohner | verwaltung, technik | `energie-stweg`; Grün: `energie-config` |
| Rosenweg Mein Telefon | bewohner | technik | – |
| Rosenweg Salz | bewohner | technik, verwaltung | – (`farbNurPruefer`: Hauswart/`SALZ_GRUPPEN` blau über `/api/salz/ich`) |
| Personen | bewohner | technik (blau: Ausschuss/Verwaltung = Grundstufe der App; gruen: „Sofort loeschen“ nur Technik/Praesident) | – |
| Profil, VM, Wetter, Internet | bewohner | – (immer rot: keine Rollenunterschiede) | |
| Zutritt | technik | – (immer grün) | |
| Mail-Freigabe | verwaltung (Freigeber nach Regel) | technik (Technik/Präsident sehen alle Mails) | – |
| Projekte, Vollmachten | bewohner | verwaltung (Technik nur mehr Umfang) | projekte-bearbeiten / vollmachten |

Kotlin-Apps: gleiche Logik in commons-rosenweg (cloud). Wechseln tut nur
Rosenweg Messenger. Die anderen Fossify-Apps bleiben rot; Gerät, Kiosk und
Karten bleiben grün.
