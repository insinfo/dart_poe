// Port of org.apache.poi.xssf.eventusermodel.XSSFBReader
library;

import 'dart:typed_data';
import '../../common/io/little_endian_input.dart';
import '../../ooxml/opc/opc_package.dart';
import '../../ooxml/opc/package_part.dart';
import '../../ooxml/opc/packaging_uri_helper.dart';
import '../../ss/util/cell_reference.dart';
import '../binary/xssfb_parser.dart';
import '../binary/xssfb_record_type.dart';
import '../binary/xssfb_shared_strings_table.dart';
import '../binary/xssfb_sheet_handler.dart';
import '../binary/xssfb_utils.dart';
import '../usermodel/xssf_workbook.dart';

class XSSFBSheetRef {
  final String relId;
  final String name;
  final String partName;
  final PackagePart part;

  XSSFBSheetRef({
    required this.relId,
    required this.name,
    required this.partName,
    required this.part,
  });

  Uint8List getBytes() => part.getBytes();
}

/// Leitor para arquivos de planilha binária do Excel (.xlsb).
class XSSFBReader {
  final OPCPackage package;
  final PackagePart workbookPart;
  final List<XSSFBSheetRef> _sheets = [];
  XSSFBSharedStringsTable? _sharedStringsTable;

  XSSFBReader(this.package) : workbookPart = _findWorkbookPart(package) {
    _loadSheets();
  }

  factory XSSFBReader.fromBytes(Uint8List bytes) {
    final pkg = OPCPackage.open(bytes);
    return XSSFBReader(pkg);
  }

  static PackagePart _findWorkbookPart(OPCPackage pkg) {
    final part = pkg.getPart('/xl/workbook.bin') ??
        pkg.parts.where((p) => p.partName.endsWith('workbook.bin')).firstOrNull;
    if (part != null) return part;
    throw FormatException('Parte /xl/workbook.bin não encontrada no pacote XLSB');
  }

  void _loadSheets() {
    final wbBytes = workbookPart.getBytes();
    final parser = _SheetRefLoader(wbBytes);
    parser.parse();

    final wbRels = workbookPart.getRelationships();
    for (final s in parser.parsedSheets) {
      final rel = wbRels.byId(s.relId);
      if (rel != null) {
        final fullPartName = PackagingURIHelper.resolvePartName(
          workbookPart.partName,
          rel.target,
        );
        final sheetPart = package.getPart(fullPartName);
        if (sheetPart != null) {
          _sheets.add(XSSFBSheetRef(
            relId: s.relId,
            name: s.name,
            partName: fullPartName,
            part: sheetPart,
          ));
        }
      }
    }
  }

  /// Retorna a tabela de strings compartilhadas (/xl/sharedStrings.bin).
  XSSFBSharedStringsTable? getSharedStringsTable() {
    if (_sharedStringsTable != null) return _sharedStringsTable;
    final sstPart = package.getPart('/xl/sharedStrings.bin') ??
        package.parts
            .where((p) => p.partName.endsWith('sharedStrings.bin'))
            .firstOrNull;
    if (sstPart != null) {
      _sharedStringsTable = XSSFBSharedStringsTable.fromBytes(sstPart.getBytes());
    }
    return _sharedStringsTable;
  }

  /// Lista de referências de todas as planilhas contidas no arquivo.
  List<XSSFBSheetRef> get sheets => List.unmodifiable(_sheets);

  /// Executa o parser sobre uma planilha usando o handler fornecido.
  void parseSheet(XSSFBSheetRef sheetRef, XSSFBSheetContentsHandler handler) {
    final sst = getSharedStringsTable();
    final sheetParser = XSSFBSheetHandler.fromBytes(
      sheetRef.getBytes(),
      stringsTable: sst,
      handler: handler,
    );
    sheetParser.parse();
  }

  /// Converte o arquivo .xlsb para uma instância em memória de [XSSFWorkbook].
  XSSFWorkbook toWorkbook() {
    final wb = XSSFWorkbook();
    final sst = getSharedStringsTable();

    for (final sheetRef in _sheets) {
      final sheet = wb.createSheet(sheetRef.name);
      final handler = _WorkbookBuildingHandler(sheet);
      final sheetParser = XSSFBSheetHandler.fromBytes(
        sheetRef.getBytes(),
        stringsTable: sst,
        handler: handler,
      );
      sheetParser.parse();
    }

    return wb;
  }
}

class _ParsedSheet {
  final String relId;
  final String name;
  _ParsedSheet(this.relId, this.name);
}

class _SheetRefLoader extends XSSFBParser {
  final List<_ParsedSheet> parsedSheets = [];

  _SheetRefLoader(Uint8List bytes)
      : super(LittleEndianByteArrayInputStream(bytes));

  @override
  void handleRecord(int recordType, Uint8List data) {
    if (recordType == XSSFBRecordType.brtBundleSh.id) {
      if (data.length < 8) return;
      var offset = 8; // pular hsState(4) + iTabID(4)
      final sbRel = StringBuffer();
      offset += XSSFBUtils.readXLWideString(data, offset, sbRel);
      final relId = sbRel.toString();

      final sbName = StringBuffer();
      if (offset < data.length) {
        XSSFBUtils.readXLWideString(data, offset, sbName);
      }
      final name = sbName.toString();
      if (relId.isNotEmpty) {
        parsedSheets.add(_ParsedSheet(relId, name));
      }
    }
  }
}

class _WorkbookBuildingHandler implements XSSFBSheetContentsHandler {
  final dynamic sheet; // XSSFSheet
  dynamic _currentRow; // XSSFRow

  _WorkbookBuildingHandler(this.sheet);

  @override
  void startRow(int rowNum) {
    _currentRow = sheet.createRow(rowNum);
  }

  @override
  void endRow(int rowNum) {
    _currentRow = null;
  }

  @override
  void cell(String cellRef, dynamic value, {int? styleIndex, String? formula}) {
    if (_currentRow == null) return;
    final cr = CellReference(cellRef);
    final c = _currentRow.createCell(cr.col);
    if (value is String) {
      c.setCellValue(value);
    } else if (value is num) {
      c.setCellValue(value.toDouble());
    } else if (value is bool) {
      c.setCellValue(value);
    }
  }
}
