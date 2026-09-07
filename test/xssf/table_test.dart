import 'package:test/test.dart';
import 'package:poe/poe.dart';

void main() {
  group('XSSFTable Creation & Serialization', () {
    test('create table, columns and serialize to XML', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Vendas');
      final range = CellRangeAddress(0, 3, 0, 2);
      final table = sheet.createTable(range);

      table.name = 'VendasTabela';
      table.displayName = 'VendasTabela';
      table.createColumn('Produto');
      table.createColumn('Preco');
      final col3 = table.createColumn('Qtd');
      col3.calculatedColumnFormula = '[Preco]*2';

      expect(table.columns.length, equals(3));
      expect(table.columns[0].name, equals('Produto'));
      expect(table.columns[1].name, equals('Preco'));
      expect(table.columns[2].name, equals('Qtd'));
      expect(table.columns[2].calculatedColumnFormula, equals('[Preco]*2'));

      final xml = table.toXml();
      expect(xml, contains('<table '));
      expect(xml, contains('name="VendasTabela"'));
      expect(xml, contains('ref="A1:C4"'));
      expect(xml, contains('<tableColumn id="1" name="Produto"/>'));
      expect(xml, contains('<calculatedColumnFormula>[Preco]*2</calculatedColumnFormula>'));
      expect(xml, contains('<tableStyleInfo '));
    });

    test('XLSX roundtrip with XSSFTable', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Dados');

      // Linha 0: Cabeçalhos
      final r0 = sheet.createRow(0);
      r0.createCell(0).setCellValue('Item');
      r0.createCell(1).setCellValue('Valor');

      // Linhas 1-3: Dados
      final r1 = sheet.createRow(1);
      r1.createCell(0).setCellValue('Notebook');
      r1.createCell(1).setCellValue(3500.0);

      final r2 = sheet.createRow(2);
      r2.createCell(0).setCellValue('Mouse');
      r2.createCell(1).setCellValue(150.0);

      final r3 = sheet.createRow(3);
      r3.createCell(0).setCellValue('Teclado');
      r3.createCell(1).setCellValue(300.0);

      final table = sheet.createTable(CellRangeAddress(0, 3, 0, 1));
      table.name = 'TabelaProdutos';
      table.displayName = 'TabelaProdutos';
      table.createColumn('Item');
      table.createColumn('Valor');
      table.styleName = 'TableStyleMedium9';

      final bytes = wb.saveToBytes();
      final reloadedWb = XSSFWorkbook.fromBytes(bytes);
      final reloadedSheet = reloadedWb.getSheet('Dados')!;

      expect(reloadedSheet.tables.length, equals(1));
      final reloadedTable = reloadedSheet.tables.first;
      expect(reloadedTable.name, equals('TabelaProdutos'));
      expect(reloadedTable.displayName, equals('TabelaProdutos'));
      expect(reloadedTable.startRow, equals(0));
      expect(reloadedTable.endRow, equals(3));
      expect(reloadedTable.startCol, equals(0));
      expect(reloadedTable.endCol, equals(1));
      expect(reloadedTable.columns.length, equals(2));
      expect(reloadedTable.columns[0].name, equals('Item'));
      expect(reloadedTable.columns[1].name, equals('Valor'));
      expect(reloadedTable.styleName, equals('TableStyleMedium9'));
    });
  });

  group('Structured Reference Formulas', () {
    test('SUM and AVERAGE with structured column reference', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Financeiro');

      final r0 = sheet.createRow(0);
      r0.createCell(0).setCellValue('Preco');
      r0.createCell(1).setCellValue('Qtd');

      final r1 = sheet.createRow(1);
      r1.createCell(0).setCellValue(10.0);
      r1.createCell(1).setCellValue(2.0);

      final r2 = sheet.createRow(2);
      r2.createCell(0).setCellValue(20.0);
      r2.createCell(1).setCellValue(3.0);

      final r3 = sheet.createRow(3);
      r3.createCell(0).setCellValue(30.0);
      r3.createCell(1).setCellValue(5.0);

      final table = sheet.createTable(CellRangeAddress(0, 3, 0, 1));
      table.name = 'Tabela1';
      table.displayName = 'Tabela1';
      table.createColumn('Preco');
      table.createColumn('Qtd');

      final evaluator = XSSFFormulaEvaluator(wb);

      // =SUM(Tabela1[Preco]) -> 10 + 20 + 30 = 60
      final sumPreco = evaluator.evaluateFormula('SUM(Tabela1[Preco])');
      expect((sumPreco as NumVal).value, equals(60.0));

      // =AVERAGE(Tabela1[Qtd]) -> (2 + 3 + 5) / 3 = 3.3333...
      final avgQtd = evaluator.evaluateFormula('AVERAGE(Tabela1[Qtd])');
      expect((avgQtd as NumVal).value, closeTo(3.3333, 0.001));
    });

    test('Current row reference [@Coluna] in calculated column', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Calculo');

      final r0 = sheet.createRow(0);
      r0.createCell(0).setCellValue('Preco');
      r0.createCell(1).setCellValue('Qtd');
      r0.createCell(2).setCellValue('Total');

      final r1 = sheet.createRow(1);
      r1.createCell(0).setCellValue(15.0);
      r1.createCell(1).setCellValue(4.0);
      final cellFormula1 = r1.createCell(2);
      cellFormula1.setCellFormula('[@Preco] * [@Qtd]');

      final r2 = sheet.createRow(2);
      r2.createCell(0).setCellValue(25.0);
      r2.createCell(1).setCellValue(2.0);
      final cellFormula2 = r2.createCell(2);
      cellFormula2.setCellFormula('TabelaVendas[@Preco] * TabelaVendas[@Qtd]');

      final table = sheet.createTable(CellRangeAddress(0, 2, 0, 2));
      table.name = 'TabelaVendas';
      table.displayName = 'TabelaVendas';
      table.createColumn('Preco');
      table.createColumn('Qtd');
      table.createColumn('Total');

      final evaluator = XSSFFormulaEvaluator(wb);
      evaluator.evaluateInCell(cellFormula1);
      evaluator.evaluateInCell(cellFormula2);

      expect(cellFormula1.numericCellValue, equals(60.0));
      expect(cellFormula2.numericCellValue, equals(50.0));
    });

    test('Special sections [#Headers] and [#All]', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('HeaderTest');

      final r0 = sheet.createRow(0);
      r0.createCell(0).setCellValue('TituloColuna');

      final r1 = sheet.createRow(1);
      r1.createCell(0).setCellValue(100.0);

      final table = sheet.createTable(CellRangeAddress(0, 1, 0, 0));
      table.name = 'MinhaTabela';
      table.displayName = 'MinhaTabela';
      table.createColumn('TituloColuna');

      final evaluator = XSSFFormulaEvaluator(wb);
      final headerVal = evaluator.evaluateFormula('MinhaTabela[[#Headers],[TituloColuna]]');
      expect((headerVal as StrVal).value, equals('TituloColuna'));
    });
  });
}
