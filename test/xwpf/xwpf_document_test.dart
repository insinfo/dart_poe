import 'package:poe/poe.dart';
import 'package:test/test.dart';

void main() {
  group('XWPFDocument (Word .docx)', () {
    test('criação básica, parágrafos, formatação de runs e texto completo', () {
      final doc = XWPFDocument();

      final p1 = doc.createParagraph();
      p1.alignment = ParagraphAlignment.center;
      p1.spacingBefore = 240;
      p1.spacingAfter = 120;

      final r1 = p1.createRun();
      r1.text = 'Relatório Corporativo';
      r1.isBold = true;
      r1.fontSize = 18;
      r1.fontFamily = 'Calibri';
      r1.color = '1F497D';

      final p2 = doc.createParagraph();
      p2.alignment = ParagraphAlignment.both;

      final r2 = p2.createRun();
      r2.text = 'Este é um parágrafo com ';
      
      final r3 = p2.createRun();
      r3.text = 'itálico';
      r3.isItalic = true;

      final r4 = p2.createRun();
      r4.text = ' e ';

      final r5 = p2.createRun();
      r5.text = 'sublinhado.';
      r5.isUnderline = true;

      expect(doc.paragraphs.length, equals(2));
      expect(p1.text, equals('Relatório Corporativo'));
      expect(p2.text, equals('Este é um parágrafo com itálico e sublinhado.'));
      expect(doc.text, contains('Relatório Corporativo\nEste é um parágrafo com itálico e sublinhado.'));
    });

    test('tabelas: linhas, células, larguras e cores de fundo', () {
      final doc = XWPFDocument();

      final table = doc.createTable(2, 2);
      expect(table.numberOfRows, equals(2));

      final r0 = table.getRow(0)!;
      final c0 = r0.getCell(0)!;
      c0.text = 'Item';
      c0.color = 'D9D9D9';
      c0.width = 3000;

      final c1 = r0.getCell(1)!;
      c1.text = 'Preço';
      c1.color = 'D9D9D9';
      c1.width = 3000;

      final r1 = table.getRow(1)!;
      r1.getCell(0)!.text = 'Servidor';
      r1.getCell(1)!.text = 'R\$ 15.000,00';

      expect(table.rows[0].tableCells[0].text, equals('Item'));
      expect(table.rows[0].tableCells[1].text, equals('Preço'));
      expect(table.rows[1].tableCells[0].text, equals('Servidor'));
      expect(table.rows[1].tableCells[1].text, equals('R\$ 15.000,00'));
      expect(doc.tables.length, equals(1));
    });

    test('round-trip completo DOCX (salvar bytes e reabrir)', () {
      final doc = XWPFDocument();

      final p = doc.createParagraph();
      p.alignment = ParagraphAlignment.right;
      final r = p.createRun();
      r.text = 'Documento Salvo com Sucesso!';
      r.isBold = true;
      r.fontSize = 14;

      final tbl = doc.createTable(1, 2);
      tbl.getRow(0)!.getCell(0)!.text = 'Chave';
      tbl.getRow(0)!.getCell(1)!.text = 'Valor';

      // Salvar pacote DOCX
      final bytes = doc.saveToBytes();
      expect(bytes.length, greaterThan(100));

      // Reabrir via XWPFDocument.fromBytes
      final openedDoc = XWPFDocument.fromBytes(bytes);
      expect(openedDoc.paragraphs.length, equals(1));
      expect(openedDoc.paragraphs.first.alignment, equals(ParagraphAlignment.right));
      expect(openedDoc.paragraphs.first.text, equals('Documento Salvo com Sucesso!'));

      final runOpened = openedDoc.paragraphs.first.runs.first;
      expect(runOpened.isBold, isTrue);
      expect(runOpened.fontSize, equals(14));

      expect(openedDoc.tables.length, equals(1));
      expect(openedDoc.tables.first.numberOfRows, equals(1));
      expect(openedDoc.tables.first.getRow(0)!.getCell(0)!.text, equals('Chave'));
      expect(openedDoc.tables.first.getRow(0)!.getCell(1)!.text, equals('Valor'));
    });
  });
}
