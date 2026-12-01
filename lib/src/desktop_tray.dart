// SPDX-License-Identifier: GPL-3.0-or-later
/// Infobereich-Symbol und "Fenster nur verstecken" – die Schnittstelle zum
/// Plugin. Die Umsetzung mit `tray_manager` und dem Fenster von nativeapi
/// steht in `desktop_tray_io.dart` (nur wo `dart:ffi` da ist); sonst
/// `desktop_tray_stub.dart`. Tests setzen einen eigenen [TrayDienst] ein.
library;

import 'package:flutter/foundation.dart';

/// Was die Basis vom Infobereich und vom Fenster braucht.
abstract class TrayDienst {
  /// Symbol im Infobereich anlegen. [symbol] = absoluter Pfad einer Bilddatei
  /// (PNG; Windows: ICO, siehe [icoAusPng]) oder null (Standardsymbol).
  /// Fehler (kein Infobereich) werfen.
  Future<void> einrichten({
    required String name,
    required String? symbol,
    required VoidCallback oeffnen,
    required VoidCallback jetztPruefen,
    required VoidCallback beenden,
    String oeffnenText = 'Öffnen',
    String pruefenText = 'Jetzt prüfen',
    String beendenText = 'Beenden',
  });

  /// true: das Schliessen des Fensters versteckt es nur (die App laeuft weiter).
  Future<void> beimSchliessenVerstecken(bool an);

  /// Fenster zeigen und nach vorn holen.
  Future<void> fensterZeigen();

  /// Fenster verstecken (aus der Taskleiste).
  Future<void> fensterVerstecken();

  /// Ist das Fenster gerade zu sehen?
  Future<bool> fensterSichtbar();

  /// Symbol und Abfangen des Schliessens wieder entfernen.
  Future<void> entfernen();
}
