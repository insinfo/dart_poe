// Port of org.apache.poi.xssf.binary.XSSFBRecordType
library;

enum XSSFBRecordType {
  brtRowHdr(0),
  brtCellBlank(1),
  brtCellRk(2),
  brtCellError(3),
  brtCellBool(4),
  brtCellReal(5),
  brtCellSt(6),
  brtCellIsst(7),
  brtFmlaString(8),
  brtFmlaNum(9),
  brtFmlaBool(10),
  brtFmlaError(11),
  brtSstItem(19),
  brtFmt(44),
  brtXf(47),
  brtColInfo(60),
  brtCellRString(62),
  brtFileVersion(128),
  brtBeginSheet(129),
  brtEndSheet(130),
  brtBeginBook(134),
  brtEndBook(135),
  brtBeginSheetData(145),
  brtEndSheetData(146),
  brtWsProp(147),
  brtWsDim(148),
  brtBundleSh(156),
  brtBeginSst(159),
  brtEndSst(160),
  brtBeginHeaderFooter(479),
  brtHLink(494),
  brtBeginFmts(615),
  brtEndFmts(616),
  brtBeginCellXFs(617),
  brtEndCellXFs(618),
  brtBeginCommentAuthors(630),
  brtEndCommentAuthors(631),
  brtCommentAuthor(632),
  brtBeginComment(635),
  brtEndComment(636),
  brtCommentText(637),
  brtAbsPath15(2071),
  unimplemented(-1);

  final int id;
  const XSSFBRecordType(this.id);

  static final Map<int, XSSFBRecordType> _typeMap = {
    for (final type in XSSFBRecordType.values) type.id: type,
  };

  static XSSFBRecordType lookup(int id) =>
      _typeMap[id] ?? XSSFBRecordType.unimplemented;
}
