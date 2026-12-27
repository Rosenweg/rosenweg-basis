// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

void main() {
  setUpAll(() => Protokoll.nurKonsole = true);
  setUp(() => Benachrichtigung.attrappe = []);
  tearDown(() => Benachrichtigung.attrappe = null);

  List<String> gezeigt() => [for (final x in Benachrichtigung.attrappe!) x.titel];

  test('was nicht mehr gilt, verschwindet; der Rest bleibt', () async {
    final m = AktiveMeldungen(AppSpeicher.imSpeicher(), 'zugewiesen');
    await m.zeigen(schluessel: 'z-1', titel: 'Eins', text: '');
    await m.zeigen(schluessel: 'z-2', titel: 'Zwei', text: '');
    await m.abgleichen(['z-2', 'z-3']);
    expect(gezeigt(), ['Zwei']);
    await m.abgleichen(const []);
    expect(gezeigt(), isEmpty);
  });

  test('gleicher Schluessel ersetzt, Nummer wie bisher', () async {
    final m = AktiveMeldungen(AppSpeicher.imSpeicher(), 'a');
    await m.zeigen(schluessel: 'meldung-41', titel: 'Alt', text: '');
    await m.zeigen(schluessel: 'meldung-41', titel: 'Neu', text: '');
    expect(gezeigt(), ['Neu']);
    expect(Benachrichtigung.attrappe!.single.id, Benachrichtigung.idFuer('meldung-41'));
  });

  test('Bereiche und fremde Benachrichtigungen bleiben unberuehrt', () async {
    final s = AppSpeicher.imSpeicher();
    await AktiveMeldungen(s, 'a').zeigen(schluessel: 'x', titel: 'A', text: '');
    await Benachrichtigung.zeigen(id: 7, titel: 'Fremd', text: '');
    await AktiveMeldungen(s, 'b').abgleichen(const []);
    expect(gezeigt(), ['A', 'Fremd']);
    await AktiveMeldungen(s, 'a').abgleichen(const []);
    expect(gezeigt(), ['Fremd']);
  });

  test('ueberlebt den Neustart der App (Datei)', () async {
    final d = await Directory.systemTemp.createTemp('rw-aktive');
    addTearDown(() => d.delete(recursive: true));
    await AktiveMeldungen(AppSpeicher.inOrdner(d), 'a').zeigen(schluessel: 'x', titel: 'A', text: '');
    await AktiveMeldungen(AppSpeicher.inOrdner(d), 'a').abgleichen(const []);
    expect(gezeigt(), isEmpty);
  });
}
