// SPDX-License-Identifier: GPL-3.0-or-later
/// Start beim Anmelden am Computer (Linux, Windows) – ohne Plugin, damit die
/// Basis kein weiteres natives Paket braucht und es sich testen laesst.
///
/// | Plattform | wie |
/// |---|---|
/// | Linux | `~/.config/autostart/<kennung>.desktop` (XDG, GNOME/KDE/XFCE) |
/// | Windows | `HKCU\Software\Microsoft\Windows\CurrentVersion\Run` (`reg.exe`), pro Person, ohne Adminrechte |
/// | macOS | **nicht moeglich**: die Apps laufen in der Sandbox und duerfen kein LaunchAgent schreiben. Die Person fuegt die App selbst unter Systemeinstellungen > Allgemein > Anmeldeobjekte hinzu ([anmeldeobjekteUri]) |
///
/// Die App wird mit `--hintergrund` gestartet: sie bleibt im Infobereich und
/// zeigt kein Fenster ([DesktopMeldungen.imHintergrundGestartet]).
library;

import 'dart:io';

import 'package:flutter/foundation.dart';

import 'konfig.dart';
import 'protokoll.dart';

/// Startet einen Befehl (Tests ersetzen es).
typedef BefehlStarten = Future<ProcessResult> Function(String programm, List<String> argumente);

class Autostart {
  Autostart(
    this.app, {
    String? programm,
    Directory? konfigOrdner,
    BefehlStarten? befehl,
    TargetPlatform? plattform,
  })  : programm = programm ?? Platform.resolvedExecutable,
        _konfigOrdner = konfigOrdner, // ignore: prefer_initializing_formals
        _befehl = befehl ?? ((p, a) => Process.run(p, a)),
        _plattform = plattform; // ignore: prefer_initializing_formals

  final RosenwegApp app;

  /// Die laufende Programmdatei.
  final String programm;
  final Directory? _konfigOrdner;
  final BefehlStarten _befehl;
  final TargetPlatform? _plattform;

  /// Argument, mit dem der Start beim Anmelden das Fenster weglaesst.
  static const argument = '--hintergrund';

  /// macOS: Anmeldeobjekte in den Systemeinstellungen.
  static final anmeldeobjekteUri = Uri.parse('x-apple.systempreferences:com.apple.LoginItems-Settings.extension');

  static const _windowsSchluessel = r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run';

  TargetPlatform get _p => _plattform ?? defaultTargetPlatform;
  bool get _linux => _p == TargetPlatform.linux;
  bool get _windows => _p == TargetPlatform.windows;

  /// Kann die App den Start beim Anmelden selbst einrichten? (nicht auf macOS)
  bool get unterstuetzt => !kIsWeb && (_linux || _windows);

  /// Gibt es einen Eintrag fuer diese App?
  Future<bool> istAn() async {
    try {
      if (_linux) return await _linuxDatei().exists();
      if (_windows) {
        final r = await _befehl('reg', ['query', _windowsSchluessel, '/v', app.kennung]);
        return r.exitCode == 0;
      }
    } catch (e) {
      Protokoll.schreiben('Autostart: Abfrage', e);
    }
    return false;
  }

  /// Eintrag anlegen oder entfernen. Wirft, wenn es nicht geht (Meldung
  /// fuer die Person: [AutostartFehler.text]).
  Future<void> setzen(bool an) async {
    if (!unterstuetzt) throw AutostartFehler('Auf diesem System lässt sich der Start beim Anmelden nicht von der App einrichten.');
    try {
      if (_linux) {
        final d = _linuxDatei();
        if (an) {
          await d.parent.create(recursive: true);
          await d.writeAsString(desktopDatei());
        } else if (await d.exists()) {
          await d.delete();
        }
      } else {
        final r = an
            ? await _befehl('reg', ['add', _windowsSchluessel, '/v', app.kennung, '/t', 'REG_SZ', '/d', windowsBefehl(), '/f'])
            : await _befehl('reg', ['delete', _windowsSchluessel, '/v', app.kennung, '/f']);
        // Entfernen, was es nicht gibt, ist kein Fehler
        if (r.exitCode != 0 && (an || await istAn())) throw AutostartFehler('Der Eintrag liess sich nicht ändern (${r.stderr}).'.replaceAll(RegExp(r'\s+'), ' '));
      }
    } on AutostartFehler {
      rethrow;
    } catch (e) {
      Protokoll.schreiben('Autostart: ${an ? 'anlegen' : 'entfernen'}', e);
      throw AutostartFehler('Der Start beim Anmelden liess sich nicht ${an ? 'einrichten' : 'entfernen'}.');
    }
  }

  File _linuxDatei() {
    final basis = _konfigOrdner?.path ??
        (Platform.environment['XDG_CONFIG_HOME'] ?? '').trim().ifEmpty('${Platform.environment['HOME'] ?? '.'}/.config');
    return File('$basis/autostart/${app.kennung}.desktop');
  }

  /// Inhalt der `.desktop`-Datei (XDG Autostart).
  String desktopDatei() => '[Desktop Entry]\n'
      'Type=Application\n'
      'Name=${app.name}\n'
      'Comment=${app.beschreibung.replaceAll('\n', ' ')}\n'
      'Exec=${_execQuote(programm)} $argument\n'
      'Terminal=false\n'
      'X-GNOME-Autostart-enabled=true\n'
      'StartupNotify=false\n';

  /// Befehl fuer die Registry: `"C:\Pfad\app.exe" --hintergrund`.
  String windowsBefehl() => '"$programm" $argument';

  // Exec: Anfuehrungszeichen, wenn noetig; " ` $ \ mit Rueckstrich (Desktop Entry Spec)
  static String _execQuote(String s) {
    if (!RegExp(r'''[\s"'\\><~|&;$*?#()`]''').hasMatch(s)) return s;
    return '"${s.replaceAllMapped(RegExp(r'["`$\\]'), (m) => '\\${m[0]}')}"';
  }
}

extension on String {
  String ifEmpty(String sonst) => isEmpty ? sonst : this;
}

/// Der Start beim Anmelden liess sich nicht aendern.
class AutostartFehler implements Exception {
  AutostartFehler(this.text);
  final String text;
  @override
  String toString() => text;
}
