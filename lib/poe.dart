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
export 'src/ss/usermodel/creation_helper.dart';
export 'src/ss/usermodel/font.dart';
export 'src/ss/usermodel/hyperlink.dart';
export 'src/ss/usermodel/workbook_factory.dart';
export 'src/xssf/usermodel/xssf_workbook.dart';
export 'src/xssf/usermodel/xssf_sheet.dart';
export 'src/xssf/usermodel/xssf_row.dart';
export 'src/xssf/usermodel/xssf_cell.dart';
export 'src/xssf/usermodel/xssf_cell_style.dart';
export 'src/xssf/usermodel/xssf_creation_helper.dart';
export 'src/xssf/usermodel/xssf_font.dart';
export 'src/xssf/usermodel/xssf_hyperlink.dart';
export 'src/xssf/usermodel/xssf_relation.dart';
export 'src/hssf/usermodel/hssf_workbook.dart';
export 'src/hssf/usermodel/hssf_sheet.dart';
export 'src/hssf/usermodel/hssf_row.dart';
export 'src/hssf/usermodel/hssf_cell.dart';
export 'src/hssf/usermodel/hssf_cell_style.dart';
export 'src/hssf/usermodel/hssf_creation_helper.dart';
export 'src/hssf/usermodel/hssf_font.dart';
export 'src/hssf/usermodel/hssf_formula_evaluator.dart';
export 'src/hssf/usermodel/hssf_hyperlink.dart';
export 'src/hssf/model/hssf_styles_table.dart';
export 'src/hssf/record/hyperlink_record.dart';
export 'src/hssf/record/sheet_records.dart';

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

// ---- Validação de Dados (Data Validation) ----
export 'src/ss/usermodel/data_validation.dart';
export 'src/ss/usermodel/data_validation_constraint.dart';
export 'src/ss/usermodel/data_validation_helper.dart';
export 'src/xssf/usermodel/xssf_data_validation.dart';
export 'src/xssf/usermodel/xssf_data_validation_constraint.dart';
export 'src/xssf/usermodel/xssf_data_validation_helper.dart';
export 'src/hssf/usermodel/hssf_data_validation.dart';
export 'src/hssf/usermodel/hssf_data_validation_constraint.dart';
export 'src/hssf/usermodel/hssf_data_validation_helper.dart';
export 'src/hssf/record/dv_record.dart';
export 'src/hssf/record/dval_record.dart';

// ---- Formatação Condicional (Conditional Formatting) ----
export 'src/ss/usermodel/comparison_operator.dart';
export 'src/ss/usermodel/condition_type.dart';
export 'src/ss/usermodel/conditional_formatting.dart';
export 'src/ss/usermodel/conditional_formatting_rule.dart';
export 'src/ss/usermodel/sheet_conditional_formatting.dart';
export 'src/xssf/usermodel/xssf_conditional_formatting.dart';
export 'src/xssf/usermodel/xssf_conditional_formatting_rule.dart';
export 'src/xssf/usermodel/xssf_sheet_conditional_formatting.dart';
export 'src/hssf/usermodel/hssf_conditional_formatting.dart';
export 'src/hssf/usermodel/hssf_conditional_formatting_rule.dart';
export 'src/hssf/usermodel/hssf_sheet_conditional_formatting.dart';
export 'src/hssf/record/cf_header_record.dart';
export 'src/hssf/record/cf_rule_record.dart';

// ---- Proteção de Planilha, Cabeçalho/Rodapé, Impressão e Layout ----
export 'src/ss/usermodel/sheet_protection.dart';
export 'src/ss/usermodel/header_footer.dart';
export 'src/ss/usermodel/print_setup.dart';
export 'src/ss/usermodel/page_margin.dart';
export 'src/hssf/record/protection_records.dart';
export 'src/hssf/record/header_footer_records.dart';
export 'src/hssf/record/page_layout_records.dart';

// ---- Tabelas do Excel (XSSFTable / ListObjects) ----
export 'src/ss/usermodel/table.dart';
export 'src/xssf/usermodel/xssf_table.dart';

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
export 'src/ss/usermodel/chart.dart';
export 'src/xssf/usermodel/xssf_chart.dart';
export 'src/ss/usermodel/pivot_table.dart';
export 'src/xssf/usermodel/xssf_pivot_table.dart';

// ---- Utilitarios de enderechamento ----
export 'src/ss/util/cell_reference.dart';
export 'src/ss/util/cell_address.dart';
export 'src/ss/util/cell_range_address.dart';

// ---- Streaming: escrita de planilhas grandes (SXSSF) ----
export 'src/xssf/streaming/sxssf_workbook.dart';
export 'src/xssf/streaming/sxssf_sheet.dart';
export 'src/xssf/streaming/sxssf_row.dart';
export 'src/xssf/streaming/sxssf_cell.dart';

// ---- Streaming: leitura por eventos (XSSFReader e XSSFBReader) ----
export 'src/xssf/eventusermodel/xssf_reader.dart';
export 'src/xssf/eventusermodel/streaming_cell.dart';
export 'src/xssf/eventusermodel/xssfb_reader.dart';
export 'src/xssf/binary/xssfb_record_type.dart';
export 'src/xssf/binary/xssfb_parser.dart';
export 'src/xssf/binary/xssfb_shared_strings_table.dart';
export 'src/xssf/binary/xssfb_sheet_handler.dart';
export 'src/xssf/binary/xssfb_utils.dart';

// ---- Fórmulas (parser + avaliação + catálogo expandido) ----
export 'src/xssf/usermodel/xssf_formula_evaluator.dart';
export 'src/ss/formula/eval_value.dart' show EvalValue, NumVal, StrVal, BoolVal, ErrVal, BlankVal, RangeVal;
export 'src/ss/formula/parser.dart' show parseFormula, FormulaParseException;
export 'src/ss/formula/ast.dart' show Expr, exprToFormula, StructuredRefExpr;
export 'src/ss/formula/functions/financial.dart';
export 'src/ss/formula/functions/statistical.dart';
export 'src/ss/formula/functions/matrix.dart';
export 'src/ss/formula/functions/dynamic_array.dart';

// ---- Contêiner POIFS (OLE2 / CFB para .xls legado e criptografia) ----
export 'src/poifs/filesystem/poifs_file_system.dart';
export 'src/poifs/filesystem/file_magic.dart';
export 'src/poifs/filesystem/document_input_stream.dart';
export 'src/poifs/property/property.dart';
export 'src/poifs/crypt/encryption_info.dart';
export 'src/poifs/crypt/decryptor.dart';
export 'src/poifs/crypt/encryptor.dart';
export 'src/poifs/crypt/agile_encryptor.dart';
export 'src/poifs/crypt/standard_encryptor.dart';
export 'src/common/io/little_endian_input.dart';
export 'src/common/io/little_endian_output.dart';

// ---- Metadados OLE2 (HPSF) ----
export 'src/hpsf/class_id.dart';
export 'src/hpsf/variant.dart';
export 'src/hpsf/section.dart';
export 'src/hpsf/property_set.dart';
export 'src/hpsf/summary_information.dart';
export 'src/hpsf/document_summary_information.dart';

// ---- Criptografia pura Dart (Zero Pub Dependencies) ----
export 'src/common/crypto/digest.dart';
export 'src/common/crypto/md5.dart';
export 'src/common/crypto/sha1.dart';
export 'src/common/crypto/sha256.dart';
export 'src/common/crypto/sha512.dart';
export 'src/common/crypto/hmac.dart';
export 'src/common/crypto/rc4.dart';
export 'src/common/crypto/aes.dart';

// ---- Infra avancada (opcional) ----
export 'src/ooxml/opc/opc.dart';
export 'src/common/store/temp_store.dart';

// ---- Microsoft Word (.docx / XWPF) ----
export 'src/xwpf/usermodel/xwpf_document.dart';
export 'src/xwpf/usermodel/xwpf_paragraph.dart';
export 'src/xwpf/usermodel/xwpf_run.dart';
export 'src/xwpf/usermodel/xwpf_table.dart';
export 'src/xwpf/usermodel/xwpf_table_row.dart';
export 'src/xwpf/usermodel/xwpf_table_cell.dart';
export 'src/xwpf/usermodel/xwpf_relation.dart';

// ---- Microsoft PowerPoint (.pptx / XSLF) ----
export 'src/xslf/usermodel/xml_slide_show.dart';
export 'src/xslf/usermodel/xslf_slide.dart';
export 'src/xslf/usermodel/xslf_text_shape.dart';
export 'src/xslf/usermodel/xslf_text_paragraph.dart';
export 'src/xslf/usermodel/xslf_text_run.dart';
export 'src/xslf/usermodel/xslf_relation.dart';

// ---- Microsoft Outlook (.msg / HSMF) ----
export 'src/hsmf/mapi_message.dart';
export 'src/hsmf/attachment.dart';
export 'src/hsmf/mapi_property.dart';

// ---- Microsoft Word (.doc / HWPF) ----
export 'src/hwpf/hwpf_document.dart';

// ---- Microsoft PowerPoint (.ppt / HSLF) ----
export 'src/hslf/hslf_slide_show.dart';

// ---- Microsoft Visio (.vsd / HDGF) ----
export 'src/hdgf/hdgf_diagram.dart';

// ---- Microsoft Visio (.vsdx / XDGF) ----
export 'src/xdgf/xml_visio_document.dart';

// ---- Microsoft Publisher (.pub / HPBF) ----
export 'src/hpbf/hpbf_document.dart';

// ---- Unified Text and Metadata Extraction (extractor) ----
export 'src/extractor/extractor_factory.dart';
export 'src/extractor/poi_text_extractor.dart';

// ---- Microsoft Outlook TNEF / winmail.dat (HMEF) ----
export 'src/hmef/hmef_message.dart';
export 'src/hmef/hmef_attachment.dart';
export 'src/hmef/compressed_rtf.dart';
export 'src/hmef/tnef_property.dart';
export 'src/hmef/tnef_attribute.dart';

// ---- VBA Macros & MS-OVBA (poifs/macros) ----
export 'src/poifs/macros/vba_macro_reader.dart';
export 'src/poifs/macros/ms_ovba_compression.dart';

// ---- Drawing Drawing Format / Escher Records (DDF) ----
export 'src/ddf/escher_record.dart';
export 'src/ddf/escher_record_types.dart';
export 'src/ddf/escher_property.dart';

// ---- Windows Metafile (.wmf / HWMF) ----
export 'src/hwmf/hwmf_picture.dart';

// ---- Enhanced Metafile (.emf / HEMF) ----
export 'src/hemf/hemf_picture.dart';

