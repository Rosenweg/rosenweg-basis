// SPDX-License-Identifier: GPL-3.0-or-later
/// „Über“ als eigene Seite, gleich in allen Apps: Logo (in der
/// Gruppenfarbe, wenn die Sitzung bekannt ist), Name, Fassung, Updates,
/// Lizenz (GPL) mit den Lizenzen der Pakete und der Quelltext.
/// Siehe docs/ueber-und-einstellungen.md.
library;

import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../aktualisierung.dart';
import '../konfig.dart';
import '../sitzung.dart';
import 'aktualisierung_leiste.dart';
import 'bausteine.dart';
import 'einstellungen.dart';

/// Oeffnet „Über“ als Seite. Die Signatur ist dieselbe wie vor 0.13.0
/// (damals ein Dialog); [sitzung] ist neu und optional: mit ihr steht das
/// Logo in der Gruppenfarbe der angemeldeten Person.
Future<void> zeigeUeber(BuildContext context, RosenwegApp app, {RosenwegSitzung? sitzung}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RosenwegUeberSeite(app: app, sitzung: sitzung)));

/// Text zur Lizenz, auch fuer Flutters Lizenzseite.
const ueberLizenz = 'Rosenweg 4303 · GNU General Public License, Version 3 oder später (GPL-3.0-or-later).';

class RosenwegUeberSeite extends StatefulWidget {
  const RosenwegUeberSeite({super.key, required this.app, this.sitzung, this.aktualisierung});
  final RosenwegApp app;
  final RosenwegSitzung? sitzung;

  /// Standard: [RosenwegAktualisierung.zuletzt].
  final RosenwegAktualisierung? aktualisierung;

  @override
  State<RosenwegUeberSeite> createState() => _RosenwegUeberSeiteState();
}

class _RosenwegUeberSeiteState extends State<RosenwegUeberSeite> {
  String? _fassung;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    try {
      final i = await PackageInfo.fromPlatform();
      if (mounted) setState(() => _fassung = '${i.version} (${i.buildNumber})');
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final s = widget.sitzung;
    final t = Theme.of(context).textTheme;
    final f = Theme.of(context).colorScheme;
    const abstand = SizedBox(height: 16);
    final logo = s != null ? FarbLogo(sitzung: s, groesse: 96, semanticLabel: app.name) : RosenwegLogo(app, groesse: 96);
    return Scaffold(
      appBar: AppBar(title: Text('Über ${app.name}')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            // Kopf: Logo, Name, Fassung, Beschreibung
            Card(
              child: Column(children: [
                Container(height: 6, color: f.primary),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                  child: Column(children: [
                    ClipRRect(borderRadius: BorderRadius.circular(22), child: SizedBox(width: 96, height: 96, child: logo)),
                    const SizedBox(height: 16),
                    Text(app.name, style: t.headlineSmall, textAlign: TextAlign.center),
                    if (_fassung != null) ...[
                      const SizedBox(height: 4),
                      Text('Fassung $_fassung', key: const Key('ueber-fassung'),
                          style: t.bodyMedium?.copyWith(color: f.onSurfaceVariant)),
                    ],
                    const SizedBox(height: 12),
                    Text(app.beschreibung, style: t.bodyLarge, textAlign: TextAlign.center),
                  ]),
                ),
              ]),
            ),
            abstand,
            AktualisierungKarte(aktualisierung: widget.aktualisierung),
            abstand,
            EinstellungsAbschnitt(
              titel: 'Lizenz',
              symbol: Icons.gavel_outlined,
              zeilen: [
                Text(ueberLizenz, style: t.bodyMedium),
                const SizedBox(height: 8),
                Text(
                  'Dieses Programm ist freie Software: Sie dürfen es weitergeben und verändern, '
                  'unter den Bedingungen der GPL, Version 3 oder später. Es kommt ohne jede Gewährleistung.',
                  style: t.bodySmall?.copyWith(color: f.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                if (app.quelle != null)
                  EinstellungsLink(
                    key: const Key('ueber-quelltext'),
                    symbol: Icons.code,
                    titel: 'Quelltext',
                    untertitel: app.quelle,
                    adresse: Uri.parse(app.quelle!),
                  ),
                EinstellungsLink(
                  key: const Key('ueber-lizenzen'),
                  symbol: Icons.description_outlined,
                  titel: 'Lizenzen der verwendeten Pakete',
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: app.name,
                    applicationVersion: _fassung,
                    applicationIcon: Padding(padding: const EdgeInsets.all(8), child: RosenwegLogo(app, groesse: 56)),
                    applicationLegalese: ueberLizenz,
                  ),
                ),
              ],
            ),
          ]),
        ),
      ),
    );
  }
}
