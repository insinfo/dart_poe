// Testes da Fase 8.9 — Comentários de Célula (Comment, CommentsTable, XSSFComment)

import 'package:poe/poe.dart';
import 'package:poe/src/common/xml/dom.dart';
import 'package:test/test.dart';

void main() {
  group('Comentários de Célula (Fase 8.9)', () {
    test('cria comentario via drawing.createCellComment e vincula a celula', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Anotacoes');
      final cell = sheet.createRow(0).createCell(0)..setCellValue('Valor');

      final drawing = sheet.createDrawingPatriarch();
      final anchor = XSSFClientAnchor(col1: 0, row1: 0);
      final comment = drawing.createCellComment(anchor);
      comment.author = 'Pedro';
      comment.string = 'Nota de revisao';

      expect(cell.cellComment, isNotNull);
      expect(cell.cellComment!.author, 'Pedro');
      expect(cell.cellComment!.string, 'Nota de revisao');
      expect(cell.cellComment!.row, 0);
      expect(cell.cellComment!.col, 0);
    });

    test('atribui cellComment diretamente na celula', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Dados');
      final cell = sheet.createRow(2).createCell(3)..setCellValue(100.0);

      final comment = sheet.getCommentsTable(true).newComment(
        CellAddress(2, 3),
        author: 'Sistema',
        text: 'Valor calculado',
      );

      cell.cellComment = comment;
      expect(sheet.getCellComment(CellAddress(2, 3))!.string, 'Valor calculado');

      // Remover comentario
      cell.cellComment = null;
      expect(sheet.getCellComment(CellAddress(2, 3)), isNull);
    });

    test('saveToBytes e reabertura preservam /xl/comments1.xml e relacoes', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Plan1');
      sheet.createRow(0).createCell(0).setCellValue('A1');
      sheet.createRow(1).createCell(1).setCellValue('B2');

      final drawing = sheet.createDrawingPatriarch();
      final c1 = drawing.createCellComment(XSSFClientAnchor(col1: 0, row1: 0))
        ..author = 'Ana'
        ..string = 'Comentario A1';

      final c2 = drawing.createCellComment(XSSFClientAnchor(col1: 1, row1: 1))
        ..author = 'Carlos'
        ..string = 'Comentario B2';

      expect(c1.author, 'Ana');
      expect(c2.author, 'Carlos');

      final bytes = wb.saveToBytes();
      final wb2 = WorkbookFactory.create(bytes) as XSSFWorkbook;
      final sheet2 = wb2.getSheetAt(0);

      final commentA1 = sheet2.getRow(0)!.getCell(0)!.cellComment;
      expect(commentA1, isNotNull);
      if (commentA1 != null) {
        expect(commentA1.author, 'Ana');
        expect(commentA1.string, 'Comentario A1');
      }

      final commentB2 = sheet2.getRow(1)!.getCell(1)!.cellComment;
      expect(commentB2, isNotNull);
      if (commentB2 != null) {
        expect(commentB2.author, 'Carlos');
        expect(commentB2.string, 'Comentario B2');
      }

      // Validar presença e estrutura do XML /xl/comments1.xml no pacote
      final commPart = wb2.package.getPart('/xl/comments1.xml');
      expect(commPart, isNotNull);
      final commXml = commPart!.getString();
      final doc = XmlDocument.parse(commXml);
      expect(doc.rootElement.qname, 'comments');
      expect(doc.rootElement.firstChild('authors'), isNotNull);
      expect(doc.rootElement.firstChild('commentList'), isNotNull);
    });
  });
}
