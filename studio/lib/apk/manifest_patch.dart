import 'dart:convert';
import 'dart:typed_data';

/// Modifica il versionCode nel manifest binario (AXML) di un APK.
///
/// Wear OS tiene in memoria i quadranti già disegnati: se un aggiornamento ha lo
/// stesso versionCode, l'orologio continua a mostrare quello vecchio. Per questo ogni
/// quadrante creato riceve un numero di versione nuovo e sempre crescente.
Uint8List setVersionCode(Uint8List manifest, int versionCode) {
  final out = Uint8List.fromList(manifest);
  final bd = ByteData.sublistView(out);
  const spOff = 8;
  if (bd.getUint16(spOff, Endian.little) != 0x0001) throw const FormatException('Manifest: string pool mancante');
  final spSize = bd.getUint32(spOff + 4, Endian.little);
  final count = bd.getUint32(spOff + 8, Endian.little);
  final flags = bd.getUint32(spOff + 16, Endian.little);
  final stringsStart = bd.getUint32(spOff + 20, Endian.little);
  final isUtf8 = flags & 0x100 != 0;

  String str(int i) {
    if (i < 0 || i >= count) return '';
    final o = bd.getUint32(spOff + 28 + 4 * i, Endian.little) + spOff + stringsStart;
    if (isUtf8) {
      var p = o;
      p += (out[p] & 0x80) != 0 ? 2 : 1; // lunghezza in caratteri
      var n = out[p];
      if (n & 0x80 != 0) {
        n = ((n & 0x7f) << 8) | out[p + 1];
        p += 2;
      } else {
        p += 1;
      }
      return utf8.decode(out.sublist(p, p + n));
    }
    final n = bd.getUint16(o, Endian.little);
    return String.fromCharCodes([for (var k = 0; k < n; k++) bd.getUint16(o + 2 + 2 * k, Endian.little)]);
  }

  var p = spOff + spSize;
  while (p + 8 <= out.length) {
    final type = bd.getUint16(p, Endian.little);
    final size = bd.getUint32(p + 4, Endian.little);
    if (size == 0) break;
    if (type == 0x0102 && str(bd.getUint32(p + 20, Endian.little)) == 'manifest') {
      final attrStart = bd.getUint16(p + 24, Endian.little);
      final attrSize = bd.getUint16(p + 26, Endian.little);
      final attrCount = bd.getUint16(p + 28, Endian.little);
      for (var k = 0; k < attrCount; k++) {
        final a = p + 16 + attrStart + attrSize * k;
        if (str(bd.getUint32(a + 4, Endian.little)) == 'versionCode') {
          if (out[a + 15] != 0x10 && out[a + 15] != 0x11) throw const FormatException('versionCode non intero');
          bd.setUint32(a + 16, versionCode, Endian.little);
          return out;
        }
      }
      throw const FormatException('versionCode non trovato');
    }
    p += size;
  }
  throw const FormatException('Elemento manifest non trovato');
}

/// Numero di versione crescente: minuti trascorsi dal 1° gennaio 2025.
int freshVersionCode([DateTime? now]) =>
    (now ?? DateTime.now()).toUtc().difference(DateTime.utc(2025)).inMinutes.clamp(2, 0x7fffffff);
