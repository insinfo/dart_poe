// Port of org.apache.poi.xssf.usermodel.XSSFPivotTable
library;

import '../../common/xml/dom.dart';
import '../../ooxml/opc/package_part.dart';
import '../../ss/usermodel/pivot_table.dart';
import '../../ss/util/cell_range_address.dart';
import '../../ss/util/cell_reference.dart';
import 'xssf_relation.dart';
import 'xssf_sheet.dart';

class XSSFPivotTable implements PivotTable {
  final XSSFSheet parentSheet;
  final XSSFSheet dataSheet;
  final CellRangeAddress sourceRange;
  final CellReference targetCell;
  final PackagePart pivotTablePart;
  final PackagePart cacheDefinitionPart;
  final int id;
  final String cacheRelId;

  @override
  String name;

  final List<int> rowLabelColumns = [];
  final List<int> columnLabelColumns = [];
  final List<({int col, String func, String? name})> dataColumns = [];

  XSSFPivotTable({
    required this.parentSheet,
    required this.dataSheet,
    required this.sourceRange,
    required this.targetCell,
    required this.pivotTablePart,
    required this.cacheDefinitionPart,
    required this.id,
    required this.cacheRelId,
    String? name,
  }) : name = name ?? 'PivotTable$id';

  @override
  void addRowLabel(int columnIndex) {
    if (!rowLabelColumns.contains(columnIndex)) {
      rowLabelColumns.add(columnIndex);
    }
  }

  @override
  void addColumnLabel(int columnIndex) {
    if (!columnLabelColumns.contains(columnIndex)) {
      columnLabelColumns.add(columnIndex);
    }
  }

  @override
  void addDataColumn(int columnIndex, {String func = 'sum', String? name}) {
    dataColumns.add((col: columnIndex, func: func, name: name));
  }

  List<String> _extractSourceColumnNames() {
    final names = <String>[];
    final headerRow = dataSheet.getRow(sourceRange.firstRow);
    for (var c = sourceRange.firstColumn; c <= sourceRange.lastColumn; c++) {
      final cell = headerRow?.getCell(c);
      final val = cell?.stringCellValue ??
          cell?.value.toString() ??
          'Coluna${c - sourceRange.firstColumn + 1}';
      names.add(val);
    }
    return names;
  }

  String toPivotTableXml() {
    final colNames = _extractSourceColumnNames();
    final numCols = sourceRange.numberOfColumns;

    final endCol = targetCell.col +
        (columnLabelColumns.length > 0
            ? columnLabelColumns.length + dataColumns.length
            : dataColumns.length + 1);
    final endRow = targetCell.row + sourceRange.numberOfRows + 2;
    final locationRef =
        '${CellReference.convertNumToColString(targetCell.col)}${targetCell.row + 1}:${CellReference.convertNumToColString(endCol)}$endRow';

    final root = XmlElement('pivotTableDefinition', [
      XmlAttribute('xmlns', XSSFRelation.nsSpreadsheetMl),
      XmlAttribute('name', name),
      XmlAttribute('cacheId', '$id'),
      XmlAttribute('dataCaption', 'Valores'),
      XmlAttribute('updatedVersion', '3'),
      XmlAttribute('minRefreshableVersion', '3'),
      XmlAttribute('createdVersion', '3'),
    ]);

    root.add(XmlElement('location', [
      XmlAttribute('ref', locationRef),
      XmlAttribute('firstHeaderRow', '1'),
      XmlAttribute('firstDataRow', '1'),
      XmlAttribute('firstDataCol', '1'),
    ]));

    // pivotFields
    final pivotFieldsEl = XmlElement('pivotFields', [
      XmlAttribute('count', '$numCols'),
    ]);
    for (var c = 0; c < numCols; c++) {
      final attrs = <XmlAttribute>[];
      if (rowLabelColumns.contains(c)) {
        attrs.add(XmlAttribute('axis', 'axisRow'));
        attrs.add(XmlAttribute('showAll', '0'));
        pivotFieldsEl.add(XmlElement('pivotField', attrs, [
          XmlElement('items', [XmlAttribute('count', '1')], [
            XmlElement('item', [XmlAttribute('t', 'default')]),
          ]),
        ]));
      } else if (columnLabelColumns.contains(c)) {
        attrs.add(XmlAttribute('axis', 'axisCol'));
        attrs.add(XmlAttribute('showAll', '0'));
        pivotFieldsEl.add(XmlElement('pivotField', attrs, [
          XmlElement('items', [XmlAttribute('count', '1')], [
            XmlElement('item', [XmlAttribute('t', 'default')]),
          ]),
        ]));
      } else if (dataColumns.any((dc) => dc.col == c)) {
        attrs.add(XmlAttribute('dataField', '1'));
        pivotFieldsEl.add(XmlElement('pivotField', attrs));
      } else {
        pivotFieldsEl.add(XmlElement('pivotField', attrs));
      }
    }
    root.add(pivotFieldsEl);

    // rowFields
    if (rowLabelColumns.isNotEmpty) {
      final rowFieldsEl = XmlElement('rowFields', [
        XmlAttribute('count', '${rowLabelColumns.length}'),
      ]);
      for (final c in rowLabelColumns) {
        rowFieldsEl.add(XmlElement('field', [XmlAttribute('x', '$c')]));
      }
      root.add(rowFieldsEl);
    }

    // colFields
    if (columnLabelColumns.isNotEmpty) {
      final colFieldsEl = XmlElement('colFields', [
        XmlAttribute('count', '${columnLabelColumns.length}'),
      ]);
      for (final c in columnLabelColumns) {
        colFieldsEl.add(XmlElement('field', [XmlAttribute('x', '$c')]));
      }
      root.add(colFieldsEl);
    }

    // dataFields
    if (dataColumns.isNotEmpty) {
      final dataFieldsEl = XmlElement('dataFields', [
        XmlAttribute('count', '${dataColumns.length}'),
      ]);
      for (final dc in dataColumns) {
        final colName = (dc.col >= 0 && dc.col < colNames.length)
            ? colNames[dc.col]
            : 'Campo${dc.col + 1}';
        final fldName = dc.name ?? '${dc.func.toUpperCase()} de $colName';
        dataFieldsEl.add(XmlElement('dataField', [
          XmlAttribute('name', fldName),
          XmlAttribute('fld', '${dc.col}'),
          XmlAttribute('subtotal', dc.func),
        ]));
      }
      root.add(dataFieldsEl);
    }

    root.add(XmlElement('pivotTableStyleInfo', [
      XmlAttribute('name', 'PivotStyleMedium9'),
      XmlAttribute('showRowHeaders', '1'),
      XmlAttribute('showColHeaders', '1'),
      XmlAttribute('showRowStripes', '0'),
      XmlAttribute('showColStripes', '0'),
      XmlAttribute('showLastColumn', '1'),
    ]));

    final doc = XmlDocument(children: [root]);
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n${doc.toXmlString()}';
  }

  String toCacheDefinitionXml() {
    final colNames = _extractSourceColumnNames();

    final root = XmlElement('pivotCacheDefinition', [
      XmlAttribute('xmlns', XSSFRelation.nsSpreadsheetMl),
      XmlAttribute('xmlns:r', XSSFRelation.nsRelationships),
      XmlAttribute('r:id', cacheRelId),
      XmlAttribute('updatedVersion', '3'),
      XmlAttribute('minRefreshableVersion', '3'),
      XmlAttribute('createdVersion', '3'),
    ]);

    root.add(XmlElement('cacheSource', [XmlAttribute('type', 'worksheet')], [
      XmlElement('worksheetSource', [
        XmlAttribute('ref', sourceRange.formatAsString()),
        XmlAttribute('sheet', dataSheet.sheetName),
      ]),
    ]));

    final cacheFieldsEl = XmlElement('cacheFields', [
      XmlAttribute('count', '${colNames.length}'),
    ]);
    for (final name in colNames) {
      cacheFieldsEl.add(XmlElement('cacheField', [
        XmlAttribute('name', name),
        XmlAttribute('numFmtId', '0'),
      ], [
        XmlElement('sharedItems', [XmlAttribute('count', '0')]),
      ]));
    }
    root.add(cacheFieldsEl);

    final doc = XmlDocument(children: [root]);
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n${doc.toXmlString()}';
  }
}
