import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

import 'zip.dart';

/// Firma APK schema v2, con una chiave RSA creata sul telefono e un certificato
/// X.509 autofirmato costruito a mano in DER. Stesso algoritmo di tool/apk_proto.py.

// ---------------- DER ----------------
Uint8List _len(int n) {
  if (n < 0x80) return Uint8List.fromList([n]);
  final b = <int>[];
  var v = n;
  while (v > 0) {
    b.insert(0, v & 0xff);
    v >>= 8;
  }
  return Uint8List.fromList([0x80 | b.length, ...b]);
}

Uint8List tlv(int tag, List<int> body) => Uint8List.fromList([tag, ..._len(body.length), ...body]);
Uint8List derSeq(List<List<int>> items) => tlv(0x30, items.expand((e) => e).toList());
Uint8List derSet(List<List<int>> items) => tlv(0x31, items.expand((e) => e).toList());

Uint8List derInt(BigInt v) {
  var hex = v.toRadixString(16);
  if (hex.length.isOdd) hex = '0$hex';
  final b = <int>[for (var i = 0; i < hex.length; i += 2) int.parse(hex.substring(i, i + 2), radix: 16)];
  if (b.isEmpty) b.add(0);
  if (b[0] & 0x80 != 0) b.insert(0, 0);
  return tlv(0x02, b);
}

Uint8List derOid(String dotted) {
  final p = dotted.split('.').map(int.parse).toList();
  final out = <int>[40 * p[0] + p[1]];
  for (final v0 in p.skip(2)) {
    var v = v0;
    final enc = <int>[v & 0x7f];
    v >>= 7;
    while (v > 0) {
      enc.insert(0, 0x80 | (v & 0x7f));
      v >>= 7;
    }
    out.addAll(enc);
  }
  return tlv(0x06, out);
}

final Uint8List derNull = Uint8List.fromList([0x05, 0x00]);
Uint8List derBits(List<int> b) => tlv(0x03, [0, ...b]);
Uint8List derUtf8(String s) => tlv(0x0c, s.codeUnits);
Uint8List derUtcTime(String s) => tlv(0x17, s.codeUnits);
Uint8List derGenTime(String s) => tlv(0x18, s.codeUnits);

// ---------------- chiave ----------------
class SigningKey {
  SigningKey(this.modulus, this.publicExponent, this.privateExponent, this.p, this.q);
  final BigInt modulus, publicExponent, privateExponent, p, q;

  RSAPrivateKey get privateKey => RSAPrivateKey(modulus, privateExponent, p, q);

  Map<String, String> toJson() => {
        'n': modulus.toRadixString(16),
        'e': publicExponent.toRadixString(16),
        'd': privateExponent.toRadixString(16),
        'p': p.toRadixString(16),
        'q': q.toRadixString(16),
      };

  static SigningKey fromJson(Map<String, dynamic> j) => SigningKey(
        BigInt.parse(j['n'] as String, radix: 16),
        BigInt.parse(j['e'] as String, radix: 16),
        BigInt.parse(j['d'] as String, radix: 16),
        BigInt.parse(j['p'] as String, radix: 16),
        BigInt.parse(j['q'] as String, radix: 16),
      );

  /// Genera una nuova chiave RSA 2048 (qualche secondo sul telefono: va fatto una volta sola).
  static SigningKey generate() {
    final rnd = Random.secure();
    final seed = Uint8List.fromList(List<int>.generate(32, (_) => rnd.nextInt(256)));
    final secure = FortunaRandom()..seed(KeyParameter(seed));
    final gen = RSAKeyGenerator()
      ..init(ParametersWithRandom(RSAKeyGeneratorParameters(BigInt.from(65537), 2048, 64), secure));
    final pair = gen.generateKeyPair();
    final pub = pair.publicKey as RSAPublicKey;
    final priv = pair.privateKey as RSAPrivateKey;
    return SigningKey(pub.modulus!, pub.publicExponent!, priv.privateExponent!, priv.p!, priv.q!);
  }
}

Uint8List _rsaSign(SigningKey key, Uint8List data) {
  final signer = RSASigner(SHA256Digest(), '0609608648016503040201')
    ..init(true, PrivateKeyParameter<RSAPrivateKey>(key.privateKey));
  return signer.generateSignature(data).bytes;
}

Uint8List _sha256(List<int> data) => SHA256Digest().process(Uint8List.fromList(data));

/// SubjectPublicKeyInfo della chiave.
Uint8List publicKeyInfo(SigningKey key) => derSeq([
      derSeq([derOid('1.2.840.113549.1.1.1'), derNull]),
      derBits(derSeq([derInt(key.modulus), derInt(key.publicExponent)])),
    ]);

/// Certificato X.509 v3 autofirmato (SHA256withRSA).
Uint8List selfSignedCert(SigningKey key, {String cn = 'D. Face Studio', int serial = 1}) {
  final name = derSeq([
    derSet([
      derSeq([derOid('2.5.4.3'), derUtf8(cn)])
    ])
  ]);
  final alg = derSeq([derOid('1.2.840.113549.1.1.11'), derNull]);
  final tbs = derSeq([
    tlv(0xa0, derInt(BigInt.two)),
    derInt(BigInt.from(serial)),
    alg,
    name,
    derSeq([derUtcTime('250101000000Z'), derGenTime('20751231235959Z')]),
    name,
    publicKeyInfo(key),
  ]);
  return derSeq([tbs, alg, derBits(_rsaSign(key, tbs))]);
}

// ---------------- firma v2 ----------------
Uint8List _u32(int v) => (ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List();
Uint8List _u64(int v) => (ByteData(8)..setUint64(0, v, Endian.little)).buffer.asUint8List();
Uint8List _lp(List<int> b) => Uint8List.fromList([..._u32(b.length), ...b]);

Uint8List _chunkDigest(List<Uint8List> sections) {
  const chunk = 1 << 20;
  final digests = BytesBuilder(copy: false);
  var count = 0;
  for (final s in sections) {
    for (var i = 0; i < s.length; i += chunk) {
      final end = min(i + chunk, s.length);
      final d = SHA256Digest()
        ..update(Uint8List.fromList([0xa5, ..._u32(end - i)]), 0, 5)
        ..update(s, i, end - i);
      final out = Uint8List(32);
      d.doFinal(out, 0);
      digests.add(out);
      count++;
    }
  }
  return _sha256([0x5a, ..._u32(count), ...digests.takeBytes()]);
}

/// Firma l'archivio con lo schema APK v2 e restituisce l'APK completo.
Uint8List signApkV2(ZipParts zip, SigningKey key, Uint8List cert) {
  const alg = 0x0103; // RSASSA-PKCS1-v1_5 con SHA2-256
  final eocdForDigest = Uint8List.fromList(zip.eocd);
  ByteData.sublistView(eocdForDigest).setUint32(16, zip.entries.length, Endian.little);
  final digest = _chunkDigest([zip.entries, zip.centralDirectory, eocdForDigest]);
  final digests = _lp(_lp([..._u32(alg), ..._lp(digest)]));
  final signedData = Uint8List.fromList([...digests, ..._lp(_lp(cert)), ..._lp(const [])]);
  final sig = _rsaSign(key, signedData);
  final signer = [..._lp(signedData), ..._lp(_lp([..._u32(alg), ..._lp(sig)])), ..._lp(publicKeyInfo(key))];
  final value = _lp(_lp(signer));
  final pair = [..._u64(4 + value.length), ..._u32(0x7109871a), ...value];
  final size = pair.length + 8 + 16;
  final block = [..._u64(size), ...pair, ..._u64(size), ...'APK Sig Block 42'.codeUnits];
  final eocd = Uint8List.fromList(zip.eocd);
  ByteData.sublistView(eocd).setUint32(16, zip.entries.length + block.length, Endian.little);
  final out = BytesBuilder(copy: false)
    ..add(zip.entries)
    ..add(block)
    ..add(zip.centralDirectory)
    ..add(eocd);
  return out.takeBytes();
}
