import 'package:poe/poe.dart';
import 'package:test/test.dart';

void main() {
  group('XSSF Hyperlinks & AutoFilter', () {
    test('cria hyperlinks URL, EMAIL, DOCUMENT e round-trip XLSX', () {
      final wb = XSSFWorkbook();
      final helper = wb.getCreationHelper();
      final sheet1 = wb.createSheet('Sheet1');
      wb.createSheet('Sheet2');

      // 1. URL hyperlink
      final row0 = sheet1.createRow(0);
      final cellUrl = row0.createCell(0);
      cellUrl.setCellValue('Google');
      final linkUrl = helper.createHyperlink(HyperlinkType.url);
      linkUrl.address = 'https://www.google.com';
      linkUrl.label = 'Ir para o Google';
      cellUrl.hyperlink = linkUrl;

      // 2. Email hyperlink
      final cellEmail = row0.createCell(1);
      cellEmail.setCellValue('Contato');
      final linkEmail = helper.createHyperlink(HyperlinkType.email);
      linkEmail.address = 'mailto:contato@example.com';
      cellEmail.hyperlink = linkEmail;

      // 3. Document hyperlink (link interno)
      final cellDoc = row0.createCell(2);
      cellDoc.setCellValue('Para Sheet2');
      final linkDoc = helper.createHyperlink(HyperlinkType.document);
      linkDoc.address = 'Sheet2!A1';
      cellDoc.hyperlink = linkDoc;

      // 4. AutoFilter
      sheet1.setAutoFilter(CellRangeAddress(0, 10, 0, 2));

      // Salva e recarrega
      final bytes = wb.saveToBytes();
      final reloaded = XSSFWorkbook.fromBytes(bytes);
      final reloadedSheet = reloaded.getSheetAt(0);

      // Verifica AutoFilter
      expect(reloadedSheet.autoFilter, isNotNull);
      expect(reloadedSheet.autoFilter!.firstRow, 0);
      expect(reloadedSheet.autoFilter!.lastRow, 10);
      expect(reloadedSheet.autoFilter!.firstCol, 0);
      expect(reloadedSheet.autoFilter!.lastCol, 2);

      // Verifica URL
      final rCellUrl = reloadedSheet.getRow(0)!.getCell(0)!;
      expect(rCellUrl.stringCellValue, 'Google');
      expect(rCellUrl.hyperlink, isNotNull);
      expect(rCellUrl.hyperlink!.type, HyperlinkType.url);
      expect(rCellUrl.hyperlink!.address, 'https://www.google.com');
      expect(rCellUrl.hyperlink!.label, 'Ir para o Google');

      // Verifica Email
      final rCellEmail = reloadedSheet.getRow(0)!.getCell(1)!;
      expect(rCellEmail.stringCellValue, 'Contato');
      expect(rCellEmail.hyperlink, isNotNull);
      expect(rCellEmail.hyperlink!.type, HyperlinkType.email);
      expect(rCellEmail.hyperlink!.address, 'mailto:contato@example.com');

      // Verifica Document
      final rCellDoc = reloadedSheet.getRow(0)!.getCell(2)!;
      expect(rCellDoc.stringCellValue, 'Para Sheet2');
      expect(rCellDoc.hyperlink, isNotNull);
      expect(rCellDoc.hyperlink!.type, HyperlinkType.document);
      expect(rCellDoc.hyperlink!.address, 'Sheet2!A1');
    });

    test('remover hyperlink da celula', () {
      final wb = XSSFWorkbook();
      final helper = wb.getCreationHelper();
      final sheet = wb.createSheet('Sheet1');
      final row = sheet.createRow(0);
      final cell = row.createCell(0);
      cell.setCellValue('Link Temporario');

      final link = helper.createHyperlink(HyperlinkType.url);
      link.address = 'https://dart.dev';
      cell.hyperlink = link;
      expect(cell.hyperlink, isNotNull);

      cell.hyperlink = null;
      expect(cell.hyperlink, isNull);

      final bytes = wb.saveToBytes();
      final reloaded = XSSFWorkbook.fromBytes(bytes);
      expect(reloaded.getSheetAt(0).getRow(0)!.getCell(0)!.hyperlink, isNull);
    });
  });
}
