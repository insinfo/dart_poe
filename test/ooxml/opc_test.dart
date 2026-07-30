// Testes da camada OPC (Fase 8.2): URIHelper, content types, relacoes,
// e round-trip de pacote.
import 'package:poe/src/ooxml/opc/opc.dart';
import 'package:test/test.dart';

void main() {
  group('PackagingURIHelper', () {
    test('relationshipPartName', () {
      expect(PackagingURIHelper.relationshipPartName('/xl/workbook.xml'),
          '/xl/_rels/workbook.xml.rels');
      expect(PackagingURIHelper.relationshipPartName('/'),
          '/_rels/.rels');
    });

    test('resolvePartName relativo', () {
      expect(
          PackagingURIHelper.resolvePartName(
              '/xl/workbook.xml', 'worksheets/sheet1.xml'),
          '/xl/worksheets/sheet1.xml');
      expect(
          PackagingURIHelper.resolvePartName(
              '/xl/worksheets/sheet1.xml', '../styles.xml'),
          '/xl/styles.xml');
      expect(PackagingURIHelper.resolvePartName('/xl/workbook.xml', '/docProps/core.xml'),
          '/docProps/core.xml');
    });

    test('relativizeTargetName', () {
      expect(
          PackagingURIHelper.relativizeTargetName(
              '/xl/workbook.xml', '/xl/worksheets/sheet1.xml'),
          'worksheets/sheet1.xml');
      expect(
          PackagingURIHelper.relativizeTargetName(
              '/xl/workbook.xml', '/xl/sharedStrings.xml'),
          'sharedStrings.xml');
      expect(
          PackagingURIHelper.relativizeTargetName('/', '/xl/workbook.xml'),
          'xl/workbook.xml');
    });

    test('extension', () {
      expect(PackagingURIHelper.extension('/xl/workbook.xml'), 'xml');
      expect(PackagingURIHelper.extension('/xl/media/image1.PNG'), 'png');
    });
  });

  group('ContentTypeManager', () {
    test('default + override, round-trip', () {
      final ctm = ContentTypeManager()
        ..addDefault('rels',
            'application/vnd.openxmlformats-package.relationships+xml')
        ..addDefault('xml', 'application/xml')
        ..addOverride('/xl/workbook.xml',
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml');

      expect(ctm.getContentType('/foo.xml'), 'application/xml');
      expect(ctm.getContentType('/xl/workbook.xml'),
          contains('spreadsheetml.sheet.main'));

      final back = ContentTypeManager.parse(ctm.toXmlString());
      expect(back.getContentType('/xl/workbook.xml'),
          contains('spreadsheetml.sheet.main'));
      expect(back.getContentType('/a/b.xml'), 'application/xml');
    });
  });

  group('OPCPackage', () {
    test('create -> parts + relations -> save -> open round-trip', () {
      final pkg = OPCPackage.create();
      const wbCt =
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml';
      const wsCt =
          'application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml';

      final wb = pkg.createPart('/xl/workbook.xml', wbCt, '<workbook/>'.codeUnits);
      pkg.createPart('/xl/worksheets/sheet1.xml', wsCt, '<worksheet/>'.codeUnits);

      pkg.addRelationship(
          'http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument',
          '/xl/workbook.xml');
      wb.addRelationship(
          'http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet',
          '/xl/worksheets/sheet1.xml');

      final bytes = pkg.saveToBytes();

      final reopened = OPCPackage.open(bytes);
      // relacao de pacote aponta para o workbook
      final rootRel = reopened.getRelationships().all.single;
      expect(reopened.relatedPart(rootRel)!.partName, '/xl/workbook.xml');
      expect(reopened.relatedPart(rootRel)!.contentType, wbCt);

      // relacao do workbook aponta para a planilha
      final wbPart = reopened.getPart('/xl/workbook.xml')!;
      final wsRel = wbPart.getRelationships().all.single;
      expect(wbPart.relatedPart(wsRel)!.partName, '/xl/worksheets/sheet1.xml');
      expect(reopened.getPart('/xl/worksheets/sheet1.xml')!.getString(),
          '<worksheet/>');
    });
  });
}
