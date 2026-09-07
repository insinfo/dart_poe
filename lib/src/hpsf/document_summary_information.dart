// Port of org.apache.poi.hpsf.DocumentSummaryInformation
library;

import 'dart:typed_data';

import 'class_id.dart';
import 'property_set.dart';
import 'section.dart';

class DocumentSummaryInformation extends PropertySet {
  static const String defaultStreamName = '\x05DocumentSummaryInformation';

  DocumentSummaryInformation() {
    sections.add(Section(formatID: ClassID.documentSummaryInformation));
  }

  DocumentSummaryInformation.fromPropertySet(PropertySet ps) {
    byteOrder = ps.byteOrder;
    format = ps.format;
    osVersion = ps.osVersion;
    classID = ps.classID;
    sections.addAll(ps.sections);
    if (sections.isEmpty) {
      sections.add(Section(formatID: ClassID.documentSummaryInformation));
    }
  }

  factory DocumentSummaryInformation.fromBytes(Uint8List bytes) {
    return DocumentSummaryInformation.fromPropertySet(
        PropertySet.fromBytes(bytes));
  }

  Section get _sec => firstSection;

  String? get category => _sec.getProperty(2) as String?;
  set category(String? val) => _sec.setProperty(2, val);

  String? get presentationFormat => _sec.getProperty(3) as String?;
  set presentationFormat(String? val) => _sec.setProperty(3, val);

  int? get byteCount => _sec.getProperty(4) as int?;
  set byteCount(int? val) => _sec.setProperty(4, val);

  int? get lineCount => _sec.getProperty(5) as int?;
  set lineCount(int? val) => _sec.setProperty(5, val);

  int? get parCount => _sec.getProperty(6) as int?;
  set parCount(int? val) => _sec.setProperty(6, val);

  int? get slideCount => _sec.getProperty(7) as int?;
  set slideCount(int? val) => _sec.setProperty(7, val);

  int? get noteCount => _sec.getProperty(8) as int?;
  set noteCount(int? val) => _sec.setProperty(8, val);

  int? get hiddenCount => _sec.getProperty(9) as int?;
  set hiddenCount(int? val) => _sec.setProperty(9, val);

  int? get mmClipCount => _sec.getProperty(10) as int?;
  set mmClipCount(int? val) => _sec.setProperty(10, val);

  bool? get scale => _sec.getProperty(11) as bool?;
  set scale(bool? val) => _sec.setProperty(11, val);

  String? get manager => _sec.getProperty(14) as String?;
  set manager(String? val) => _sec.setProperty(14, val);

  String? get company => _sec.getProperty(15) as String?;
  set company(String? val) => _sec.setProperty(15, val);

  int? get cchWithSpaces => _sec.getProperty(17) as int?;
  set cchWithSpaces(int? val) => _sec.setProperty(17, val);
}
