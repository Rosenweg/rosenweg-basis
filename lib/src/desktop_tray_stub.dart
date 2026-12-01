// SPDX-License-Identifier: GPL-3.0-or-later
import 'desktop_tray.dart';

/// Ohne `dart:ffi` (Browser): es gibt weder Infobereich noch Fenster.
TrayDienst trayDienstErzeugen() => throw UnsupportedError('Kein Infobereich in dieser Umgebung.');
