import 'dart:typed_data';

import 'package:poe/poe.dart';
import 'package:poe/src/hssf/record/record_input_stream.dart';
import 'package:test/test.dart';

void main() {
  group('HSSF Hyperlinks & AutoFilter', () {
    test('HyperlinkRecord round-trip binario BIFF8 (URL)', () {
      final rec = HyperlinkRecord()..newUrlLink();
      rec.range = CellRangeAddress(1, 1, 2, 2);
      rec.address = 'https://apache.org';
      rec.label = 'Apache Software Foundation';

      final bytes = rec.serializeToBytes();
      final ris = RecordInputStream.fromBytes(Uint8List.fromList(bytes))
        ..nextRecord();
      final parsed = HyperlinkRecord.parse(ris);

      expect(parsed.range.firstRow, 1);
      expect(parsed.range.lastRow, 1);
      expect(parsed.range.firstCol, 2);
      expect(parsed.range.lastCol, 2);
      expect(parsed.address, 'https://apache.org');
      expect(parsed.label, 'Apache Software Foundation');
      expect(parsed.isUrlLink, isTrue);
    });

    test('HyperlinkRecord round-trip binario BIFF8 (Document Link)', () {
      final rec = HyperlinkRecord()..newDocumentLink();
      rec.range = CellRangeAddress(0, 0, 0, 0);
      rec.address = 'Sheet2!B5';
      rec.label = 'Pular para Sheet2';

      final bytes = rec.serializeToBytes();
      final ris = RecordInputStream.fromBytes(Uint8List.fromList(bytes))
        ..nextRecord();
      final parsed = HyperlinkRecord.parse(ris);

      expect(parsed.address, 'Sheet2!B5');
      expect(parsed.label, 'Pular para Sheet2');
      expect(parsed.isDocumentLink, isTrue);
    });

    test('AutoFilterInfoRecord round-trip binario', () {
      final rec = AutoFilterInfoRecord(5);
      final bytes = rec.serializeToBytes();
      final ris = RecordInputStream.fromBytes(Uint8List.fromList(bytes))
        ..nextRecord();
      final parsed = AutoFilterInfoRecord.parse(ris);

      expect(parsed.numEntries, 5);
      expect(parsed.sid, AutoFilterInfoRecord.recordSid);
    });

    test('HSSFWorkbook: cria hyperlinks e autofiltro, salva e recarrega em .xls', () {
      final wb = HSSFWorkbook();
      final helper = wb.getCreationHelper();
      final sheet = wb.createSheet('Resumo');

      final row = sheet.createRow(0);
      final cell0 = row.createCell(0);
      cell0.setCellValue('Website');
      final linkUrl = helper.createHyperlink(HyperlinkType.url);
      linkUrl.address = 'https://dart.dev';
      linkUrl.label = 'Site do Dart';
      cell0.hyperlink = linkUrl;

      final cell1 = row.createCell(1);
      cell1.setCellValue('Email');
      final linkEmail = helper.createHyperlink(HyperlinkType.email);
      linkEmail.address = 'mailto:dev@dart.dev';
      linkEmail.label = 'Email de suporte';
      cell1.hyperlink = linkEmail;

      sheet.setAutoFilter(CellRangeAddress(0, 10, 0, 3));

      final bytes = wb.saveToBytes();
      expect(bytes.length, greaterThan(512));

      // Reabre via HSSFWorkbook
      final reloaded = HSSFWorkbook.fromBytes(bytes);
      final rSheet = reloaded.getSheetAt(0);

      expect(rSheet.autoFilter, isNotNull);
      expect(rSheet.autoFilter!.lastCol, 3); // 4 colunas

      final rCell0 = rSheet.getRow(0)!.getCell(0)!;
      expect(rCell0.stringCellValue, 'Website');
      expect(rCell0.hyperlink, isNotNull);
      expect(rCell0.hyperlink!.address, 'https://dart.dev');
      expect(rCell0.hyperlink!.label, 'Site do Dart');
      expect(rCell0.hyperlink!.type, HyperlinkType.url);

      final rCell1 = rSheet.getRow(0)!.getCell(1)!;
      expect(rCell1.stringCellValue, 'Email');
      expect(rCell1.hyperlink, isNotNull);
      expect(rCell1.hyperlink!.address, 'mailto:dev@dart.dev');
      expect(rCell1.hyperlink!.label, 'Email de suporte');
      expect(rCell1.hyperlink!.type, HyperlinkType.email);

      // Reabre via WorkbookFactory polimorfico
      final factoryWb = WorkbookFactory.create(bytes);
      expect(factoryWb, isA<HSSFWorkbook>());
      final fwSheet = factoryWb.getSheetAt(0);
      expect(fwSheet.getRow(0)!.getCell(0)!.hyperlink?.address, 'https://dart.dev');
    });
  });
}
