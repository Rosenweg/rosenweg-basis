// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import 'farben.dart';

/// Anteilsbalken (`h-2 rounded-full`, Budget- und Solaranteil): [anteil] 0-1
/// in der Primaerfarbe auf `surfaceContainerHighest`; ab [warnAb] in der
/// Warnfarbe, ueber 1 (z. B. Budget ueberschritten) rot.
class AnteilsBalken extends StatelessWidget {
  const AnteilsBalken({super.key, required this.anteil, this.warnAb, this.beschriftung, this.hoehe = 8});
  final double anteil;

  /// null = nie Warnfarbe.
  final double? warnAb;

  /// Text fuer Screenreader, z. B. "Budget".
  final String? beschriftung;
  final double hoehe;

  @override
  Widget build(BuildContext context) {
    final f = Theme.of(context).colorScheme;
    final farbe = anteil > 1 ? f.error : (warnAb != null && anteil >= warnAb! ? RosenwegFarben.warnung : f.primary);
    return Semantics(
      label: beschriftung,
      value: '${(anteil * 100).round()} Prozent',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(hoehe),
        child: SizedBox(
          height: hoehe,
          child: Stack(children: [
            Positioned.fill(child: ColoredBox(color: f.surfaceContainerHighest)),
            Positioned.fill(
              child: FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: anteil.clamp(0.0, 1.0), child: ColoredBox(color: farbe)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Kennzahlkarte: Titel, grosser Wert, Einheit, Untertitel, optional
/// Symbol und [AnteilsBalken] (`energie` Live-Karten, `vollmachten stats`).
class KennzahlKarte extends StatelessWidget {
  const KennzahlKarte({
    super.key,
    required this.titel,
    required this.wert,
    this.einheit,
    this.untertitel,
    this.symbol,
    this.anteil,
    this.warnAb,
    this.antippen,
  });
  final String titel;
  final String wert;
  final String? einheit;
  final String? untertitel;
  final IconData? symbol;

  /// Fortschritt 0-1 unter dem Wert.
  final double? anteil;
  final double? warnAb;
  final VoidCallback? antippen;

  @override
  Widget build(BuildContext context) {
    final f = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Card(
      color: f.surfaceContainerLow,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: f.outlineVariant)),
      child: InkWell(
        onTap: antippen,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              if (symbol != null) ...[Icon(symbol, size: 18, color: f.onSurfaceVariant), const SizedBox(width: 6)],
              Expanded(child: Text(titel, style: t.labelLarge?.copyWith(color: f.onSurfaceVariant), overflow: TextOverflow.ellipsis)),
            ]),
            const SizedBox(height: 6),
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Flexible(child: Text(wert, style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis)),
              if (einheit != null) ...[const SizedBox(width: 4), Text(einheit!, style: t.titleSmall?.copyWith(color: f.onSurfaceVariant))],
            ]),
            if (anteil != null) ...[const SizedBox(height: 10), AnteilsBalken(anteil: anteil!, warnAb: warnAb, beschriftung: titel)],
            if (untertitel != null) ...[const SizedBox(height: 6), Text(untertitel!, style: t.bodySmall?.copyWith(color: f.onSurfaceVariant))],
          ]),
        ),
      ),
    );
  }
}

/// Raster fuer Kennzahlkarten: so viele Spalten wie mit [minBreite] passen
/// (Handy: eine oder zwei), alle gleich breit.
class KennzahlRaster extends StatelessWidget {
  const KennzahlRaster({super.key, required this.children, this.minBreite = 220, this.abstand = 12});
  final List<Widget> children;
  final double minBreite;
  final double abstand;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final n = ((c.maxWidth + abstand) / (minBreite + abstand)).floor().clamp(1, children.isEmpty ? 1 : children.length);
        final w = (c.maxWidth - abstand * (n - 1)) / n;
        return Wrap(spacing: abstand, runSpacing: abstand, children: [for (final k in children) SizedBox(width: w, child: k)]);
      });
}
