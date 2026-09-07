import 'dart:typed_data';
import 'package:test/test.dart';
import 'package:poe/poe.dart';

void main() {
  group('Unified Text Extraction (ExtractorFactory)', () {
    test('ExtractorFactory on XLSX document', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Resumo Financeiro');
      final row = sheet.createRow(0);
      row.createCell(0).setCellValue('Vendas');
      row.createCell(1).setCellValue(15000.0);

      final bytes = wb.saveToBytes();
      final extractor = ExtractorFactory.create(bytes);

      expect(extractor, isA<ExcelExtractor>());
      final text = extractor.getText();
      expect(text, contains('Resumo Financeiro'));
      expect(text, contains('Vendas'));
      expect(text, contains('15000'));
    });

    test('ExtractorFactory on DOCX document', () {
      final doc = XWPFDocument();
      final p1 = doc.createParagraph();
      final r1 = p1.createRun();
      r1.setText('Relatório Executivo Anual');

      final p2 = doc.createParagraph();
      p2.createRun().setText('Todos os objetivos foram atingidos.');

      final bytes = doc.saveToBytes();
      final extractor = ExtractorFactory.create(bytes);

      expect(extractor, isA<WordExtractor>());
      final text = extractor.getText();
      expect(text, contains('Relatório Executivo Anual'));
      expect(text, contains('Todos os objetivos foram atingidos.'));
    });

    test('ExtractorFactory on PPTX document', () {
      final ppt = XMLSlideShow();
      final slide = ppt.createSlide();
      final shape = slide.createTextBox();
      shape.text = 'Apresentação de Resultados Q3';

      final bytes = ppt.saveToBytes();
      final extractor = ExtractorFactory.create(bytes);

      expect(extractor, isA<PowerPointExtractor>());
      final text = extractor.getText();
      expect(text, contains('Apresentação de Resultados Q3'));
    });

    test('ExtractorFactory on HSSF XLS legacy document', () {
      final wb = HSSFWorkbook();
      final sheet = wb.createSheet('Legado');
      final row = sheet.createRow(0);
      row.createCell(0).setCellValue('BIFF8');

      final bytes = wb.saveToBytes();
      final extractor = ExtractorFactory.create(bytes);

      expect(extractor, isA<ExcelExtractor>());
      expect(extractor.getText(), contains('BIFF8'));
    });

    test('ExtractorFactory throws on empty file', () {
      expect(() => ExtractorFactory.create(Uint8List(0)), throwsFormatException);
    });
  });
}
