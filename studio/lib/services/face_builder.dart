import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import '../apk/face_packager.dart';
import '../apk/manifest_patch.dart';
import '../apk/signer.dart';

/// Chiave di firma del telefono: creata la prima volta e poi riusata, così ogni
/// nuovo quadrante si installa sopra il precedente nello stesso posto.
class KeyStore {
  static SigningKey? _key;
  static Uint8List? _cert;

  static Future<bool> exists() async => File(await _path()).exists();

  static Future<String> _path() async => '${(await getApplicationSupportDirectory()).path}/chiave_firma.json';

  static Future<(SigningKey, Uint8List)> load() async {
    if (_key != null) return (_key!, _cert!);
    final f = File(await _path());
    if (await f.exists()) {
      final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      _key = SigningKey.fromJson(Map<String, dynamic>.from(j['key'] as Map));
      _cert = base64Decode(j['cert'] as String);
    } else {
      final res = await compute(_generate, 0);
      _key = SigningKey.fromJson(Map<String, dynamic>.from(res['key'] as Map));
      _cert = base64Decode(res['cert'] as String);
      await f.writeAsString(jsonEncode(res));
    }
    return (_key!, _cert!);
  }

  static Map<String, dynamic> _generate(int _) {
    final key = SigningKey.generate();
    final cert = selfSignedCert(key, serial: DateTime.now().millisecondsSinceEpoch);
    return {'key': key.toJson(), 'cert': base64Encode(cert)};
  }
}

/// Dati prodotti dal motore di disegno per un quadrante.
class FaceExport {
  FaceExport(this.xml, this.images);
  final String xml;
  final Map<String, Uint8List> images;

  static FaceExport fromMessage(Map<String, dynamic> msg) {
    final files = Map<String, dynamic>.from(msg['files'] as Map);
    return FaceExport(msg['xml'] as String, {
      for (final e in files.entries) e.key: base64Decode((e.value as String).split(',').last),
    });
  }
}

/// Crea l'APK del quadrante nel posto scelto (1-3) e restituisce il file salvato.
Future<File> buildFaceApk(FaceExport face, int slot, String fileName) async {
  final template = (await rootBundle.load('assets/templates/face$slot.apk')).buffer.asUint8List();
  final (key, cert) = await KeyStore.load();
  final apk = await compute(_package, {
    'template': template,
    'xml': face.xml,
    'images': face.images,
    'key': key.toJson(),
    'cert': cert,
    'version': freshVersionCode(),
  });
  final dir = await getApplicationDocumentsDirectory();
  final out = File('${dir.path}/$fileName');
  await out.writeAsBytes(apk, flush: true);
  return out;
}

Uint8List _package(Map<String, dynamic> a) => packageWatchFace(
      template: a['template'] as Uint8List,
      watchFaceXml: a['xml'] as String,
      images: Map<String, Uint8List>.from(a['images'] as Map),
      key: SigningKey.fromJson(Map<String, dynamic>.from(a['key'] as Map)),
      cert: a['cert'] as Uint8List,
      versionCode: a['version'] as int,
    );
