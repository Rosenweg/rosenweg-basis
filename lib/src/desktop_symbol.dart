// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:typed_data';

/// Aus einem PNG eine ICO-Datei machen (ein Bild, PNG eingebettet; geht ab
/// Windows Vista). Windows zeigt im Infobereich nur ICO. Breite und Hoehe
/// stehen im PNG-Kopf; ab 256 Pixel schreibt ICO `0`. Kein PNG:
/// [FormatException].
Uint8List icoAusPng(Uint8List png) {
  const kopf = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  if (png.length < 24 || [for (var i = 0; i < 8; i++) png[i]].toString() != kopf.toString()) {
    throw const FormatException('kein PNG');
  }
  final d = ByteData.sublistView(png);
  final b = d.getUint32(16), h = d.getUint32(20);
  if (b == 0 || h == 0 || b > 256 || h > 256) throw const FormatException('PNG fuer ICO zu gross (hoechstens 256 x 256)');
  final out = BytesBuilder();
  final k = ByteData(22)
    ..setUint16(0, 0, Endian.little) // reserviert
    ..setUint16(2, 1, Endian.little) // Typ: Symbol
    ..setUint16(4, 1, Endian.little) // ein Bild
    ..setUint8(6, b == 256 ? 0 : b)
    ..setUint8(7, h == 256 ? 0 : h)
    ..setUint8(8, 0) // Farben
    ..setUint8(9, 0)
    ..setUint16(10, 1, Endian.little) // Ebenen
    ..setUint16(12, 32, Endian.little) // Bit je Pixel
    ..setUint32(14, png.length, Endian.little)
    ..setUint32(18, 22, Endian.little); // Lage der Bilddaten
  out
    ..add(k.buffer.asUint8List())
    ..add(png);
  return out.toBytes();
}
