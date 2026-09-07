// Port of org.apache.poi.xssf.usermodel.XSSFTable, XSSFTableColumn, and XSSFTableStyleInfo
library;

import '../../common/xml/dom.dart';
import '../../ss/usermodel/table.dart';
import '../../ss/util/cell_range_address.dart';
import '../../ss/util/cell_reference.dart';
import 'xssf_relation.dart';
import 'xssf_sheet.dart';

class XSSFTableStyleInfo implements TableStyleInfo {
  @override
  String? name;
  @override
  bool showFirstColumn;
  @override
  bool showLastColumn;
  @override
  bool showRowStripes;
  @override
  bool showColumnStripes;

  XSSFTableStyleInfo({
    this.name = 'TableStyleMedium2',
    this.showFirstColumn = false,
    this.showLastColumn = false,
    this.showRowStripes = true,
    this.showColumnStripes = false,
  });

  factory XSSFTableStyleInfo.fromXml(XmlElement el) {
    return XSSFTableStyleInfo(
      name: el.getAttribute('name'),
      showFirstColumn: el.getAttribute('showFirstColumn') == '1',
      showLastColumn: el.getAttribute('showLastColumn') == '1',
      showRowStripes: el.getAttribute('showRowStripes') == '1',
      showColumnStripes: el.getAttribute('showColumnStripes') == '1',
    );
  }

  XmlElement toXml() {
    final attrs = <XmlAttribute>[];
    if (name != null) attrs.add(XmlAttribute('name', name!));
    attrs.add(XmlAttribute('showFirstColumn', showFirstColumn ? '1' : '0'));
    attrs.add(XmlAttribute('showLastColumn', showLastColumn ? '1' : '0'));
    attrs.add(XmlAttribute('showRowStripes', showRowStripes ? '1' : '0'));
    attrs.add(XmlAttribute('showColumnStripes', showColumnStripes ? '1' : '0'));
    return XmlElement('tableStyleInfo', attrs);
  }
}

class XSSFTableColumn implements TableColumn {
  @override
  int id;

  @override
  String name;

  @override
  String? calculatedColumnFormula;

  @override
  String? totalsRowFormula;

  @override
  String? totalsRowFunction;

  @override
  String? totalsRowLabel;

  XSSFTableColumn({
    required this.id,
    required this.name,
    this.calculatedColumnFormula,
    this.totalsRowFormula,
    this.totalsRowFunction,
    this.totalsRowLabel,
  });

  factory XSSFTableColumn.fromXml(XmlElement el) {
    final id = int.tryParse(el.getAttribute('id') ?? '1') ?? 1;
    final name = el.getAttribute('name') ?? 'Column$id';
    final calcF = el.firstChild('calculatedColumnFormula')?.text;
    final totF = el.firstChild('totalsRowFormula')?.text;
    final totFn = el.getAttribute('totalsRowFunction');
    final totLbl = el.getAttribute('totalsRowLabel');

    return XSSFTableColumn(
      id: id,
      name: name,
      calculatedColumnFormula: calcF,
      totalsRowFormula: totF,
      totalsRowFunction: totFn,
      totalsRowLabel: totLbl,
    );
  }

  XmlElement toXml() {
    final attrs = <XmlAttribute>[
      XmlAttribute('id', '$id'),
      XmlAttribute('name', name),
    ];
    if (totalsRowFunction != null) {
      attrs.add(XmlAttribute('totalsRowFunction', totalsRowFunction!));
    }
    if (totalsRowLabel != null) {
      attrs.add(XmlAttribute('totalsRowLabel', totalsRowLabel!));
    }

    final children = <XmlNode>[];
    if (calculatedColumnFormula != null) {
      children.add(XmlElement('calculatedColumnFormula', [], [XmlText(calculatedColumnFormula!)]));
    }
    if (totalsRowFormula != null) {
      children.add(XmlElement('totalsRowFormula', [], [XmlText(totalsRowFormula!)]));
    }

    return XmlElement('tableColumn', attrs, children);
  }
}

class XSSFTable implements Table {
  final XSSFSheet _sheet;
  String? partName;
  int id;
  @override
  String name;
  @override
  String displayName;

  CellRangeAddress _range;
  @override
  int headerRowCount;
  @override
  int totalsRowCount;

  final List<XSSFTableColumn> _columns = [];
  XSSFTableStyleInfo? _styleInfo;
  bool autoFilter;

  XSSFTable(
    this._sheet, {
    this.id = 1,
    String? name,
    String? displayName,
    CellRangeAddress? range,
    this.headerRowCount = 1,
    this.totalsRowCount = 0,
    this.autoFilter = true,
    this.partName,
    XSSFTableStyleInfo? styleInfo,
  })  : name = name ?? 'Table$id',
        displayName = displayName ?? name ?? 'Table$id',
        _range = range ?? CellRangeAddress(0, 0, 0, 0),
        _styleInfo = styleInfo ?? XSSFTableStyleInfo();

  @override
  XSSFSheet get sheet => _sheet;

  @override
  CellRangeAddress get range => _range;

  @override
  set range(CellRangeAddress val) => _range = val;

  @override
  int get startRow => _range.firstRow;
  @override
  int get endRow => _range.lastRow;
  @override
  int get startCol => _range.firstCol;
  @override
  int get endCol => _range.lastCol;

  @override
  List<XSSFTableColumn> get columns => _columns;

  @override
  TableStyleInfo? get styleInfo => _styleInfo;

  @override
  String? get styleName => _styleInfo?.name;

  @override
  set styleName(String? styleName) {
    _styleInfo ??= XSSFTableStyleInfo();
    _styleInfo!.name = styleName;
  }

  XSSFTableColumn createColumn(String columnName) {
    for (final col in _columns) {
      if (col.name.toLowerCase() == columnName.toLowerCase()) {
        throw ArgumentError('Column "$columnName" already exists in table');
      }
    }
    var maxId = 0;
    for (final col in _columns) {
      if (col.id > maxId) maxId = col.id;
    }
    final newCol = XSSFTableColumn(id: maxId + 1, name: columnName);
    _columns.add(newCol);
    return newCol;
  }

  @override
  TableColumn? findColumnByName(String colName) {
    final lower = colName.toLowerCase();
    for (final col in _columns) {
      if (col.name.toLowerCase() == lower) return col;
    }
    return null;
  }

  int findColumnIndex(String colName) {
    final lower = colName.toLowerCase();
    for (var i = 0; i < _columns.length; i++) {
      if (_columns[i].name.toLowerCase() == lower) return i;
    }
    return -1;
  }

  factory XSSFTable.fromXml(XmlElement root, XSSFSheet sheet, [String? partName]) {
    final id = int.tryParse(root.getAttribute('id') ?? '1') ?? 1;
    final name = root.getAttribute('name') ?? 'Table$id';
    final displayName = root.getAttribute('displayName') ?? name;
    final refStr = root.getAttribute('ref') ?? 'A1';
    final refParts = refStr.split(':');
    CellRangeAddress rng;
    if (refParts.length == 2) {
      final c1 = CellReference(refParts[0]);
      final c2 = CellReference(refParts[1]);
      rng = CellRangeAddress(c1.row, c2.row, c1.col, c2.col);
    } else {
      final c1 = CellReference(refParts[0]);
      rng = CellRangeAddress(c1.row, c1.row, c1.col, c1.col);
    }

    final hCount = int.tryParse(root.getAttribute('headerRowCount') ?? '1') ?? 1;
    final tCount = int.tryParse(root.getAttribute('totalsRowCount') ?? '0') ?? 0;
    final hasAutoFilter = root.firstChild('autoFilter') != null;

    XSSFTableStyleInfo? style;
    final styleEl = root.firstChild('tableStyleInfo');
    if (styleEl != null) {
      style = XSSFTableStyleInfo.fromXml(styleEl);
    }

    final table = XSSFTable(
      sheet,
      id: id,
      name: name,
      displayName: displayName,
      range: rng,
      headerRowCount: hCount,
      totalsRowCount: tCount,
      autoFilter: hasAutoFilter,
      partName: partName,
      styleInfo: style,
    );

    final colsEl = root.firstChild('tableColumns');
    if (colsEl != null) {
      for (final colEl in colsEl.childrenNamed('tableColumn')) {
        table.columns.add(XSSFTableColumn.fromXml(colEl));
      }
    }

    return table;
  }

  String toXml() {
    final startRef =
        CellReference.rowCol(startRow, startCol).formatAsString();
    final endRef = CellReference.rowCol(endRow, endCol).formatAsString();
    final refStr = '$startRef:$endRef';

    final attrs = <XmlAttribute>[
      XmlAttribute('xmlns', XSSFRelation.nsSpreadsheetMl),
      XmlAttribute('id', '$id'),
      XmlAttribute('name', name),
      XmlAttribute('displayName', displayName),
      XmlAttribute('ref', refStr),
    ];
    if (headerRowCount != 1) {
      attrs.add(XmlAttribute('headerRowCount', '$headerRowCount'));
    }
    if (totalsRowCount != 0) {
      attrs.add(XmlAttribute('totalsRowCount', '$totalsRowCount'));
    }

    final children = <XmlNode>[];

    if (autoFilter) {
      children.add(XmlElement('autoFilter', [XmlAttribute('ref', refStr)]));
    }

    final colElements = _columns.map((c) => c.toXml()).toList();
    children.add(XmlElement(
      'tableColumns',
      [XmlAttribute('count', '${_columns.length}')],
      colElements,
    ));

    if (_styleInfo != null) {
      children.add(_styleInfo!.toXml());
    }

    final root = XmlElement('table', attrs, children);
    final doc = XmlDocument(children: [root]);
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n${doc.toXmlString()}';
  }
}
