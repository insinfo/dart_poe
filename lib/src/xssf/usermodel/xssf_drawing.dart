// Port of org.apache.poi.xssf.usermodel.XSSFDrawing
library;

import '../../common/xml/dom.dart';
import '../../ooxml/opc/package_part.dart';
import '../../ss/usermodel/client_anchor.dart';
import '../../ss/usermodel/drawing.dart';
import '../../ss/util/cell_address.dart';
import 'xssf_client_anchor.dart';
import 'xssf_comment.dart';
import 'xssf_picture.dart';
import 'xssf_picture_data.dart';
import 'xssf_relation.dart';
import 'xssf_sheet.dart';

class XSSFDrawing implements Drawing {
  final XSSFSheet sheet;
  final PackagePart drawingPart;
  final List<XSSFPicture> _pictures = [];

  XSSFDrawing(this.sheet, this.drawingPart);

  List<XSSFPicture> get pictures => List.unmodifiable(_pictures);

  @override
  XSSFPicture createPicture(ClientAnchor anchor, int pictureIndex) {
    if (anchor is! XSSFClientAnchor) {
      throw ArgumentError('Anchor deve ser um XSSFClientAnchor');
    }
    final allPics = sheet.workbook.getAllPictures();
    if (pictureIndex < 0 || pictureIndex >= allPics.length) {
      throw IndexError.withLength(pictureIndex, allPics.length, name: 'pictureIndex');
    }

    final picData = allPics[pictureIndex] as XSSFPictureData;

    // Adicionar relacao do desenho para a imagem
    final rels = drawingPart.getRelationships();
    var rel = rels.byType(XSSFRelation.relImage).where((r) {
      return r.target == picData.packagePart.partName;
    }).firstOrNull;

    rel ??= drawingPart.addRelationship(
      XSSFRelation.relImage,
      picData.packagePart.partName,
    );

    final pic = XSSFPicture(anchor, picData, pictureIndex, rel.id);
    _pictures.add(pic);
    return pic;
  }

  @override
  XSSFComment createCellComment(ClientAnchor anchor) {
    final commentsTable = sheet.getCommentsTable(true);
    final address = CellAddress(anchor.row1, anchor.col1);
    return commentsTable.newComment(address, anchor: anchor);
  }

  String toXmlString() {
    final root = XmlElement('xdr:wsDr', [
      XmlAttribute('xmlns:xdr', XSSFRelation.nsSpreadsheetDrawing),
      XmlAttribute('xmlns:a', XSSFRelation.nsDrawingMl),
      XmlAttribute('xmlns:r', XSSFRelation.nsRelationships),
    ]);

    for (var i = 0; i < _pictures.length; i++) {
      final pic = _pictures[i];
      final anchor = pic.clientAnchor as XSSFClientAnchor;

      final twoCell = XmlElement('xdr:twoCellAnchor', [
        XmlAttribute('editAs', 'twoCell'),
      ]);

      twoCell.add(anchor.toFromXml());
      twoCell.add(anchor.toToXml());

      final picEl = XmlElement('xdr:pic', null, [
        XmlElement('xdr:nvPicPr', null, [
          XmlElement('xdr:cNvPr', [
            XmlAttribute('id', '${i + 1}'),
            XmlAttribute('name', 'Picture ${i + 1}'),
          ]),
          XmlElement('xdr:cNvPicPr'),
        ]),
        XmlElement('xdr:blipFill', null, [
          XmlElement('a:blip', [XmlAttribute('r:embed', pic.relId)]),
          XmlElement('a:stretch', null, [XmlElement('a:fillRect')]),
        ]),
        XmlElement('xdr:spPr', null, [
          XmlElement('a:xfrm', null, [
            XmlElement('a:off', [XmlAttribute('x', '0'), XmlAttribute('y', '0')]),
            XmlElement('a:ext', [XmlAttribute('cx', '0'), XmlAttribute('cy', '0')]),
          ]),
          XmlElement('a:prstGeom', [XmlAttribute('prst', 'rect')], [XmlElement('a:avLst')]),
        ]),
      ]);

      twoCell.add(picEl);
      twoCell.add(XmlElement('xdr:clientData'));
      root.add(twoCell);
    }

    final doc = XmlDocument(
      declaration: XmlDeclaration(version: '1.0', encoding: 'UTF-8', standalone: 'yes'),
      children: [root],
    );
    return doc.toXmlString();
  }
}
