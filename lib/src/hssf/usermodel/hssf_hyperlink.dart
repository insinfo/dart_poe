// Port of org.apache.poi.hssf.usermodel.HSSFHyperlink
library;

import '../../ss/usermodel/hyperlink.dart';
import '../record/hyperlink_record.dart';

class HSSFHyperlink implements Hyperlink {
  final HyperlinkRecord record;
  final HyperlinkType _linkType;

  HSSFHyperlink(HyperlinkType type, {HyperlinkRecord? existingRecord})
      : _linkType = type,
        record = existingRecord ?? HyperlinkRecord() {
    if (existingRecord == null) {
      switch (type) {
        case HyperlinkType.url:
        case HyperlinkType.email:
          record.newUrlLink();
        case HyperlinkType.file:
          record.newFileLink();
        case HyperlinkType.document:
          record.newDocumentLink();
        case HyperlinkType.none:
          break;
      }
    }
  }

  factory HSSFHyperlink.fromRecord(HyperlinkRecord record) {
    HyperlinkType type;
    if (record.isFileLink) {
      type = HyperlinkType.file;
    } else if (record.isDocumentLink) {
      type = HyperlinkType.document;
    } else if (record.address.startsWith('mailto:')) {
      type = HyperlinkType.email;
    } else {
      type = HyperlinkType.url;
    }
    return HSSFHyperlink(type, existingRecord: record);
  }

  @override
  String get address => record.address;

  @override
  set address(String addr) => record.address = addr;

  @override
  String? get label => record.label;

  @override
  set label(String? l) => record.label = l;

  @override
  HyperlinkType get type => _linkType;

  @override
  int get firstRow => record.range.firstRow;

  @override
  set firstRow(int row) => record.range.firstRow = row;

  @override
  int get lastRow => record.range.lastRow;

  @override
  set lastRow(int row) => record.range.lastRow = row;

  @override
  int get firstColumn => record.range.firstCol;

  @override
  set firstColumn(int col) => record.range.firstCol = col;

  @override
  int get lastColumn => record.range.lastCol;

  @override
  set lastColumn(int col) => record.range.lastCol = col;

  String? get textMark => record.textMark;
  set textMark(String? tm) => record.textMark = tm;
}
