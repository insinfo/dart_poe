// Port of org.apache.poi.xssf.usermodel.XSSFPicture
library;

import '../../ss/usermodel/client_anchor.dart';
import '../../ss/usermodel/drawing.dart';
import '../../ss/usermodel/picture_data.dart';
import 'xssf_client_anchor.dart';
import 'xssf_picture_data.dart';

class XSSFPicture implements Picture {
  final XSSFClientAnchor _anchor;
  final XSSFPictureData _pictureData;
  final int pictureIndex;
  final String relId;

  XSSFPicture(this._anchor, this._pictureData, this.pictureIndex, this.relId);

  @override
  ClientAnchor get clientAnchor => _anchor;

  @override
  PictureData get pictureData => _pictureData;
}
