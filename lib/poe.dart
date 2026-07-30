/// poe — biblioteca Dart pura para ler e escrever planilhas Excel (XLSX/XLS),
/// reimplementando o Apache POI. Zero dependencias; portavel em web, backend,
/// Flutter e AngularDart.
///
/// Uso basico:
/// ```dart
/// final wb = XSSFWorkbook();
/// final sheet = wb.createSheet('Dados');
/// sheet.createRow(0).createCell(0).setCellValue('Ola');
/// final bytes = wb.saveToBytes();
/// // ...
/// final lido = WorkbookFactory.create(bytes);
/// ```
/// Ver docs/ para o plano de engenharia e docs/08-roadmap.md para o escopo por fase.
library;

// ---- API publica de alto nivel (POI-fiel) ----
export 'src/ss/usermodel/workbook.dart';
export 'src/ss/usermodel/sheet.dart';
export 'src/ss/usermodel/row.dart';
export 'src/ss/usermodel/cell.dart';
export 'src/ss/usermodel/cell_style.dart';
export 'src/ss/usermodel/font.dart';
export 'src/ss/usermodel/workbook_factory.dart';
export 'src/xssf/usermodel/xssf_workbook.dart';
export 'src/xssf/usermodel/xssf_sheet.dart';
export 'src/xssf/usermodel/xssf_row.dart';
export 'src/xssf/usermodel/xssf_cell.dart';
export 'src/xssf/usermodel/xssf_cell_style.dart';
export 'src/xssf/usermodel/xssf_font.dart';
export 'src/hssf/usermodel/hssf_workbook.dart';
export 'src/hssf/usermodel/hssf_sheet.dart';
export 'src/hssf/usermodel/hssf_row.dart';
export 'src/hssf/usermodel/hssf_cell.dart';
export 'src/hssf/usermodel/hssf_cell_style.dart';
export 'src/hssf/usermodel/hssf_font.dart';
export 'src/hssf/model/hssf_styles_table.dart';

// ---- Tipos e enums do modelo ----
export 'src/ss/usermodel/cell_type.dart';
export 'src/ss/usermodel/cell_value.dart';
export 'src/ss/usermodel/data_formatter.dart';
export 'src/ss/usermodel/border_style.dart';
export 'src/ss/usermodel/builtin_formats.dart';
export 'src/ss/usermodel/date_util.dart';
export 'src/ss/usermodel/fill_pattern_type.dart';
export 'src/ss/usermodel/font_underline.dart';
export 'src/ss/usermodel/horizontal_alignment.dart';
export 'src/ss/usermodel/vertical_alignment.dart';

// ---- Desenhos, Imagens e Comentários ----
export 'src/ss/usermodel/picture_data.dart';
export 'src/ss/usermodel/client_anchor.dart';
export 'src/ss/usermodel/drawing.dart';
export 'src/ss/usermodel/comment.dart';
export 'src/xssf/usermodel/xssf_client_anchor.dart';
export 'src/xssf/usermodel/xssf_drawing.dart';
export 'src/xssf/usermodel/xssf_picture_data.dart';
export 'src/xssf/usermodel/xssf_picture.dart';
export 'src/xssf/usermodel/xssf_comment.dart';

// ---- Utilitarios de enderechamento ----
export 'src/ss/util/cell_reference.dart';
export 'src/ss/util/cell_address.dart';
export 'src/ss/util/cell_range_address.dart';

// ---- Streaming: escrita de planilhas grandes (SXSSF) ----
export 'src/xssf/streaming/sxssf_workbook.dart';
export 'src/xssf/streaming/sxssf_sheet.dart';
export 'src/xssf/streaming/sxssf_row.dart';
export 'src/xssf/streaming/sxssf_cell.dart';

// ---- Streaming: leitura por eventos (XSSFReader) ----
export 'src/xssf/eventusermodel/xssf_reader.dart';
export 'src/xssf/eventusermodel/streaming_cell.dart';

// ---- Fórmulas (parser + avaliação) ----
export 'src/xssf/usermodel/xssf_formula_evaluator.dart';
export 'src/ss/formula/eval_value.dart' show EvalValue, NumVal, StrVal, BoolVal, ErrVal, BlankVal, RangeVal;
export 'src/ss/formula/parser.dart' show parseFormula, FormulaParseException;
export 'src/ss/formula/ast.dart' show Expr, exprToFormula;

// ---- Contêiner POIFS (OLE2 / CFB para .xls legado) ----
export 'src/poifs/filesystem/poifs_file_system.dart';
export 'src/poifs/filesystem/file_magic.dart';
export 'src/poifs/filesystem/document_input_stream.dart';
export 'src/poifs/property/property.dart';
export 'src/common/io/little_endian_input.dart';
export 'src/common/io/little_endian_output.dart';

// ---- Infra avancada (opcional) ----
export 'src/ooxml/opc/opc.dart';
export 'src/common/store/temp_store.dart';
