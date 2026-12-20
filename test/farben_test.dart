// SPDX-License-Identifier: GPL-3.0-or-later
//
// Grundton = Logo-Rot statt Altrosa (Stefan 20.12.2026). Die Werte stehen
// auch in commons-rosenweg cloud RosenwegStil (native Anmeldeseiten); aendert
// sich hier etwas, dort nachziehen:
//   RW_FARBEN=1 flutter test test/farben_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

String _hex(Color c) => '#${c.toARGB32().toRadixString(16).substring(2).toUpperCase()}';

void main() {
  test('ohne Gruppe: Logo-Rot, kein Altrosa', () {
    final hell = rosenwegThema(Brightness.light).colorScheme;
    final dunkel = rosenwegThema(Brightness.dark).colorScheme;
    expect(RosenwegFarben.grundton, RosenwegFarben.rot);
    expect(_hex(hell.primary), '#AF101A');
    expect(_hex(hell.primaryContainer), '#D32F2F');
    expect(_hex(dunkel.primary), '#FFB3AC');
    expect(_hex(dunkel.primaryContainer), '#D32F2F');
    // Rot: Farbton nahe 0°, nicht ins Violette (das alte #8E4958 lag bei 348°).
    for (final c in [hell.primary, dunkel.primary]) {
      final h = HSLColor.fromColor(c).hue;
      expect(h < 10 || h > 355, isTrue, reason: '${_hex(c)} Farbton $h');
    }
  });

  test('Werte fuer RosenwegStil ausgeben', () {
    if (Platform.environment['RW_FARBEN'] == null) return;
    for (final b in Brightness.values) {
      final s = rosenwegThema(b).colorScheme;
      // ignore: avoid_print
      print('${b.name}: primary ${_hex(s.primary)} onPrimary ${_hex(s.onPrimary)} '
          'primaryContainer ${_hex(s.primaryContainer)} onPrimaryContainer ${_hex(s.onPrimaryContainer)} '
          'surface ${_hex(s.surface)} onSurface ${_hex(s.onSurface)} onSurfaceVariant ${_hex(s.onSurfaceVariant)} '
          'surfaceContainerLow ${_hex(s.surfaceContainerLow)} surfaceContainer ${_hex(s.surfaceContainer)} '
          'outline ${_hex(s.outline)} outlineVariant ${_hex(s.outlineVariant)} error ${_hex(s.error)} '
          'errorContainer ${_hex(s.errorContainer)} onErrorContainer ${_hex(s.onErrorContainer)}');
    }
  });
}
