// Port of org.apache.poi.hssf.usermodel.HSSFWorkbook
library;

import 'dart:typed_data';

import '../../poifs/filesystem/poifs_file_system.dart';
import '../../ss/formula/ast.dart';
import '../../ss/formula/parser.dart';
import '../../ss/usermodel/cell_style.dart';
import '../../ss/usermodel/cell_type.dart';
import '../../ss/usermodel/cell_value.dart';
import '../../ss/usermodel/font.dart';
import '../../ss/usermodel/workbook.dart';
import '../../ss/util/cell_range_address.dart';
import '../model/hssf_styles_table.dart';
import '../record/bof_record.dart';
import '../record/boundsheet_record.dart';
import '../record/cell_records.dart';
import '../record/cf_header_record.dart';
import '../record/cf_rule_record.dart';
import '../record/dimensions_record.dart';
import '../record/dv_record.dart';
import '../record/dval_record.dart';
import '../record/eof_record.dart';
import '../record/formula/ptg_codec.dart';
import '../record/hyperlink_record.dart';
import '../record/record.dart';
import '../record/record_factory.dart';
import '../record/record_input_stream.dart';
import '../record/row_record.dart';
import '../record/sheet_records.dart';
import '../record/sst_record.dart';
import '../record/style_records.dart';
import 'hssf_cell.dart';
import 'hssf_cell_style.dart';
import 'hssf_conditional_formatting.dart';
import 'hssf_conditional_formatting_rule.dart';
import 'hssf_creation_helper.dart';
import 'hssf_data_validation.dart';
import 'hssf_font.dart';
import 'hssf_hyperlink.dart';
import 'hssf_sheet.dart';
import '../../hpsf/document_summary_information.dart';
import '../../hpsf/summary_information.dart';
import '../../ss/usermodel/header_footer.dart';
import '../record/header_footer_records.dart';
import '../record/page_layout_records.dart';
import '../record/protection_records.dart';

class HSSFWorkbook implements Workbook {
  final List<HSSFSheet> _sheets = [];
  HSSFStylesTable stylesTable = HSSFStylesTable.createDefault();

  SummaryInformation? summaryInformation;
  DocumentSummaryInformation? documentSummaryInformation;

  SummaryInformation createInformationProperties() {
    return summaryInformation ??= SummaryInformation();
  }

  DocumentSummaryInformation createDocumentSummaryInformation() {
    return documentSummaryInformation ??= DocumentSummaryInformation();
  }

  HSSFWorkbook();

  factory HSSFWorkbook.fromBytes(Uint8List bytes) {
    return HSSFWorkbook.fromFileSystem(POIFSFileSystem.open(bytes));
  }

  factory HSSFWorkbook.fromFileSystem(POIFSFileSystem poifs) {
    final wbName = poifs.hasEntry('Workbook') ? 'Workbook' : 'Book';
    final stream = poifs.createDocumentInputStream(wbName);

    final ris = RecordInputStream.fromBytes(stream.data);
    final records = RecordFactory.createRecords(ris);

    final wb = HSSFWorkbook();

    // Localizar SSTRecord, BoundSheetRecords e os records de estilo (FONT/XF/
    // FORMAT/PALETTE), estes ultimos vivendo nos "Workbook Globals" (antes do
    // primeiro BOF de planilha), junto com os demais records ja procurados
    // aqui do mesmo jeito (varredura da lista completa).
    SSTRecord? sst;
    final boundSheets = <BoundSheetRecord>[];
    final fonts = <HSSFFontRecord>[];
    final xfs = <ExtendedFormatRecord>[];
    final formats = <FormatRecord>[];
    PaletteRecord? palette;

    for (final r in records) {
      switch (r) {
        case SSTRecord():
          sst = r;
        case BoundSheetRecord():
          boundSheets.add(r);
        case HSSFFontRecord():
          fonts.add(r);
        case ExtendedFormatRecord():
          xfs.add(r);
        case FormatRecord():
          formats.add(r);
        case PaletteRecord():
          palette = r;
      }
    }

    if (fonts.isNotEmpty || xfs.isNotEmpty) {
      wb.stylesTable = HSSFStylesTable()
        ..fonts.addAll(fonts)
        ..xfs.addAll(xfs)
        ..formats.addAll(formats)
        ..palette = palette;
    }

    // Criar planilhas a partir dos BoundSheetRecords
    for (final bs in boundSheets) {
      final sheet = wb.createSheet(bs.sheetName);
      if (bs.bofOffset > 0 && bs.bofOffset < stream.data.length) {
        final sheetRis = RecordInputStream.fromBytes(stream.data.sublist(bs.bofOffset));
        _parseSheetRecords(sheet, sheetRis, sst, wb.stylesTable);
      }
    }

    if (poifs.hasEntry(SummaryInformation.defaultStreamName)) {
      try {
        final s = poifs
            .createDocumentInputStream(SummaryInformation.defaultStreamName);
        wb.summaryInformation = SummaryInformation.fromBytes(s.data);
      } catch (_) {}
    }

    if (poifs.hasEntry(DocumentSummaryInformation.defaultStreamName)) {
      try {
        final s = poifs.createDocumentInputStream(
            DocumentSummaryInformation.defaultStreamName);
        wb.documentSummaryInformation =
            DocumentSummaryInformation.fromBytes(s.data);
      } catch (_) {}
    }

    return wb;
  }

  static void _parseSheetRecords(
    HSSFSheet sheet,
    RecordInputStream ris,
    SSTRecord? sst,
    HSSFStylesTable stylesTable,
  ) {
    FormulaRecord? lastFormulaRecord;
    HSSFCell? lastFormulaCell;
    CFHeaderRecord? activeCFHeader;
    final activeCFRules = <HSSFConditionalFormattingRule>[];

    void flushCF() {
      if (activeCFHeader != null) {
        sheet.conditionalFormattings.add(
          HSSFConditionalFormatting.fromRecords(activeCFHeader!, List.of(activeCFRules)),
        );
        activeCFHeader = null;
        activeCFRules.clear();
      }
    }

    while (ris.hasNextRecord()) {
      ris.nextRecord();
      if (ris.sid == EOFRecord.recordSid && recordsParsed) break;
      final record = RecordFactory.createRecord(ris);
      if (record is EOFRecord) break;

      switch (record) {
        case RowRecord(:final rowNumber):
          sheet.createRow(rowNumber);
        case LabelSSTRecord(:final row, :final column, :final sstIndex, :final xfIndex):
          final cell = sheet.createRow(row).createCell(column);
          final text = (sst != null && sstIndex < sst.uniqueStrings)
              ? sst.getString(sstIndex)
              : '';
          cell.setCellValue(text);
          cell.cellStyle = HSSFCellStyle(stylesTable, xfIndex);
        case NumberRecord(:final row, :final column, :final value, :final xfIndex):
          final cell = sheet.createRow(row).createCell(column);
          cell.setCellValue(value);
          cell.cellStyle = HSSFCellStyle(stylesTable, xfIndex);
        case RKRecord(:final row, :final column, :final xfIndex):
          final cell = sheet.createRow(row).createCell(column);
          cell.setCellValue(record.value);
          cell.cellStyle = HSSFCellStyle(stylesTable, xfIndex);
        case MulRKRecord(:final row, :final firstColumn, :final numColumns):
          final r = sheet.createRow(row);
          for (var i = 0; i < numColumns; i++) {
            final cell = r.createCell(firstColumn + i);
            cell.setCellValue(record.valueAt(i));
            cell.cellStyle = HSSFCellStyle(stylesTable, record.xfs[i]);
          }
        case MulBlankRecord(:final row, :final firstColumn, :final numColumns):
          final r = sheet.createRow(row);
          for (var i = 0; i < numColumns; i++) {
            final cell = r.createCell(firstColumn + i);
            cell.cellStyle = HSSFCellStyle(stylesTable, record.xfs[i]);
          }
        case LabelRecord(:final row, :final column, :final value, :final xfIndex):
          final cell = sheet.createRow(row).createCell(column);
          cell.setCellValue(value);
          cell.cellStyle = HSSFCellStyle(stylesTable, xfIndex);
        case BoolErrRecord(:final row, :final column, :final value, :final isError, :final xfIndex):
          final cell = sheet.createRow(row).createCell(column);
          if (isError) {
            cell.setCellValue(const ErrorValue('#VALUE!'));
          } else {
            cell.setCellValue(value != 0);
          }
          cell.cellStyle = HSSFCellStyle(stylesTable, xfIndex);
        case FormulaRecord(:final row, :final column, :final value, :final xfIndex, :final tokenBytes, :final isStringResult):
          final cell = sheet.createRow(row).createCell(column);
          if (tokenBytes != null) {
            final formulaText = exprToFormula(decodePtgBytesToFormula(tokenBytes));
            cell.setCellValue(FormulaValue(formulaText, cached: isStringResult ? const TextValue('') : NumberValue(value)));
          } else {
            cell.setCellValue(value);
          }
          cell.cellStyle = HSSFCellStyle(stylesTable, xfIndex);
          lastFormulaRecord = record;
          lastFormulaCell = cell;
        case StringRecord(:final text):
          if (lastFormulaRecord != null && lastFormulaCell != null) {
            final formulaText = lastFormulaCell.cellFormula ?? '';
            lastFormulaCell.setCellValue(FormulaValue(formulaText, cached: TextValue(text)));
          }
        case MergeCellsRecord(:final regions):
          for (final reg in regions) {
            sheet.addMergedRegion(reg);
          }
        case ColumnInfoRecord(:final firstCol, :final lastCol, :final colWidth):
          final widthInChars = colWidth / 256.0;
          for (var c = firstCol; c <= lastCol; c++) {
            sheet.setColumnWidth(c, widthInChars);
          }
        case DefaultColWidthRecord(:final width):
          sheet.defaultColumnWidth = width.toDouble();
        case WindowTwoRecord(:final displayGridlines, :final displayRowColHeadings):
          sheet.displayGridlines = displayGridlines;
          sheet.displayRowColHeadings = displayRowColHeadings;
        case PaneRecord(:final x, :final y):
          sheet.createFreezePane(x, y);
        case AutoFilterInfoRecord(:final numEntries):
          // se autofiltro presente, salva um range padrao cobrindo as colunas
          sheet.setAutoFilter(CellRangeAddress(0, 0, 0, numEntries > 0 ? numEntries - 1 : 0));
        case HyperlinkRecord():
          sheet.setHyperlink(HSSFHyperlink.fromRecord(record));
        case CFHeaderRecord():
          flushCF();
          activeCFHeader = record;
        case CFRuleRecord():
          activeCFRules.add(HSSFConditionalFormattingRule.fromRecord(record));
        case DVRecord():
          sheet.addValidationData(HSSFDataValidation.fromRecord(record));
        case DVALRecord():
          // cabeçalho processado junto aos registros DV
          break;
        case LeftMarginRecord(:final margin):
          sheet.pageMargins.left = margin;
        case RightMarginRecord(:final margin):
          sheet.pageMargins.right = margin;
        case TopMarginRecord(:final margin):
          sheet.pageMargins.top = margin;
        case BottomMarginRecord(:final margin):
          sheet.pageMargins.bottom = margin;
        case HeaderRecord(:final text):
          final h = Header.fromRawText(text);
          sheet.header.left = h.left;
          sheet.header.center = h.center;
          sheet.header.right = h.right;
        case FooterRecord(:final text):
          final f = Footer.fromRawText(text);
          sheet.footer.left = f.left;
          sheet.footer.center = f.center;
          sheet.footer.right = f.right;
        case HorizontalPageBreakRecord(:final breaks):
          for (final b in breaks) {
            sheet.setRowBreak(b);
          }
        case VerticalPageBreakRecord(:final breaks):
          for (final b in breaks) {
            sheet.setColumnBreak(b);
          }
        case PrintSetupRecord():
          sheet.printSetup.paperSize = record.paperSize;
          sheet.printSetup.scale = record.scale;
          sheet.printSetup.pageStart = record.pageStart;
          sheet.printSetup.fitWidth = record.fitWidth;
          sheet.printSetup.fitHeight = record.fitHeight;
          sheet.printSetup.landscape = record.landscape;
          sheet.printSetup.copies = record.copies;
        case ProtectRecord(:final isProtected):
          sheet.sheetProtection.isProtected = isProtected;
        case PasswordRecord(:final passwordHash):
          sheet.sheetProtection.passwordHashInt = passwordHash;
        case BlankRecord(:final row, :final column, :final xfIndex):
          final cell = sheet.createRow(row).createCell(column);
          cell.cellStyle = HSSFCellStyle(stylesTable, xfIndex);
      }
      if (record is! CFHeaderRecord && record is! CFRuleRecord) {
        flushCF();
      }
      if (record is! FormulaRecord) {
        lastFormulaRecord = null;
        lastFormulaCell = null;
      }
    }
    flushCF();
  }

  static bool get recordsParsed => true;

  @override
  int get numberOfSheets => _sheets.length;

  @override
  Iterable<HSSFSheet> get sheets => List.unmodifiable(_sheets);

  @override
  HSSFCreationHelper getCreationHelper() => HSSFCreationHelper(this);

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

  int getSheetIndex(Object sheetOrName) {
    if (sheetOrName is HSSFSheet) return _sheets.indexOf(sheetOrName);
    if (sheetOrName is String) {
      final u = sheetOrName.toUpperCase();
      return _sheets.indexWhere((s) => s.sheetName.toUpperCase() == u);
    }
    return -1;
  }

  void removeSheetAt(int index) => _sheets.removeAt(index);

  @override
  int createDataFormat(String format) => stylesTable.putFormat(format);

  @override
  CellStyle createCellStyle() {
    final idx = stylesTable.createXf();
    return HSSFCellStyle(stylesTable, idx);
  }

  @override
  Font createFont() {
    // Adiciona uma fonte NOVA (sem deduplicar): createFont() deve sempre
    // devolver uma fonte independente que o chamador pode editar a vontade,
    // sem risco de acidentalmente aliasing com a fonte default (indice 0)
    // ou com qualquer outra ja existente no pool (ao contrario de putFont,
    // usado internamente por HSSFCellStyle.setFont ao *aplicar* uma fonte).
    stylesTable.fonts.add(HSSFFontRecord());
    return HSSFFont(stylesTable, stylesTable.fonts.length - 1);
  }

  @override
  Uint8List saveToBytes({String? password}) {
    final sst = SSTRecord();
    final wbRecords = <Record>[BOFRecord.createWorkbook()];

    // Records de estilo (Workbook Globals): ordem canonica do BIFF8 e
    // BOF -> FONT* -> FORMAT* -> XF* -> (STYLE*) -> PALETTE (se houver) ->
    // BoundSheet* -> SST -> EOF. Emitidos logo apos o BOF inicial e antes
    // dos BoundSheetRecords, para que o offset de cada BOF de planilha
    // (calculado abaixo) ja considere esses bytes.
    wbRecords.addAll(stylesTable.fonts);
    wbRecords.addAll(stylesTable.formats);
    wbRecords.addAll(stylesTable.xfs);
    final customPalette = stylesTable.palette;
    if (customPalette != null) wbRecords.add(customPalette);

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

      // DefaultColWidth e ColumnInfoRecords
      if (sheet.defaultColumnWidth != 8.0) {
        sRecords.add(DefaultColWidthRecord(sheet.defaultColumnWidth.toInt()));
      }
      final sortedCols = sheet.columnWidths.keys.toList()..sort();
      for (final col in sortedCols) {
        final w = sheet.columnWidths[col]!;
        sRecords.add(ColumnInfoRecord(
          firstCol: col,
          lastCol: col,
          colWidth: (w * 256).toInt(),
        ));
      }

      var maxRow = 0;
      var maxCol = 0;

      for (final row in sheet.rows) {
        if (row.rowNum > maxRow) maxRow = row.rowNum;
        sRecords.add(RowRecord(rowNumber: row.rowNum));

        for (final cell in row.cells) {
          if (cell.columnIndex > maxCol) maxCol = cell.columnIndex;
          final xfIndex = cell.cellStyle?.index ?? 0x000F;
          switch (cell.cellType) {
            case CellType.string:
              final idx = sst.addString(cell.stringCellValue);
              sRecords.add(LabelSSTRecord(row: cell.rowIndex, column: cell.columnIndex, sstIndex: idx, xfIndex: xfIndex));
            case CellType.numeric:
              sRecords.add(NumberRecord(row: cell.rowIndex, column: cell.columnIndex, value: cell.numericCellValue, xfIndex: xfIndex));
            case CellType.boolean:
              sRecords.add(BoolErrRecord.boolVal(row: cell.rowIndex, column: cell.columnIndex, value: cell.booleanCellValue, xfIndex: xfIndex));
            case CellType.error:
              sRecords.add(BoolErrRecord.errorVal(row: cell.rowIndex, column: cell.columnIndex, errorCode: 0x0F, xfIndex: xfIndex));
            case CellType.formula:
              final formulaText = cell.cellFormula;
              Uint8List? tokens;
              if (formulaText != null) {
                try {
                  tokens = encodeFormulaToPtgBytes(parseFormula(formulaText));
                } catch (_) {
                  tokens = null;
                }
              }
              final cellVal = cell.value;
              final isStr = cellVal is FormulaValue && cellVal.cached is TextValue;
              sRecords.add(FormulaRecord(
                row: cell.rowIndex,
                column: cell.columnIndex,
                value: isStr ? 0 : cell.numericCellValue,
                tokenBytes: tokens,
                xfIndex: xfIndex,
                isStringResult: isStr,
              ));
              if (isStr) {
                final text = (cellVal.cached as TextValue).value;
                sRecords.add(StringRecord(text));
              }
            default:
              sRecords.add(BlankRecord(row: cell.rowIndex, column: cell.columnIndex, xfIndex: xfIndex));
          }
        }
      }

      // Inserir DimensionsRecord logo antes dos records de linhas/celulas
      final dimPos = sRecords.indexWhere((r) => r is RowRecord);
      final insertPos = dimPos >= 0 ? dimPos : sRecords.length;
      sRecords.insert(insertPos, DimensionsRecord(firstRow: 0, lastRow: maxRow, firstCol: 0, lastCol: maxCol));

      // WindowTwo e Pane
      final win2 = WindowTwoRecord();
      win2.displayGridlines = sheet.displayGridlines;
      win2.displayRowColHeadings = sheet.displayRowColHeadings;
      if (sheet.freezePaneColSplit > 0 || sheet.freezePaneRowSplit > 0) {
        win2.freezePanes = true;
        sRecords.add(PaneRecord(
          x: sheet.freezePaneColSplit,
          y: sheet.freezePaneRowSplit,
          topRow: sheet.freezePaneRowSplit,
          leftColumn: sheet.freezePaneColSplit,
        ));
      }
      sRecords.add(win2);

      // Margins
      sRecords.add(TopMarginRecord(sheet.pageMargins.top));
      sRecords.add(BottomMarginRecord(sheet.pageMargins.bottom));
      sRecords.add(LeftMarginRecord(sheet.pageMargins.left));
      sRecords.add(RightMarginRecord(sheet.pageMargins.right));

      // Header & Footer
      final hText = sheet.header.toRawText();
      if (hText.isNotEmpty) {
        sRecords.add(HeaderRecord(hText));
      }
      final fText = sheet.footer.toRawText();
      if (fText.isNotEmpty) {
        sRecords.add(FooterRecord(fText));
      }

      // Page Breaks
      if (sheet.rowBreaks.isNotEmpty) {
        sRecords.add(HorizontalPageBreakRecord(sheet.rowBreaks));
      }
      if (sheet.colBreaks.isNotEmpty) {
        sRecords.add(VerticalPageBreakRecord(sheet.colBreaks));
      }

      // PrintSetup
      final ps = sheet.printSetup;
      sRecords.add(PrintSetupRecord(
        paperSize: ps.paperSize,
        scale: ps.scale,
        pageStart: ps.pageStart,
        fitWidth: ps.fitWidth,
        fitHeight: ps.fitHeight,
        options: ps.landscape ? 0x02 : 0x00,
        headerMargin: sheet.pageMargins.header,
        footerMargin: sheet.pageMargins.footer,
        copies: ps.copies,
      ));

      // Protection
      if (sheet.isProtected) {
        sRecords.add(ProtectRecord(isProtected: true));
        if (sheet.sheetProtection.passwordHashInt != null) {
          sRecords.add(PasswordRecord(sheet.sheetProtection.passwordHashInt!));
        }
      }

      // MergeCellsRecord
      if (sheet.mergedRegions.isNotEmpty) {
        sRecords.add(MergeCellsRecord(sheet.mergedRegions));
      }

      // AutoFilterInfoRecord
      if (sheet.autoFilter != null) {
        final range = sheet.autoFilter!;
        final numCols = range.lastCol - range.firstCol + 1;
        sRecords.add(AutoFilterInfoRecord(numCols));
      }

      // HyperlinkRecords
      for (final hl in sheet.hyperlinks) {
        sRecords.add(hl.record);
      }

      // ConditionalFormatting records (CFHeaderRecord + CFRuleRecords)
      for (final cf in sheet.conditionalFormattings) {
        sRecords.add(cf.createHeaderRecord());
        for (final rule in cf.rules) {
          sRecords.add(rule.createCFRuleRecord());
        }
      }

      // DataValidation records (DVALRecord + DVRecords)
      if (sheet.getDataValidations().isNotEmpty) {
        sRecords.add(DVALRecord(dvNo: sheet.getDataValidations().length));
        for (final dv in sheet.getDataValidations()) {
          sRecords.add(dv.createDVRecord());
        }
      }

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

    final streams = <String, Uint8List>{'Workbook': wbStreamBytes};
    if (summaryInformation != null) {
      streams[SummaryInformation.defaultStreamName] =
          summaryInformation!.toBytes();
    }
    if (documentSummaryInformation != null) {
      streams[DocumentSummaryInformation.defaultStreamName] =
          documentSummaryInformation!.toBytes();
    }

    // Empacotar em um POIFS OLE2 FileSystem
    return POIFSFileSystem.createPackage(streams);
  }
}

// Aliases para consts de CellType
const cellTypeNumeric = CellType.numeric;
const cellTypeString = CellType.string;
const cellTypeFormula = CellType.formula;
