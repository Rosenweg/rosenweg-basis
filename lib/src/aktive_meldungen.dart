// SPDX-License-Identifier: GPL-3.0-or-later
/// Benachrichtigungen, die still verschwinden, sobald ihr Vorgang nicht mehr
/// gilt (Entscheid Stefan 27.12.2026: ohne Ton, ohne „erledigt“; in der App
/// bleibt der Vorgang sichtbar).
///
/// ```dart
/// final m = k.meldungen('zugewiesen');
/// final liste = await api.bearbeiten('aktiv');        // scheitert sie: nichts abraeumen
/// await m.abgleichen([for (final x in liste) if (x.mir) 'zugewiesen-${x.id}']);
/// await m.zeigen(schluessel: 'zugewiesen-41', titel: …, text: …);
/// ```
///
/// [abgleichen] nur mit der **vollstaendigen Antwort** des Servers rufen. Ein
/// Fehler, eine gekuerzte Liste oder eine Zeitueberschreitung ist keine
/// Erledigung.
///
/// | Plattform | entfernt | wann |
/// |---|---|---|
/// | Android | ja | nach dem Push des Servers, sonst bei der Abfrage (etwa 15 min); nicht nach „Beenden erzwingen“ |
/// | iOS | ja | bei der naechsten Abfrage – wann, entscheidet iOS; nach dem Wegwischen der App erst beim Oeffnen |
/// | macOS, Linux | ja | nur solange die App laeuft |
/// | Windows | **nur als MSIX installiert** – sonst laesst das Plugin es nicht zu | nur solange die App laeuft |
library;

import 'benachrichtigung.dart';
import 'speicher.dart';

class AktiveMeldungen {
  AktiveMeldungen(this.speicher, this.bereich);

  final AppSpeicher speicher;

  /// Gruppe, die zusammen abgeglichen wird (eine Liste des Servers).
  final String bereich;

  String get _k => 'aktive-meldungen:$bereich';

  Future<Set<String>> _gemerkt() async {
    final v = await speicher.lesen(_k);
    return {for (final x in v is List ? v : const []) '$x'};
  }

  /// Zeigen und merken. Die Nummer ist [Benachrichtigung.idFuer]\([schluessel]\);
  /// gleicher [schluessel] ersetzt die fruehere.
  Future<void> zeigen({
    required String schluessel,
    required String titel,
    required String text,
    String? ziel,
    String? kanal,
  }) async {
    // Zuerst merken: bricht das System danach ab, bleibt keine Meldung ohne Merker stehen
    final g = await _gemerkt();
    if (g.add(schluessel)) await speicher.schreiben(_k, g.toList());
    await Benachrichtigung.zeigen(id: Benachrichtigung.idFuer(schluessel), titel: titel, text: text, ziel: ziel, kanal: kanal);
  }

  /// Entfernt alles Gezeigte dieses Bereichs, das nicht in [gueltig] steht.
  Future<void> abgleichen(Iterable<String> gueltig) async {
    final g = await _gemerkt();
    final weg = g.difference(gueltig.toSet());
    if (weg.isEmpty) return;
    for (final s in weg) {
      await Benachrichtigung.entfernen(Benachrichtigung.idFuer(s));
    }
    final bleibt = g.difference(weg);
    await speicher.schreiben(_k, bleibt.isEmpty ? null : bleibt.toList());
  }
}
