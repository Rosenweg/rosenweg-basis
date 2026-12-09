# Desktop-Ansicht wie die Webseiten

Auf dem Computer (Fenster ab 840 px: Windows, macOS, Linux) sollen die Apps
Aufbau und Bedienung ihrer Webseite haben: Tabellen statt Listen,
Filterleisten, Karten, Dialoge, Reiter. Das **Smartphone behält das
App-Layout**. Die Bausteine schalten selbst nach Breite um
(`Fensterklasse.ausBreite(...).istBreit`, wie `RosenwegGeruest`,
`RosenwegSpalten`, `RosenwegListe`); die App schreibt die Seite einmal.

Regeln:

- **Farben** kommen aus dem App-Theme (`ColorScheme`, `RosenwegFarben`), nie aus den Webseiten.
- **Keine Querlinks**: der Kopf zeigt Logo, App-Name und Konto, keine Menüs zu anderen Apps oder Seiten.
- Texte der Web-Seite für Desktop übernehmen; die Bausteine liefern nur Form und Bedienung.

Die Beispiel-App zeigt alles auf der Seite „Desktop“ (`example/lib/desktop_beispiel.dart`).

| Baustein | Web-Vorbild | Datei |
|---|---|---|
| `RosenwegKopf`, `KontoMenue` (Einstellungen, Über, Abmelden; docs/ueber-und-einstellungen.md), `RosenwegGeruest(sitzung:, untertitel:, band:, einstellungen:, menue:)` | Kopfzeile ohne `nav.js` | `kopf.dart`, `geruest.dart` |
| `BestaetigungsBand` | „n Aktionen warten“ (`authentik-auth.js`) | `heikle_aktion.dart` |
| `RosenwegTabelle`, `TabellenAktion` | `personen.html`, `isp-admin.html` | `tabelle_ansicht.dart` |
| `StatusSchild`, `StatusArt` | `.marke m-gut/…` | `status_schild.dart` |
| `WarnKarte` | `#alerts-bar`, `#notfall-banner` | `warnkarte.dart` |
| `frageHeikel`, `heikleAktion` | `confirm(...)` und 202-Bestätigung per E-Mail | `heikle_aktion.dart` |
| `FilterLeiste`, `FilterAuswahl`, `FilterChipEintrag` | `verwaltung-mail-outbox.html` | `filterleiste.dart` |
| `ReiterLeiste`, `ReiterBereich` | `tab-btn` in `isp-admin.html` | `reiter.dart` |
| `RosenwegFormularDialog`, `zeigeFormularDialog`, `FormularRaster` | Modal in `reklamationen.html` | `dialog_formular.dart` |
| `KennzahlKarte`, `KennzahlRaster`, `AnteilsBalken` | Live-Karten, Budget-Balken | `kennzahl.dart` |
| `RosenwegMasterDetail` | `tv.html`, `salz.html` | `master_detail.dart` |

## Kopf

```dart
RosenwegGeruest(
  titel: const Text('Reparatur'),
  logo: FarbLogo(sitzung: s, klein: true),   // Handy
  sitzung: s,                                // Desktop: RosenwegKopf statt AppBar
  untertitel: 'Schadensmeldungen',
  band: BestaetigungsBand(anzahl: offene, anzeigen: zeigeOffene),
  ziele: [...],
)
```

Ohne `sitzung` bleibt alles wie bisher. Menüs oder Links zu anderen Apps gibt
es im Kopf nicht; `aktionen` sind nur für Aktionen der eigenen Seite.

## Tabelle und Filterleiste

```dart
Column(children: [
  FilterLeiste(
    onSuche: (s) => setState(() => suche = s),
    auswahlen: [FilterAuswahl(label: 'Status', wert: status, optionen: {'alle': 'Alle', 'offen': 'Offen'}, onChanged: (v) => setState(() => status = v))],
    zaehler: '${sicht.length} von ${alle.length}',
    export: ExportMenue<Meldung>(...),
  ),
  Expanded(
    child: RosenwegTabelle<Meldung>(
      eintraege: sicht,
      spalten: [
        ListenSpalte(id: 'nr', titel: 'Nr.', text: (m) => '${m.nr}', breite: 64, sortierbar: true, rechts: true),
        ListenSpalte(id: 'status', titel: 'Status', zelle: (c, m) => StatusSchild(m.text, art: m.art), breite: 120),
      ],
      kachel: (c, m) => ListTile(title: Text(m.titel)),       // Handy
      antippen: bearbeiten,
      aktionen: (m) => [TabellenAktion(titel: 'Löschen', symbol: Icons.delete_outline, gefaehrlich: true, aufruf: () => loeschen(m))],
      durchgestrichen: (m) => m.storniert,
      summenzeile: {'kosten': summe},
    ),
  ),
])
```

`RosenwegTabelle` sortiert selbst (Zahlen als Zahlen, sonst Text ohne
Gross-/Kleinschreibung; eigener Schlüssel über `sortWert`). Für lange Listen
mit seitenweisem Laden bleibt `RosenwegListe`.

## StatusSchild ersetzen

Die Kopien in den Apps (projekte, profil, mailfreigabe, sicherungen,
reparatur) werden durch den Baustein ersetzt. Die App behält ihre
Status-Aufzählung und gibt nur Text und Art weiter:

```dart
StatusSchild(status.text, art: status.art)                 // StatusArt.gut/warn/schlecht/info/grau
StatusSchild(status.text, farbe: status.farbe(scheme))     // oder die bisherige Farbe
```

## Heikle Aktionen

```dart
final r = await heikleAktion<void>(context,
    titel: 'Sicherung löschen',
    zusammenfassung: 'Sicherung vom 1.12. löschen?',
    folgen: ['Sie kann nicht wiederhergestellt werden.'],
    grundLabel: 'Grund', grundPflicht: true, ja: 'Löschen',
    aktion: (grund) => api.delete('/api/sicherungen/$id'));
if (r.erledigt) neuLaden();            // r.wartetAufEmail: Hinweis wurde gezeigt
```

Fordert die API eine frische Anmeldung, läuft `mitBestaetigung`; antwortet
sie 202 (`BestaetigungPerEmail`), erscheint der E-Mail-Hinweis mit Ablaufzeit.

## Dialog, Reiter, Kennzahlen, Master-Detail

```dart
await zeigeFormularDialog(context, titel: 'Meldung bearbeiten',
    formKey: key, onSpeichern: () => api.put(...), onLoeschen: () => api.delete(...),
    child: FormularRaster(children: [feld1, feld2, RasterZelle(spanne: 2, child: notiz)]));

ReiterBereich(seiten: [ReiterSeite(reiter: ReiterEintrag(id: 'a', titel: 'Anträge', zaehler: 3, sichtbar: darf), seite: (_) => ...)])

KennzahlRaster(children: [KennzahlKarte(titel: 'Budget', wert: '95', einheit: '%', anteil: 0.95, warnAb: 0.9)])

RosenwegMasterDetail<Mail>(liste: (c, gewaehlt, waehlen) => ..., detail: (c, m) => ..., detailTitel: (m) => m.betreff)
```

Der Dialog ist höchstens 560 px breit, Titel und Knöpfe bleiben stehen, nur
der Inhalt scrollt; ein Fehler von `onSpeichern` erscheint im Dialog, der
Dialog bleibt offen. Unter 600 px füllt er den Bildschirm. `ReiterBereich`
braucht eine begrenzte Höhe (z. B. in `Expanded`).

## Noch offen (nicht in diesem Stand)

Mehrzeilenfeld „eine pro Zeile“ und dynamische Unterlisten, aufklappbare
Abschnitte/Baum, Zoom im Diagramm (siehe Liste der Paritätsprüfung).
