// port of org.apache.poi.ss.usermodel.Sheet (subconjunto MVP)
library;

import '../util/cell_range_address.dart';
import 'data_validation.dart';
import 'data_validation_helper.dart';
import 'header_footer.dart';
import 'page_margin.dart';
import 'print_setup.dart';
import 'row.dart';
import 'sheet_conditional_formatting.dart';
import 'sheet_protection.dart';

abstract class Sheet {
  String get sheetName;

  /// Cria (ou retorna) a linha [rownum] (0-based).
  Row createRow(int rownum);

  /// Linha [rownum], ou null se ausente.
  Row? getRow(int rownum);

  /// Linhas existentes, em ordem crescente.
  Iterable<Row> get rows;

  int get firstRowNum;
  int get lastRowNum;
  int get physicalNumberOfRows;

  /// Une as celulas de [region] e retorna seu indice.
  int addMergedRegion(CellRangeAddress region);
  List<CellRangeAddress> get mergedRegions;

  /// Largura da coluna [columnIndex] em unidades de caractere (null = padrao).
  void setColumnWidth(int columnIndex, double widthInChars);
  double? getColumnWidth(int columnIndex);

  /// Filtro automatico sobre o intervalo retangular de celulas.
  void setAutoFilter(CellRangeAddress range);
  CellRangeAddress? get autoFilter;

  /// Retorna o helper para criação de validações de dados.
  DataValidationHelper getDataValidationHelper();

  /// Retorna as validações de dados configuradas nesta planilha.
  List<DataValidation> getDataValidations();

  /// Adiciona uma validação de dados à planilha.
  void addValidationData(DataValidation dataValidation);

  /// Retorna a interface de formatação condicional desta planilha.
  SheetConditionalFormatting getSheetConditionalFormatting();

  /// Proteção de planilha
  SheetProtection get sheetProtection;
  bool get isProtected;
  void protectSheet(String? password, {String? algorithm});
  bool validateSheetPassword(String password);

  /// Cabeçalho e Rodapé
  Header get header;
  Footer get footer;

  /// Configurações de impressão e margens
  PrintSetup get printSetup;
  PageMargin get pageMargins;

  /// Quebras de página
  List<int> get rowBreaks;
  List<int> get colBreaks;
  void setRowBreak(int row);
  void removeRowBreak(int row);
  void setColumnBreak(int column);
  void removeColumnBreak(int column);
}



