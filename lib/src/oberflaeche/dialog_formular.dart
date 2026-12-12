// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import 'bausteine.dart';
import 'geruest.dart';

/// Formular im Dialog statt auf einer Vollbildseite (`reklamationen`,
/// `handwerker`, `personen #modal`): hoechstens [breite] (560 px), Titel oben
/// und Knopfleiste unten bleiben stehen, nur der Inhalt scrollt, Esc
/// schliesst. Auf dem Handy (unter 600 px) fuellt er den Bildschirm.
///
/// Meist ueber [zeigeFormularDialog] aufgerufen. Wirft [onSpeichern], bleibt
/// der Dialog offen und zeigt den Fehlersatz ([fehlerText]); sonst schliesst
/// er mit `true`.
class RosenwegFormularDialog extends StatefulWidget {
  const RosenwegFormularDialog({
    super.key,
    required this.titel,
    required this.child,
    this.onSpeichern,
    this.onLoeschen,
    this.speichernText = 'Speichern',
    this.loeschenText = 'Löschen',
    this.abbrechenText = 'Abbrechen',
    this.formKey,
    this.breite = 560,
  });
  final String titel;
  final Widget child;

  /// null = kein Speichern-Knopf (nur Ansicht, "Schliessen").
  final Future<void> Function()? onSpeichern;

  /// Zeigt links unten "Loeschen" (rot); die Rueckfrage macht die App ([frageHeikel]).
  final Future<void> Function()? onLoeschen;
  final String speichernText, loeschenText, abbrechenText;

  /// Wird vor [onSpeichern] mit `validate()` geprueft.
  final GlobalKey<FormState>? formKey;
  final double breite;

  @override
  State<RosenwegFormularDialog> createState() => _RosenwegFormularDialogState();
}

class _RosenwegFormularDialogState extends State<RosenwegFormularDialog> {
  bool _laeuft = false;
  String? _fehler;

  Future<void> _los(Future<void> Function() aktion, {bool pruefen = false}) async {
    if (pruefen && widget.formKey?.currentState?.validate() == false) return;
    setState(() {
      _laeuft = true;
      _fehler = null;
    });
    try {
      await aktion();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _laeuft = false;
          _fehler = fehlerText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final voll = MediaQuery.sizeOf(context).width < Fensterklasse.mittelAb;
    final koerper = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 8, 8),
        child: Row(children: [
          Expanded(child: Text(widget.titel, style: t.titleLarge)),
          IconButton(tooltip: 'Schliessen', onPressed: _laeuft ? null : () => Navigator.pop(context), icon: const Icon(Icons.close)),
        ]),
      ),
      Divider(height: 1, color: f.outlineVariant),
      Flexible(
        child: Scrollbar(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              widget.formKey == null ? widget.child : Form(key: widget.formKey, child: widget.child),
              if (_fehler != null) ...[const SizedBox(height: 12), Hinweis(_fehler!, art: HinweisArt.fehler)],
            ]),
          ),
        ),
      ),
      Divider(height: 1, color: f.outlineVariant),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Row(children: [
          if (widget.onLoeschen != null)
            TextButton(
              onPressed: _laeuft ? null : () => _los(widget.onLoeschen!),
              style: TextButton.styleFrom(foregroundColor: f.error),
              child: Text(widget.loeschenText),
            ),
          const Spacer(),
          TextButton(onPressed: _laeuft ? null : () => Navigator.pop(context), child: Text(widget.onSpeichern == null ? 'Schliessen' : widget.abbrechenText)),
          if (widget.onSpeichern != null) ...[
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _laeuft ? null : () => _los(widget.onSpeichern!, pruefen: true),
              child: _laeuft
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(widget.speichernText),
            ),
          ],
        ]),
      ),
    ]);
    if (voll) return Dialog.fullscreen(child: Scaffold(body: SafeArea(child: koerper)));
    return Dialog(
      backgroundColor: f.surfaceContainerHigh,
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: widget.breite, maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        child: koerper,
      ),
    );
  }
}

/// Zeigt einen [RosenwegFormularDialog]. true = gespeichert bzw. geloescht,
/// null = abgebrochen.
///
/// ```dart
/// final ok = await zeigeFormularDialog(context,
///   titel: 'Meldung bearbeiten',
///   child: FormularRaster(children: [RasterZelle(child: TextField(...)), ...]),
///   onSpeichern: () => api.put('/api/reklamationen/$id', daten));
/// if (ok == true) neuLaden();
/// ```
Future<bool?> zeigeFormularDialog(
  BuildContext context, {
  required String titel,
  required Widget child,
  Future<void> Function()? onSpeichern,
  Future<void> Function()? onLoeschen,
  String speichernText = 'Speichern',
  GlobalKey<FormState>? formKey,
  double breite = 560,
}) =>
    showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => RosenwegFormularDialog(
        titel: titel,
        onSpeichern: onSpeichern,
        onLoeschen: onLoeschen,
        speichernText: speichernText,
        formKey: formKey,
        breite: breite,
        child: child,
      ),
    );

/// Eine Zelle im [FormularRaster]; [spanne] = wie viele Spalten sie braucht.
class RasterZelle extends StatelessWidget {
  const RasterZelle({super.key, required this.child, this.spanne = 1});
  final Widget child;
  final int spanne;
  @override
  Widget build(BuildContext context) => child;
}

/// Formularraster mit 2 oder 3 Spalten (Desktop-Dialog); unter 480 px Breite
/// eine Spalte. Kinder ohne [RasterZelle] belegen eine Spalte.
class FormularRaster extends StatelessWidget {
  const FormularRaster({super.key, required this.children, this.spalten = 2, this.abstand = 16});
  final List<Widget> children;
  final int spalten;
  final double abstand;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final n = c.maxWidth < 480 ? 1 : spalten;
        final w = (c.maxWidth - abstand * (n - 1)) / n;
        return Wrap(spacing: abstand, runSpacing: abstand, children: [
          for (final k in children)
            SizedBox(
              width: n == 1 ? c.maxWidth : w * (k is RasterZelle ? k.spanne.clamp(1, n) : 1) + abstand * ((k is RasterZelle ? k.spanne.clamp(1, n) : 1) - 1),
              child: k,
            ),
        ]);
      });
}
