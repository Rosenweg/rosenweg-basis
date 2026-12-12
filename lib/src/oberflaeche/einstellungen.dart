// SPDX-License-Identifier: GPL-3.0-or-later
/// Eine Einstellungsseite je App (Entscheid Stefan 09.12.2026), erreichbar
/// ueber das Konto-Menue → „Einstellungen“ ([KontoMenue], [zeigeEinstellungen]).
///
/// Oben der gemeinsame Rosenweg-Teil, gleich in allen Apps: Anmeldung,
/// Updates, „Am Computer“ (nur wo es [DesktopMeldungen] gibt) und „Über“.
/// Darunter die Abschnitte der App, gebaut aus [EinstellungsAbschnitt],
/// [EinstellungsSchalter], [EinstellungsAuswahl], [EinstellungsLink] und
/// [EinstellungsWert], damit alle Apps gleich aussehen. Aufbau, Reihenfolge
/// und Texte: docs/ueber-und-einstellungen.md.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../aktualisierung.dart';
import '../desktop_meldungen.dart';
import '../konfig.dart';
import '../protokoll.dart';
import '../sitzung.dart';
import 'aktualisierung_leiste.dart';
import 'anmeldeschirm.dart' show AnmeldungKarte;
import 'bausteine.dart';
import 'desktop_meldungen_schalter.dart';
import 'ueber.dart';

/// Baut die Abschnitte der App fuer die Einstellungsseite. Wird erst beim
/// Oeffnen aufgerufen, die Werte sind also frisch.
typedef EinstellungsBauer = List<Widget> Function(BuildContext context);

/// Oeffnet die Einstellungsseite der App. [abschnitte]: die eigenen
/// Einstellungen der App (unter dem Rosenweg-Teil). Ohne [sitzung] (vor der
/// Anmeldung) fehlt der Abschnitt „Anmeldung“.
Future<void> zeigeEinstellungen(
  BuildContext context,
  RosenwegApp app, {
  RosenwegSitzung? sitzung,
  List<Widget> abschnitte = const [],
}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => RosenwegEinstellungenSeite(app: app, sitzung: sitzung, abschnitte: abschnitte),
    ));

/// Die Einstellungsseite (eigene Seite mit AppBar „Einstellungen“). Am
/// Desktop mittig, hoechstens 720 px breit.
class RosenwegEinstellungenSeite extends StatelessWidget {
  const RosenwegEinstellungenSeite({
    super.key,
    required this.app,
    this.sitzung,
    this.abschnitte = const [],
    this.aktualisierung,
    this.desktopMeldungen,
  });

  final RosenwegApp app;

  /// Fuer den Abschnitt „Anmeldung“; null = keiner (vor der Anmeldung).
  final RosenwegSitzung? sitzung;

  /// Eigene Abschnitte der App, unter dem Rosenweg-Teil.
  final List<Widget> abschnitte;

  /// Standard: [RosenwegAktualisierung.zuletzt].
  final RosenwegAktualisierung? aktualisierung;

  /// Standard: [DesktopMeldungen.aktuell]; null = kein Abschnitt „Am Computer“.
  final DesktopMeldungen? desktopMeldungen;

  @override
  Widget build(BuildContext context) {
    final s = sitzung;
    final dm = desktopMeldungen ?? DesktopMeldungen.aktuell;
    const abstand = SizedBox(height: 16);
    return Scaffold(
      appBar: AppBar(title: const Text('Einstellungen')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            const EinstellungsUeberschrift('Rosenweg', key: Key('einstellungen-rosenweg')),
            if (s != null) ...[
              AnmeldungKarte(sitzung: s, nachAbmelden: () => Navigator.of(context).maybePop()),
              abstand,
            ],
            AktualisierungKarte(aktualisierung: aktualisierung),
            if (dm != null) ...[
              abstand,
              EinstellungsAbschnitt(
                key: const Key('einstellungen-computer'),
                titel: 'Am Computer',
                symbol: Icons.computer_outlined,
                zeilen: [DesktopMeldungenSchalter(dienst: dm)],
              ),
            ],
            abstand,
            EinstellungsAbschnitt(
              titel: 'Über',
              symbol: Icons.info_outline,
              zeilen: [
                EinstellungsLink(
                  key: const Key('einstellungen-ueber'),
                  titel: 'Über ${app.name}',
                  untertitel: 'Fassung, Lizenz, Quelltext',
                  onTap: () => zeigeUeber(context, app, sitzung: s),
                ),
              ],
            ),
            if (abschnitte.isNotEmpty) ...[
              const SizedBox(height: 24),
              EinstellungsUeberschrift(app.name, key: const Key('einstellungen-app')),
              for (final (i, a) in abschnitte.indexed) ...[if (i > 0) abstand, a],
            ],
          ]),
        ),
      ),
    );
  }
}

/// Zwischentitel der Einstellungsseite („Rosenweg“, App-Name).
class EinstellungsUeberschrift extends StatelessWidget {
  const EinstellungsUeberschrift(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
        child: Text(text,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold)),
      );
}

/// Ein Abschnitt der Einstellungen: Karte ([Abschnitt]) mit Titel, Symbol,
/// optional Erklaersatz und den [zeilen] untereinander.
class EinstellungsAbschnitt extends StatelessWidget {
  const EinstellungsAbschnitt({super.key, required this.titel, this.symbol, this.erklaerung, required this.zeilen, this.aktion});
  final String titel;
  final IconData? symbol;
  final String? erklaerung;
  final List<Widget> zeilen;

  /// Knopf rechts im Titel.
  final Widget? aktion;

  @override
  Widget build(BuildContext context) => Abschnitt(
        titel: titel,
        symbol: symbol,
        erklaerung: erklaerung,
        aktion: aktion,
        kind: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: zeilen),
      );
}

/// Schalter: Titel, Erklaerung, ein/aus. Der Schalter springt gleich um;
/// wirft [onChanged], springt er zurueck und die Meldung kommt unten
/// ([fehlerText]). Aendert sich [wert] von aussen, folgt er.
class EinstellungsSchalter extends StatefulWidget {
  const EinstellungsSchalter({super.key, required this.titel, this.untertitel, this.symbol, required this.wert, required this.onChanged});
  final String titel;
  final String? untertitel;
  final IconData? symbol;
  final bool wert;

  /// null = gesperrt.
  final FutureOr<void> Function(bool wert)? onChanged;

  @override
  State<EinstellungsSchalter> createState() => _EinstellungsSchalterState();
}

class _EinstellungsSchalterState extends State<EinstellungsSchalter> {
  late bool _wert = widget.wert;
  bool _laeuft = false;

  @override
  void didUpdateWidget(EinstellungsSchalter alt) {
    super.didUpdateWidget(alt);
    if (alt.wert != widget.wert) _wert = widget.wert;
  }

  Future<void> _setzen(bool v) async {
    final vorher = _wert;
    setState(() {
      _wert = v;
      _laeuft = true;
    });
    try {
      await widget.onChanged!(v);
    } catch (e) {
      Protokoll.schreiben('Einstellung „${widget.titel}“', e);
      if (mounted) {
        setState(() => _wert = vorher);
        zeigeMeldung(context, fehlerText(e), fehler: true);
      }
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
  }

  @override
  Widget build(BuildContext context) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        secondary: widget.symbol == null ? null : Icon(widget.symbol),
        title: Text(widget.titel),
        subtitle: widget.untertitel == null ? null : Text(widget.untertitel!),
        value: _wert,
        onChanged: widget.onChanged == null || _laeuft ? null : _setzen,
      );
}

/// Auswahl aus wenigen festen Werten: zeigt den gewaehlten, ein Tipp oeffnet
/// die Liste. Fehler wie bei [EinstellungsSchalter].
class EinstellungsAuswahl<T> extends StatefulWidget {
  const EinstellungsAuswahl({
    super.key,
    required this.titel,
    this.untertitel,
    this.symbol,
    required this.wert,
    required this.optionen,
    required this.onChanged,
  });
  final String titel;

  /// Erklaerung unter dem gewaehlten Wert.
  final String? untertitel;
  final IconData? symbol;
  final T wert;

  /// Wert → Text, in der gezeigten Reihenfolge.
  final Map<T, String> optionen;

  /// null = gesperrt.
  final FutureOr<void> Function(T wert)? onChanged;

  @override
  State<EinstellungsAuswahl<T>> createState() => _EinstellungsAuswahlState<T>();
}

class _EinstellungsAuswahlState<T> extends State<EinstellungsAuswahl<T>> {
  late T _wert = widget.wert;
  bool _laeuft = false;

  @override
  void didUpdateWidget(EinstellungsAuswahl<T> alt) {
    super.didUpdateWidget(alt);
    if (alt.wert != widget.wert) _wert = widget.wert;
  }

  Future<void> _waehlen() async {
    final neu = await showDialog<T>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text(widget.titel),
        children: [
          for (final MapEntry(:key, :value) in widget.optionen.entries)
            ListTile(
              title: Text(value),
              leading: Icon(key == _wert ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                  color: key == _wert ? Theme.of(c).colorScheme.primary : null),
              onTap: () => Navigator.pop(c, key),
            ),
        ],
      ),
    );
    if (neu == null || neu == _wert || !mounted) return;
    final vorher = _wert;
    setState(() {
      _wert = neu;
      _laeuft = true;
    });
    try {
      await widget.onChanged!(neu);
    } catch (e) {
      Protokoll.schreiben('Einstellung „${widget.titel}“', e);
      if (mounted) {
        setState(() => _wert = vorher);
        zeigeMeldung(context, fehlerText(e), fehler: true);
      }
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final f = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: widget.symbol == null ? null : Icon(widget.symbol),
      title: Text(widget.titel),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.optionen[_wert] ?? '$_wert', style: t.bodyMedium?.copyWith(color: f.primary)),
        if (widget.untertitel != null) Text(widget.untertitel!),
      ]),
      trailing: const Icon(Icons.arrow_drop_down),
      enabled: widget.onChanged != null && !_laeuft,
      onTap: _waehlen,
    );
  }
}

/// Zeile, die etwas oeffnet: eine Seite der App ([onTap]) oder eine Adresse
/// ([adresse], ausserhalb der App).
class EinstellungsLink extends StatelessWidget {
  const EinstellungsLink({super.key, required this.titel, this.untertitel, this.symbol, this.onTap, this.adresse})
      : assert(onTap != null || adresse != null, 'onTap oder adresse');
  final String titel;
  final String? untertitel;
  final IconData? symbol;
  final VoidCallback? onTap;
  final Uri? adresse;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: symbol == null ? null : Icon(symbol),
        title: Text(titel),
        subtitle: untertitel == null ? null : Text(untertitel!),
        trailing: Icon(adresse != null && onTap == null ? Icons.open_in_new : Icons.chevron_right),
        onTap: onTap ??
            () async {
              try {
                if (!await launchUrl(adresse!, mode: LaunchMode.externalApplication)) throw StateError('nicht geoeffnet');
              } catch (e) {
                Protokoll.schreiben('Adresse oeffnen: $adresse', e);
                if (context.mounted) zeigeMeldung(context, '$adresse liess sich nicht öffnen.', fehler: true);
              }
            },
      );
}

/// Nur anzeigen, nicht aendern: Bezeichnung links, Wert rechts (kopierbar).
class EinstellungsWert extends StatelessWidget {
  const EinstellungsWert({super.key, required this.titel, required this.wert});
  final String titel;
  final String wert;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final f = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 150, child: Text(titel, style: t.bodyMedium?.copyWith(color: f.onSurfaceVariant))),
        Expanded(child: SelectableText(wert, style: t.bodyMedium)),
      ]),
    );
  }
}
