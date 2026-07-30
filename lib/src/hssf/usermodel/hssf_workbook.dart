// Port of org.apache.poi.hssf.usermodel.HSSFWorkbook
library;

import 'dart:typed_data';

import '../../common/io/little_endian_output.dart';
import '../../poifs/filesystem/poifs_file_system.dart';
import '../../poifs/property/property.dart';
import '../../poifs/property/property_table.dart';
import '../../poifs/storage/bat_block.dart';
import '../../poifs/storage/header_block.dart';
import '../../ss/usermodel/cell_style.dart';
import '../../ss/usermodel/cell_type.dart';
import '../../ss/usermodel/font.dart';
import '../../ss/usermodel/workbook.dart';
import '../record/bof_record.dart';
import '../record/boundsheet_record.dart';
import '../record/cell_records.dart';
import '../record/dimensions_record.dart';
import '../record/eof_record.dart';
import '../record/record.dart';
import '../record/record_factory.dart';
import '../record/record_input_stream.dart';
import '../record/row_record.dart';
import '../record/sst_record.dart';
import 'hssf_sheet.dart';

class HSSFWorkbook implements Workbook {
  final List<HSSFSheet> _sheets = [];

  HSSFWorkbook();

  factory HSSFWorkbook.fromBytes(Uint8List bytes) {
    final poifs = POIFSFileSystem.open(bytes);
    final wbName = poifs.hasEntry('Workbook') ? 'Workbook' : 'Book';
    final stream = poifs.createDocumentInputStream(wbName);

    final ris = RecordInputStream.fromBytes(stream.data);
    final records = RecordFactory.createRecords(ris);

    final wb = HSSFWorkbook();

    // Localizar SSTRecord e BoundSheetRecords
    SSTRecord? sst;
    final boundSheets = <BoundSheetRecord>[];

    for (final r in records) {
      if (r is SSTRecord) sst = r;
      if (r is BoundSheetRecord) boundSheets.add(r);
    }

    // Criar planilhas a partir dos BoundSheetRecords
    for (final bs in boundSheets) {
      final sheet = wb.createSheet(bs.sheetName);
      if (bs.bofOffset > 0 && bs.bofOffset < stream.data.length) {
        final sheetRis = RecordInputStream.fromBytes(stream.data.sublist(bs.bofOffset));
        _parseSheetRecords(sheet, sheetRis, sst);
      }
    }

    return wb;
  }

  static void _parseSheetRecords(HSSFSheet sheet, RecordInputStream ris, SSTRecord? sst) {
    while (ris.hasNextRecord()) {
      ris.nextRecord();
      if (ris.sid == EOFRecord.recordSid && recordsParsed) break;
      final record = RecordFactory.createRecord(ris);
      if (record is EOFRecord) break;

      switch (record) {
        case RowRecord(:final rowNumber):
          sheet.createRow(rowNumber);
        case LabelSSTRecord(:final row, :final column, :final sstIndex):
          final cell = sheet.createRow(row).createCell(column);
          final text = (sst != null && sstIndex < sst.uniqueStrings)
              ? sst.getString(sstIndex)
              : '';
          cell.setCellValue(text);
        case NumberRecord(:final row, :final column, :final value):
          final cell = sheet.createRow(row).createCell(column);
          cell.setCellValue(value);
        case FormulaRecord(:final row, :final column, :final value):
          final cell = sheet.createRow(row).createCell(column);
          cell.setCellValue(value);
        case BlankRecord(:final row, :final column):
          sheet.createRow(row).createCell(column);
      }
    }
  }

  static bool get recordsParsed => true;

  @override
  int get numberOfSheets => _sheets.length;

  @override
  Iterable<HSSFSheet> get sheets => List.unmodifiable(_sheets);

  @override
  HSSFSheet createSheet([String? name]) {
    final sName = name ?? 'Sheet${_sheets.length + 1}';
    final sheet = HSSFSheet(this, sName);
    _sheets.add(sheet);
    return sheet;
  }

  @override
  HSSFSheet? getSheet(String name) {
    final u = name.toUpperCase();
    return _sheets.where((s) => s.sheetName.toUpperCase() == u).firstOrNull;
  }

  @override
  HSSFSheet getSheetAt(int index) => _sheets[index];

  @override
  int getSheetIndex(Object sheetOrName) {
    if (sheetOrName is HSSFSheet) return _sheets.indexOf(sheetOrName);
    if (sheetOrName is String) {
      final u = sheetOrName.toUpperCase();
      return _sheets.indexWhere((s) => s.sheetName.toUpperCase() == u);
    }
    return -1;
  }

  @override
  void removeSheetAt(int index) => _sheets.removeAt(index);

  @override
  int createDataFormat(String format) => 0;

  @override
  CellStyle createCellStyle() {
    throw UnsupportedError('CellStyle em .xls BIFF8 nao implementado nesta fatia');
  }

  @override
  Font createFont() {
    throw UnsupportedError('Font em .xls BIFF8 nao implementado nesta fatia');
  }

  @override
  Uint8List saveToBytes() {
    final sst = SSTRecord();
    final wbRecords = <Record>[BOFRecord.createWorkbook()];

    final boundSheetRecords = <BoundSheetRecord>[];
    for (final sheet in _sheets) {
      final bs = BoundSheetRecord(sheetName: sheet.sheetName);
      boundSheetRecords.add(bs);
      wbRecords.add(bs);
    }

    // Coletar celulas e strings compartilhadas
    final sheetRecordLists = <List<Record>>[];
    for (final sheet in _sheets) {
      final sRecords = <Record>[BOFRecord.createSheet()];
      var maxRow = 0;
      var maxCol = 0;

      for (final row in sheet.rows) {
        if (row.rowNum > maxRow) maxRow = row.rowNum;
        sRecords.add(RowRecord(rowNumber: row.rowNum));

        for (final cell in row.cells) {
          if (cell.columnIndex > maxCol) maxCol = cell.columnIndex;
          switch (cell.cellType) {
            case cellTypeString:
            final idx = sst.addString(cell.stringCellValue);
            sRecords.add(LabelSSTRecord(row: cell.rowIndex, column: cell.columnIndex, sstIndex: idx));
            case cellTypeNumeric:
            sRecords.add(NumberRecord(row: cell.rowIndex, column: cell.columnIndex, value: cell.numericCellValue));
            case cellTypeFormula:
            sRecords.add(FormulaRecord(row: cell.rowIndex, column: cell.columnIndex, value: cell.numericCellValue));
            default:
            sRecords.add(BlankRecord(row: cell.rowIndex, column: cell.columnIndex));
          }
        }
      }

      sRecords.insert(1, DimensionsRecord(firstRow: 0, lastRow: maxRow, firstCol: 0, lastCol: maxCol));
      sRecords.add(const EOFRecord());
      sheetRecordLists.add(sRecords);
    }

    wbRecords.add(sst);
    wbRecords.add(const EOFRecord());

    // Calcular offsets de BOF de cada planilha
    var currentOffset = 0;
    for (final r in wbRecords) {
      currentOffset += r.recordSize;
    }

    for (var i = 0; i < _sheets.length; i++) {
      boundSheetRecords[i].bofOffset = currentOffset;
      for (final r in sheetRecordLists[i]) {
        currentOffset += r.recordSize;
      }
    }

    // Serializar todas as BIFF records no stream Workbook
    final wbStreamBuilder = BytesBuilder(copy: false);
    for (final r in wbRecords) {
      wbStreamBuilder.add(r.serializeToBytes());
    }
    for (final sList in sheetRecordLists) {
      for (final r in sList) {
        wbStreamBuilder.add(r.serializeToBytes());
      }
    }

    final wbStreamBytes = wbStreamBuilder.toBytes();

    // Empacotar em um POIFS OLE2 FileSystem
    return _buildOle2FileSystem(wbStreamBytes);
  }

  static Uint8List _buildOle2FileSystem(Uint8List wbStreamBytes) {
    const sectorSize = 512;
    const miniCutoff = 4096;

    final isMini = wbStreamBytes.length < miniCutoff;

    // Setor 0: Mini Stream (se < 4096) ou Primeiro Setor do Workbook (se >= 4096)
    final root = RootProperty(startBlock: isMini ? 0 : -2, size: isMini ? _ceilSector(wbStreamBytes.length, sectorSize) : 0);
    final doc = DocumentProperty(
      name: 'Workbook',
      startBlock: 0,
      size: wbStreamBytes.length,
    );
    root.children.add(doc);
    root.childPropertyIndex = 1;

    final propTable = PropertyTable.parse(Uint8List.fromList([
      ...root.toBytes(),
      ...doc.toBytes(),
    ]));
    final propBytes = propTable.toBytes();

    final sectors = <Uint8List>[];

    if (isMini) {
      // 1. Mini Stream no Setor 0 (e subsequentes se necessário)
      final miniSectorsCount = _ceilSector(wbStreamBytes.length, 64) ~/ 64;
      final miniFatValues = List<int>.generate(miniSectorsCount, (i) => i == miniSectorsCount - 1 ? BATConstants.endOfChain : i + 1);
      final miniFatBlock = BATBlock(miniFatValues);

      final paddedWb = Uint8List(_ceilSector(wbStreamBytes.length, sectorSize));
      paddedWb.setRange(0, wbStreamBytes.length, wbStreamBytes);

      for (var i = 0; i < paddedWb.length ~/ sectorSize; i++) {
        sectors.add(paddedWb.sublist(i * sectorSize, (i + 1) * sectorSize));
      }

      final propSectorIdx = sectors.length;
      final paddedProp = Uint8List(_ceilSector(propBytes.length, sectorSize));
      paddedProp.setRange(0, propBytes.length, propBytes);
      for (var i = 0; i < paddedProp.length ~/ sectorSize; i++) {
        sectors.add(paddedProp.sublist(i * sectorSize, (i + 1) * sectorSize));
      }

      final miniFatSectorIdx = sectors.length;
      sectors.add(miniFatBlock.toBytes(sectorSize));

      final fatSectorIdx = sectors.length;
      final fatValues = List<int>.filled(sectors.length + 1, BATConstants.endOfChain);
      for (var i = 0; i < propSectorIdx - 1; i++) {
        fatValues[i] = i + 1;
      }
      fatValues[propSectorIdx - 1] = BATConstants.endOfChain; // fim do mini stream
      fatValues[propSectorIdx] = BATConstants.endOfChain; // fim do prop table
      fatValues[miniFatSectorIdx] = BATConstants.endOfChain; // fim do mini fat
      fatValues[fatSectorIdx] = BATConstants.fatSector;

      sectors.add(BATBlock(fatValues).toBytes(sectorSize));

      final header = HeaderBlock(
        bigBlockSize: sectorSize,
        bATCount: 1,
        propertyStart: propSectorIdx,
        sbatStart: miniFatSectorIdx,
        sbatCount: 1,
        xbatStart: -2,
        xbatCount: 0,
        bATArray: [fatSectorIdx],
      );

      final result = BytesBuilder(copy: false);
      result.add(header.toBytes());
      for (final s in sectors) {
        result.add(s);
      }
      return result.toBytes();
    } else {
      // Stream principal grande (>= 4096 bytes)
      final wbSectorsCount = _ceilSector(wbStreamBytes.length, sectorSize) ~/ sectorSize;
      final paddedWb = Uint8List(wbSectorsCount * sectorSize);
      paddedWb.setRange(0, wbStreamBytes.length, wbStreamBytes);

      for (var i = 0; i < wbSectorsCount; i++) {
        sectors.add(paddedWb.sublist(i * sectorSize, (i + 1) * sectorSize));
      }

      final propSectorIdx = sectors.length;
      final paddedProp = Uint8List(_ceilSector(propBytes.length, sectorSize));
      paddedProp.setRange(0, propBytes.length, propBytes);
      for (var i = 0; i < paddedProp.length ~/ sectorSize; i++) {
        sectors.add(paddedProp.sublist(i * sectorSize, (i + 1) * sectorSize));
      }

      final fatSectorIdx = sectors.length;
      final fatValues = List<int>.filled(sectors.length + 1, BATConstants.endOfChain);
      for (var i = 0; i < wbSectorsCount - 1; i++) {
        fatValues[i] = i + 1;
      }
      fatValues[wbSectorsCount - 1] = BATConstants.endOfChain;
      fatValues[propSectorIdx] = BATConstants.endOfChain;
      fatValues[fatSectorIdx] = BATConstants.fatSector;

      sectors.add(BATBlock(fatValues).toBytes(sectorSize));

      final header = HeaderBlock(
        bigBlockSize: sectorSize,
        bATCount: 1,
        propertyStart: propSectorIdx,
        sbatStart: -2,
        sbatCount: 0,
        xbatStart: -2,
        xbatCount: 0,
        bATArray: [fatSectorIdx],
      );

      final result = BytesBuilder(copy: false);
      result.add(header.toBytes());
      for (final s in sectors) {
        result.add(s);
      }
      return result.toBytes();
    }
  }

  static int _ceilSector(int size, int sectorSize) {
    return ((size + sectorSize - 1) ~/ sectorSize) * sectorSize;
  }
}

// Aliases para consts de CellType
const cellTypeNumeric = CellType.numeric;
const cellTypeString = CellType.string;
const cellTypeFormula = CellType.formula;
