import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:d_face_studio/apk/face_packager.dart';
import 'package:d_face_studio/apk/manifest_patch.dart';
import 'package:d_face_studio/apk/signer.dart';
import 'package:d_face_studio/apk/zip.dart';
import 'package:d_face_studio/model/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('crc32 di riferimento', () {
    expect(crc32(Uint8List.fromList(utf8.encode('123456789'))), 0xCBF43926);
  });

  test('zip: scrittura e rilettura, dati allineati a 4 byte', () {
    final entries = [
      ZipEntry('AndroidManifest.xml', Uint8List.fromList(List.generate(13, (i) => i))),
      ZipEntry('resources.arsc', Uint8List.fromList(List.generate(101, (i) => i * 3 & 255))),
      ZipEntry('res/raw/watchface.xml', Uint8List.fromList(utf8.encode('<WatchFace/>'))),
    ];
    final z = buildZip(entries);
    final all = Uint8List.fromList([...z.entries, ...z.centralDirectory, ...z.eocd]);
    final back = readZip(all);
    expect(back.map((e) => e.name).toList(), entries.map((e) => e.name).toList());
    for (var i = 0; i < entries.length; i++) {
      expect(back[i].data, entries[i].data);
    }
    // ogni blocco di dati inizia a un offset multiplo di 4
    final bd = ByteData.sublistView(all);
    var p = 0;
    for (final e in entries) {
      final n = bd.getUint16(p + 26, Endian.little), x = bd.getUint16(p + 28, Endian.little);
      expect((p + 30 + n + x) % 4, 0);
      p += 30 + n + x + e.data.length;
    }
  });

  test('DER: interi e OID', () {
    expect(derInt(BigInt.from(128)), [0x02, 0x02, 0x00, 0x80]);
    expect(derInt(BigInt.from(65537)), [0x02, 0x03, 0x01, 0x00, 0x01]);
    expect(derOid('1.2.840.113549.1.1.11'), [0x06, 0x09, 0x2a, 0x86, 0x48, 0x86, 0xf7, 0x0d, 0x01, 0x01, 0x0b]);
  });

  test('catalogo: scrittura di un valore annidato', () {
    final c = writePath(defaultConfig(), 'dial.color', 'black');
    expect(readPath(c, 'dial.color'), 'black');
    expect(readPath(defaultConfig(), 'dial.color'), 'white');
  });

  // Prova completa sul modello vero (compilato in CI): crea e firma un quadrante.
  // CI poi controlla il file con apksigner.
  final tpl = Platform.environment['TEMPLATE_APK'];
  test('crea e firma un quadrante dal modello', () {
    final template = File(tpl!).readAsBytesSync();
    final key = SigningKey.generate();
    final cert = selfSignedCert(key);
    final png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');
    final apk = packageWatchFace(
      template: template,
      watchFaceXml: '<?xml version="1.0" encoding="utf-8"?>\n<WatchFace width="466" height="466"/>\n',
      images: {'bg': png, 'hour': png, 'preview': png},
      key: key,
      cert: cert,
      versionCode: 777777,
    );
    final out = Platform.environment['OUT_APK'] ?? 'build/test_face.apk';
    File(out)
      ..createSync(recursive: true)
      ..writeAsBytesSync(apk);
    final names = readZip(apk).map((e) => e.name).toList();
    expect(freshVersionCode(DateTime.utc(2026, 12, 6)), greaterThan(1));
    expect(names, contains('res/raw/watchface.xml'));
    expect(names.where((n) => n.startsWith('META-INF/')), isEmpty);
  }, skip: tpl == null ? 'serve TEMPLATE_APK' : false, timeout: const Timeout(Duration(minutes: 3)));

  // Quadrante vero esportato dal motore di disegno (tool/check_renderer.py).
  final faceDir = Platform.environment['FACE_DIR'];
  test('impacchetta un quadrante vero esportato dal motore', () {
    final dir = Directory(faceDir!);
    final images = <String, Uint8List>{
      for (final f in dir.listSync().whereType<File>().where((f) => f.path.endsWith('.png') && !f.path.endsWith('composto.png')))
        f.uri.pathSegments.last.replaceAll('.png', ''): f.readAsBytesSync(),
    };
    final key = SigningKey.generate();
    final apk = packageWatchFace(
      template: File(tpl!).readAsBytesSync(),
      watchFaceXml: File('${dir.path}/watchface.xml').readAsStringSync(),
      images: images,
      key: key,
      cert: selfSignedCert(key),
    );
    File(Platform.environment['REAL_APK'] ?? 'build/real_face.apk')
      ..createSync(recursive: true)
      ..writeAsBytesSync(apk);
  }, skip: faceDir == null || tpl == null ? 'serve FACE_DIR' : false, timeout: const Timeout(Duration(minutes: 3)));
}
