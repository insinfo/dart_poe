// Port of org.apache.poi.xssf.usermodel.XSSFCreationHelper
library;

import '../../ss/usermodel/creation_helper.dart';
import '../../ss/usermodel/hyperlink.dart';
import 'xssf_hyperlink.dart';
import 'xssf_workbook.dart';

class XSSFCreationHelper implements CreationHelper {
  final XSSFWorkbook workbook;

  XSSFCreationHelper(this.workbook);

  @override
  XSSFHyperlink createHyperlink(HyperlinkType type) => XSSFHyperlink(type);
}
