// Port of org.apache.poi.xssf.usermodel.XSSFClientAnchor
library;

import '../../common/xml/dom.dart';
import '../../ss/usermodel/client_anchor.dart';

class XSSFClientAnchor implements ClientAnchor {
  @override
  int col1;
  @override
  int row1;
  @override
  int col2;
  @override
  int row2;

  @override
  int dx1;
  @override
  int dy1;
  @override
  int dx2;
  @override
  int dy2;

  @override
  AnchorType anchorType;

  XSSFClientAnchor({
    this.dx1 = 0,
    this.dy1 = 0,
    this.dx2 = 0,
    this.dy2 = 0,
    this.col1 = 0,
    this.row1 = 0,
    this.col2 = 0,
    this.row2 = 0,
    this.anchorType = AnchorType.moveAndResize,
  });

  XmlElement toFromXml() {
    return XmlElement('xdr:from', null, [
      XmlElement('xdr:col', null, [XmlText('$col1')]),
      XmlElement('xdr:colOff', null, [XmlText('$dx1')]),
      XmlElement('xdr:row', null, [XmlText('$row1')]),
      XmlElement('xdr:rowOff', null, [XmlText('$dy1')]),
    ]);
  }

  XmlElement toToXml() {
    return XmlElement('xdr:to', null, [
      XmlElement('xdr:col', null, [XmlText('$col2')]),
      XmlElement('xdr:colOff', null, [XmlText('$dx2')]),
      XmlElement('xdr:row', null, [XmlText('$row2')]),
      XmlElement('xdr:rowOff', null, [XmlText('$dy2')]),
    ]);
  }
}
