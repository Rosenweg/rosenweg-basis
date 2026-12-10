# Darstellung: Thema, Sprache, Schrift, Hülle

Entscheid Stefan 10.12.2026: Thema, Sprache, Schriftgrösse und ein Platz für eine
App-Sperre gehören in die Basis, damit keine App den `RosenwegRahmen` kopieren muss
(erster Fall: der Messenger, `lib/seiten/rahmen.dart`). Seit 0.16.0, Code in
`lib/src/oberflaeche/darstellung.dart` und `lib/src/oberflaeche/rahmen.dart`.

Alles ist **optional**. Ohne Angabe bleibt jede App wie bisher: hell/dunkel nach dem
System, Deutsch (de-CH) auch in Flutters eigenen Texten, Schrift wie das System.

## Schnittstelle

```dart
final darstellung = ValueNotifier(const RosenwegDarstellung());

void main() => rosenwegStarten(
      app,
      (sitzung) => Start(sitzung: sitzung),
      darstellung: darstellung,                          // Thema, Sprache, Schrift
      huelle: (sitzung, context, kind) => Sperre(child: kind), // ueber allem
      vorbereiten: (sitzung) async => darstellung.value = await gespeicherte(),
    );

// in den Einstellungen der App, wirkt sofort:
darstellung.value = darstellung.value.mit(themaModus: ThemeMode.dark, schwarz: true, schriftFaktor: 1.15);
```

| Teil | Wirkung | Standard |
|---|---|---|
| `RosenwegDarstellung.themaModus` | `ThemeMode` (System, hell, dunkel) | `ThemeMode.system` |
| `.schwarz` | dunkles Thema auf schwarzem Grund (OLED, `rosenwegSchwarz`), Gruppenfarben bleiben | `false` |
| `.sprache` | `Locale` der App; `null` (`wieDasGeraet()`) = wie das Gerät | `de-CH` |
| `.sprachen` | `supportedLocales` | `de-CH`, `de` |
| `.uebersetzungen` | `localizationsDelegates` (eigene Texte der App dazu) | `GlobalMaterialLocalizations.delegates` |
| `.spracheWaehlen` | `localeResolutionCallback`, wenn `sprache` null ist | – |
| `.schriftFaktor` | mal die Schriftgrösse des Systems (`RosenwegSchriftFaktor`, nichtlineare Grössen bleiben) | `1` |
| `darstellung:` | ein `ValueListenable<RosenwegDarstellung>`; jede Änderung baut nur die MaterialApp neu, Seiten und Zustand bleiben | `RosenwegDarstellung.standard` |
| `huelle:` | legt sich um die ganze App, über alle Seiten und Dialoge (z. B. Sperrschirm); hat Thema, Sprache und Schrift der App, aber keinen Navigator | – |
| `vorbereiten:` | läuft vor dem ersten Bild (nach dem Fehlerfang, vor dem Start der Anmeldung): gespeicherte Werte laden, kein Aufblitzen, eine Sperre liegt schon beim ersten Bild | – |

`RosenwegRahmen` hat `darstellung:` und `huelle:` ebenso (dort `TransitionBuilder`).

Reihenfolge im `builder` der MaterialApp, von innen nach aussen: Seiten → Leiste
„Neue Fassung“ → `huelle` → Schriftfaktor.

## Was bei der App bleibt

- **Speichern** der Werte und die **Einstellungsseite** dazu (eigener Abschnitt auf
  der Einstellungsseite, docs/ueber-und-einstellungen.md). Die Basis kennt keine
  Speicher-Schlüssel und keine Auswahllisten.
- Die **Sperre** selbst (PIN, Fingerabdruck, Zeit im Hintergrund): die Basis gibt nur
  den Platz.
- Eigene Übersetzungen (`uebersetzungen:` ergänzen).
