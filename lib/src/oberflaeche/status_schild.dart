// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import 'farben.dart';

/// Bedeutung einer Statusmarke, wie `.marke m-gut/m-warn/m-schlecht/m-info/m-grau`
/// auf den Web-Seiten. Die Farben kommen aus dem App-Theme, nicht aus dem Web.
enum StatusArt {
  gut,
  warn,
  schlecht,
  info,
  grau;

  /// Farbe der Marke im aktuellen Theme.
  Color farbe(ColorScheme f) => switch (this) {
        StatusArt.gut => RosenwegFarben.gut,
        StatusArt.warn => RosenwegFarben.warnung,
        StatusArt.schlecht => f.error,
        StatusArt.info => f.primary,
        StatusArt.grau => f.onSurfaceVariant,
      };
}

/// Statusmarke (Pille): Text in Farbe auf leicht getoentem Grund.
///
/// Ersetzt die fuenffach kopierte `StatusSchild` der Apps. Die App legt nur
/// fest, welche [StatusArt] ihr Status hat:
///
/// ```dart
/// StatusSchild(status.text, art: status.art)
/// // oder mit eigener Farbe, wenn die App schon eine hat:
/// StatusSchild(status.text, farbe: status.farbe(Theme.of(context).colorScheme))
/// ```
class StatusSchild extends StatelessWidget {
  const StatusSchild(this.text, {super.key, this.art = StatusArt.grau, this.farbe});
  final String text;
  final StatusArt art;

  /// Ueberschreibt die Farbe der [art].
  final Color? farbe;

  @override
  Widget build(BuildContext context) {
    final c = farbe ?? art.farbe(Theme.of(context).colorScheme);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.1),
        border: Border.all(color: c.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(text, style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}
