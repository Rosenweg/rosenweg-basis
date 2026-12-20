// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../sitzung.dart';
import 'bausteine.dart';
import 'einstellungen.dart';
import 'ueber.dart';

/// Kopf der Desktop-Ansicht: Logo ([FarbLogo]), App-Name, optional
/// Untertitel, Platz fuer Aktionen und rechts das Konto ([KontoMenue]:
/// Name, „Einstellungen“, „Über“, „Abmelden“). Wie die Kopfzeile der Webseiten, aber **ohne** die Menues
/// und Querlinks von `nav.js` - keine Sprunge zu anderen Apps oder Seiten.
///
/// Wird von [RosenwegGeruest] ab 840 px benutzt, wenn `sitzung` gesetzt ist;
/// auf dem Handy bleibt die AppBar. Auch einzeln als `Scaffold.appBar` nutzbar.
class RosenwegKopf extends StatelessWidget implements PreferredSizeWidget {
  const RosenwegKopf({
    super.key,
    required this.sitzung,
    this.titel,
    this.untertitel,
    this.aktionen = const [],
    this.einstellungen,
    this.menue = const [],
  });
  final RosenwegSitzung sitzung;

  /// An [KontoMenue] weitergegeben.
  final EinstellungsBauer? einstellungen;
  final List<KontoMenuePunkt> menue;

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
          KontoMenue(sitzung: sitzung, einstellungen: einstellungen, punkte: menue),
        ]),
      ),
    );
  }
}

/// Ein Menuepunkt der App im [KontoMenue] (zwischen „Einstellungen“ und
/// „Über“), z. B. „Protokoll senden“.
class KontoMenuePunkt {
  const KontoMenuePunkt({required this.titel, this.symbol, required this.aktion});
  final String titel;
  final IconData? symbol;
  final FutureOr<void> Function(BuildContext context) aktion;
}

/// Konto-Menue, gleich in allen Apps (docs/ueber-und-einstellungen.md):
///
/// 1. Name der angemeldeten Person (nur [kompakt], sonst steht er am Knopf)
/// 2. „Einstellungen“ ([zeigeEinstellungen] mit [einstellungen] der App)
/// 3. [punkte] der App
/// 4. „Über …“ ([zeigeUeber])
/// 5. „Abmelden“ mit Rueckfrage – nicht am geteilten Telefon
///
/// Am Desktop rechts im [RosenwegKopf] (Symbol und Name), auf dem Handy
/// [kompakt] in der AppBar (nur das Symbol).
class KontoMenue extends StatelessWidget {
  const KontoMenue({
    super.key,
    required this.sitzung,
    this.einstellungen,
    this.punkte = const [],
    this.kompakt = false,
    this.abmeldenText,
  });
  final RosenwegSitzung sitzung;

  /// Eigene Abschnitte der App fuer die Einstellungsseite.
  final EinstellungsBauer? einstellungen;

  /// Eigene Menuepunkte der App.
  final List<KontoMenuePunkt> punkte;

  /// Nur das Symbol (Handy-AppBar).
  final bool kompakt;

  /// Text der Rueckfrage beim Abmelden; Standard: wie in [AnmeldungKarte].
  final String? abmeldenText;

  static const _einstellungen = -1, _ueber = -2, _abmelden = -3;

  Future<void> _gewaehlt(BuildContext context, int v) async {
    final app = sitzung.app;
    switch (v) {
      case _einstellungen:
        await zeigeEinstellungen(context, app, sitzung: sitzung, abschnitte: einstellungen?.call(context) ?? const []);
      case _ueber:
        await zeigeUeber(context, app, sitzung: sitzung);
      case _abmelden:
        if (await frage(context, 'Abmelden?',
            abmeldenText ?? '${app.name} meldet sich auf diesem Gerät ab. Andere Rosenweg-Apps bleiben angemeldet.',
            ja: 'Abmelden')) {
          await sitzung.abmelden();
        }
      default:
        if (v >= 0 && v < punkte.length && context.mounted) await punkte[v].aktion(context);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: sitzung,
        builder: (context, _) {
          final name = sitzung.name;
          final mitName = name != null && name.isNotEmpty;
          PopupMenuItem<int> punkt(int wert, String text, IconData? symbol, {Key? key}) => PopupMenuItem(
                key: key,
                value: wert,
                child: Row(children: [
                  Icon(symbol ?? Icons.chevron_right, size: 20),
                  const SizedBox(width: 12),
                  Flexible(child: Text(text)),
                ]),
              );
          return PopupMenuButton<int>(
            tooltip: 'Konto',
            onSelected: (v) => _gewaehlt(context, v),
            itemBuilder: (_) => [
              if (kompakt && mitName)
                PopupMenuItem<int>(enabled: false, child: Text(name, style: Theme.of(context).textTheme.titleSmall)),
              punkt(_einstellungen, 'Einstellungen', Icons.settings_outlined, key: const Key('konto-einstellungen')),
              for (final (i, p) in punkte.indexed) punkt(i, p.titel, p.symbol),
              const PopupMenuDivider(),
              punkt(_ueber, 'Über ${sitzung.app.name}', Icons.info_outline, key: const Key('konto-ueber')),
              // Nicht am geteilten Telefon und nicht ueber die Begleit-App (Abmelden dort)
              if (!sitzung.geteiltesTelefon && sitzung.stand.art != AnmeldeArt.begleitApp)
                punkt(_abmelden, 'Abmelden', Icons.logout, key: const Key('konto-abmelden')),
            ],
            child: kompakt
                ? const Padding(padding: EdgeInsets.all(12), child: Icon(Icons.account_circle_outlined))
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.account_circle_outlined),
                      if (mitName) ...[const SizedBox(width: 8), ConstrainedBox(constraints: const BoxConstraints(maxWidth: 200), child: Text(name, overflow: TextOverflow.ellipsis))],
                      const Icon(Icons.arrow_drop_down),
                    ]),
                  ),
          );
        },
      );
}
