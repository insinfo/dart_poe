// port of org.apache.poi.ss.usermodel.WorkbookFactory (subconjunto MVP)
//
// Detecta o formato pelos bytes iniciais (FileMagic) e cria o Workbook. Por ora
// so XSSF (.xlsx); .xls (OLE2) e uma fase posterior.
library;

import 'dart:typed_data';

import '../../hssf/usermodel/hssf_workbook.dart';
import '../../poifs/crypt/decryptor.dart';
import '../../poifs/crypt/encryption_info.dart';
import '../../poifs/filesystem/poifs_file_system.dart';
import '../../xssf/eventusermodel/xssfb_reader.dart';
import '../../xssf/usermodel/xssf_workbook.dart';
import '../../ooxml/opc/opc_package.dart';
import 'workbook.dart';

class WorkbookFactory {
  WorkbookFactory._();

  static Workbook create(Uint8List bytes, {String? password}) {
    if (_isOle2(bytes)) {
      final fs = POIFSFileSystem.open(bytes);
      if (fs.hasEntry('EncryptionInfo')) {
        final info = EncryptionInfo.fromFileSystem(fs);
        final decryptor = Decryptor.getInstance(info);
        final pwd = password ?? Decryptor.DEFAULT_PASSWORD;
        if (!decryptor.verifyPassword(pwd)) {
          throw FormatException(
            password == null
                ? 'Workbook protegido com senha. Forneca o parametro password.'
                : 'Senha incorreta para o workbook.',
          );
        }
        final decryptedBytes = decryptor.getData(fs);
        return create(decryptedBytes, password: password);
      }
      return HSSFWorkbook.fromFileSystem(fs);
    }
    if (_isZip(bytes)) {
      final pkg = OPCPackage.open(bytes);
      if (pkg.getPart('/xl/workbook.bin') != null ||
          pkg.parts.any((p) => p.partName.endsWith('workbook.bin'))) {
        final reader = XSSFBReader(pkg);
        return reader.toWorkbook();
      }
      return XSSFWorkbook.fromPackage(pkg);
    }
    throw const FormatException('Formato de arquivo desconhecido.');
  }

  static bool _isZip(Uint8List b) =>
      b.length >= 4 &&
      b[0] == 0x50 &&
      b[1] == 0x4b &&
      (b[2] == 0x03 || b[2] == 0x05 || b[2] == 0x07);

  static bool _isOle2(Uint8List b) =>
      b.length >= 8 &&
      b[0] == 0xd0 &&
      b[1] == 0xcf &&
      b[2] == 0x11 &&
      b[3] == 0xe0 &&
      b[4] == 0xa1 &&
      b[5] == 0xb1 &&
      b[6] == 0x1a &&
      b[7] == 0xe1;
}
