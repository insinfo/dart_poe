// Port of org.apache.poi.ss.usermodel.CreationHelper
library;

import 'hyperlink.dart';

abstract class CreationHelper {
  Hyperlink createHyperlink(HyperlinkType type);
}
