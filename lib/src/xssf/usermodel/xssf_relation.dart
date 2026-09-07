// port of org.apache.poi.xssf.usermodel.XSSFRelation (constantes) + namespaces
library;

class XSSFRelation {
  XSSFRelation._();

  // Namespaces
  static const String nsSpreadsheetMl =
      'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  static const String nsRelationships =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  static const String nsSpreadsheetDrawing =
      'http://schemas.openxmlformats.org/drawingml/2006/spreadsheetDrawing';
  static const String nsDrawingMl =
      'http://schemas.openxmlformats.org/drawingml/2006/main';

  // Content types
  static const String ctWorkbook =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml';
  static const String ctWorksheet =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml';
  static const String ctStyles =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml';
  static const String ctSharedStrings =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sharedStrings+xml';
  static const String ctDrawing =
      'application/vnd.openxmlformats-officedocument.drawing+xml';
  static const String ctComments =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.comments+xml';
  static const String ctTable =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.table+xml';
  static const String ctChart =
      'application/vnd.openxmlformats-officedocument.drawingml.chart+xml';
  static const String ctPivotTable =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.pivotTable+xml';
  static const String ctPivotCacheDefinition =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.pivotCacheDefinition+xml';

  // Relationship types
  static const String relOfficeDocument =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument';
  static const String relWorksheet =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet';
  static const String relStyles =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles';
  static const String relSharedStrings =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/sharedStrings';
  static const String relDrawing =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/drawing';
  static const String relImage =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/image';
  static const String relComments =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/comments';
  static const String relHyperlink =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/hyperlink';
  static const String relTable =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/table';
  static const String relChart =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/chart';
  static const String relPivotTable =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/pivotTable';
  static const String relPivotCacheDefinition =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/pivotCacheDefinition';
}
