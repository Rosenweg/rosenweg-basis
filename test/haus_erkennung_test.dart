// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

/// Nachgebauter DNS-Server auf 127.0.0.1: antwortet je nach [art].
/// [nurName]: nur fuer diesen Namen (z. B. 'location.rosenweg4303.ch') antworten, sonst NXDOMAIN.
Future<RawDatagramSocket> dnsServer(String art,
    {List<String> txt = const [], String? nurName, InternetAddress? adresse, int port = 0}) async {
  final s = await RawDatagramSocket.bind(adresse ?? InternetAddress.loopbackIPv4, port);
  s.listen((ev) {
    if (ev != RawSocketEvent.read) return;
    final d = s.receive();
    if (d == null || art == 'stumm') return;
    final q = d.data;
    final a = nurName != null && frageName(q) != nurName ? 'nxdomain' : art;
    final antwort = BytesBuilder()
      // ID (bei 'fremde-id' verfaelscht), Flags: Antwort + RD + RA, RCODE
      ..add([a == 'fremde-id' ? q[0] ^ 0xff : q[0], q[1], 0x81, a == 'nxdomain' ? 0x83 : 0x80])
      ..add([0, 1, 0, a == 'nxdomain' ? 0 : 1, 0, 0, 0, 0])
      ..add(q.sublist(12)); // Frage zurueck
    if (a != 'nxdomain') {
      final rdata = BytesBuilder();
      for (final t in txt) {
        rdata
          ..addByte(t.length)
          ..add(t.codeUnits);
      }
      final r = rdata.toBytes();
      antwort
        ..add([0xc0, 0x0c, 0, 16, 0, 1, 0, 0, 0, 60, r.length >> 8, r.length & 0xff])
        ..add(r);
    }
    s.send(antwort.toBytes(), d.address, d.port);
  });
  return s;
}

/// Name aus der Frage einer DNS-Anfrage (ab Byte 12).
String frageName(Uint8List q) {
  final teile = <String>[];
  var i = 12;
  while (i < q.length && q[i] != 0) {
    teile.add(String.fromCharCodes(q.sublist(i + 1, i + 1 + q[i])));
    i += 1 + q[i];
  }
  return teile.join('.');
}

Future<bool> pruefen(RawDatagramSocket s, {Duration zeit = const Duration(milliseconds: 1500)}) =>
    HausErkennung(server: () async => [InternetAddress.loopbackIPv4], zeit: zeit, port: s.port).imHaus();

void main() {
  test('Treffer: exakter Wert', () async {
    final s = await dnsServer('ok', txt: [RosenwegKonfig.standard.hausDnsWert]);
    expect(await pruefen(s), isTrue);
    s.close();
  });

  test('Treffer: Wert in zwei Teilstrings', () async {
    final s = await dnsServer('ok', txt: ['Rosenweg', ' GBT']);
    expect(await pruefen(s), isTrue);
    s.close();
  });

  test('fremder Wert', () async {
    for (final w in ['Anderes Haus', 'rosenweg gbt', 'Rosenweg GBT ']) {
      final s = await dnsServer('ok', txt: [w]);
      expect(await pruefen(s), isFalse, reason: w);
      s.close();
    }
  });

  test('keine Antwort: nach der Zeitgrenze unterwegs', () async {
    final s = await dnsServer('stumm');
    final uhr = Stopwatch()..start();
    expect(await pruefen(s, zeit: const Duration(milliseconds: 300)), isFalse);
    expect(uhr.elapsedMilliseconds, lessThan(1500));
    s.close();
  });

  test('NXDOMAIN (oeffentlicher DNS) und fremde ID', () async {
    for (final art in ['nxdomain', 'fremde-id']) {
      final s = await dnsServer(art, txt: [RosenwegKonfig.standard.hausDnsWert]);
      expect(await pruefen(s, zeit: const Duration(milliseconds: 400)), isFalse, reason: art);
      s.close();
    }
  });

  test('nur der volle Name location.rosenweg4303.ch bekannt: im Haus', () async {
    final s = await dnsServer('ok', txt: [RosenwegKonfig.standard.hausDnsWert], nurName: 'location.rosenweg4303.ch');
    expect(await pruefen(s), isTrue);
    s.close();
  });

  test('nur die lokale TLD location bekannt: im Haus', () async {
    final s = await dnsServer('ok', txt: [RosenwegKonfig.standard.hausDnsWert], nurName: 'location');
    expect(await pruefen(s), isTrue);
    s.close();
  });

  test('oeffentlicher DNS antwortet schneller leer, Haus-DNS mit Eintrag: im Haus', () async {
    final haus = await dnsServer('ok', txt: [RosenwegKonfig.standard.hausDnsWert]);
    final oeffentlich =
        await dnsServer('nxdomain', adresse: InternetAddress('127.0.0.2'), port: haus.port);
    final r = await HausErkennung(
            server: () async => [InternetAddress('127.0.0.2'), InternetAddress.loopbackIPv4], port: haus.port)
        .imHaus();
    expect(r, isTrue);
    haus.close();
    oeffentlich.close();
  });

  test('keine DNS-Server bekannt (z. B. Linux ohne resolv.conf)', () async {
    expect(await HausErkennung(server: () async => const []).imHaus(), isFalse);
  });

  test('resolv.conf lesen', () {
    final l = resolvConfLesen('# x\nsearch a\nnameserver 100.64.2.1\nnameserver fe80::1%en0\n nameserver 127.0.0.53\n');
    expect(l.map((a) => a.address), ['100.64.2.1', 'fe80::1', '127.0.0.53']);
  });

  test('echter System-Resolver antwortet ohne Absturz', () async {
    // Auf dem Entwicklungsrechner ausser Haus: false; im Haus mit Eintrag: true.
    final r = await HausErkennung().imHaus();
    expect(r, isA<bool>());
  });
}
