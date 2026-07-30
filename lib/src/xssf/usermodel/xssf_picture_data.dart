// Port of org.apache.poi.xssf.usermodel.XSSFPictureData
library;

import 'dart:typed_data';

import '../../ooxml/opc/package_part.dart';
import '../../ss/usermodel/picture_data.dart';

class XSSFPictureData implements PictureData {
  final PackagePart packagePart;
  final WorkbookPictureType _pictureType;

  XSSFPictureData(this.packagePart, this._pictureType);

  @override
  Uint8List get data => packagePart.getBytes();

  @override
  WorkbookPictureType get pictureType => _pictureType;

  @override
  String get mimeType => _pictureType.mimeType;

  @override
  String get extension => _pictureType.extension;
}
