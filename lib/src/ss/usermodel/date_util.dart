// port of org.apache.poi.ss.usermodel.DateUtil
//
// Conversao entre data serial do Excel e DateTime, FIEL ao POI incluindo o bug
// do ano bissexto de 1900 (o Excel considera 29/02/1900 valido) e o windowing
// 1904. Usa UTC para determinismo (equivalente a getJavaCalendarUTC do POI).
library;

class DateUtil {
  DateUtil._();

  static const int secondsPerMinute = 60;
  static const int minutesPerHour = 60;
  static const int hoursPerDay = 24;
  static const int secondsPerDay = hoursPerDay * minutesPerHour * secondsPerMinute;
  static const int dayMilliseconds = secondsPerDay * 1000;

  /// true se [serial] e uma data serial valida do Excel (>= 0).
  static bool isValidExcelDate(double serial) => serial >= 0;

  /// Converte um [DateTime] em data serial do Excel.
  static double getExcelDate(DateTime date, {bool use1904windowing = false}) {
    final d = date.isUtc ? date : date.toUtc();
    final year = d.year;
    final dayOfYear =
        d.difference(DateTime.utc(year, 1, 1)).inDays + 1; // 1-based
    return _internalGetExcelDate(year, dayOfYear, d.hour, d.minute, d.second,
        d.millisecond, use1904windowing);
  }

  static double _internalGetExcelDate(int year, int dayOfYear, int hour,
      int minute, int second, int milliSecond, bool use1904windowing) {
    if ((!use1904windowing && year < 1900) ||
        (use1904windowing && year < 1904)) {
      return -1;
    }
    final fraction =
        ((((hour * 60.0 + minute) * 60.0 + second) * 1000.0 + milliSecond)) /
            dayMilliseconds;
    var value = fraction + _absoluteDay(year, dayOfYear, use1904windowing);
    if (!use1904windowing && value >= 60) {
      value++;
    } else if (use1904windowing) {
      value--;
    }
    return value;
  }

  static int _absoluteDay(int year, int dayOfYear, bool use1904windowing) =>
      dayOfYear + _daysInPriorYears(year, use1904windowing);

  static int _daysInPriorYears(int year, bool use1904windowing) {
    final yr1 = year - 1;
    final leapDays = (yr1 ~/ 4) - (yr1 ~/ 100) + (yr1 ~/ 400) - 460;
    return 365 * (year - (use1904windowing ? 1904 : 1900)) + leapDays;
  }

  /// Heuristica fiel ao espirito do POI: true se a format string [formatString]
  /// (indice embutido [formatIndex]) representa uma data/hora.
  static bool isADateFormat(int formatIndex, String? formatString) {
    if (formatString == null) return false;
    if (formatIndex == 0) return false; // General
    var fs = formatString;
    if (fs == 'General' || fs == '@' || fs.isEmpty) return false;
    // remove secoes de cor/condicao [..], texto entre aspas e escapes \x.
    fs = fs.replaceAll(RegExp(r'\[[^\]]*\]'), '');
    fs = fs.replaceAll(RegExp('"[^"]*"'), '');
    fs = fs.replaceAll(RegExp(r'\\.'), '');
    fs = fs.replaceAll(RegExp('_.'), ''); // espacamento
    // usa a 1a secao (positivos)
    final semi = fs.indexOf(';');
    if (semi >= 0) fs = fs.substring(0, semi);
    return RegExp(r'[yYmMdDhHsS]').hasMatch(fs) &&
        !RegExp(r'[#0]\s*[eE]').hasMatch(fs);
  }

  /// Converte uma data serial do Excel em [DateTime] (UTC).
  static DateTime? getJavaDate(double serial, {bool use1904windowing = false}) {
    if (!isValidExcelDate(serial)) return null;
    final wholeDays = serial.floor();
    final millisecondsInDay =
        ((serial - wholeDays) * dayMilliseconds + 0.5).toInt();

    var startYear = 1900;
    var dayAdjust = -1; // Excel acha que 29/02/1900 existe
    if (use1904windowing) {
      startYear = 1904;
      dayAdjust = 1;
    } else if (wholeDays < 61) {
      // datas antes de 01/03/1900: sem o dia falso do bug de 1900
      dayAdjust = 0;
    }
    return DateTime.utc(startYear, 1, wholeDays + dayAdjust)
        .add(Duration(milliseconds: millisecondsInDay));
  }
}
