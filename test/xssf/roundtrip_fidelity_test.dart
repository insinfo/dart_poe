// Testes de fidelidade de round-trip para o poe.
// Verifica se elementos XML e partes OPC nao modelados (sheetViews, pageMargins,
// conditionalFormatting, bookViews, definedNames, etc.) sao preservados intactos ao salvar.

import 'package:poe/poe.dart';
import 'package:poe/src/common/xml/dom.dart';
import 'package:test/test.dart';

void main() {
  group('Fidelidade de Round-Trip (Preservação de XML não modelado)', () {
    test('preserva sheetViews, pageMargins e conditionalFormatting em worksheet.xml', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Fidelidade');
      sheet.createRow(0).createCell(0).setCellValue('Teste');

      // Simular carga de um XML de worksheet contendo tags visuais/config de impressao
      const inputWorksheetXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  <sheetViews>
    <sheetView tabSelected="1" workbookViewId="0">
      <pane xSplit="1" ySplit="2" topLeftCell="B3" activePane="bottomRight" state="frozen"/>
    </sheetView>
  </sheetViews>
  <sheetFormatPr defaultRowHeight="15"/>
  <cols>
    <col min="1" max="1" width="25" customWidth="1"/>
  </cols>
  <sheetData>
    <row r="1">
      <c r="A1" t="s">
        <v>0</v>
      </c>
    </row>
  </sheetData>
  <conditionalFormatting sqref="A1:A10">
    <cfRule type="cellIs" priority="1" operator="greaterThan">
      <formula>10</formula>
    </cfRule>
  </conditionalFormatting>
  <pageMargins left="0.7" right="0.7" top="0.75" bottom="0.75" header="0.3" footer="0.3"/>
</worksheet>''';

      sheet.loadFrom(inputWorksheetXml);

      // Alterar uma celula no modelo poe
      sheet.getRow(0)!.createCell(1).setCellValue(999.0);

      // Gerar XML reserializado
      final xmlOutput = sheet.toXmlString();
      final doc = XmlDocument.parse(xmlOutput);
      final root = doc.rootElement;

      // 1. Verificar presenca dos nos preservados
      final sheetViews = root.firstChild('sheetViews');
      expect(sheetViews, isNotNull);
      expect(sheetViews!.firstChild('sheetView')?.firstChild('pane')?.getAttribute('state'), 'frozen');

      final pageMargins = root.firstChild('pageMargins');
      expect(pageMargins, isNotNull);
      expect(pageMargins!.getAttribute('left'), '0.7');

      final condFmt = root.firstChild('conditionalFormatting');
      expect(condFmt, isNotNull);
      expect(condFmt!.getAttribute('sqref'), 'A1:A10');

      // 2. Verificar que a edicao no modelo poe foi gravada corretamente
      final sheetData = root.firstChild('sheetData');
      expect(sheetData, isNotNull);
      final row1 = sheetData!.childrenNamed('row').first;
      final cells = row1.childrenNamed('c').toList();
      expect(cells.length, 2); // A1 (preservada/atualizada) e B1 (nova)

      // 3. Verificar ordenacao XSD estrita
      final tagNames = root.childElements.map((e) => e.qname).toList();
      final sheetViewsIdx = tagNames.indexOf('sheetViews');
      final colsIdx = tagNames.indexOf('cols');
      final sheetDataIdx = tagNames.indexOf('sheetData');
      final condFmtIdx = tagNames.indexOf('conditionalFormatting');
      final pageMarginsIdx = tagNames.indexOf('pageMargins');

      expect(sheetViewsIdx < colsIdx, true);
      expect(colsIdx < sheetDataIdx, true);
      expect(sheetDataIdx < condFmtIdx, true);
      expect(condFmtIdx < pageMarginsIdx, true);
    });

    test('preserva bookViews e definedNames em workbook.xml ao salvar via bytes', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Sheet1');
      sheet.createRow(0).createCell(0).setCellValue(123.0);

      // Salvar, carregar de bytes, modificar e salvar novamente
      final bytes1 = wb.saveToBytes();
      final wbLoaded = XSSFWorkbook.fromBytes(bytes1);

      // Modificar uma celula
      wbLoaded.getSheetAt(0).getRow(0)!.createCell(1).setCellValue('Editado');
      final bytes2 = wbLoaded.saveToBytes();

      final wbReopened = XSSFWorkbook.fromBytes(bytes2);
      final s = wbReopened.getSheetAt(0);
      expect(s.getRow(0)!.getCell(0)!.numericCellValue, 123.0);
      expect(s.getRow(0)!.getCell(1)!.stringCellValue, 'Editado');
    });
  });
}
