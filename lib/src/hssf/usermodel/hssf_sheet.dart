// Port of org.apache.poi.hssf.usermodel.HSSFSheet
library;

import '../../ss/usermodel/data_validation.dart';
import '../../ss/usermodel/data_validation_helper.dart';
import '../../ss/usermodel/drawing.dart';
import '../../ss/usermodel/header_footer.dart';
import '../../ss/usermodel/page_margin.dart';
import '../../ss/usermodel/print_setup.dart';
import '../../ss/usermodel/sheet.dart';
import '../../ss/usermodel/sheet_conditional_formatting.dart';
import '../../ss/usermodel/sheet_protection.dart';
import '../../ss/util/cell_range_address.dart';
import 'hssf_conditional_formatting.dart';
import 'hssf_data_validation.dart';
import 'hssf_data_validation_helper.dart';
import 'hssf_hyperlink.dart';
import 'hssf_row.dart';
import 'hssf_sheet_conditional_formatting.dart';
import 'hssf_workbook.dart';

class HSSFSheet implements Sheet {
  final HSSFWorkbook workbook;
  @override
  final String sheetName;

  final Map<int, HSSFRow> _rows = {};
  final List<CellRangeAddress> _merges = [];
  CellRangeAddress? _autoFilter;
  final Map<String, HSSFHyperlink> _hyperlinks = {};
  final List<HSSFDataValidation> _dataValidations = [];
  final List<HSSFConditionalFormatting> _conditionalFormattings = [];
  SheetProtection _sheetProtection = SheetProtection();
  Header _header = Header();
  Footer _footer = Footer();
  final PrintSetup _printSetup = PrintSetup();
  final PageMargin _pageMargins = PageMargin();
  final Set<int> _rowBreaks = {};
  final Set<int> _colBreaks = {};

  HSSFSheet(this.workbook, this.sheetName);

  @override
  HSSFRow createRow(int rownum) =>
      _rows.putIfAbsent(rownum, () => HSSFRow(this, rownum));

  @override
  HSSFRow? getRow(int rownum) => _rows[rownum];

  @override
  Iterable<HSSFRow> get rows {
    final keys = _rows.keys.toList()..sort();
    return keys.map((k) => _rows[k]!);
  }

  @override
  int get firstRowNum =>
      _rows.isEmpty ? -1 : _rows.keys.reduce((a, b) => a < b ? a : b);

  @override
  int get lastRowNum =>
      _rows.isEmpty ? -1 : _rows.keys.reduce((a, b) => a > b ? a : b);

  @override
  int get physicalNumberOfRows => _rows.length;

  @override
  int addMergedRegion(CellRangeAddress region) {
    _merges.add(region);
    return _merges.length - 1;
  }

  @override
  List<CellRangeAddress> get mergedRegions => List.unmodifiable(_merges);

  @override
  CellRangeAddress? get autoFilter => _autoFilter;

  @override
  void setAutoFilter(CellRangeAddress range) => _autoFilter = range;

  @override
  DataValidationHelper getDataValidationHelper() => const HSSFDataValidationHelper();

  @override
  List<HSSFDataValidation> getDataValidations() => List.unmodifiable(_dataValidations);

  @override
  void addValidationData(DataValidation dataValidation) {
    if (dataValidation is HSSFDataValidation) {
      _dataValidations.add(dataValidation);
    }
  }

  @override
  SheetConditionalFormatting getSheetConditionalFormatting() =>
      HSSFSheetConditionalFormatting(this);

  List<HSSFConditionalFormatting> get conditionalFormattings =>
      _conditionalFormattings;

  @override
  SheetProtection get sheetProtection => _sheetProtection;

  @override
  bool get isProtected => _sheetProtection.isProtected;

  @override
  void protectSheet(String? password, {String? algorithm}) {
    _sheetProtection.setPassword(password, algorithm: algorithm ?? 'xor');
  }

  @override
  bool validateSheetPassword(String password) =>
      _sheetProtection.validatePassword(password);

  @override
  Header get header => _header;

  @override
  Footer get footer => _footer;

  @override
  PrintSetup get printSetup => _printSetup;

  @override
  PageMargin get pageMargins => _pageMargins;

  @override
  List<int> get rowBreaks => (_rowBreaks.toList()..sort());

  @override
  List<int> get colBreaks => (_colBreaks.toList()..sort());

  @override
  void setRowBreak(int row) => _rowBreaks.add(row);

  @override
  void removeRowBreak(int row) => _rowBreaks.remove(row);

  @override
  void setColumnBreak(int column) => _colBreaks.add(column);

  @override
  void removeColumnBreak(int column) => _colBreaks.remove(column);

  HSSFHyperlink? getHyperlink(int row, int col) => _hyperlinks['$row:$col'];

  void setHyperlink(HSSFHyperlink link) {
    for (var r = link.firstRow; r <= link.lastRow; r++) {
      for (var c = link.firstColumn; c <= link.lastColumn; c++) {
        _hyperlinks['$r:$c'] = link;
      }
    }
  }

  void removeHyperlink(int row, int col) {
    final link = _hyperlinks.remove('$row:$col');
    if (link != null) {
      for (var r = link.firstRow; r <= link.lastRow; r++) {
        for (var c = link.firstColumn; c <= link.lastColumn; c++) {
          _hyperlinks.remove('$r:$c');
        }
      }
    }
  }

  List<HSSFHyperlink> get hyperlinks {
    final set = <HSSFHyperlink>{};
    set.addAll(_hyperlinks.values);
    return set.toList();
  }

  double defaultColumnWidth = 8.0;
  final Map<int, double> _columnWidths = {};
  bool displayGridlines = true;
  bool displayRowColHeadings = true;
  int freezePaneColSplit = 0;
  int freezePaneRowSplit = 0;

  @override
  void setColumnWidth(int columnIndex, double widthInChars) {
    _columnWidths[columnIndex] = widthInChars;
  }

  @override
  double? getColumnWidth(int columnIndex) =>
      _columnWidths[columnIndex] ?? defaultColumnWidth;

  Map<int, double> get columnWidths => Map.unmodifiable(_columnWidths);

  void createFreezePane(int colSplit, int rowSplit) {
    freezePaneColSplit = colSplit;
    freezePaneRowSplit = rowSplit;
  }

  Drawing createDrawingPatriarch() {
    throw UnsupportedError('Desenhos em .xls (ddf/Escher) nao implementados nesta fatia');
  }
}
