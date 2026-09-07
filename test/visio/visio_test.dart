import 'dart:convert';
import 'dart:typed_data';

import 'package:poe/poe.dart';
import 'package:poe/src/common/zip/zip_archive.dart';
import 'package:test/test.dart';

void main() {
  group('HDGFDiagram (Visio .vsd)', () {
    test('leitura de diagrama VSD sintético com VisioDocument stream', () {
      // Build a minimal VisioDocument stream with a version header
      final vsdData = Uint8List(256);
      // Version at offset 0x00 (Visio 2003 = 11)
      vsdData[0x00] = 11;
      vsdData[0x01] = 0;

      final vsdBytes = POIFSFileSystem.createPackage({
        'VisioDocument': vsdData,
      });

      expect(FileMagic.valueOf(vsdBytes), equals(FileMagic.ole2));

      final diagram = HDGFDiagram.fromBytes(vsdBytes);
      expect(diagram.version, equals(11));
      expect(diagram.pageCount, greaterThanOrEqualTo(1));
      expect(diagram.pages.first.pageNumber, equals(1));
    });

    test('exceção para stream VisioDocument ausente', () {
      final badBytes = POIFSFileSystem.createPackage({
        'SomeOtherStream': Uint8List(100),
      });
      expect(
        () => HDGFDiagram.fromBytes(badBytes),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('XmlVisioDocument (Visio .vsdx)', () {
    test('leitura de diagrama VSDX sintético com páginas e shapes', () {
      // Build a minimal .vsdx OPC package
      final archive = ZipArchive();

      // [Content_Types].xml
      archive.setFile(
        '[Content_Types].xml',
        utf8.encode('''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="xml" ContentType="application/xml"/>
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Override PartName="/visio/document.xml" ContentType="application/vnd.ms-visio.drawing.main+xml"/>
  <Override PartName="/visio/pages/pages.xml" ContentType="application/vnd.ms-visio.pages+xml"/>
  <Override PartName="/visio/pages/page1.xml" ContentType="application/vnd.ms-visio.page+xml"/>
</Types>'''),
      );

      // _rels/.rels
      archive.setFile(
        '_rels/.rels',
        utf8.encode('''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.microsoft.com/visio/2010/relationships/document" Target="visio/document.xml"/>
</Relationships>'''),
      );

      // visio/document.xml
      archive.setFile(
        'visio/document.xml',
        utf8.encode('''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<VisioDocument xmlns="http://schemas.microsoft.com/office/visio/2012/main"/>'''),
      );

      // visio/pages/pages.xml
      archive.setFile(
        'visio/pages/pages.xml',
        utf8.encode('''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Pages xmlns="http://schemas.microsoft.com/office/visio/2012/main">
  <Page ID="0" Name="Diagrama-1"/>
</Pages>'''),
      );

      // visio/pages/page1.xml
      archive.setFile(
        'visio/pages/page1.xml',
        utf8.encode('''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<PageContents xmlns="http://schemas.microsoft.com/office/visio/2012/main">
  <Shapes>
    <Shape ID="1" Name="Retângulo">
      <Text>Olá Visio</Text>
    </Shape>
    <Shape ID="2" Name="Elipse">
      <Text>Segundo Shape</Text>
    </Shape>
  </Shapes>
</PageContents>'''),
      );

      final vsdxBytes = archive.encode();

      final doc = XmlVisioDocument.fromBytes(Uint8List.fromList(vsdxBytes));
      expect(doc.pageCount, equals(1));
      expect(doc.pages[0].name, equals('Diagrama-1'));
      expect(doc.pages[0].shapes.length, equals(2));
      expect(doc.pages[0].shapes[0].text, equals('Olá Visio'));
      expect(doc.pages[0].shapes[0].name, equals('Retângulo'));
      expect(doc.pages[0].shapes[1].text, equals('Segundo Shape'));
    });
  });
}
