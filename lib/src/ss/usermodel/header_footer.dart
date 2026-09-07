// Port of org.apache.poi.ss.usermodel.HeaderFooter
library;

class HeaderFooter {
  String left;
  String center;
  String right;

  HeaderFooter({
    this.left = '',
    this.center = '',
    this.right = '',
  });

  factory HeaderFooter.fromRawText(String raw) {
    final hf = HeaderFooter();
    if (raw.isEmpty) return hf;

    var text = raw;
    while (text.length > 1) {
      if (!text.startsWith('&')) {
        hf.center = text;
        break;
      }
      final tag = text.substring(0, 2);
      var pos = text.length;
      switch (tag) {
        case '&L':
          final nextC = text.indexOf('&C', 2);
          final nextR = text.indexOf('&R', 2);
          if (nextC != -1) pos = nextC;
          if (nextR != -1 && nextR < pos) pos = nextR;
          hf.left = text.substring(2, pos);
          text = text.substring(pos);
          break;
        case '&C':
          final nextL = text.indexOf('&L', 2);
          final nextR = text.indexOf('&R', 2);
          if (nextL != -1) pos = nextL;
          if (nextR != -1 && nextR < pos) pos = nextR;
          hf.center = text.substring(2, pos);
          text = text.substring(pos);
          break;
        case '&R':
          final nextL = text.indexOf('&L', 2);
          final nextC = text.indexOf('&C', 2);
          if (nextL != -1) pos = nextL;
          if (nextC != -1 && nextC < pos) pos = nextC;
          hf.right = text.substring(2, pos);
          text = text.substring(pos);
          break;
        default:
          hf.center = text;
          text = '';
          break;
      }
    }
    return hf;
  }

  String toRawText() {
    final sb = StringBuffer();
    if (left.isNotEmpty) {
      sb.write('&L$left');
    }
    if (center.isNotEmpty) {
      sb.write('&C$center');
    }
    if (right.isNotEmpty) {
      sb.write('&R$right');
    }
    return sb.toString();
  }

  // Formatting code helpers
  static String page() => '&P';
  static String numPages() => '&N';
  static String date() => '&D';
  static String time() => '&T';
  static String file() => '&F';
  static String tab() => '&A';
  static String bold() => '&B';
  static String italic() => '&I';
  static String underline() => '&U';
}

class Header extends HeaderFooter {
  Header({super.left, super.center, super.right});
  factory Header.fromRawText(String raw) {
    final hf = HeaderFooter.fromRawText(raw);
    return Header(left: hf.left, center: hf.center, right: hf.right);
  }
}

class Footer extends HeaderFooter {
  Footer({super.left, super.center, super.right});
  factory Footer.fromRawText(String raw) {
    final hf = HeaderFooter.fromRawText(raw);
    return Footer(left: hf.left, center: hf.center, right: hf.right);
  }
}
