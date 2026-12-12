// SPDX-License-Identifier: GPL-3.0-or-later
// Desktop-Bausteine: Tabelle, Filterleiste, Reiter, Dialog, Kennzahlen,
// Master-Detail. Fenster breiter als 840 px ansehen, dann schmal ziehen.
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

class _Eintrag {
  const _Eintrag(this.nr, this.titel, this.status, {this.betrag = 0});
  final int nr;
  final String titel;
  final String status; // offen | erledigt | abgewiesen
  final double betrag;
}

const _alle = [
  _Eintrag(1, 'Wasserhahn tropft', 'offen', betrag: 120),
  _Eintrag(2, 'Licht im Keller defekt', 'erledigt', betrag: 45.5),
  _Eintrag(3, 'Lift klemmt', 'offen', betrag: 980),
  _Eintrag(4, 'Waschmaschine laut', 'abgewiesen'),
];

StatusArt _art(String s) => switch (s) { 'offen' => StatusArt.warn, 'erledigt' => StatusArt.gut, _ => StatusArt.grau };

class DesktopBeispiel extends StatefulWidget {
  const DesktopBeispiel({super.key});
  @override
  State<DesktopBeispiel> createState() => _DesktopBeispielState();
}

class _DesktopBeispielState extends State<DesktopBeispiel> {
  String _suche = '', _status = 'alle';

  List<_Eintrag> get _sicht =>
      [for (final e in _alle) if ((_status == 'alle' || e.status == _status) && e.titel.toLowerCase().contains(_suche.toLowerCase())) e];

  Future<void> _bearbeiten(_Eintrag e) => zeigeFormularDialog(context,
      titel: 'Meldung ${e.nr}',
      onSpeichern: () async => zeigeMeldung(context, 'Gespeichert (Vorführung)'),
      child: FormularRaster(children: [
        TextFormField(initialValue: e.titel, decoration: const InputDecoration(labelText: 'Titel')),
        TextFormField(initialValue: e.status, decoration: const InputDecoration(labelText: 'Status')),
        RasterZelle(spanne: 2, child: TextFormField(maxLines: 3, decoration: const InputDecoration(labelText: 'Notiz'))),
      ]));

  Future<void> _loeschen(_Eintrag e) async {
    final r = await heikleAktion<void>(context,
        titel: 'Meldung löschen',
        zusammenfassung: '„${e.titel}“ wirklich löschen?',
        folgen: const ['Die Meldung ist danach nicht mehr sichtbar.'],
        grundLabel: 'Grund',
        grundPflicht: true,
        ja: 'Löschen',
        aktion: (grund) async {});
    if (r.erledigt && mounted) zeigeMeldung(context, '„${e.titel}“ gelöscht (Vorführung)');
  }

  Widget _tabelle() => RosenwegTabelle<_Eintrag>(
        eintraege: _sicht,
        spalten: [
          ListenSpalte<_Eintrag>(id: 'nr', titel: 'Nr.', text: (e) => '${e.nr}', breite: 64, sortierbar: true, rechts: true),
          ListenSpalte<_Eintrag>(id: 'titel', titel: 'Meldung', text: (e) => e.titel, flex: 3, sortierbar: true),
          ListenSpalte<_Eintrag>(id: 'status', titel: 'Status', zelle: (c, e) => StatusSchild(e.status, art: _art(e.status)), breite: 120),
          ListenSpalte<_Eintrag>(id: 'betrag', titel: 'Kosten', text: (e) => e.betrag.toStringAsFixed(2), breite: 100, sortierbar: true, rechts: true),
        ],
        summenzeile: {'betrag': _sicht.fold<double>(0, (a, e) => a + e.betrag).toStringAsFixed(2)},
        durchgestrichen: (e) => e.status == 'abgewiesen',
        kachel: (c, e) => ListTile(title: Text(e.titel), subtitle: Text(e.status), trailing: StatusSchild(e.status, art: _art(e.status))),
        antippen: _bearbeiten,
        aktionen: (e) => [TabellenAktion(titel: 'Löschen', symbol: Icons.delete_outline, gefaehrlich: true, aufruf: () => _loeschen(e))],
      );

  @override
  Widget build(BuildContext context) => ReiterBereich(seiten: [
        ReiterSeite(
          reiter: ReiterEintrag(id: 'tabelle', titel: 'Meldungen', zaehler: _alle.where((e) => e.status == 'offen').length),
          seite: (_) => ListView(padding: const EdgeInsets.all(16), children: [
            const WarnKarte(titel: 'Lift klemmt', text: 'Der Lift in Haus 3 steht seit gestern. Techniker ist angefragt.'),
            const SizedBox(height: 12),
            FilterLeiste(
              onSuche: (s) => setState(() => _suche = s),
              auswahlen: [
                FilterAuswahl(
                  label: 'Status',
                  wert: _status,
                  optionen: const {'alle': 'Alle', 'offen': 'Offen', 'erledigt': 'Erledigt', 'abgewiesen': 'Abgewiesen'},
                  onChanged: (v) => setState(() => _status = v),
                ),
              ],
              zaehler: '${_sicht.length} von ${_alle.length}',
            ),
            const SizedBox(height: 12),
            Card(child: _tabelle()),
          ]),
        ),
        ReiterSeite(
          reiter: const ReiterEintrag(id: 'zahlen', titel: 'Kennzahlen'),
          seite: (_) => ListView(padding: const EdgeInsets.all(16), children: const [
            KennzahlRaster(children: [
              KennzahlKarte(titel: 'Offen', wert: '2', symbol: Icons.pending_actions),
              KennzahlKarte(titel: 'Budget', wert: '1145', einheit: 'CHF', anteil: 0.92, warnAb: 0.9, untertitel: 'von 1250 CHF'),
              KennzahlKarte(titel: 'Solar', wert: '4.2', einheit: 'kW', anteil: 0.5),
            ]),
          ]),
        ),
        ReiterSeite(
          reiter: const ReiterEintrag(id: 'md', titel: 'Master-Detail'),
          seite: (_) => RosenwegMasterDetail<_Eintrag>(
            liste: (c, g, waehlen) => ListView(children: [
              for (final e in _alle) ListTile(title: Text(e.titel), selected: e == g, onTap: () => waehlen(e)),
            ]),
            detail: (c, e) => Padding(padding: const EdgeInsets.all(24), child: Text('Meldung ${e.nr}: ${e.titel}', style: Theme.of(c).textTheme.titleLarge)),
            detailTitel: (e) => 'Meldung ${e.nr}',
          ),
        ),
      ]);
}
