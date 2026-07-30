// Port of org.apache.poi.ss.usermodel.PictureData
library;

import 'dart:typed_data';

/// Tipos de imagem suportados no POI / Excel.
enum WorkbookPictureType {
  png('image/png', 'png', 6),
  jpeg('image/jpeg', 'jpeg', 5),
  gif('image/gif', 'gif', 7),
  emf('image/x-emf', 'emf', 2),
  wmf('image/x-wmf', 'wmf', 3),
  dib('image/bmp', 'dib', 4);

  final String mimeType;
  final String extension;
  final int poiValue;

  const WorkbookPictureType(this.mimeType, this.extension, this.poiValue);
}

/// Interface para dados de imagem encapsulados no workbook.
abstract class PictureData {
  Uint8List get data;
  WorkbookPictureType get pictureType;
  String get mimeType;
  String get extension;
}
