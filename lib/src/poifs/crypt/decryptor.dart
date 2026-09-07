// Port of org.apache.poi.poifs.crypt.Decryptor
library;

import 'dart:typed_data';

import '../filesystem/poifs_file_system.dart';
import 'agile_decryptor.dart';
import 'encryption_info.dart';
import 'standard_decryptor.dart';

abstract class Decryptor {
  static const String DEFAULT_PASSWORD = 'VelvetSweatshop';
  static const String DEFAULT_POIFS_ENTRY = 'EncryptedPackage';

  final EncryptionInfo encryptionInfo;

  Decryptor(this.encryptionInfo);

  static Decryptor getInstance(EncryptionInfo info) {
    switch (info.mode) {
      case EncryptionMode.agile:
        return AgileDecryptor(info);
      case EncryptionMode.standard:
        return StandardDecryptor(info);
    }
  }

  /// Verifica a senha fornecida para o workbook.
  bool verifyPassword(String password);

  /// Descriptografa o pacote e retorna os bytes do arquivo ZIP (.xlsx).
  Uint8List getData(POIFSFileSystem fs) {
    final dis = fs.createDocumentInputStream(DEFAULT_POIFS_ENTRY);
    return decryptPackage(dis.data);
  }

  /// Descriptografa os bytes brutos do stream EncryptedPackage.
  Uint8List decryptPackage(Uint8List encryptedPackageData);
}
