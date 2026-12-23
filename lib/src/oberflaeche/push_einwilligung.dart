// SPDX-License-Identifier: GPL-3.0-or-later
/// Einwilligung in die eigene Verbindung, nur in der Fassung aus Google Play auf Android
/// (Entscheid Stefan 22.12.2026): Beim ersten Start nach der Anmeldung fragt die App
/// **einmal**, ob sie bei Ausfall von Google (FCM) eine eigene Verbindung zum Rosenweg-Server
/// offen halten darf. Bei Ja laeuft sie nur, solange FCM nicht geht, danach wieder aus; bei
/// Nein nie. Die APK-Fassung (Rosenweg /apps, geteilte Telefone) wechselt weiter von selbst
/// und fragt nicht. Der Schalter [PushEinwilligungSchalter] aendert die Antwort spaeter.
library;

import 'package:material_ui/material_ui.dart';

import '../push.dart';

/// Text der Frage (auch fuer Store-Unterlagen und Tests).
const pushEinwilligungTitel = 'Meldungen auch ohne Google?';
const pushEinwilligungText = 'Meldungen kommen normalerweise über Google (FCM). Geht das einmal nicht – zum Beispiel, weil das Internet im Haus '
    'gestört ist –, kann die App stattdessen selbst eine Verbindung zum Rosenweg-Server offen halten. Dann erscheint eine dauerhafte '
    'Meldung, und die App braucht etwas mehr Akku. Sobald Google wieder geht, beendet die App diese Verbindung von selbst.\n\n'
    'Ohne diese Erlaubnis fragt die App bei einem Ausfall nur alle 15 Minuten nach Neuem.';

/// Legt sich um den Inhalt der App ([rosenwegStarten] tut das, wenn `push:` gesetzt ist) und
/// zeigt die Frage einmal, solange [RosenwegPush.einwilligung] offen ist.
class PushEinwilligungFrage extends StatefulWidget {
  const PushEinwilligungFrage({super.key, required this.kind});
  final Widget kind;

  @override
  State<PushEinwilligungFrage> createState() => _PushEinwilligungFrageState();
}

class _PushEinwilligungFrageState extends State<PushEinwilligungFrage> {
  var _gezeigt = false;

  @override
  void initState() {
    super.initState();
    RosenwegPush.einwilligung.addListener(_pruefen);
    _pruefen();
  }

  @override
  void dispose() {
    RosenwegPush.einwilligung.removeListener(_pruefen);
    super.dispose();
  }

  void _pruefen() {
    if (_gezeigt || RosenwegPush.einwilligung.value != PushEinwilligung.offen) return;
    _gezeigt = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _fragen());
  }

  Future<void> _fragen() async {
    if (!mounted) return;
    final erlaubt = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text(pushEinwilligungTitel),
          content: const SingleChildScrollView(child: Text(pushEinwilligungText)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Nein')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Ja, erlauben')),
          ],
        ),
      ),
    );
    if (erlaubt != null) await RosenwegPush.einwilligungSetzen(erlaubt);
  }

  @override
  Widget build(BuildContext context) => widget.kind;
}

/// Schalter fuer die Einstellungen einer App. Unsichtbar, wo es keine Einwilligung braucht
/// (APK-Fassung, iOS, Desktop).
class PushEinwilligungSchalter extends StatelessWidget {
  const PushEinwilligungSchalter({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<PushEinwilligung?>(
        valueListenable: RosenwegPush.einwilligung,
        builder: (context, e, _) => e == null
            ? const SizedBox.shrink()
            : SwitchListTile(
                title: const Text('Eigene Verbindung, wenn Google ausfällt'),
                subtitle: const Text('Nur solange Meldungen über Google nicht ankommen. Zeigt dann eine dauerhafte Meldung und braucht etwas mehr Akku.'),
                value: e == PushEinwilligung.ja,
                onChanged: RosenwegPush.einwilligungSetzen,
              ),
      );
}
