// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import 'geruest.dart';

/// Liste links, Detail rechts (`verwaltung-mail-outbox`, `tv.html`,
/// `salz.html`): ab 840 px zwei Spalten ([RosenwegSpalten]), darunter nur die
/// Liste - ein Tipp oeffnet das Detail als eigene Seite, wie auf dem Handy
/// gewohnt.
///
/// ```dart
/// RosenwegMasterDetail<Mail>(
///   liste: (context, gewaehlt, waehlen) => RosenwegTabelle<Mail>(..., antippen: waehlen),
///   detail: (context, mail) => MailDetail(mail),
///   detailTitel: (mail) => mail.betreff,
/// )
/// ```
class RosenwegMasterDetail<T> extends StatefulWidget {
  const RosenwegMasterDetail({
    super.key,
    required this.liste,
    required this.detail,
    this.detailTitel,
    this.gewaehlt,
    this.onGewaehlt,
    this.leerText = 'Eintrag auswählen',
    this.listeBreite = 420,
    this.maxBreite = 1280,
  });

  /// Baut die Liste; ruft [waehlen] mit dem angeklickten Eintrag. [gewaehlt]
  /// ist der aktuelle Eintrag (am Desktop zum Hervorheben).
  final Widget Function(BuildContext context, T? gewaehlt, void Function(T eintrag) waehlen) liste;
  final Widget Function(BuildContext context, T eintrag) detail;

  /// Titel der Detailseite auf dem Handy.
  final String Function(T eintrag)? detailTitel;

  /// Anfangsauswahl.
  final T? gewaehlt;
  final ValueChanged<T>? onGewaehlt;
  final String leerText;
  final double listeBreite;
  final double maxBreite;

  @override
  State<RosenwegMasterDetail<T>> createState() => _RosenwegMasterDetailState<T>();
}

class _RosenwegMasterDetailState<T> extends State<RosenwegMasterDetail<T>> {
  late T? _gewaehlt = widget.gewaehlt;

  void _waehlen(T e, {required bool seite}) {
    setState(() => _gewaehlt = e);
    widget.onGewaehlt?.call(e);
    if (seite) {
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (c) => Scaffold(
          appBar: AppBar(title: Text(widget.detailTitel?.call(e) ?? '')),
          body: widget.detail(c, e),
        ),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = Theme.of(context).colorScheme;
    final g = _gewaehlt;
    return RosenwegSpalten(
      linksBreite: widget.listeBreite,
      maxBreite: widget.maxBreite,
      links: widget.liste(context, g, (e) => _waehlen(e, seite: false)),
      rechts: g == null
          ? Center(child: Text(widget.leerText, style: TextStyle(color: f.onSurfaceVariant)))
          : KeyedSubtree(key: ValueKey(g), child: widget.detail(context, g)),
      schmal: widget.liste(context, g, (e) => _waehlen(e, seite: true)),
    );
  }
}
