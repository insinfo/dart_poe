import 'package:poe/poe.dart';
import 'package:test/test.dart';

void main() {
  group('XSSFPivotTable', () {
    test('criação, configuração e serialização de Tabela Dinâmica', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Dados');

      // Cabeçalho
      final h = sheet.createRow(0);
      h.createCell(0).setCellValue('Regiao');
      h.createCell(1).setCellValue('Vendedor');
      h.createCell(2).setCellValue('Vendas');

      // Dados
      final r1 = sheet.createRow(1);
      r1.createCell(0).setCellValue('Sul');
      r1.createCell(1).setCellValue('Lucas');
      r1.createCell(2).setCellValue(1200.0);

      final r2 = sheet.createRow(2);
      r2.createCell(0).setCellValue('Norte');
      r2.createCell(1).setCellValue('Mariana');
      r2.createCell(2).setCellValue(2500.0);

      final r3 = sheet.createRow(3);
      r3.createCell(0).setCellValue('Sul');
      r3.createCell(1).setCellValue('Lucas');
      r3.createCell(2).setCellValue(1800.0);

      // Criar Pivot Table em E2
      final source = CellRangeAddress(0, 3, 0, 2);
      final target = CellReference('E2');
      final pt = sheet.createPivotTable(source, target);

      expect(pt.name, equals('PivotTable1'));
      expect(sheet.pivotTables.length, equals(1));

      pt.addRowLabel(0); // Regiao
      pt.addColumnLabel(1); // Vendedor
      pt.addDataColumn(2, func: 'sum', name: 'Soma de Vendas');

      final ptXml = pt.toPivotTableXml();
      expect(ptXml, contains('<pivotTableDefinition'));
      expect(ptXml, contains('name="PivotTable1"'));
      expect(ptXml, contains('axis="axisRow"'));
      expect(ptXml, contains('axis="axisCol"'));
      expect(ptXml, contains('name="Soma de Vendas"'));
      expect(ptXml, contains('subtotal="sum"'));

      final cacheXml = pt.toCacheDefinitionXml();
      expect(cacheXml, contains('<pivotCacheDefinition'));
      expect(cacheXml, contains('sheet="Dados"'));
      expect(cacheXml, contains('name="Regiao"'));
      expect(cacheXml, contains('name="Vendedor"'));
      expect(cacheXml, contains('name="Vendas"'));

      // Salvar XLSX completo e verificar integridade OPC
      final bytes = wb.saveToBytes();
      final pkg = OPCPackage.open(bytes);

      // Partes presentes
      final ptPart = pkg.getPart('/xl/pivotTables/pivotTable1.xml');
      expect(ptPart, isNotNull);
      expect(ptPart!.contentType, equals(XSSFRelation.ctPivotTable));
      expect(ptPart.getString(), contains('PivotTable1'));

      final cdPart = pkg.getPart('/xl/pivotCache/pivotCacheDefinition1.xml');
      expect(cdPart, isNotNull);
      expect(cdPart!.contentType, equals(XSSFRelation.ctPivotCacheDefinition));
      expect(cdPart.getString(), contains('Vendedor'));

      // Relações
      final sRels = pkg.getPart('/xl/worksheets/sheet1.xml')!.getRelationships();
      final ptRels = sRels.byType(XSSFRelation.relPivotTable);
      expect(ptRels.length, equals(1));
      expect(
        PackagingURIHelper.resolvePartName(
            '/xl/worksheets/sheet1.xml', ptRels.first.target),
        equals('/xl/pivotTables/pivotTable1.xml'),
      );

      final wbXml = pkg.getPart('/xl/workbook.xml')!.getString();
      expect(wbXml, contains('<pivotCaches>'));
      expect(wbXml, contains('cacheId="1"'));
    });
  });
}
