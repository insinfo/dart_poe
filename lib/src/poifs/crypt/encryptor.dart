// Port of org.apache.poi.poifs.crypt.Encryptor
library;

import 'dart:typed_data';

import 'agile_encryptor.dart';
import 'encryption_info.dart';
import 'standard_encryptor.dart';

abstract class Encryptor {
  final EncryptionInfo encryptionInfo;

  Encryptor(this.encryptionInfo);

  static Encryptor getInstance(EncryptionInfo info) {
    switch (info.mode) {
      case EncryptionMode.agile:
        return AgileEncryptor(info);
      case EncryptionMode.standard:
        return StandardEncryptor(info);
    }
  }

  /// Cifra os bytes de um pacote [plainPackageData] usando a [password] e retorna
  /// os streams OLE2 necessários para compor o arquivo criptografado ('EncryptionInfo' e 'EncryptedPackage').
  Map<String, Uint8List> encrypt(Uint8List plainPackageData, String password);
}
