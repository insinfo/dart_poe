import 'package:poe/poe.dart';
import 'package:test/test.dart';

void main() {
  group('XSSFChart & DrawingML Charts', () {
    test('create column chart with series, categories and values', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Vendas');

      // Dados:
      // A1: Regiao, B1: Faturamento
      // A2: Norte,  B2: 12000
      // A3: Sul,    B3: 25000
      // A4: Leste,  B4: 18000
      // A5: Oeste,  B5: 22000
      sheet.createRow(0)
        ..createCell(0).setCellValue('Regiao')
        ..createCell(1).setCellValue('Faturamento');

      final dados = [
        ('Norte', 12000.0),
        ('Sul', 25000.0),
        ('Leste', 18000.0),
        ('Oeste', 22000.0),
      ];

      for (var i = 0; i < dados.length; i++) {
        final r = sheet.createRow(i + 1);
        r.createCell(0).setCellValue(dados[i].$1);
        r.createCell(1).setCellValue(dados[i].$2);
      }

      final drawing = sheet.createDrawingPatriarch();
      final anchor = XSSFClientAnchor(
        col1: 3,
        row1: 1,
        col2: 10,
        row2: 15,
      );

      final chart = drawing.createChart(anchor);
      chart.title = 'Faturamento por Regiao';
      chart.chartType = ChartType.column;

      chart.addSeries(
        title: 'Faturamento',
        titleFormula: 'Vendas!\$B\$1',
        categoryFormula: 'Vendas!\$A\$2:\$A\$5',
        valuesFormula: 'Vendas!\$B\$2:\$B\$5',
      );

      expect(drawing.charts.length, equals(1));
      expect(chart.chartId, equals(1));
      expect(chart.title, equals('Faturamento por Regiao'));
      expect(chart.chartType, equals(ChartType.column));
      expect(chart.series.length, equals(1));

      // Verificar XML do chart
      final chartXml = chart.toXmlString();
      expect(chartXml, contains('<c:chartSpace'));
      expect(chartXml, contains('<c:barChart'));
      expect(chartXml, contains('<c:barDir val="col"/>'));
      expect(chartXml, contains('<c:f>Vendas!\$A\$2:\$A\$5</c:f>'));
      expect(chartXml, contains('<c:f>Vendas!\$B\$2:\$B\$5</c:f>'));
      expect(chartXml, contains('<c:catAx'));
      expect(chartXml, contains('<c:valAx'));

      // Verificar XML do drawing
      final drawingXml = drawing.toXmlString();
      expect(drawingXml, contains('<xdr:graphicFrame'));
      expect(drawingXml, contains('http://schemas.openxmlformats.org/drawingml/2006/chart'));
      expect(drawingXml, contains(chart.relId));

      // Salvar para bytes e verificar se o pacote ZIP contém a parte do chart
      final bytes = wb.saveToBytes();
      final pkg = OPCPackage.open(bytes);
      final chartPart = pkg.getPart('/xl/charts/chart1.xml');
      expect(chartPart, isNotNull);
      expect(chartPart!.contentType, equals(XSSFRelation.ctChart));
      expect(chartPart.getString(), contains('Vendas!\$B\$2:\$B\$5'));
    });

    test('create pie chart without axes', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Pizza');
      final drawing = sheet.createDrawingPatriarch();
      final anchor = XSSFClientAnchor(col1: 2, row1: 2, col2: 8, row2: 12);

      final chart = drawing.createChart(anchor);
      chart.title = 'Participacao';
      chart.chartType = ChartType.pie;

      chart.addSeries(
        title: 'Market Share',
        categoryFormula: 'Pizza!\$A\$1:\$A\$3',
        valuesFormula: 'Pizza!\$B\$1:\$B\$3',
      );

      final chartXml = chart.toXmlString();
      expect(chartXml, contains('<c:pieChart'));
      expect(chartXml, isNot(contains('<c:catAx')));
      expect(chartXml, isNot(contains('<c:valAx')));
    });
  });
}
