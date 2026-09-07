import 'package:poe/poe.dart';
import 'package:test/test.dart';

void main() {
  group('HPSF Variant & PropertySet Serialization', () {
    test('Variant FileTime <-> DateTime roundtrip', () {
      final now = DateTime.utc(2026, 3, 15, 14, 30, 0);
      final ft = Variant.dateTimeToFiletime(now);
      final dt = Variant.filetimeToDateTime(ft);
      expect(dt, equals(now));
    });

    test('Section toBytes and read roundtrip with diverse Variant types', () {
      final sec = Section(formatID: ClassID.summaryInformation);
      sec.setProperty(2, 'Meu Titulo Incrivel');
      sec.setProperty(4, 'Autor Teste');
      sec.setProperty(14, 42); // page count
      sec.setProperty(12, DateTime.utc(2026, 1, 1, 10, 0, 0)); // created

      final bytes = sec.toBytes();
      final restored = Section.read(bytes, 0, formatID: ClassID.summaryInformation);

      expect(restored.getProperty(2), equals('Meu Titulo Incrivel'));
      expect(restored.getProperty(4), equals('Autor Teste'));
      expect(restored.getProperty(14), equals(42));
      expect(restored.getProperty(12), equals(DateTime.utc(2026, 1, 1, 10, 0, 0)));
    });

    test('PropertySet toBytes and fromBytes roundtrip', () {
      final ps = PropertySet();
      final sec = ps.firstSection;
      sec.formatID = ClassID.summaryInformation;
      sec.setProperty(2, 'Documento Corporativo');
      sec.setProperty(18, 'Poe Excel Generator');

      final bytes = ps.toBytes();
      expect(PropertySet.isPropertySetStream(bytes), isTrue);

      final restored = PropertySet.fromBytes(bytes);
      expect(restored.sections.length, equals(1));
      expect(restored.sections[0].getProperty(2), equals('Documento Corporativo'));
      expect(restored.sections[0].getProperty(18), equals('Poe Excel Generator'));
    });
  });

  group('SummaryInformation & DocumentSummaryInformation', () {
    test('SummaryInformation typed getters and setters', () {
      final si = SummaryInformation();
      si.title = 'Demonstrativo Financeiro Q1';
      si.subject = 'Contabilidade 2026';
      si.author = 'Equipe Poe';
      si.keywords = 'financas, excel, poe, dart';
      si.comments = 'Gerado via biblioteca poe pura';
      si.applicationName = 'poe/dart';
      si.pageCount = 5;
      si.wordCount = 1200;
      si.createDateTime = DateTime.utc(2026, 2, 10, 8, 30, 0);

      final bytes = si.toBytes();
      final restored = SummaryInformation.fromBytes(bytes);

      expect(restored.title, equals('Demonstrativo Financeiro Q1'));
      expect(restored.subject, equals('Contabilidade 2026'));
      expect(restored.author, equals('Equipe Poe'));
      expect(restored.keywords, equals('financas, excel, poe, dart'));
      expect(restored.comments, equals('Gerado via biblioteca poe pura'));
      expect(restored.applicationName, equals('poe/dart'));
      expect(restored.pageCount, equals(5));
      expect(restored.wordCount, equals(1200));
      expect(restored.createDateTime, equals(DateTime.utc(2026, 2, 10, 8, 30, 0)));
    });

    test('DocumentSummaryInformation typed getters and setters', () {
      final dsi = DocumentSummaryInformation();
      dsi.company = 'Acme Corporation';
      dsi.manager = 'Diretor Geral';
      dsi.category = 'Relatorios';
      dsi.lineCount = 150;
      dsi.scale = false;

      final bytes = dsi.toBytes();
      final restored = DocumentSummaryInformation.fromBytes(bytes);

      expect(restored.company, equals('Acme Corporation'));
      expect(restored.manager, equals('Diretor Geral'));
      expect(restored.category, equals('Relatorios'));
      expect(restored.lineCount, equals(150));
      expect(restored.scale, isFalse);
    });
  });

  group('HSSFWorkbook OLE2 Metadata Roundtrip', () {
    test('HSSFWorkbook save and read with SummaryInformation & DocumentSummaryInformation', () {
      final wb = HSSFWorkbook();
      final sheet = wb.createSheet('Dados');
      sheet.createRow(0).createCell(0).setCellValue('Vendas 2026');

      final si = wb.createInformationProperties();
      si.title = 'Planilha de Vendas HSSF';
      si.author = 'Engenharia Poe';

      final dsi = wb.createDocumentSummaryInformation();
      dsi.company = 'Google Deepmind Partner';
      dsi.category = 'Comercial';

      final xlsBytes = wb.saveToBytes();
      expect(FileMagic.valueOf(xlsBytes), equals(FileMagic.ole2));

      // Reabrir via HSSFWorkbook.fromBytes
      final restoredWb = HSSFWorkbook.fromBytes(xlsBytes);
      expect(restoredWb.numberOfSheets, equals(1));
      expect(restoredWb.getSheet('Dados')!.getRow(0)!.getCell(0)!.stringCellValue, equals('Vendas 2026'));

      // Verificar metadados restaurados
      expect(restoredWb.summaryInformation, isNotNull);
      expect(restoredWb.summaryInformation!.title, equals('Planilha de Vendas HSSF'));
      expect(restoredWb.summaryInformation!.author, equals('Engenharia Poe'));

      expect(restoredWb.documentSummaryInformation, isNotNull);
      expect(restoredWb.documentSummaryInformation!.company, equals('Google Deepmind Partner'));
      expect(restoredWb.documentSummaryInformation!.category, equals('Comercial'));
    });
  });
}
