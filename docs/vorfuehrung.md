# Vorführung ohne Konto

Stand 10.12.2026, seit 0.17.0. Entscheid Stefan 10.12.2026 (zuerst im Messenger, statt eines
Prüfkontos für Google Play): Apps aus Google Play zeigen vor der Anmeldung zwei Knöpfe,
**„Anmelden“** und **„Vorführung ansehen“**. Die Vorführung ist die App mit erfundenen Daten: die
Attrappe der App statt des Servers, keine echten Personen, nichts wird gesendet.

Code: `lib/src/oberflaeche/vorfuehrung.dart`, übernommen aus dem Messenger
(`lib/seiten/vorfuehrung.dart`: `StartOhneAnmeldung`, `Vorfuehrung`).

## Bisher: nur per Build-Schalter

Die Apps aus der Vorlage haben `lib/attrappe.dart` (eine `Transport`-Attrappe der Haupt-API) und in
`main.dart`:

```dart
sitzung: attrappe ? RosenwegSitzung(appAngaben, transport: Attrappe()) : null,
```

mit `const attrappe = bool.fromEnvironment('RW_ATTRAPPE')` in `lib/app.dart`. Die Vorführdaten gibt
es also nur in einem eigenen Build (`--dart-define=RW_ATTRAPPE=1`) für Entwicklung, Tests und
Bildschirmfotos.

## Neu: zur Laufzeit wählbar

```dart
rosenwegStarten(
  appAngaben,
  (sitzung) => Haupt(sitzung: sitzung),
  vorfuehrung: RosenwegVorfuehrung(transport: Attrappe.new, text: 'Beispiel-Listen mit erfundenen Personen'),
);
```

Die Zeile `sitzung: attrappe ? … : null` fällt dann weg:

| Build | Verhalten |
|---|---|
| Play (`ROSENWEG_PLAY=true`) | Startseite `RosenwegStartOhneAnmeldung` mit „Anmelden“ und „Vorführung ansehen“ |
| `RW_ATTRAPPE=1` | gleich die Vorführung, wie bisher (der Schalter heisst jetzt in der Basis `rosenwegAttrappeSchalter`) |
| sonst (APK, Desktop, Web) | unverändert: gleich der Anmeldeschirm. Mit `immer: true` auch hier die Startseite |

„Vorführung ansehen“ öffnet `RosenwegVorfuehrungSeite`: eine eigene `RosenwegSitzung` mit einer
**neuen** Attrappe (`transport()` je Vorführung), Band „Vorführung“ oben rechts, Inhalt wie
angemeldet (oder `RosenwegVorfuehrung.inhalt`). Abmelden oder Zurück führt zur Startseite.

Schutz: Eine Sitzung mit festem Transport (`festerTransport`) meldet beim Abmelden nur sich selbst ab,
nie die echte Anmeldung des Geräts (vorher hätte sie auf Android commons-rosenweg abgemeldet), und
bekommt nie Push.

Weitere Angaben:

- `vorbereiten: (sitzung) async {…}` – vor dem Start der Vorführungs-Sitzung (z. B. Einstellungen
  nur im Speicher, wie der Messenger mit `AppSpeicher.imSpeicher()`).
- `RosenwegVorfuehrung.laeuft` – `ValueNotifier<bool>`: eine Vorführung ist offen (z. B. keine
  echten Erinnerungen planen).
- Apps mit eigenem Teil ohne Anmeldung (`ohneAnmeldung:`) bauen `VorfuehrungKnopf` selbst ein.

## Was eine App braucht

Eine Attrappe, die die Endpunkte der App mit erfundenen Daten beantwortet, mindestens
`GET /api/auth/me`. Die Vorlage hat sie (`vorlage/lib/attrappe.dart`); Apps aus der Vorlage geben nur
noch `vorfuehrung: RosenwegVorfuehrung(transport: Attrappe.new)` mit.

Der Messenger kann seine eigene Startseite gegen diese tauschen; seine Vorführung braucht zusätzlich
den Messenger-Dienst ohne Server (`messengerAttrappe()`), den er in `inhalt:` selbst anlegt.
