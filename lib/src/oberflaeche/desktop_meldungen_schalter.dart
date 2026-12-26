// SPDX-License-Identifier: GPL-3.0-or-later
/// Der Schalter in den Einstellungen: "Meldungen auch bei geschlossener App".
/// Zeigt sich nur dort, wo [DesktopMeldungen] laeuft (Computer, nicht
/// Stationen); sonst nichts.
library;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../desktop_meldungen.dart';
import '../protokoll.dart';
import 'bausteine.dart';

class DesktopMeldungenSchalter extends StatelessWidget {
  const DesktopMeldungenSchalter({super.key, this.dienst, this.titel = 'Meldungen auch bei geschlossener App'});

  /// Standard: [DesktopMeldungen.aktuell].
  final DesktopMeldungen? dienst;
  final String titel;

  @override
  Widget build(BuildContext context) {
    final d = dienst ?? DesktopMeldungen.aktuell;
    if (d == null) return const SizedBox.shrink();
    return ValueListenableBuilder<bool>(
      valueListenable: d.an,
      builder: (context, ein, _) {
        final mac = !d.autostartMoeglich && defaultTargetPlatform == TargetPlatform.macOS;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SwitchListTile(
            key: const Key('desktop-meldungen'),
            contentPadding: EdgeInsets.zero,
            title: Text(titel),
            subtitle: Text(
              d.autostartMoeglich
                  ? 'Die App startet beim Anmelden im Hintergrund und bleibt im Infobereich, auch wenn Sie das Fenster schliessen. '
                      'Alle 15 Minuten fragt sie nach Neuem und meldet es. Ausschalten: Symbol im Infobereich, „Beenden“.'
                  : 'Die App bleibt im Infobereich, auch wenn Sie das Fenster schliessen, und meldet Neues.'
                      '${mac ? ' Damit sie beim Anmelden von selbst startet, füge sie unter Systemeinstellungen > Allgemein > Anmeldeobjekte hinzu.' : ''}',
            ),
            value: ein,
            onChanged: (v) async {
              try {
                await d.setzen(v);
              } on AutostartFehler catch (e) {
                if (context.mounted) zeigeMeldung(context, e.text, fehler: true);
              } catch (e) {
                Protokoll.schreiben('Desktop-Meldungen schalten', e);
                if (context.mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
              }
            },
          ),
          if (mac && ein)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('desktop-meldungen-anmeldeobjekte'),
                onPressed: () => launchUrl(Autostart.anmeldeobjekteUri),
                icon: const Icon(Icons.open_in_new),
                label: const Text('Anmeldeobjekte öffnen'),
              ),
            ),
        ]);
      },
    );
  }
}
