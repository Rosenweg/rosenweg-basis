# „Über“ und „Einstellungen“ – gleich in allen Apps

Entscheid Stefan 09.12.2026: **eine** Einstellungsseite je App, erreichbar über
das Konto-Menü → „Einstellungen“. Die Basis liefert das Gerüst und den
gemeinsamen Rosenweg-Teil oben, die App hängt ihre eigenen Abschnitte darunter.
Alle Apps bekommen die Seite, auch ohne eigene Einstellungen. Beim Umzug darf
**keine Einstellung wegfallen**.

Seit 0.13.0. Bausteine: `lib/src/oberflaeche/einstellungen.dart`,
`lib/src/oberflaeche/ueber.dart`, `KontoMenue` in `lib/src/oberflaeche/kopf.dart`.

## Konto-Menü

`KontoMenue` (im `RosenwegKopf` am Desktop, auf dem Handy rechts in der AppBar
des `RosenwegGeruest`, sobald `sitzung:` gesetzt ist). Reihenfolge:

1. Name der angemeldeten Person (nur Handy, am Desktop steht er am Knopf)
2. **Einstellungen**
3. eigene Punkte der App (`menue:` / `punkte:`), z. B. „Protokoll senden“
4. **Über ‹App-Name›**
5. **Abmelden** mit Rückfrage – nicht am geteilten Telefon (das macht Rosenweg Gerät)

Keine Querlinks zu anderen Apps (docs/desktop-ansicht.md).

## Einstellungsseite

`zeigeEinstellungen(context, app, sitzung: s, abschnitte: [...])` bzw.
`RosenwegEinstellungenSeite`. Titel „Einstellungen“, am Desktop mittig, höchstens
720 px breit. Von oben nach unten:

| Teil | Abschnitt | wann |
|---|---|---|
| **Rosenweg** | Anmeldung (`AnmeldungKarte`: angemeldet als, womit, Abmelden) | mit Sitzung |
| | Updates (`AktualisierungKarte`) | immer; zeigt selbst, wer aktualisiert |
| | Am Computer (`DesktopMeldungenSchalter`: Meldungen bei geschlossener App, Start beim Anmelden) | nur wo `DesktopMeldungen` läuft (Computer, nicht Stationen) |
| | Über (Link auf die Über-Seite) | immer |
| **‹App-Name›** | eigene Abschnitte der App | nur wenn die App welche hat |

Die Gruppenfarbe ist keine Einstellung: sie folgt den Rechten der Person
(docs/gruppenfarbe.md) und zeigt sich im Thema und im Logo.

### Bausteine für die Abschnitte der App

| Baustein | Zweck |
|---|---|
| `EinstellungsAbschnitt(titel:, symbol:, erklaerung:, zeilen: [...])` | Karte wie `Abschnitt`, Zeilen untereinander |
| `EinstellungsSchalter(titel:, untertitel:, wert:, onChanged:)` | ein/aus; springt sofort um, bei einer Ausnahme in `onChanged` zurück mit Meldung |
| `EinstellungsAuswahl<T>(titel:, wert:, optionen: {wert: 'Text'}, onChanged:)` | wenige feste Werte, Liste im Dialog; Fehler wie beim Schalter |
| `EinstellungsLink(titel:, onTap:)` / `(adresse: Uri)` | eigene Seite der App öffnen bzw. Adresse ausserhalb |
| `EinstellungsWert(titel:, wert:)` | nur anzeigen (kopierbar), z. B. Gerätename |
| `EinstellungsUeberschrift` | Zwischentitel (macht die Seite selbst) |

`onChanged` darf `async` sein; `null` sperrt die Zeile (z. B. solange der
Speicher lädt). Farben nur aus dem Thema.

### Texte

- Titel kurz, als Substantiv oder Tätigkeit: „Kurze Einträge“, „Sortierung“, „Ton bei neuen Meldungen“.
- Untertitel ein ganzer Satz, was passiert: „Nur Titel und Datum zeigen.“
- Du-Form, Schweizer Schreibung (ss statt ß), keine Technik („Token“, „Cache“).
- Abschnittstitel als Bereich: „Anzeige“, „Meldungen“, „Gerät“.

## Über-Seite

`zeigeUeber(context, app)` – Signatur wie bis 0.12 (damals ein Dialog), darum
bekommen alle Apps die neue Seite ohne Änderung. Neu optional `sitzung:` für das
Logo in der Gruppenfarbe. Inhalt:

1. Kopf: Logo (in der Gruppenfarbe), App-Name, „Fassung x.y.z (Bau)“ aus
   `PackageInfo`, Beschreibung (`RosenwegApp.beschreibung`)
2. Updates (`AktualisierungKarte`)
3. Lizenz: GPL-3.0-or-later, Hinweis freie Software, „Quelltext“
   (`RosenwegApp.quelle`), „Lizenzen der verwendeten Pakete“ (Flutters Lizenzseite)

## Umzug einer App

Vorher hat jede App ihr eigenes `_Menue` (Anmeldung, Über, Abmelden) in
`aktionen`. Danach:

```dart
RosenwegGeruest(
  titel: Text(app.name),
  logo: FarbLogo(sitzung: sitzung, klein: true),
  sitzung: sitzung,                                   // Kopf am Desktop, Konto-Menü auf dem Handy
  einstellungen: (_) => [MeineEinstellungen(sitzung: sitzung)],   // weglassen, wenn keine
  menue: [KontoMenuePunkt(titel: 'Protokoll senden', symbol: Icons.send, aktion: protokollSenden)],
  ziele: [...],
)
```

- Das eigene `_Menue` aus `aktionen` entfernen (sonst gibt es zwei Menüs).
- Bisherige Einstellungen (eigene Seiten, Schalter in Menüs, Dialoge) als
  Abschnitte in `einstellungen:` übernehmen – **nichts weglassen**. Was eine eigene
  Seite braucht, als `EinstellungsLink(onTap: …)`.
- Aufräumen vor dem Abmelden (z. B. `HintergrundAbfrage.abmelden`) mit
  `sitzung.vorAbmelden(...)` anmelden statt im eigenen Menü.
- Eigener Rückfragetext beim Abmelden: `KontoMenue(abmeldenText: …)` bzw. direkt
  `RosenwegKopf`/`KontoMenue` verwenden.
- Ohne `RosenwegGeruest` (eigene AppBar): `KontoMenue(sitzung: s, kompakt: true, einstellungen: …)` in `actions`.
- Vor der Anmeldung (z. B. Teil ohne Anmeldung): `zeigeEinstellungen(context, app)` ohne Sitzung.

Beispiel: `vorlage/lib/seiten/haupt.dart` (`EinstellungenVorlage`).
