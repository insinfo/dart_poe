// Port of org.apache.poi.ss.usermodel.Drawing
library;

import 'client_anchor.dart';
import 'comment.dart';
import 'picture_data.dart';

abstract class Picture {
  ClientAnchor get clientAnchor;
  PictureData get pictureData;
}

abstract class Drawing {
  Picture createPicture(ClientAnchor anchor, int pictureIndex);
  Comment createCellComment(ClientAnchor anchor);
}
