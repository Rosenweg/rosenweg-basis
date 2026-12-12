// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import '../netz/fehler.dart';
import '../rechte.dart';
import 'rechte_bausteine.dart';

/// Antwort von [frageHeikel]: bestaetigt, mit Begruendung (falls verlangt).
class HeikleBestaetigung {
  const HeikleBestaetigung({this.grund});
  final String? grund;
}

/// Rueckfrage vor einer heiklen Aktion (Loeschen, Wiederherstellen,
/// Freigeben): Zusammenfassung, die **Folgen** als Liste und auf Wunsch eine
/// Begruendung. Ersetzt das `confirm(...)` der Web-Seiten. null = abgebrochen.
///
/// [folgen] sind kurze Saetze ("Die Daten dieser VM werden ueberschrieben.").
/// Mit [grundLabel] erscheint ein Textfeld; mit [grundPflicht] ist "Ja" erst
/// mit Text frei.
Future<HeikleBestaetigung?> frageHeikel(
  BuildContext context, {
  required String titel,
  required String zusammenfassung,
  List<String> folgen = const [],
  String? grundLabel,
  bool grundPflicht = false,
  String ja = 'Bestätigen',
  bool gefaehrlich = true,
}) =>
    showDialog<HeikleBestaetigung>(
      context: context,
      builder: (c) => _HeikelDialog(
        titel: titel,
        zusammenfassung: zusammenfassung,
        folgen: folgen,
        grundLabel: grundLabel,
        grundPflicht: grundPflicht,
        ja: ja,
        gefaehrlich: gefaehrlich,
      ),
    );

class _HeikelDialog extends StatefulWidget {
  const _HeikelDialog({
    required this.titel,
    required this.zusammenfassung,
    required this.folgen,
    required this.grundLabel,
    required this.grundPflicht,
    required this.ja,
    required this.gefaehrlich,
  });
  final String titel, zusammenfassung, ja;
  final List<String> folgen;
  final String? grundLabel;
  final bool grundPflicht, gefaehrlich;

  @override
  State<_HeikelDialog> createState() => _HeikelDialogState();
}

class _HeikelDialogState extends State<_HeikelDialog> {
  final _grund = TextEditingController();

  @override
  void dispose() {
    _grund.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final frei = !widget.grundPflicht || _grund.text.trim().isNotEmpty;
    return AlertDialog(
      title: Text(widget.titel),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.zusammenfassung, style: t.bodyLarge),
          if (widget.folgen.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: f.surfaceContainerHigh, borderRadius: BorderRadius.circular(8)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Folgen', style: t.labelLarge),
                const SizedBox(height: 4),
                for (final s in widget.folgen)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('•  '),
                      Expanded(child: Text(s)),
                    ]),
                  ),
              ]),
            ),
          ],
          if (widget.grundLabel != null) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _grund,
              minLines: 1,
              maxLines: 3,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: widget.grundLabel! + (widget.grundPflicht ? ' *' : '')),
            ),
          ],
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
        FilledButton(
          onPressed: frei
              ? () => Navigator.pop(context, HeikleBestaetigung(grund: widget.grundLabel == null ? null : _grund.text.trim()))
              : null,
          style: widget.gefaehrlich ? FilledButton.styleFrom(backgroundColor: f.error, foregroundColor: f.onError) : null,
          child: Text(widget.ja),
        ),
      ],
    );
  }
}

/// Ausgang von [heikleAktion].
class HeikleAktionErgebnis<T> {
  const HeikleAktionErgebnis._(this.wert, this.abgebrochen, this.wartetAufEmail);

  /// Rueckgabe der Aktion; null, wenn abgebrochen oder noch zu bestaetigen.
  final T? wert;
  final bool abgebrochen;

  /// Die API antwortete 202: die Aktion wartet auf den Link in der E-Mail.
  final bool wartetAufEmail;

  /// Die Aktion ist gelaufen.
  bool get erledigt => !abgebrochen && !wartetAufEmail;
}

/// Heikle Aktion in einem Zug: [frageHeikel], dann [aktion] (mit
/// [mitBestaetigung], falls die API eine frische Anmeldung verlangt). Antwortet
/// die API 202 mit "Bestaetigung per E-Mail" ([BestaetigungPerEmail]), erscheint
/// der Hinweis mit Ablaufzeit ([zeigeEmailBestaetigung]) statt eines Fehlers.
/// Andere Fehler gehen weiter an die App.
///
/// ```dart
/// final r = await heikleAktion(context,
///     titel: 'Sicherung löschen', zusammenfassung: 'Sicherung vom 1.12. löschen?',
///     folgen: ['Sie kann nicht wiederhergestellt werden.'],
///     grundLabel: 'Grund',
///     aktion: (grund) => api.delete('/api/sicherungen/$id?grund=$grund'));
/// if (r.erledigt) neuLaden();
/// ```
Future<HeikleAktionErgebnis<T>> heikleAktion<T>(
  BuildContext context, {
  required String titel,
  required String zusammenfassung,
  required Future<T> Function(String? grund) aktion,
  List<String> folgen = const [],
  String? grundLabel,
  bool grundPflicht = false,
  String ja = 'Bestätigen',
  bool gefaehrlich = true,
  RosenwegRechte? rechte,
}) async {
  final b = await frageHeikel(context,
      titel: titel, zusammenfassung: zusammenfassung, folgen: folgen, grundLabel: grundLabel, grundPflicht: grundPflicht, ja: ja, gefaehrlich: gefaehrlich);
  if (b == null || !context.mounted) return HeikleAktionErgebnis<T>._(null, true, false);
  try {
    final r = await mitBestaetigung<T>(context, () => aktion(b.grund), rechte: rechte);
    return HeikleAktionErgebnis<T>._(r, r == null, false);
  } on BestaetigungPerEmail catch (e) {
    if (context.mounted) await zeigeEmailBestaetigung(context, e);
    return HeikleAktionErgebnis<T>._(null, false, true);
  }
}

/// Band am Fensterkopf: "n Aktionen warten auf deine Bestaetigung" (Web
/// `_offeneBestaetigungen`). Bei 0 unsichtbar. [anzeigen] oeffnet die Liste
/// der App (z. B. ein Dialog); ohne Knopf bleibt es ein reiner Hinweis.
class BestaetigungsBand extends StatelessWidget {
  const BestaetigungsBand({super.key, required this.anzahl, this.anzeigen});
  final int anzahl;
  final VoidCallback? anzeigen;

  @override
  Widget build(BuildContext context) {
    if (anzahl <= 0) return const SizedBox.shrink();
    final f = Theme.of(context).colorScheme;
    return Material(
      color: f.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(children: [
          Icon(Icons.mark_email_unread_outlined, size: 20, color: f.onPrimaryContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              anzahl == 1 ? '1 Aktion wartet auf deine Bestätigung per E-Mail.' : '$anzahl Aktionen warten auf deine Bestätigung per E-Mail.',
              style: TextStyle(color: f.onPrimaryContainer),
            ),
          ),
          if (anzeigen != null) TextButton(onPressed: anzeigen, child: const Text('Anzeigen')),
        ]),
      ),
    );
  }
}
