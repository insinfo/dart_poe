// Testes da Fase 8.9 — Desenhos e Imagens (XSSFDrawing, XSSFPicture, XSSFClientAnchor, addPicture)

import 'dart:typed_data';

import 'package:poe/poe.dart';
import 'package:poe/src/common/xml/dom.dart';
import 'package:test/test.dart';

void main() {
  group('Desenhos e Imagens em XLSX (Fase 8.9)', () {
    test('addPicture registra imagem no workbook', () {
      final wb = XSSFWorkbook();
      final samplePngBytes = Uint8List.fromList([
        0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, // PNG header
        0x00, 0x00, 0x00, 0x0d, 0x49, 0x48, 0x44, 0x52,
      ]);

      final picIdx = wb.addPicture(samplePngBytes, WorkbookPictureType.png);
      expect(picIdx, 0);

      final pictures = wb.getAllPictures();
      expect(pictures.length, 1);
      expect(pictures[0].pictureType, WorkbookPictureType.png);
      expect(pictures[0].mimeType, 'image/png');
      expect(pictures[0].extension, 'png');
      expect(pictures[0].data, samplePngBytes);
    });

    test('createDrawingPatriarch e createPicture geram DrawingML e OPC partes', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Imagens');
      sheet.createRow(0).createCell(0).setCellValue('Logo');

      final samplePngBytes = Uint8List.fromList([
        0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a,
      ]);
      final picIdx = wb.addPicture(samplePngBytes, WorkbookPictureType.png);

      final drawing = sheet.createDrawingPatriarch();
      final anchor = XSSFClientAnchor(
        col1: 0,
        row1: 1,
        col2: 4,
        row2: 10,
        dx1: 10,
        dy1: 20,
        dx2: 100,
        dy2: 200,
      );

      final pic = drawing.createPicture(anchor, picIdx);
      expect(pic.pictureData.data, samplePngBytes);
      expect(drawing.pictures.length, 1);

      // Serializar workbook para bytes
      final bytes = wb.saveToBytes();
      expect(bytes.isNotEmpty, true);

      // Reabrir workbook e checar integridade
      final wb2 = WorkbookFactory.create(bytes) as XSSFWorkbook;
      expect(wb2.getAllPictures().length, 1);
      expect(wb2.getAllPictures()[0].data, samplePngBytes);

      // Checar que a parte OPC de imagem existe
      final imgPart = wb2.package.getPart('/xl/media/image1.png');
      expect(imgPart, isNotNull);
      expect(imgPart!.getBytes(), samplePngBytes);

      // Checar que o XML do desenho existe e contem xdr:twoCellAnchor
      final drawingPart = wb2.package.getPart('/xl/drawings/drawing1.xml');
      expect(drawingPart, isNotNull);

      final drawingXml = drawingPart!.getString();
      final doc = XmlDocument.parse(drawingXml);
      expect(doc.rootElement.qname, 'xdr:wsDr');

      final twoCell = doc.rootElement.firstChild('xdr:twoCellAnchor');
      expect(twoCell, isNotNull);

      final fromCol = twoCell!.firstChild('xdr:from')?.firstChild('xdr:col')?.text;
      final toRow = twoCell.firstChild('xdr:to')?.firstChild('xdr:row')?.text;
      expect(fromCol, '0');
      expect(toRow, '10');

      // Checar tag <drawing r:id="..."> no XML da worksheet
      final sheetPart = wb2.package.getPart('/xl/worksheets/sheet1.xml');
      expect(sheetPart, isNotNull);
      final sheetXml = sheetPart!.getString();
      expect(sheetXml.contains('<drawing'), true);
    });
  });
}
