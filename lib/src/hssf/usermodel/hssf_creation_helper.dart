// Port of org.apache.poi.hssf.usermodel.HSSFCreationHelper
library;

import '../../ss/usermodel/creation_helper.dart';
import '../../ss/usermodel/hyperlink.dart';
import 'hssf_hyperlink.dart';
import 'hssf_workbook.dart';

class HSSFCreationHelper implements CreationHelper {
  final HSSFWorkbook workbook;

  HSSFCreationHelper(this.workbook);

  @override
  HSSFHyperlink createHyperlink(HyperlinkType type) => HSSFHyperlink(type);
}
