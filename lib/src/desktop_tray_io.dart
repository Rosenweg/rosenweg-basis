// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/foundation.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import 'desktop_tray.dart';
import 'protokoll.dart';

TrayDienst trayDienstErzeugen() => _PluginTray();

/// `tray_manager` (Symbol, Menue) und `window_manager` (Schliessen abfangen,
/// Fenster zeigen und verstecken), beide mit der nativen API von nativeapi.
///
/// Linux: das Symbol ist ein StatusNotifierItem; Klicks darauf meldet der
/// Panel nicht, nur das Menue geht. Unter GNOME zeigt es erst die Erweiterung
/// "AppIndicator" an.
class _PluginTray implements TrayDienst {
  VoidCallback? _oeffnen, _pruefen, _beenden;

  // Verweise halten: ein eingesammeltes TrayIcon entfernt das Symbol, und die
  // Klick-Zuhoerer haengen an den Dart-Objekten der Menuepunkte.
  TrayIcon? _symbol;
  Menu? _menue;
  List<MenuItem> _punkte = const [];

  Window? _fenster;
  ListenerId? _schliessenZuhoerer;

  @override
  Future<void> einrichten({
    required String name,
    required String? symbol,
    required VoidCallback oeffnen,
    required VoidCallback jetztPruefen,
    required VoidCallback beenden,
    String oeffnenText = 'Öffnen',
    String pruefenText = 'Jetzt prüfen',
    String beendenText = 'Beenden',
  }) async {
    _oeffnen = oeffnen;
    _pruefen = jetztPruefen;
    _beenden = beenden;

    var trayIcon = _symbol;
    if (trayIcon == null) {
      if (!TrayManager.instance.isSupported()) {
        throw UnsupportedError('Kein Infobereich');
      }
      trayIcon = TrayIcon.create();
      if (trayIcon == null) throw StateError('Infobereich-Symbol fehlt');
      // Windows, macOS: Klick oeffnet das Fenster (Linux meldet keine Klicks).
      trayIcon.addListener((event) {
        if (event is TrayIconClickedEvent) _oeffnen?.call();
      });
      _symbol = trayIcon;
    }
    if (symbol != null) {
      final bild = Image.fromFile(symbol);
      if (bild == null) {
        throw ArgumentError.value(symbol, 'symbol', 'Bild nicht lesbar');
      }
      trayIcon.icon = bild;
    }
    trayIcon.setTooltip(name);

    final menue = Menu.create();
    if (menue == null) throw StateError('Menue fehlt');
    MenuItem punkt(String text, VoidCallback aktion) {
      final p = MenuItem.createWithLabelAndType(text, MenuItemType.normal);
      if (p == null) throw StateError('Menuepunkt fehlt');
      p.addListener((event) {
        if (event is MenuItemClickedEvent) aktion();
      });
      return p;
    }

    final punkte = [
      punkt(oeffnenText, () => _oeffnen?.call()),
      punkt(pruefenText, () => _pruefen?.call()),
      punkt(beendenText, () => _beenden?.call()),
    ];
    menue
      ..addItem(punkte[0])
      ..addItem(punkte[1])
      ..addSeparator()
      ..addItem(punkte[2]);
    trayIcon.setContextMenu(menue);
    // Rechtsklick oeffnet das Menue; Linux braucht den Ausloeser, damit der
    // Panel das Menue ueberhaupt bekommt.
    trayIcon.setContextMenuTrigger(ContextMenuTrigger.rightClicked);
    trayIcon.setVisible(true);

    final altesMenue = _menue;
    final altePunkte = _punkte;
    _menue = menue;
    _punkte = punkte;
    for (final p in altePunkte) {
      p.dispose();
    }
    altesMenue?.dispose();
  }

  // ---- Fenster

  /// Das Fenster der App. Einmal gefunden, bleibt es gemerkt: Windows meldet
  /// sonst nur das aktive Fenster als aktuelles.
  Window get _f {
    final f = _fenster ?? WindowManager.instance.getCurrent();
    if (f == null) throw StateError('Kein Fenster gefunden');
    return _fenster = f;
  }

  @override
  Future<void> beimSchliessenVerstecken(bool an) async {
    final fenster = _f;
    if (an && _schliessenZuhoerer == null) {
      // Das Schliessen abbrechen und das Fenster nur verstecken.
      _schliessenZuhoerer = fenster.addListener((event) {
        if (event is WindowCloseRequestedEvent) {
          event.request.cancel();
          fenster.hide();
        }
      });
    } else if (!an) {
      _zuhoererWeg();
    }
  }

  void _zuhoererWeg() {
    final id = _schliessenZuhoerer;
    if (id == null) return;
    _fenster?.removeListener(id);
    _schliessenZuhoerer = null;
  }

  @override
  Future<void> fensterZeigen() async {
    _f
      ..show()
      ..focus();
  }

  @override
  Future<void> fensterVerstecken() async => _f.hide();

  @override
  Future<bool> fensterSichtbar() async => _f.isVisible;

  @override
  Future<void> entfernen() async {
    try {
      _zuhoererWeg();
      _symbol?.dispose();
      _symbol = null;
      for (final p in _punkte) {
        p.dispose();
      }
      _punkte = const [];
      _menue?.dispose();
      _menue = null;
    } catch (e) {
      Protokoll.schreiben('Infobereich entfernen', e);
    }
  }
}
