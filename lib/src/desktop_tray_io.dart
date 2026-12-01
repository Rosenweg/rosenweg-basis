// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/foundation.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import 'desktop_tray.dart';
import 'protokoll.dart';

TrayDienst trayDienstErzeugen() => _PluginTray();

/// `tray_manager` (Symbol, Menue) und `window_manager` (Schliessen abfangen,
/// Fenster zeigen und verstecken).
///
/// Linux: das Symbol ist ein AppIndicator; Klicks darauf meldet der Panel
/// nicht, nur das Menue geht. Unter GNOME zeigt es erst die Erweiterung
/// "AppIndicator" an.
class _PluginTray with TrayListener, WindowListener implements TrayDienst {
  VoidCallback? _oeffnen, _pruefen, _beenden;
  bool _symbolDa = false;
  bool _fensterLauscht = false;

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
    if (symbol != null) await trayManager.setIcon(symbol);
    await trayManager.setToolTip(name);
    await trayManager.setContextMenu(Menu(items: [
      MenuItem(key: 'oeffnen', label: oeffnenText),
      MenuItem(key: 'pruefen', label: pruefenText),
      MenuItem.separator(),
      MenuItem(key: 'beenden', label: beendenText),
    ]));
    if (!_symbolDa) trayManager.addListener(this);
    _symbolDa = true;
  }

  // ---- Symbol
  @override
  void onTrayIconMouseDown() => _oeffnen?.call(); // Windows, macOS: Klick oeffnet das Fenster

  @override
  void onTrayIconRightMouseDown() => trayManager.popUpContextMenu();

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (menuItem.key) {
      case 'oeffnen':
        _oeffnen?.call();
      case 'pruefen':
        _pruefen?.call();
      case 'beenden':
        _beenden?.call();
    }
  }

  // ---- Fenster
  @override
  Future<void> beimSchliessenVerstecken(bool an) async {
    await windowManager.ensureInitialized();
    await windowManager.setPreventClose(an);
    if (an && !_fensterLauscht) {
      windowManager.addListener(this);
      _fensterLauscht = true;
    } else if (!an && _fensterLauscht) {
      windowManager.removeListener(this);
      _fensterLauscht = false;
    }
  }

  /// Mit `setPreventClose(true)` kommt das Schliessen hier an, das Fenster
  /// bleibt – wir verstecken es.
  @override
  void onWindowClose() => windowManager.hide();

  @override
  Future<void> fensterZeigen() async {
    await windowManager.show();
    await windowManager.focus();
  }

  @override
  Future<void> fensterVerstecken() => windowManager.hide();

  @override
  Future<bool> fensterSichtbar() => windowManager.isVisible();

  @override
  Future<void> entfernen() async {
    try {
      if (_fensterLauscht) {
        windowManager.removeListener(this);
        _fensterLauscht = false;
      }
      await windowManager.setPreventClose(false);
      if (_symbolDa) {
        trayManager.removeListener(this);
        await trayManager.destroy();
        _symbolDa = false;
      }
    } catch (e) {
      Protokoll.schreiben('Infobereich entfernen', e);
    }
  }
}
