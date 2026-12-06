import 'dart:convert';
import 'dart:typed_data';

import 'manifest_patch.dart';
import 'signer.dart';
import 'zip.dart';

/// Costruisce l'APK di un quadrante partendo da un modello (compilato in CI) e
/// sostituendo watchface.xml e le immagini dei livelli. Le immagini dei livelli non
/// usati restano quelle vuote del modello.
Uint8List packageWatchFace({
  required Uint8List template,
  required String watchFaceXml,
  required Map<String, Uint8List> images,
  required SigningKey key,
  required Uint8List cert,
  int? versionCode,
}) {
  final out = <ZipEntry>[];
  final used = <String>{};
  for (final e in readZip(template)) {
    if (e.name.startsWith('META-INF/')) continue; // vecchie firme
    if (e.name == 'AndroidManifest.xml') {
      // versione sempre nuova, altrimenti l'orologio continua a mostrare il quadrante vecchio
      out.add(ZipEntry(e.name, setVersionCode(e.data, versionCode ?? freshVersionCode())));
      continue;
    }
    if (e.name == 'res/raw/watchface.xml') {
      out.add(ZipEntry(e.name, Uint8List.fromList(utf8.encode(watchFaceXml))));
      continue;
    }
    final m = RegExp(r'^res/drawable[^/]*/([a-z0-9_]+)\.png$').firstMatch(e.name);
    if (m != null && images.containsKey(m.group(1))) {
      out.add(ZipEntry(e.name, images[m.group(1)]!));
      used.add(m.group(1)!);
      continue;
    }
    out.add(e);
  }
  final missing = images.keys.toSet().difference(used);
  if (missing.isNotEmpty) {
    throw StateError('Il modello non ha posto per: ${missing.join(', ')}');
  }
  return signApkV2(buildZip(out), key, cert);
}
