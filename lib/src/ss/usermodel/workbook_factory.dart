// port of org.apache.poi.ss.usermodel.WorkbookFactory (subconjunto MVP)
//
// Detecta o formato pelos bytes iniciais (FileMagic) e cria o Workbook. Por ora
// so XSSF (.xlsx); .xls (OLE2) e uma fase posterior.
library;

import 'dart:typed_data';

import '../../hssf/usermodel/hssf_workbook.dart';
import '../../xssf/usermodel/xssf_workbook.dart';
import 'workbook.dart';

class WorkbookFactory {
  WorkbookFactory._();

  static Workbook create(Uint8List bytes) {
    if (_isOle2(bytes)) {
      return HSSFWorkbook.fromBytes(bytes);
    }
    if (_isZip(bytes)) {
      return XSSFWorkbook.fromBytes(bytes);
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
