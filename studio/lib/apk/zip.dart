import 'dart:io' show ZLibCodec;
import 'dart:typed_data';

/// Lettura e scrittura minimale di archivi ZIP, quanto basta per gli APK.
///
/// In scrittura ogni voce è "stored" (non compressa) e i dati sono allineati a 4 byte,
/// come richiede Android per resources.arsc.
class ZipEntry {
  ZipEntry(this.name, this.data);
  final String name;
  final Uint8List data;
}

final List<int> _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int crc32(Uint8List data) {
  var c = 0xFFFFFFFF;
  for (final b in data) {
    c = _crcTable[(c ^ b) & 0xFF] ^ (c >> 8);
  }
  return (c ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

/// Legge tutte le voci di un archivio ZIP (stored o deflate).
List<ZipEntry> readZip(Uint8List bytes) {
  final bd = ByteData.sublistView(bytes);
  var eocd = -1;
  for (var i = bytes.length - 22; i >= 0 && i >= bytes.length - 22 - 0xFFFF; i--) {
    if (bd.getUint32(i, Endian.little) == 0x06054b50) {
      eocd = i;
      break;
    }
  }
  if (eocd < 0) throw const FormatException('Archivio ZIP non valido');
  final count = bd.getUint16(eocd + 10, Endian.little);
  var p = bd.getUint32(eocd + 16, Endian.little);
  final out = <ZipEntry>[];
  for (var i = 0; i < count; i++) {
    if (bd.getUint32(p, Endian.little) != 0x02014b50) {
      throw const FormatException('Directory centrale ZIP non valida');
    }
    final method = bd.getUint16(p + 10, Endian.little);
    final csize = bd.getUint32(p + 20, Endian.little);
    final nlen = bd.getUint16(p + 28, Endian.little);
    final xlen = bd.getUint16(p + 30, Endian.little);
    final clen = bd.getUint16(p + 32, Endian.little);
    final local = bd.getUint32(p + 42, Endian.little);
    final name = String.fromCharCodes(bytes.sublist(p + 46, p + 46 + nlen));
    final lnlen = bd.getUint16(local + 26, Endian.little);
    final lxlen = bd.getUint16(local + 28, Endian.little);
    final start = local + 30 + lnlen + lxlen;
    final raw = Uint8List.sublistView(bytes, start, start + csize);
    Uint8List data;
    if (method == 0) {
      data = Uint8List.fromList(raw);
    } else if (method == 8) {
      data = Uint8List.fromList(ZLibCodec(raw: true).decode(raw));
    } else {
      throw FormatException('Metodo di compressione non supportato: $method');
    }
    out.add(ZipEntry(name, data));
    p += 46 + nlen + xlen + clen;
  }
  return out;
}

/// Parti di un archivio ZIP: voci, directory centrale, fine directory.
class ZipParts {
  ZipParts(this.entries, this.centralDirectory, this.eocd);
  final Uint8List entries;
  final Uint8List centralDirectory;
  final Uint8List eocd;
}

/// Scrive le voci come archivio ZIP non compresso e allineato a 4 byte.
ZipParts buildZip(List<ZipEntry> entries) {
  final out = BytesBuilder(copy: false);
  final cd = BytesBuilder(copy: false);
  var offset = 0;
  for (final e in entries) {
    final name = Uint8List.fromList(e.name.codeUnits);
    final crc = crc32(e.data);
    final base = offset + 30 + name.length;
    final pad = (4 - base % 4) % 4;
    final h = ByteData(30)
      ..setUint32(0, 0x04034b50, Endian.little)
      ..setUint16(4, 10, Endian.little)
      ..setUint16(6, 0, Endian.little)
      ..setUint16(8, 0, Endian.little)
      ..setUint16(10, 0, Endian.little)
      ..setUint16(12, 0x21, Endian.little)
      ..setUint32(14, crc, Endian.little)
      ..setUint32(18, e.data.length, Endian.little)
      ..setUint32(22, e.data.length, Endian.little)
      ..setUint16(26, name.length, Endian.little)
      ..setUint16(28, pad, Endian.little);
    out
      ..add(h.buffer.asUint8List())
      ..add(name)
      ..add(Uint8List(pad))
      ..add(e.data);
    final c = ByteData(46)
      ..setUint32(0, 0x02014b50, Endian.little)
      ..setUint16(4, 10, Endian.little)
      ..setUint16(6, 10, Endian.little)
      ..setUint16(8, 0, Endian.little)
      ..setUint16(10, 0, Endian.little)
      ..setUint16(12, 0, Endian.little)
      ..setUint16(14, 0x21, Endian.little)
      ..setUint32(16, crc, Endian.little)
      ..setUint32(20, e.data.length, Endian.little)
      ..setUint32(24, e.data.length, Endian.little)
      ..setUint16(28, name.length, Endian.little)
      ..setUint16(30, 0, Endian.little)
      ..setUint16(32, 0, Endian.little)
      ..setUint16(34, 0, Endian.little)
      ..setUint16(36, 0, Endian.little)
      ..setUint32(38, 0, Endian.little)
      ..setUint32(42, offset, Endian.little);
    cd
      ..add(c.buffer.asUint8List())
      ..add(name);
    offset = base + pad + e.data.length;
  }
  final entriesBytes = out.takeBytes();
  final cdBytes = cd.takeBytes();
  final eocd = ByteData(22)
    ..setUint32(0, 0x06054b50, Endian.little)
    ..setUint16(4, 0, Endian.little)
    ..setUint16(6, 0, Endian.little)
    ..setUint16(8, entries.length, Endian.little)
    ..setUint16(10, entries.length, Endian.little)
    ..setUint32(12, cdBytes.length, Endian.little)
    ..setUint32(16, entriesBytes.length, Endian.little)
    ..setUint16(20, 0, Endian.little);
  return ZipParts(entriesBytes, cdBytes, eocd.buffer.asUint8List());
}
