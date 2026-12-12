// SPDX-License-Identifier: GPL-3.0-or-later
/// Vorfuehrung ohne Konto (Entscheid Stefan 10.12.2026, zuerst im Messenger):
/// Apps aus Google Play zeigen vor der Anmeldung „Anmelden“ und „Vorführung
/// ansehen“. Die Vorfuehrung ist die App mit erfundenen Daten (Attrappe der
/// App statt Server, keine echten Personen) – fuer die Pruefung von Google Play
/// und fuer alle ohne Rosenweg-Konto.
///
/// Bisher gab es die Attrappe nur per Build-Schalter (`--dart-define=RW_ATTRAPPE=1`);
/// mit [RosenwegVorfuehrung] ist sie zur Laufzeit waehlbar:
///
/// ```dart
/// rosenwegStarten(
///   appAngaben,
///   (sitzung) => Haupt(sitzung: sitzung),
///   vorfuehrung: RosenwegVorfuehrung(transport: Attrappe.new, text: 'Beispiel-Chats mit erfundenen Personen.'),
/// );
/// ```
///
/// * Play-Build (`ROSENWEG_PLAY`): Startseite mit beiden Knoepfen
///   ([RosenwegStartOhneAnmeldung]), sofern die App kein eigenes `ohneAnmeldung`
///   hat (dort [VorfuehrungKnopf] selbst einbauen).
/// * `--dart-define=RW_ATTRAPPE=1`: wie bisher gleich die Vorfuehrung, ohne Startseite.
/// * Sonst (APK, Desktop, Web): nichts aendert sich, ausser [RosenwegVorfuehrung.immer].
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../aktualisierung.dart' show rosenwegPlayBuild;
import '../konfig.dart';
import '../netz/api.dart';
import '../sitzung.dart';
import 'bausteine.dart';
import 'rechte_bausteine.dart';

/// Build-Schalter wie bisher in den Apps (`lib/app.dart`: `attrappe`).
const bool rosenwegAttrappeSchalter = bool.fromEnvironment('RW_ATTRAPPE');

/// Was eine App fuer die Vorfuehrung mitgibt.
class RosenwegVorfuehrung {
  const RosenwegVorfuehrung({required this.transport, this.inhalt, this.text, this.immer = false, this.vorbereiten});

  /// Erzeugt die Attrappe der App (antwortet wie die Haupt-API), je Vorfuehrung neu.
  final Transport Function() transport;

  /// Inhalt der Vorfuehrung; ohne Angabe derselbe wie angemeldet.
  final Widget Function(RosenwegSitzung sitzung)? inhalt;

  /// Ein Satz unter dem Knopf, z. B. „Beispiel-Chats mit erfundenen Personen.“
  final String? text;

  /// Knopf auch ausserhalb des Play-Builds zeigen.
  final bool immer;

  /// Laeuft vor dem Start der Vorfuehrungs-Sitzung (z. B. Einstellungen nur im Speicher).
  final Future<void> Function(RosenwegSitzung sitzung)? vorbereiten;

  /// Satz unter dem Knopf.
  String get hinweis => 'Ohne Konto: ${text ?? 'Beispieldaten mit erfundenen Personen'}, nichts wird gesendet.';

  /// Erscheint die Startseite mit dem Knopf?
  bool get zeigen => rosenwegPlayBuild || immer;

  /// Eigene Sitzung mit der Attrappe (keine Anmeldung, kein Server).
  RosenwegSitzung sitzung(RosenwegApp app) => RosenwegSitzung(app, transport: transport());

  /// Laeuft gerade irgendwo eine Vorfuehrung? (z. B. keine echten Meldungen planen)
  static final laeuft = ValueNotifier<bool>(false);
}

/// Startseite vor der Anmeldung (Play-Build): „Anmelden“ und „Vorführung ansehen“.
/// Wie der Messenger (`lib/seiten/vorfuehrung.dart`), fuer alle Apps.
class RosenwegStartOhneAnmeldung extends StatelessWidget {
  const RosenwegStartOhneAnmeldung({super.key, required this.sitzung, required this.vorfuehrung, required this.inhalt});
  final RosenwegSitzung sitzung;
  final RosenwegVorfuehrung vorfuehrung;

  /// Inhalt der App (fuer die Vorfuehrung, wenn [RosenwegVorfuehrung.inhalt] fehlt).
  final Widget Function(RosenwegSitzung sitzung) inhalt;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: FarbLogo(sitzung: sitzung, groesse: 96)),
                  const SizedBox(height: 20),
                  Text(sitzung.app.name, textAlign: TextAlign.center, style: t.textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  Text(sitzung.app.beschreibung, textAlign: TextAlign.center, style: t.textTheme.bodyMedium),
                  const SizedBox(height: 28),
                  FilledButton.icon(
                    key: const Key('start-anmelden'),
                    onPressed: () => unawaited(sitzung.anmeldungZeigen()),
                    icon: const Icon(Icons.login),
                    label: const Text('Anmelden'),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Für Bewohnerinnen und Bewohner der Siedlung Rosenweg mit Rosenweg-Konto.',
                    textAlign: TextAlign.center,
                    style: t.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 24),
                  VorfuehrungKnopf(app: sitzung.app, vorfuehrung: vorfuehrung, inhalt: inhalt),
                  const SizedBox(height: 6),
                  Text(vorfuehrung.hinweis, textAlign: TextAlign.center, style: t.textTheme.bodySmall),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Knopf „Vorführung ansehen“ (fuer Apps mit eigenem Teil ohne Anmeldung).
class VorfuehrungKnopf extends StatelessWidget {
  const VorfuehrungKnopf({super.key, required this.app, required this.vorfuehrung, required this.inhalt});
  final RosenwegApp app;
  final RosenwegVorfuehrung vorfuehrung;
  final Widget Function(RosenwegSitzung sitzung) inhalt;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        key: const Key('start-vorfuehrung'),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => RosenwegVorfuehrungSeite(app: app, vorfuehrung: vorfuehrung, inhalt: inhalt)),
        ),
        icon: const Icon(Icons.play_circle_outline),
        label: const Text('Vorführung ansehen'),
      );
}

/// Die App mit erfundenen Daten: eigene Sitzung mit der Attrappe, ohne Server.
/// Abmelden oder Zurueck fuehrt zur Startseite. Oben rechts das Band „Vorführung“.
class RosenwegVorfuehrungSeite extends StatefulWidget {
  const RosenwegVorfuehrungSeite({super.key, required this.app, required this.vorfuehrung, required this.inhalt});
  final RosenwegApp app;
  final RosenwegVorfuehrung vorfuehrung;
  final Widget Function(RosenwegSitzung sitzung) inhalt;

  @override
  State<RosenwegVorfuehrungSeite> createState() => _RosenwegVorfuehrungSeiteState();
}

class _RosenwegVorfuehrungSeiteState extends State<RosenwegVorfuehrungSeite> {
  late final RosenwegSitzung _sitzung = widget.vorfuehrung.sitzung(widget.app);

  @override
  void initState() {
    super.initState();
    RosenwegVorfuehrung.laeuft.value = true;
    _sitzung.addListener(_pruefen);
    unawaited(_starten());
  }

  Future<void> _starten() async {
    await widget.vorfuehrung.vorbereiten?.call(_sitzung);
    await _sitzung.starten();
  }

  void _pruefen() {
    if ((_sitzung.phase == Phase.abgemeldet || _sitzung.phase == Phase.fehler) && mounted) {
      unawaited(Navigator.of(context).maybePop());
    }
  }

  @override
  void dispose() {
    _sitzung.removeListener(_pruefen);
    RosenwegVorfuehrung.laeuft.value = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _sitzung,
        builder: (context, _) => _sitzung.phase == Phase.bereit
            ? Banner(
                message: 'Vorführung',
                location: BannerLocation.topEnd,
                child: RechteBereich(
                  rechte: _sitzung.rechte,
                  child: Builder(builder: (_) => (widget.vorfuehrung.inhalt ?? widget.inhalt)(_sitzung)),
                ),
              )
            : const Scaffold(body: LadeAnzeige()),
      );
}
