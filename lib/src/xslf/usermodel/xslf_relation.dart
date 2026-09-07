// Port of org.apache.poi.xslf.usermodel.XSLFRelation
library;

class XSLFRelation {
  XSLFRelation._();

  // Namespaces
  static const String nsPresentationMl =
      'http://schemas.openxmlformats.org/presentationml/2006/main';
  static const String nsDrawingMl =
      'http://schemas.openxmlformats.org/drawingml/2006/main';
  static const String nsRelationships =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';

  // Content Types
  static const String ctPresentation =
      'application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml';
  static const String ctTemplate =
      'application/vnd.openxmlformats-officedocument.presentationml.template.main+xml';
  static const String ctSlide =
      'application/vnd.openxmlformats-officedocument.presentationml.slide+xml';
  static const String ctSlideLayout =
      'application/vnd.openxmlformats-officedocument.presentationml.slideLayout+xml';
  static const String ctSlideMaster =
      'application/vnd.openxmlformats-officedocument.presentationml.slideMaster+xml';
  static const String ctTheme =
      'application/vnd.openxmlformats-officedocument.theme+xml';

  // Relationship Types
  static const String relPresentation =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument';
  static const String relSlide =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide';
  static const String relSlideLayout =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout';
  static const String relSlideMaster =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster';
  static const String relTheme =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/theme';
  static const String relHyperlink =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/hyperlink';
  static const String relImage =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/image';
}
