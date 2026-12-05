"""Prototipo (Python) dell'impacchettamento fatto dall'app sul telefono.

Stesso algoritmo del codice Dart (lib/apk/...): riscrive l'APK modello con i file nuovi,
tutti "stored" e allineati a 4 byte, e lo firma con lo schema APK v2 usando un certificato
X.509 costruito a mano in DER. Serve a verificare l'algoritmo prima di scriverlo in Dart.
Uso: python3 apk_proto.py IN.apk OUT.apk
"""
import hashlib, struct, sys, time, zipfile, zlib
from cryptography.hazmat.primitives.asymmetric import rsa, padding
from cryptography.hazmat.primitives import hashes


# ---------- DER ----------
def der_len(n):
    if n < 0x80: return bytes([n])
    b = n.to_bytes((n.bit_length() + 7) // 8, 'big'); return bytes([0x80 | len(b)]) + b
def tlv(tag, body): return bytes([tag]) + der_len(len(body)) + body
def seq(*items): return tlv(0x30, b''.join(items))
def set_(*items): return tlv(0x31, b''.join(items))
def integer(v):
    b = v.to_bytes(max(1, (v.bit_length() + 7) // 8), 'big')
    if b[0] & 0x80: b = b'\x00' + b
    return tlv(0x02, b)
def oid(dotted):
    p = [int(v) for v in dotted.split('.')]; out = bytes([40 * p[0] + p[1]])
    for v in p[2:]:
        enc = [v & 0x7f]; v >>= 7
        while v: enc.insert(0, 0x80 | (v & 0x7f)); v >>= 7
        out += bytes(enc)
    return tlv(0x06, out)
NULL = b'\x05\x00'
def bitstring(b): return tlv(0x03, b'\x00' + b)
def utf8(s): return tlv(0x0c, s.encode())
def utctime(s): return tlv(0x17, s.encode())
def gentime(s): return tlv(0x18, s.encode())


def make_cert(priv, cn='D. Face Studio'):
    pub = priv.public_key().public_numbers()
    spki = seq(seq(oid('1.2.840.113549.1.1.1'), NULL), bitstring(seq(integer(pub.n), integer(pub.e))))
    name = seq(set_(seq(oid('2.5.4.3'), utf8(cn))))
    alg = seq(oid('1.2.840.113549.1.1.11'), NULL)
    tbs = seq(tlv(0xa0, integer(2)), integer(int(time.time()) | 1), alg, name,
              seq(utctime('250101000000Z'), gentime('20751231235959Z')), name, spki)
    sig = priv.sign(tbs, padding.PKCS1v15(), hashes.SHA256())
    return seq(tbs, alg, bitstring(sig)), spki


# ---------- zip ----------
def build_zip(entries):
    """entries: lista (nome, dati). Tutto stored, dati allineati a 4 byte."""
    out = bytearray(); cd = bytearray()
    for name, data in entries:
        nb = name.encode(); crc = zlib.crc32(data) & 0xffffffff
        off = len(out); base = off + 30 + len(nb)
        pad = (4 - base % 4) % 4
        out += struct.pack('<IHHHHHIIIHH', 0x04034b50, 10, 0, 0, 0, 0x21, crc, len(data), len(data), len(nb), pad)
        out += nb + b'\x00' * pad + data
        cd += struct.pack('<IHHHHHHIIIHHHHHII', 0x02014b50, 10, 10, 0, 0, 0, 0x21, crc, len(data), len(data), len(nb), 0, 0, 0, 0, 0, off) + nb
    cd_off = len(out)
    eocd = struct.pack('<IHHHHIIH', 0x06054b50, 0, 0, len(entries), len(entries), len(cd), cd_off, 0)
    return bytes(out), bytes(cd), eocd


# ---------- firma v2 ----------
def chunk_digest(sections):
    chunks = []
    for s in sections:
        for i in range(0, len(s), 1 << 20):
            c = s[i:i + (1 << 20)]
            chunks.append(hashlib.sha256(b'\xa5' + struct.pack('<I', len(c)) + c).digest())
    return hashlib.sha256(b'\x5a' + struct.pack('<I', len(chunks)) + b''.join(chunks)).digest()
def lp(b): return struct.pack('<I', len(b)) + b


def sign_v2(entries_blob, cd, eocd, priv, cert, spki):
    # durante il calcolo, l'EOCD punta all'inizio del blocco di firma (= fine delle voci)
    eocd_d = eocd[:16] + struct.pack('<I', len(entries_blob)) + eocd[20:]
    digest = chunk_digest([entries_blob, cd, eocd_d])
    ALG = 0x0103  # RSASSA-PKCS1-v1_5 con SHA2-256
    digests = lp(lp(struct.pack('<I', ALG) + lp(digest)))
    signed_data = digests + lp(lp(cert)) + lp(b'')
    sig = priv.sign(signed_data, padding.PKCS1v15(), hashes.SHA256())
    signer = lp(signed_data) + lp(lp(struct.pack('<I', ALG) + lp(sig))) + lp(spki)
    value = lp(lp(signer))
    pair = struct.pack('<QI', 4 + len(value), 0x7109871a) + value
    size = len(pair) + 8 + 16
    block = struct.pack('<Q', size) + pair + struct.pack('<Q', size) + b'APK Sig Block 42'
    cd_off = len(entries_blob) + len(block)
    eocd_f = eocd[:16] + struct.pack('<I', cd_off) + eocd[20:]
    return entries_blob + block + cd + eocd_f


def main():
    src, dst = sys.argv[1], sys.argv[2]
    z = zipfile.ZipFile(src)
    entries = [(n, z.read(n)) for n in z.namelist() if not n.startswith('META-INF/')]
    blob, cd, eocd = build_zip(entries)
    priv = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    cert, spki = make_cert(priv)
    open(dst, 'wb').write(sign_v2(blob, cd, eocd, priv, cert, spki))
    print('scritto', dst)


if __name__ == '__main__':
    main()
