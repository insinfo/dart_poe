// Port of org.apache.poi.hpsf.SummaryInformation
library;

import 'dart:typed_data';

import 'class_id.dart';
import 'property_set.dart';
import 'section.dart';

class SummaryInformation extends PropertySet {
  static const String defaultStreamName = '\x05SummaryInformation';

  SummaryInformation() {
    sections.add(Section(formatID: ClassID.summaryInformation));
  }

  SummaryInformation.fromPropertySet(PropertySet ps) {
    byteOrder = ps.byteOrder;
    format = ps.format;
    osVersion = ps.osVersion;
    classID = ps.classID;
    sections.addAll(ps.sections);
    if (sections.isEmpty) {
      sections.add(Section(formatID: ClassID.summaryInformation));
    }
  }

  factory SummaryInformation.fromBytes(Uint8List bytes) {
    return SummaryInformation.fromPropertySet(PropertySet.fromBytes(bytes));
  }

  Section get _sec => firstSection;

  String? get title => _sec.getProperty(2) as String?;
  set title(String? val) => _sec.setProperty(2, val);

  String? get subject => _sec.getProperty(3) as String?;
  set subject(String? val) => _sec.setProperty(3, val);

  String? get author => _sec.getProperty(4) as String?;
  set author(String? val) => _sec.setProperty(4, val);

  String? get keywords => _sec.getProperty(5) as String?;
  set keywords(String? val) => _sec.setProperty(5, val);

  String? get comments => _sec.getProperty(6) as String?;
  set comments(String? val) => _sec.setProperty(6, val);

  String? get template => _sec.getProperty(7) as String?;
  set template(String? val) => _sec.setProperty(7, val);

  String? get lastAuthor => _sec.getProperty(8) as String?;
  set lastAuthor(String? val) => _sec.setProperty(8, val);

  String? get revNumber => _sec.getProperty(9) as String?;
  set revNumber(String? val) => _sec.setProperty(9, val);

  DateTime? get editTime => _sec.getProperty(10) as DateTime?;
  set editTime(DateTime? val) => _sec.setProperty(10, val);

  DateTime? get lastPrinted => _sec.getProperty(11) as DateTime?;
  set lastPrinted(DateTime? val) => _sec.setProperty(11, val);

  DateTime? get createDateTime => _sec.getProperty(12) as DateTime?;
  set createDateTime(DateTime? val) => _sec.setProperty(12, val);

  DateTime? get lastSaveDateTime => _sec.getProperty(13) as DateTime?;
  set lastSaveDateTime(DateTime? val) => _sec.setProperty(13, val);

  int? get pageCount => _sec.getProperty(14) as int?;
  set pageCount(int? val) => _sec.setProperty(14, val);

  int? get wordCount => _sec.getProperty(15) as int?;
  set wordCount(int? val) => _sec.setProperty(15, val);

  int? get charCount => _sec.getProperty(16) as int?;
  set charCount(int? val) => _sec.setProperty(16, val);

  String? get applicationName => _sec.getProperty(18) as String?;
  set applicationName(String? val) => _sec.setProperty(18, val);

  int? get security => _sec.getProperty(19) as int?;
  set security(int? val) => _sec.setProperty(19, val);
}
