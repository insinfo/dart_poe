// Port of org.apache.poi.xwpf.usermodel.XWPFRelation
library;

class XWPFRelation {
  XWPFRelation._();

  // Namespaces
  static const String nsWordprocessingMl =
      'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
  static const String nsRelationships =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  static const String nsDrawingMl =
      'http://schemas.openxmlformats.org/drawingml/2006/main';
  static const String nsWordprocessingDrawing =
      'http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing';

  // Content Types
  static const String ctDocument =
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml';
  static const String ctTemplate =
      'application/vnd.openxmlformats-officedocument.wordprocessingml.template.main+xml';
  static const String ctStyles =
      'application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml';
  static const String ctNumbering =
      'application/vnd.openxmlformats-officedocument.wordprocessingml.numbering+xml';
  static const String ctHeader =
      'application/vnd.openxmlformats-officedocument.wordprocessingml.header+xml';
  static const String ctFooter =
      'application/vnd.openxmlformats-officedocument.wordprocessingml.footer+xml';
  static const String ctSettings =
      'application/vnd.openxmlformats-officedocument.wordprocessingml.settings+xml';
  static const String ctWebSettings =
      'application/vnd.openxmlformats-officedocument.wordprocessingml.webSettings+xml';
  static const String ctFontTable =
      'application/vnd.openxmlformats-officedocument.wordprocessingml.fontTable+xml';

  // Relationship Types
  static const String relDocument =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument';
  static const String relStyles =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles';
  static const String relNumbering =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/numbering';
  static const String relHeader =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/header';
  static const String relFooter =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/footer';
  static const String relSettings =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/settings';
  static const String relWebSettings =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/webSettings';
  static const String relFontTable =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/fontTable';
  static const String relHyperlink =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/hyperlink';
  static const String relImage =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/image';
}
