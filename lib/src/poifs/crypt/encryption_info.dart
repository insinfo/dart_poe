// Port of org.apache.poi.poifs.crypt.EncryptionInfo
library;

import 'dart:convert';
import 'dart:typed_data';

import '../../common/xml/dom.dart';
import '../filesystem/document_input_stream.dart';
import '../filesystem/poifs_file_system.dart';

enum EncryptionMode {
  standard,
  agile,
}

class StandardEncryptionHeader {
  final int flags;
  final int sizeExtra;
  final int algId;
  final int algIdHash;
  final int keySize; // bits, e.g. 128
  final int providerType;
  final int reserved1;
  final int reserved2;
  final String cspName;

  StandardEncryptionHeader({
    required this.flags,
    required this.sizeExtra,
    required this.algId,
    required this.algIdHash,
    required this.keySize,
    required this.providerType,
    required this.reserved1,
    required this.reserved2,
    required this.cspName,
  });
}

class StandardEncryptionVerifier {
  final int saltSize;
  final Uint8List salt;
  final Uint8List encryptedVerifier;
  final int verifierHashSize;
  final Uint8List encryptedVerifierHash;
  final int spinCount;

  StandardEncryptionVerifier({
    required this.saltSize,
    required this.salt,
    required this.encryptedVerifier,
    required this.verifierHashSize,
    required this.encryptedVerifierHash,
    this.spinCount = 50000,
  });
}

class AgileEncryptionHeader {
  final int saltSize;
  final int blockSize;
  final int keyBits;
  final int hashSize;
  final String cipherAlgorithm;
  final String cipherChaining;
  final String hashAlgorithm;
  final Uint8List salt;

  AgileEncryptionHeader({
    required this.saltSize,
    required this.blockSize,
    required this.keyBits,
    required this.hashSize,
    required this.cipherAlgorithm,
    required this.cipherChaining,
    required this.hashAlgorithm,
    required this.salt,
  });
}

class AgileEncryptionVerifier {
  final int spinCount;
  final int saltSize;
  final int blockSize;
  final int keyBits;
  final int hashSize;
  final String cipherAlgorithm;
  final String cipherChaining;
  final String hashAlgorithm;
  final Uint8List salt;
  final Uint8List encryptedVerifierHashInput;
  final Uint8List encryptedVerifierHashValue;
  final Uint8List encryptedKeyValue;

  AgileEncryptionVerifier({
    required this.spinCount,
    required this.saltSize,
    required this.blockSize,
    required this.keyBits,
    required this.hashSize,
    required this.cipherAlgorithm,
    required this.cipherChaining,
    required this.hashAlgorithm,
    required this.salt,
    required this.encryptedVerifierHashInput,
    required this.encryptedVerifierHashValue,
    required this.encryptedKeyValue,
  });
}

class EncryptionInfo {
  final EncryptionMode mode;
  final int versionMajor;
  final int versionMinor;
  final int encryptionFlags;

  StandardEncryptionHeader? standardHeader;
  StandardEncryptionVerifier? standardVerifier;

  AgileEncryptionHeader? agileHeader;
  AgileEncryptionVerifier? agileVerifier;

  EncryptionInfo(this.mode)
      : versionMajor = mode == EncryptionMode.agile ? 4 : 4,
        versionMinor = mode == EncryptionMode.agile ? 4 : 2,
        encryptionFlags = mode == EncryptionMode.agile ? 0x0040 : 0x0024;

  EncryptionInfo._({
    required this.mode,
    required this.versionMajor,
    required this.versionMinor,
    required this.encryptionFlags,
  });

  factory EncryptionInfo.fromFileSystem(POIFSFileSystem fs) {
    final DocumentInputStream dis = fs.createDocumentInputStream('EncryptionInfo');
    return EncryptionInfo.fromBytes(dis.data);
  }

  factory EncryptionInfo.fromBytes(Uint8List bytes) {
    if (bytes.length < 8) {
      throw const FormatException('Stream EncryptionInfo muito curto.');
    }
    final bd = ByteData.sublistView(bytes);
    final versionMajor = bd.getUint16(0, Endian.little);
    final versionMinor = bd.getUint16(2, Endian.little);
    final encryptionFlags = bd.getUint32(4, Endian.little);

    if (versionMajor == 4 && versionMinor == 4) {
      // Agile encryption: XML descriptor follows at byte offset 8
      final info = EncryptionInfo._(
        mode: EncryptionMode.agile,
        versionMajor: versionMajor,
        versionMinor: versionMinor,
        encryptionFlags: encryptionFlags,
      );
      _parseAgileXml(info, bytes.sublist(8));
      return info;
    } else if (versionMajor >= 2 && versionMajor <= 4 && versionMinor == 2) {
      // Standard encryption: binary descriptor
      final info = EncryptionInfo._(
        mode: EncryptionMode.standard,
        versionMajor: versionMajor,
        versionMinor: versionMinor,
        encryptionFlags: encryptionFlags,
      );
      _parseStandardBinary(info, bytes, 8);
      return info;
    } else {
      throw FormatException(
        'Modo de criptografia nao suportado: v$versionMajor.$versionMinor flags=0x${encryptionFlags.toRadixString(16)}',
      );
    }
  }

  static void _parseStandardBinary(EncryptionInfo info, Uint8List bytes, int offset) {
    final bd = ByteData.sublistView(bytes);
    var pos = offset;

    final headerSize = bd.getUint32(pos, Endian.little);
    pos += 4;

    final flags = bd.getUint32(pos, Endian.little);
    final sizeExtra = bd.getUint32(pos + 4, Endian.little);
    final algId = bd.getUint32(pos + 8, Endian.little);
    final algIdHash = bd.getUint32(pos + 12, Endian.little);
    final keySize = bd.getUint32(pos + 16, Endian.little);
    final providerType = bd.getUint32(pos + 20, Endian.little);
    final reserved1 = bd.getUint32(pos + 24, Endian.little);
    final reserved2 = bd.getUint32(pos + 28, Endian.little);

    // CSP Name: UTF-16LE characters until null terminator or end of header
    final cspStart = pos + 32;
    final cspEnd = offset + 4 + headerSize;
    final cspUnits = <int>[];
    for (var i = cspStart; i + 1 < cspEnd; i += 2) {
      final code = bd.getUint16(i, Endian.little);
      if (code == 0) break;
      cspUnits.add(code);
    }
    final cspName = String.fromCharCodes(cspUnits);

    info.standardHeader = StandardEncryptionHeader(
      flags: flags,
      sizeExtra: sizeExtra,
      algId: algId,
      algIdHash: algIdHash,
      keySize: keySize,
      providerType: providerType,
      reserved1: reserved1,
      reserved2: reserved2,
      cspName: cspName,
    );

    // Verifier follows immediately after header
    pos = offset + 4 + headerSize;
    final saltSize = bd.getUint32(pos, Endian.little);
    pos += 4;

    final salt = bytes.sublist(pos, pos + saltSize);
    pos += saltSize;

    final encryptedVerifier = bytes.sublist(pos, pos + 16);
    pos += 16;

    final verifierHashSize = bd.getUint32(pos, Endian.little);
    pos += 4;

    final encryptedVerifierHash = bytes.sublist(pos, pos + 32);

    info.standardVerifier = StandardEncryptionVerifier(
      saltSize: saltSize,
      salt: salt,
      encryptedVerifier: encryptedVerifier,
      verifierHashSize: verifierHashSize,
      encryptedVerifierHash: encryptedVerifierHash,
    );
  }

  static void _parseAgileXml(EncryptionInfo info, Uint8List xmlBytes) {
    // Trim any trailing null or whitespace bytes
    var end = xmlBytes.length;
    while (end > 0 && xmlBytes[end - 1] == 0) {
      end--;
    }
    final xmlStr = utf8.decode(xmlBytes.sublist(0, end));
    final doc = XmlDocument.parse(xmlStr);
    final root = doc.rootElement;

    // keyData
    final keyDataEl = root.descendants.firstWhere(
      (e) => e.localName == 'keyData',
      orElse: () => throw const FormatException('Elemento keyData ausente no XML de criptografia Agile.'),
    );

    info.agileHeader = AgileEncryptionHeader(
      saltSize: int.tryParse(keyDataEl.getAttribute('saltSize') ?? '') ?? 16,
      blockSize: int.tryParse(keyDataEl.getAttribute('blockSize') ?? '') ?? 16,
      keyBits: int.tryParse(keyDataEl.getAttribute('keyBits') ?? '') ?? 128,
      hashSize: int.tryParse(keyDataEl.getAttribute('hashSize') ?? '') ?? 64,
      cipherAlgorithm: keyDataEl.getAttribute('cipherAlgorithm') ?? 'AES',
      cipherChaining: keyDataEl.getAttribute('cipherChaining') ?? 'ChainingModeCBC',
      hashAlgorithm: keyDataEl.getAttribute('hashAlgorithm') ?? 'SHA512',
      salt: base64.decode(keyDataEl.getAttribute('saltValue') ?? ''),
    );

    // encryptedKey (inside keyEncryptors/keyEncryptor)
    final encKeyEl = root.descendants.firstWhere(
      (e) => e.localName == 'encryptedKey',
      orElse: () => throw const FormatException('Elemento encryptedKey ausente no XML de criptografia Agile.'),
    );

    info.agileVerifier = AgileEncryptionVerifier(
      spinCount: int.tryParse(encKeyEl.getAttribute('spinCount') ?? '') ?? 100000,
      saltSize: int.tryParse(encKeyEl.getAttribute('saltSize') ?? '') ?? 16,
      blockSize: int.tryParse(encKeyEl.getAttribute('blockSize') ?? '') ?? 16,
      keyBits: int.tryParse(encKeyEl.getAttribute('keyBits') ?? '') ?? 128,
      hashSize: int.tryParse(encKeyEl.getAttribute('hashSize') ?? '') ?? 64,
      cipherAlgorithm: encKeyEl.getAttribute('cipherAlgorithm') ?? 'AES',
      cipherChaining: encKeyEl.getAttribute('cipherChaining') ?? 'ChainingModeCBC',
      hashAlgorithm: encKeyEl.getAttribute('hashAlgorithm') ?? 'SHA512',
      salt: base64.decode(encKeyEl.getAttribute('saltValue') ?? ''),
      encryptedVerifierHashInput: base64.decode(encKeyEl.getAttribute('encryptedVerifierHashInput') ?? ''),
      encryptedVerifierHashValue: base64.decode(encKeyEl.getAttribute('encryptedVerifierHashValue') ?? ''),
      encryptedKeyValue: base64.decode(encKeyEl.getAttribute('encryptedKeyValue') ?? ''),
    );
  }
}
