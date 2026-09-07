import 'package:poe/poe.dart';
import 'package:test/test.dart';

void main() {
  group('XMLSlideShow (PowerPoint .pptx)', () {
    test('criação básica, slides, formas de texto e formatação', () {
      final ppt = XMLSlideShow();
      ppt.setPageSize(960, 540); // 16:9

      final slide = ppt.createSlide();
      expect(slide.slideNumber, equals(1));

      // Título do slide
      slide.title = 'Apresentação de Resultados';
      expect(slide.title, equals('Apresentação de Resultados'));

      // Caixa de texto com múltiplos runs
      final tb = slide.createTextBox();
      tb.setAnchor(100, 150, 600, 200);

      final p = tb.addNewTextParagraph();
      p.textAlign = TextAlign.center;

      final r1 = p.addNewTextRun();
      r1.text = 'Vendas Totais: ';
      r1.fontSize = 20;

      final r2 = p.addNewTextRun();
      r2.text = 'R\$ 2.500.000';
      r2.fontSize = 24;
      r2.isBold = true;
      r2.fontColor = '008000'; // Verde

      expect(tb.text, contains('Vendas Totais: R\$ 2.500.000'));
      expect(slide.shapes.length, equals(2)); // Título + Caixa
    });

    test('múltiplos slides e ordenação', () {
      final ppt = XMLSlideShow();

      final s1 = ppt.createSlide();
      s1.title = 'Slide 1 - Introdução';

      final s2 = ppt.createSlide();
      s2.title = 'Slide 2 - Metodologia';

      final s3 = ppt.createSlide();
      s3.title = 'Slide 3 - Conclusão';

      expect(ppt.slides.length, equals(3));
      expect(ppt.slides[0].title, equals('Slide 1 - Introdução'));
      expect(ppt.slides[1].title, equals('Slide 2 - Metodologia'));
      expect(ppt.slides[2].title, equals('Slide 3 - Conclusão'));
    });

    test('round-trip completo PPTX (salvar bytes e reabrir)', () {
      final ppt = XMLSlideShow();
      ppt.setPageSize(960, 540);

      final s1 = ppt.createSlide();
      s1.title = 'Keynote 2026';

      final box = s1.createTextBox();
      box.setAnchor(80, 120, 500, 150);
      final p = box.addNewTextParagraph();
      p.textAlign = TextAlign.right;
      final r = p.addNewTextRun();
      r.text = 'Engenharia de Software';
      r.fontSize = 22;
      r.isItalic = true;
      r.fontColor = '1F497D';

      // Salvar pacote PPTX
      final bytes = ppt.saveToBytes();
      expect(bytes.length, greaterThan(100));

      // Reabrir via XMLSlideShow.fromBytes
      final openedPpt = XMLSlideShow.fromBytes(bytes);
      expect(openedPpt.slides.length, equals(1));
      expect(openedPpt.pageWidth, equals(960));
      expect(openedPpt.pageHeight, equals(540));

      final openedSlide = openedPpt.slides.first;
      expect(openedSlide.shapes.length, equals(2));
      expect(openedSlide.title, equals('Keynote 2026'));

      final openedBox = openedSlide.shapes[1];
      expect(openedBox.x, closeTo(80, 0.1));
      expect(openedBox.y, closeTo(120, 0.1));
      expect(openedBox.text, equals('Engenharia de Software'));

      final openedRun = openedBox.textParagraphs.first.textRuns.first;
      expect(openedRun.isItalic, isTrue);
      expect(openedRun.fontSize, equals(22));
      expect(openedRun.fontColor, equals('1F497D'));
    });
  });
}
