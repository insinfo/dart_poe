import 'package:test/test.dart';
import 'package:poe/poe.dart';

void main() {
  group('Sheet Protection', () {
    test('XOR hash algorithm and password validation', () {
      final prot = SheetProtection();
      expect(prot.isProtected, isFalse);

      prot.setPassword('Velociraptor', algorithm: 'xor');
      expect(prot.isProtected, isTrue);
      expect(prot.algorithmName, equals('xor'));
      expect(prot.validatePassword('Velociraptor'), isTrue);
      expect(prot.validatePassword('WrongPass'), isFalse);
    });

    test('Agile SHA-512 hash algorithm and password validation', () {
      final prot = SheetProtection();
      prot.setPassword('Secret123', algorithm: 'SHA-512');
      expect(prot.isProtected, isTrue);
      expect(prot.algorithmName, equals('SHA-512'));
      expect(prot.validatePassword('Secret123'), isTrue);
      expect(prot.validatePassword('Secret321'), isFalse);
    });

    test('XSSF sheet protection roundtrip', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Protected');
      sheet.createRow(0).createCell(0).setCellValue('Confidential');
      sheet.protectSheet('PoeRocks', algorithm: 'SHA-512');
      sheet.sheetProtection.options.formatCells = false;
      sheet.sheetProtection.options.insertRows = false;

      final bytes = wb.saveToBytes();
      final reloadedWb = XSSFWorkbook.fromBytes(bytes);
      final reloadedSheet = reloadedWb.getSheet('Protected')!;

      expect(reloadedSheet.isProtected, isTrue);
      expect(reloadedSheet.validateSheetPassword('PoeRocks'), isTrue);
      expect(reloadedSheet.validateSheetPassword('Other'), isFalse);
      expect(reloadedSheet.sheetProtection.options.formatCells, isFalse);
    });

    test('HSSF sheet protection roundtrip', () {
      final wb = HSSFWorkbook();
      final sheet = wb.createSheet('ProtectedHSSF');
      sheet.createRow(0).createCell(0).setCellValue('Confidential BIFF8');
      sheet.protectSheet('ExcelOld');

      final bytes = wb.saveToBytes();
      final reloadedWb = HSSFWorkbook.fromBytes(bytes);
      final reloadedSheet = reloadedWb.getSheet('ProtectedHSSF')!;

      expect(reloadedSheet.isProtected, isTrue);
      expect(reloadedSheet.validateSheetPassword('ExcelOld'), isTrue);
      expect(reloadedSheet.validateSheetPassword('Wrong'), isFalse);
    });
  });

  group('Header and Footer', () {
    test('HeaderFooter parse and raw text formatting codes', () {
      final hf = HeaderFooter(
        left: 'Relatorio',
        center: 'Pagina ${HeaderFooter.page()} de ${HeaderFooter.numPages()}',
        right: '${HeaderFooter.date()} ${HeaderFooter.time()}',
      );
      final raw = hf.toRawText();
      expect(raw, contains('&LRelatorio'));
      expect(raw, contains('&CPagina &P de &N'));
      expect(raw, contains('&R&D &T'));

      final parsed = HeaderFooter.fromRawText(raw);
      expect(parsed.left, equals('Relatorio'));
      expect(parsed.center, equals('Pagina &P de &N'));
      expect(parsed.right, equals('&D &T'));
    });

    test('XSSF Header and Footer roundtrip', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('HF');
      sheet.createRow(0).createCell(0).setCellValue('Test HF');
      sheet.header.left = 'Empresa XYZ';
      sheet.header.center = 'Titulo do Relatorio';
      sheet.footer.center = 'Pagina &P de &N';

      final bytes = wb.saveToBytes();
      final reloadedWb = XSSFWorkbook.fromBytes(bytes);
      final reloadedSheet = reloadedWb.getSheet('HF')!;

      expect(reloadedSheet.header.left, equals('Empresa XYZ'));
      expect(reloadedSheet.header.center, equals('Titulo do Relatorio'));
      expect(reloadedSheet.footer.center, equals('Pagina &P de &N'));
    });

    test('HSSF Header and Footer roundtrip', () {
      final wb = HSSFWorkbook();
      final sheet = wb.createSheet('HFHSSF');
      sheet.createRow(0).createCell(0).setCellValue('Test HF BIFF8');
      sheet.header.left = 'Contoso';
      sheet.footer.center = 'Fim';

      final bytes = wb.saveToBytes();
      final reloadedWb = HSSFWorkbook.fromBytes(bytes);
      final reloadedSheet = reloadedWb.getSheet('HFHSSF')!;

      expect(reloadedSheet.header.left, equals('Contoso'));
      expect(reloadedSheet.footer.center, equals('Fim'));
    });
  });

  group('Print Setup and Margins', () {
    test('PageMargin inch / cm conversion', () {
      expect(PageMargin.inchesToCm(1.0), closeTo(2.54, 0.001));
      expect(PageMargin.cmToInches(2.54), closeTo(1.0, 0.001));
    });

    test('XSSF Print Setup and Margins roundtrip', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('PageLayout');
      sheet.createRow(0).createCell(0).setCellValue('Print Me');

      sheet.printSetup.paperSize = PaperSize.a4;
      sheet.printSetup.landscape = true;
      sheet.printSetup.scale = 85;

      sheet.pageMargins.top = 1.0;
      sheet.pageMargins.bottom = 1.2;
      sheet.pageMargins.left = 0.8;
      sheet.pageMargins.right = 0.8;
      sheet.pageMargins.header = 0.4;
      sheet.pageMargins.footer = 0.4;

      final bytes = wb.saveToBytes();
      final reloadedWb = XSSFWorkbook.fromBytes(bytes);
      final reloadedSheet = reloadedWb.getSheet('PageLayout')!;

      expect(reloadedSheet.printSetup.paperSize, equals(PaperSize.a4));
      expect(reloadedSheet.printSetup.landscape, isTrue);
      expect(reloadedSheet.printSetup.scale, equals(85));
      expect(reloadedSheet.pageMargins.top, closeTo(1.0, 0.001));
      expect(reloadedSheet.pageMargins.bottom, closeTo(1.2, 0.001));
      expect(reloadedSheet.pageMargins.left, closeTo(0.8, 0.001));
      expect(reloadedSheet.pageMargins.right, closeTo(0.8, 0.001));
    });

    test('HSSF Print Setup and Margins roundtrip', () {
      final wb = HSSFWorkbook();
      final sheet = wb.createSheet('PageLayoutHSSF');
      sheet.createRow(0).createCell(0).setCellValue('Print BIFF8');

      sheet.printSetup.paperSize = PaperSize.legal;
      sheet.printSetup.landscape = true;
      sheet.printSetup.scale = 90;
      sheet.pageMargins.top = 0.9;
      sheet.pageMargins.bottom = 0.9;

      final bytes = wb.saveToBytes();
      final reloadedWb = HSSFWorkbook.fromBytes(bytes);
      final reloadedSheet = reloadedWb.getSheet('PageLayoutHSSF')!;

      expect(reloadedSheet.printSetup.paperSize, equals(PaperSize.legal));
      expect(reloadedSheet.printSetup.landscape, isTrue);
      expect(reloadedSheet.printSetup.scale, equals(90));
      expect(reloadedSheet.pageMargins.top, closeTo(0.9, 0.001));
      expect(reloadedSheet.pageMargins.bottom, closeTo(0.9, 0.001));
    });
  });

  group('Page Breaks', () {
    test('XSSF row and column breaks roundtrip', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Breaks');
      sheet.createRow(0).createCell(0).setCellValue('A1');

      sheet.setRowBreak(10);
      sheet.setRowBreak(25);
      sheet.setColumnBreak(5);
      sheet.setColumnBreak(12);

      sheet.removeRowBreak(25);

      expect(sheet.rowBreaks, equals([10]));
      expect(sheet.colBreaks, equals([5, 12]));

      final bytes = wb.saveToBytes();
      final reloadedWb = XSSFWorkbook.fromBytes(bytes);
      final reloadedSheet = reloadedWb.getSheet('Breaks')!;

      expect(reloadedSheet.rowBreaks, equals([10]));
      expect(reloadedSheet.colBreaks, equals([5, 12]));
    });

    test('HSSF row and column breaks roundtrip', () {
      final wb = HSSFWorkbook();
      final sheet = wb.createSheet('BreaksHSSF');
      sheet.createRow(0).createCell(0).setCellValue('A1');

      sheet.setRowBreak(7);
      sheet.setRowBreak(14);
      sheet.setColumnBreak(3);

      final bytes = wb.saveToBytes();
      final reloadedWb = HSSFWorkbook.fromBytes(bytes);
      final reloadedSheet = reloadedWb.getSheet('BreaksHSSF')!;

      expect(reloadedSheet.rowBreaks, equals([7, 14]));
      expect(reloadedSheet.colBreaks, equals([3]));
    });
  });
}
