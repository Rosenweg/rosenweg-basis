# Bausteine für den Desktop: Export, Druck, Mehrfachauswahl, Anträge

Die Web-Seiten können Listen nach Excel exportieren, drucken und Anträge
stellen. Diese Bausteine tragen das in die Apps – auf Handy **und** Computer
gleich. Die Apps schreiben nur noch die Spalten bzw. die Felder; Speichern,
Drucken, Suchen und Status kommen aus der Basis. Alle Beispiele laufen in der
[Beispiel-App](../README.md#beispiel-app) (Seiten „Liste“ und „Antrag“).

| Baustein | Was | Wo |
|---|---|---|
| CSV-Export | Tabelle als CSV für Excel speichern | `tabelle.dart`, `ExportMenue`, `csvSpeichern` |
| PDF und Druck | Tabelle als PDF ansehen, drucken, speichern | `pdf_tabelle.dart`, `tabelleDrucken`, `PdfVorschauSeite` |
| Mehrfachauswahl mit Suche | Mehrere Einträge aus langer Liste wählen | `MehrfachAuswahlFeld`, `mehrfachAuswahlSuchen` |
| Antrag mit Statusliste | Formular für einen Antrag + eigene Anträge mit Status | `AntragBereich` |

## CSV-Export

```dart
final spalten = [
  TabellenSpalte<Reklamation>('Nr.', (r) => '${r.id}', rechts: true),
  TabellenSpalte<Reklamation>('Meldung', (r) => r.titel, breite: 3),
];

// in der AppBar oder über der Liste
ExportMenue<Reklamation>(
  titel: 'Meldungen', dateiname: 'meldungen', spalten: spalten,
  eintraege: () => steuerung.eintraege, // erst beim Antippen gelesen: gilt die aktuelle Suche/der Filter
)
```

Eine `RosenwegListe` hat ihre Spalten schon: `tabellenSpaltenAus(listenSpalten)`
übernimmt die mit `text:` (Spalten mit eigenem Widget fallen weg).

Die Datei ist, was Excel in der Schweiz erwartet:

- **UTF-8 mit BOM**, damit Umlaute stimmen;
- **Semikolon** als Trenner, Zeilenende CRLF;
- Zellen mit `;`, `"` oder Zeilenumbruch stehen in Anführungszeichen (`"` wird `""`);
- **Formelschutz**: Text, der mit `=`, `@`, `+` oder `-` beginnt (ausser Zahlen wie
  `-12.50`), bekommt ein `'` davor, damit Excel eine eingegebene Zeile nicht als
  Formel rechnet. Abschalten: `formelSchutz: false` (`csvZelle`, `csvText`, `tabelleAlsCsv`).

Gespeichert wird wie sonst überall mit `dateiSpeichern`: „Speichern unter“ am
Computer, Teilen-Menü am Telefon. Reiner Text-Teil ohne Oberfläche:
`tabelleAlsCsv(spalten, eintraege)` → Bytes; `csvText(kopf, zeilen)` → Text.

`vorher:` läuft vor dem Export (z. B. der Eintrag ins Protokoll, den die API
vor einem Personen-Export verlangt). Wirft es, wird nichts gespeichert und die
Meldung erscheint.

## PDF und Druck

`ExportMenue` bietet auch „Als PDF drucken oder speichern“. Das baut
`tabelleAlsPdf` (A4, quer ab fünf Spalten, Titel, Untertitel, Kopfzeile der
Tabelle auf jeder Seite, Fuss mit Datum und „Seite x von y“) und zeigt es in
`PdfVorschauSeite` mit **Drucken** (Systemdialog; an den Stationen direkt auf
den Hausdrucker), **Speichern** und **Teilen**.

```dart
final pdf = await tabelleAlsPdf(titel: 'Meldungen', untertitel: 'offen', spalten: spalten, eintraege: liste);
await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PdfVorschauSeite(titel: 'Meldungen', datei: pdf)));
await druckePdf(context, pdf); // oder gleich drucken
```

- Die eingebauten PDF-Schriften kennen nur Latin-1. `pdfText` ersetzt
  typografische Zeichen („ “ – … €), alles andere Unbekannte wird `?`.
- Vorbild war `rosenweg-vollmachten` (`pdfDrucken`, `PdfDruckSeite`). Die
  Namen in der Basis sind absichtlich andere (`druckePdf`, `PdfVorschauSeite`),
  damit die Vollmachten-App beim Umstieg auf die neue Basis nicht an
  doppelten Namen stolpert; sie kann ihre eigenen später durch die der Basis
  ersetzen. Die Basis zieht dafür `pdf` und `printing` mit (wie Vollmachten).
- `printing` laedt beim Konfigurieren des Linux- und Windows-Baus eine eigene pdfium von
  github.com (CMake `download_project`). Fehlt das Netz kurz, steht nur „Build step for pdfium
  failed“ im Log; `app.yml` wiederholt den Bau deshalb bis zu 3 Mal (seit 0.11.1). Lokal einfach
  `flutter clean` und neu bauen. In den Apps ist dafuer nichts in `windows/CMakeLists.txt` noetig.
- Tests ersetzen den Systemdialog mit `druckenAttrappe` und das Speichern
  mit `speichernAttrappe`.

## Mehrfachauswahl mit Suche

```dart
MehrfachAuswahlFeld<Gruppe>(
  name: 'gruppen', titel: 'Berechtigte Gruppen', pflicht: true,
  optionen: alleGruppen,             // alles in der App: Suche filtert sofort
  // oder: suchen: (q) => api.gruppen(q),   // der Server sucht
  text: (g) => g.name, untertitel: (g) => g.beschreibung, schluessel: (g) => g.id,
  wert: gewaehlt, geaendert: (l) => setState(() => gewaehlt = l),
)
```

- Ein Feld im Formular: die Auswahl steht als Chips (Kreuz entfernt einen),
  Antippen öffnet den Dialog mit Suchfeld, Häkchen, Zähler, **Alle (Treffer)**,
  **Keine**, Übernehmen.
- Die Auswahl bleibt über mehrere Suchen erhalten, auch über ausgeblendete Einträge.
- `hoechstens: n` begrenzt; `pflicht: true` verlangt mindestens einen.
- Ohne Feld: `mehrfachAuswahlSuchen(context, …)` gibt die Auswahl oder `null`
  (abgebrochen) zurück.
- Das Gegenstück für **einen** Eintrag ist `SuchAuswahlFeld`; Mehrfachwahl **in** einer Liste
  (Kästchen vor den Zeilen) macht `RosenwegListe(mehrfachauswahl: true)`.

## Antragsformular mit Statusliste

`AntragBereich<T>`: ab 840 px das Formular links und die eigenen Anträge
rechts, auf dem Handy ein Knopf, der das Formular aufklappt, darunter die Liste.
Jeder Antrag zeigt Titel, Untertitel, Datum und ein farbiges Status-Etikett
(`AntragArt`: `offen`, `genehmigt`, `abgelehnt`, `neutral`); aufgeklappt die
Antwort (`detail`) und – bei offenen Anträgen – „Zurückziehen“ (mit Rückfrage).

Der Baustein kennt **keine App-Logik**. Die App liefert:

| Parameter | Wozu |
|---|---|
| `laden` | die eigenen Anträge holen |
| `anzeige` | aus einem Antrag der App einen `AntragEintrag` (Titel, Status, …) machen |
| `felder` | Felder des Formulars (`TextFeld`, `AuswahlFeld`, `MehrfachAuswahlFeld` …) |
| `senden` | Antrag schicken; wirft bei Fehlern, die Meldung steht am Feld bzw. oben im Formular |
| `nachSenden` | Felder leeren |
| `zurueckziehen` | optional; zieht zurück |

Nach dem Senden lädt die Liste neu. Gedacht für Rosenweg Internet (VLAN,
Umleitung, Reverse-Proxy, Mail-Relay) und Rosenweg Profil (Adress- und
Wohnungsänderung). Das Etikett gibt es auch einzeln: `AntragStatusEtikett`.

## Umstellen der Apps

Die Apps stellen erst nach dem Merge und dem Tag der Basis um: `ref:` in der
`pubspec.yaml` auf das neue Tag, danach die eigenen CSV-Bauer (Personen:
`personenCsv`) und den Vollmachten-Druck durch diese Bausteine ersetzen.
