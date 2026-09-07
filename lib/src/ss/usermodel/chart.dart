// Port of org.apache.poi.ss.usermodel.Chart
library;

enum ChartType {
  bar,
  column,
  line,
  pie,
  scatter,
}

abstract class Chart {
  ChartType get chartType;
  set chartType(ChartType type);
  String? get title;
  set title(String? value);
}
