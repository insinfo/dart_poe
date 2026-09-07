import 'dart:convert';
import 'dart:typed_data';

import 'package:poe/src/common/crypto/aes.dart';
import 'package:poe/src/common/crypto/hmac.dart';
import 'package:poe/src/common/crypto/md5.dart';
import 'package:poe/src/common/crypto/rc4.dart';
import 'package:poe/src/common/crypto/sha1.dart';
import 'package:poe/src/common/crypto/sha256.dart';
import 'package:poe/src/common/crypto/sha512.dart';
import 'package:test/test.dart';

String _toHex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

void main() {
  group('Pure Dart Cryptography Primitives', () {
    test('MD5 RFC 1321 vectors', () {
      expect(_toHex(md5([])), 'd41d8cd98f00b204e9800998ecf8427e');
      expect(
        _toHex(md5(utf8.encode('The quick brown fox jumps over the lazy dog'))),
        '9e107d9d372bb6826bd81d3542a419d6',
      );
    });

    test('SHA-1 FIPS 180-4 vectors', () {
      expect(_toHex(sha1([])), 'da39a3ee5e6b4b0d3255bfef95601890afd80709');
      expect(
        _toHex(sha1(utf8.encode('The quick brown fox jumps over the lazy dog'))),
        '2fd4e1c67a2d28fced849ee1bb76e7391b93eb12',
      );
    });

    test('SHA-256 FIPS 180-4 vectors', () {
      expect(
        _toHex(sha256([])),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
      expect(
        _toHex(sha256(utf8.encode('The quick brown fox jumps over the lazy dog'))),
        'd7a8fbb307d7809469ca9abcb0082e4f8d5651e46d3cdb762d02d0bf37c9e592',
      );
    });

    test('SHA-512 FIPS 180-4 vectors', () {
      expect(
        _toHex(sha512([])),
        'cf83e1357eefb8bdf1542850d66d8007d620e4050b5715dc83f4a921d36ce9ce47d0d13c5d85f2b0ff8318d2877eec2f63b931bd47417a81a538327af927da3e',
      );
      expect(
        _toHex(sha512(utf8.encode('abc'))),
        'ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f',
      );
    });

    test('HMAC-SHA1 and HMAC-SHA256 vectors', () {
      final key = utf8.encode('key');
      final data = utf8.encode('The quick brown fox jumps over the lazy dog');
      expect(
        _toHex(hmacSha1(key, data)),
        'de7c9b85b8b78aa6bc8a7a36f70a90701c9db4d9',
      );
      expect(
        _toHex(hmacSha256(key, data)),
        'f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8',
      );
      expect(
        hmacSha512(key, data).length,
        64,
      );
    });

    test('RC4 encryption and decryption round-trip', () {
      final key = utf8.encode('Key');
      final plain = utf8.encode('Plaintext');
      final cipher = RC4(key).encrypt(plain);
      expect(_toHex(cipher).toUpperCase(), 'BBF316E8D940AF0AD3');

      final dec = RC4(key).decrypt(cipher);
      expect(utf8.decode(dec), 'Plaintext');
    });

    test('AES-128 standard vector and round-trip (ECB & CBC)', () {
      final key = Uint8List(16);
      final pt = Uint8List(16);
      final aes = AES(key);

      final ct = aes.encryptBlock(pt);
      expect(_toHex(ct), '66e94bd4ef8a2c3b884cfa59ca342b2e');
      expect(aes.decryptBlock(ct), pt);

      // ECB 32 bytes
      final pt32 = Uint8List.fromList(List.generate(32, (i) => i));
      final ecbEnc = aes.encryptECB(pt32);
      expect(aes.decryptECB(ecbEnc), pt32);

      // CBC 32 bytes
      final iv = Uint8List.fromList(List.generate(16, (i) => 0xA0 + i));
      final cbcEnc = aes.encryptCBC(pt32, iv);
      expect(aes.decryptCBC(cbcEnc, iv), pt32);
    });

    test('AES-256 standard vector and round-trip (ECB & CBC)', () {
      final key256 = Uint8List(32);
      final pt = Uint8List(16);
      final aes256 = AES(key256);

      final ct = aes256.encryptBlock(pt);
      // NIST AES-256 with 32 zero key and 16 zero block: dc95c078a2408989ad48a21492842087
      expect(_toHex(ct), 'dc95c078a2408989ad48a21492842087');
      expect(aes256.decryptBlock(ct), pt);

      final pt48 = Uint8List.fromList(List.generate(48, (i) => (i * 7) & 0xFF));
      final iv = Uint8List.fromList(List.generate(16, (i) => 0x55 ^ i));
      final cbcEnc = aes256.encryptCBC(pt48, iv);
      expect(aes256.decryptCBC(cbcEnc, iv), pt48);
    });
  });
}
