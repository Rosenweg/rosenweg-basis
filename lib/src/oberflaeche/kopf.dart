// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/material.dart';

import '../sitzung.dart';
import 'bausteine.dart';

/// Kopf der Desktop-Ansicht: Logo ([FarbLogo]), App-Name, optional
/// Untertitel, Platz fuer Aktionen und rechts das Konto (Name, "Über",
/// "Abmelden"). Wie die Kopfzeile der Webseiten, aber **ohne** die Menues
/// und Querlinks von `nav.js` - keine Sprunge zu anderen Apps oder Seiten.
///
/// Wird von [RosenwegGeruest] ab 840 px benutzt, wenn `sitzung` gesetzt ist;
/// auf dem Handy bleibt die AppBar. Auch einzeln als `Scaffold.appBar` nutzbar.
class RosenwegKopf extends StatelessWidget implements PreferredSizeWidget {
  const RosenwegKopf({super.key, required this.sitzung, this.titel, this.untertitel, this.aktionen = const []});
  final RosenwegSitzung sitzung;

  /// Standard: der App-Name.
  final Widget? titel;
  final String? untertitel;
  final List<Widget> aktionen;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final f = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Material(
      color: f.surface,
      child: Container(
        height: preferredSize.height + MediaQuery.paddingOf(context).top,
        padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top, 8, 0),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: f.outlineVariant))),
        child: Row(children: [
          FarbLogo(sitzung: sitzung, klein: true, groesse: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              DefaultTextStyle(
                style: t.titleLarge!.copyWith(color: f.onSurface),
                overflow: TextOverflow.ellipsis,
                child: titel ?? Text(sitzung.app.name),
              ),
              if (untertitel != null) Text(untertitel!, style: t.bodySmall?.copyWith(color: f.onSurfaceVariant), overflow: TextOverflow.ellipsis),
            ]),
          ),
          ...aktionen,
          KontoMenue(sitzung: sitzung),
        ]),
      ),
    );
  }
}

/// Konto rechts im Kopf: Name der angemeldeten Person, Menue mit "Über …" und
/// "Abmelden" (nicht am geteilten Telefon).
class KontoMenue extends StatelessWidget {
  const KontoMenue({super.key, required this.sitzung});
  final RosenwegSitzung sitzung;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: sitzung,
        builder: (context, _) {
          final name = sitzung.name;
          return PopupMenuButton<String>(
            tooltip: 'Konto',
            onSelected: (v) {
              if (v == 'ueber') zeigeUeber(context, sitzung.app);
              if (v == 'abmelden') sitzung.abmelden();
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'ueber', child: Text('Über ${sitzung.app.name}')),
              if (!sitzung.geteiltesTelefon) const PopupMenuItem(value: 'abmelden', child: Text('Abmelden')),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.account_circle_outlined),
                if (name != null && name.isNotEmpty) ...[const SizedBox(width: 8), ConstrainedBox(constraints: const BoxConstraints(maxWidth: 200), child: Text(name, overflow: TextOverflow.ellipsis))],
                const Icon(Icons.arrow_drop_down),
              ]),
            ),
          );
        },
      );
}
