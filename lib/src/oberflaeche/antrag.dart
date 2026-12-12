// SPDX-License-Identifier: GPL-3.0-or-later
/// Antragsformular mit Statusliste: links (Desktop) das Formular fuer einen
/// neuen Antrag, rechts die eigenen Antraege mit Status, auf dem Handy
/// untereinander. Fuer alles nach dem Muster "beantragen – warten –
/// genehmigt/abgelehnt": VLAN beantragen, Umleitung, Mail-Relay, Aenderung
/// der Wohnung.
///
/// Der Baustein kennt **keine App-Logik**: die App liefert die Felder, das
/// Senden, das Laden der Liste und wie ein Eintrag aussieht.
///
/// ```dart
/// AntragBereich<VlanAntrag>(
///   laden: () => api.vlanAntraege(),
///   anzeige: (a) => AntragEintrag(id: a.id, titel: a.name, untertitel: a.grund,
///       status: a.offen ? const AntragStatus.offen() : AntragStatus('Bewilligt', AntragArt.genehmigt),
///       datum: a.gestellt, zurueckziehbar: a.offen),
///   felder: (_) => [TextFeld(name: 'name', titel: 'Name', controller: name, pflicht: true)],
///   senden: () => api.vlanBeantragen(name.text),
///   nachSenden: name.clear,
///   zurueckziehen: (a) => api.vlanZurueck(a.id),
/// )
/// ```
library;

import 'package:material_ui/material_ui.dart';

import 'bausteine.dart';
import 'formular.dart';
import 'geruest.dart';

/// Wie ein Status aussieht.
enum AntragArt {
  /// Wartet auf Entscheid (neutral-bunt).
  offen,

  /// Bewilligt, erledigt, aktiv (gruen).
  genehmigt,

  /// Abgelehnt, fehlgeschlagen (rot).
  abgelehnt,

  /// Zurueckgezogen, abgelaufen (grau).
  neutral,
}

/// Status eines Antrags: Text und Art.
class AntragStatus {
  const AntragStatus(this.text, this.art);
  const AntragStatus.offen([this.text = 'Offen']) : art = AntragArt.offen;
  const AntragStatus.genehmigt([this.text = 'Genehmigt']) : art = AntragArt.genehmigt;
  const AntragStatus.abgelehnt([this.text = 'Abgelehnt']) : art = AntragArt.abgelehnt;
  const AntragStatus.zurueckgezogen([this.text = 'Zurückgezogen']) : art = AntragArt.neutral;
  final String text;
  final AntragArt art;
}

/// Ein Antrag in der Statusliste.
class AntragEintrag {
  const AntragEintrag({
    required this.id,
    required this.titel,
    required this.status,
    this.untertitel,
    this.datum,
    this.detail,
    this.zurueckziehbar = false,
  });

  /// Eindeutig in der Liste.
  final Object id;
  final String titel;
  final String? untertitel;
  final AntragStatus status;
  final DateTime? datum;

  /// Mehr Text; erscheint beim Aufklappen (Antwort der Verwaltung, Grund der Ablehnung).
  final String? detail;

  /// Zeigt "Zurückziehen" (nur mit `zurueckziehen` im Bereich).
  final bool zurueckziehbar;
}

/// Kleines Etikett mit dem Status (Farbe nach [AntragArt]).
class AntragStatusEtikett extends StatelessWidget {
  const AntragStatusEtikett(this.status, {super.key});
  final AntragStatus status;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final (Color grund, Color schrift) = switch (status.art) {
      AntragArt.offen => (s.tertiaryContainer, s.onTertiaryContainer),
      AntragArt.genehmigt => (const Color(0xFFDCEFDC), const Color(0xFF1B5E20)),
      AntragArt.abgelehnt => (s.errorContainer, s.onErrorContainer),
      AntragArt.neutral => (s.surfaceContainerHighest, s.onSurfaceVariant),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: grund, borderRadius: BorderRadius.circular(12)),
      child: Text(status.text, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: schrift)),
    );
  }
}

/// Formular und Statusliste, siehe Bibliotheksbeschreibung.
class AntragBereich<T> extends StatefulWidget {
  const AntragBereich({
    super.key,
    required this.laden,
    required this.anzeige,
    required this.felder,
    required this.senden,
    this.nachSenden,
    this.zurueckziehen,
    this.formularTitel = 'Neuer Antrag',
    this.listenTitel = 'Meine Anträge',
    this.sendenText = 'Antrag senden',
    this.gesendetText = 'Antrag gesendet.',
    this.leerText = 'Noch keine Anträge.',
    this.formularKopf,
  });

  /// Die eigenen Antraege (neueste zuerst, wie die App sie sortiert haben will).
  final Future<List<T>> Function() laden;
  final AntragEintrag Function(T antrag) anzeige;

  /// Felder des Formulars (`TextFeld`, `AuswahlFeld` …).
  final List<Widget> Function(BuildContext context) felder;

  /// Schickt den Antrag; wirft bei Fehlern (wie [RosenwegApi]), die Meldung
  /// erscheint am Feld bzw. oben im Formular.
  final Future<void> Function() senden;

  /// Nach dem Senden: Felder leeren.
  final VoidCallback? nachSenden;

  /// Zieht einen Antrag zurueck (nach Rueckfrage); nur fuer Eintraege mit
  /// [AntragEintrag.zurueckziehbar].
  final Future<void> Function(T antrag)? zurueckziehen;
  final String formularTitel;
  final String listenTitel;
  final String sendenText;
  final String gesendetText;
  final String leerText;

  /// Erklaerung ueber dem Formular.
  final Widget? formularKopf;

  @override
  State<AntragBereich<T>> createState() => AntragBereichState<T>();
}

class AntragBereichState<T> extends State<AntragBereich<T>> {
  List<T>? _antraege;
  Object? _fehler;
  bool _laedt = false;
  bool _formOffen = false;
  int _runde = 0;

  @override
  void initState() {
    super.initState();
    neuLaden();
  }

  /// Liste vom Server neu holen.
  Future<void> neuLaden() async {
    setState(() {
      _laedt = true;
      _fehler = null;
    });
    try {
      final l = await widget.laden();
      if (mounted) setState(() => _antraege = l);
    } catch (e) {
      if (mounted) setState(() => _fehler = e);
    } finally {
      if (mounted) setState(() => _laedt = false);
    }
  }

  Future<void> _gesendet() async {
    widget.nachSenden?.call();
    setState(() {
      _runde++; // Felder neu aufbauen (Pruefzustand weg)
      _formOffen = false;
    });
    await neuLaden();
  }

  Future<void> _zurueck(T a, AntragEintrag e) async {
    if (!await frage(context, 'Antrag zurückziehen?', '„${e.titel}“ wird zurückgezogen.', ja: 'Zurückziehen', gefaehrlich: true)) return;
    if (!mounted) return;
    try {
      await widget.zurueckziehen!(a);
      if (mounted) zeigeMeldung(context, 'Zurückgezogen.');
      await neuLaden();
    } catch (e) {
      if (mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    }
  }

  Widget _formular() => Abschnitt(
        titel: widget.formularTitel,
        symbol: Icons.edit_note,
        kind: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (widget.formularKopf != null) ...[widget.formularKopf!, const SizedBox(height: 12)],
          RosenwegFormular(
            key: ValueKey(_runde),
            scrollen: false,
            fragenBeimVerlassen: false,
            speichernText: widget.sendenText,
            gespeichertText: widget.gesendetText,
            speichern: widget.senden,
            gespeichert: _gesendet,
            felder: widget.felder(context),
          ),
        ]),
      );

  Widget _liste() {
    final l = _antraege;
    final Widget inhalt;
    if (_fehler != null && l == null) {
      inhalt = FehlerAnzeige.aus(_fehler!, nochmals: neuLaden);
    } else if (l == null) {
      inhalt = const Padding(padding: EdgeInsets.all(24), child: LadeAnzeige());
    } else if (l.isEmpty) {
      inhalt = Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(widget.leerText, key: const Key('antrag-leer')));
    } else {
      inhalt = Column(children: [
        for (final a in l) _Zeile(eintrag: widget.anzeige(a), zurueck: widget.zurueckziehen == null ? null : (e) => _zurueck(a, e)),
      ]);
    }
    return Abschnitt(
      titel: widget.listenTitel,
      symbol: Icons.list_alt,
      kind: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(onPressed: _laedt ? null : neuLaden, icon: const Icon(Icons.refresh), label: const Text('Neu laden')),
        ),
        if (_laedt && l != null) const LinearProgressIndicator(minHeight: 2),
        inhalt,
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => RosenwegSpalten(
        linksBreite: 420,
        links: ListView(padding: const EdgeInsets.all(16), children: [_formular()]),
        rechts: ListView(padding: const EdgeInsets.all(16), children: [_liste()]),
        schmal: ListView(padding: const EdgeInsets.all(16), children: [
          if (_formOffen)
            _formular()
          else
            FilledButton.icon(
              key: const Key('antrag-neu'),
              onPressed: () => setState(() => _formOffen = true),
              icon: const Icon(Icons.add),
              label: Text(widget.formularTitel),
            ),
          const SizedBox(height: 16),
          _liste(),
        ]),
      );
}

class _Zeile extends StatelessWidget {
  const _Zeile({required this.eintrag, required this.zurueck});
  final AntragEintrag eintrag;
  final void Function(AntragEintrag)? zurueck;

  @override
  Widget build(BuildContext context) {
    final e = eintrag;
    final d = e.datum;
    final unter = [?e.untertitel, if (d != null) datumText(d)].join(' · ');
    final kannZurueck = zurueck != null && e.zurueckziehbar;
    final hatMehr = (e.detail ?? '').isNotEmpty || kannZurueck;
    final kopf = Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(e.titel, style: Theme.of(context).textTheme.titleSmall),
          if (unter.isNotEmpty) Text(unter, style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
      AntragStatusEtikett(e.status),
    ]);
    if (!hatMehr) {
      return Padding(padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4), child: kopf);
    }
    return ExpansionTile(
      key: ValueKey('antrag-${e.id}'),
      tilePadding: const EdgeInsets.symmetric(horizontal: 4),
      childrenPadding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      title: kopf,
      children: [
        if ((e.detail ?? '').isNotEmpty) Text(e.detail!),
        if (kannZurueck)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(onPressed: () => zurueck!(e), icon: const Icon(Icons.undo), label: const Text('Zurückziehen')),
          ),
      ],
    );
  }
}
