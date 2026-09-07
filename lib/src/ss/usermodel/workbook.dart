// port of org.apache.poi.ss.usermodel.Workbook (subconjunto MVP)
library;

import 'dart:typed_data';

import 'cell_style.dart';
import 'creation_helper.dart';
import 'font.dart';
import 'sheet.dart';

abstract class Workbook {
  /// Cria uma planilha nova (nome auto se nulo) e a anexa.
  Sheet createSheet([String? sheetName]);

  int get numberOfSheets;
  Sheet getSheetAt(int index);
  Sheet? getSheet(String name);
  Iterable<Sheet> get sheets;

  /// Retorna o auxiliar de criacao para hyperlinks, formulas, etc.
  CreationHelper getCreationHelper();

  /// Cria um estilo novo no pool e retorna-o.
  CellStyle createCellStyle();

  /// Cria uma fonte nova e retorna-a.
  Font createFont();

  /// Registra (ou reaproveita) uma format string e retorna seu numFmtId.
  int createDataFormat(String format);

  /// Serializa o workbook para bytes (.xlsx ou .xls).
  /// Se [password] for fornecida, grava o arquivo criptografado por senha em contêiner OLE2.
  Uint8List saveToBytes({String? password});
}
