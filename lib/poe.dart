/// poe — biblioteca Dart pura para ler e escrever planilhas Excel (XLSX/XLS),
/// reimplementando o Apache POI. Zero dependencias; portavel em web, backend,
/// Flutter e AngularDart.
///
/// Ver docs/ para o plano de engenharia. A API publica de alto nivel (Workbook,
/// Sheet, Row, Cell, WorkbookFactory, XSSFWorkbook) cresce por fase — ver
/// docs/08-roadmap.md.
library;

// Infra (Fase 8.0) — util para consumidores avancados; sera encapsulada.
export 'src/common/zip/zip_archive.dart';
export 'src/common/xml/dom.dart';
export 'src/common/xml/sax.dart' show XmlNameUtil;
export 'src/common/xml/serializer.dart' show XmlEscape;
export 'src/common/io/little_endian.dart';
export 'src/common/store/temp_store.dart';
