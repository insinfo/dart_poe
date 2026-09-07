// Port of org.apache.poi.extractor.POITextExtractor and specific extractors
library;

import '../hdgf/hdgf_diagram.dart';
import '../hmef/hmef_message.dart';
import '../hpbf/hpbf_document.dart';
import '../hslf/hslf_slide_show.dart';
import '../hsmf/mapi_message.dart';
import '../hwpf/hwpf_document.dart';
import '../ss/usermodel/cell.dart';
import '../ss/usermodel/cell_type.dart';
import '../ss/usermodel/workbook.dart';
import '../xdgf/xml_visio_document.dart';
import '../xslf/usermodel/xml_slide_show.dart';
import '../xwpf/usermodel/xwpf_document.dart';

/// Common abstract base class for all POI text and metadata extractors.
abstract class POITextExtractor {
  /// Retrieves all text from the document.
  String getText();

  /// Retrieves document metadata properties (e.g. Title, Author, Creation Date).
  Map<String, dynamic> getMetadata() => const {};

  /// Retrieves metadata formatted as human-readable text.
  String getMetadataText() {
    final meta = getMetadata();
    if (meta.isEmpty) return '';
    final sb = StringBuffer();
    for (final e in meta.entries) {
      sb.writeln('${e.key}: ${e.value}');
    }
    return sb.toString();
  }

  @override
  String toString() => getText();
}

/// Extractor for Excel workbooks (both XLSX and XLS).
class ExcelExtractor extends POITextExtractor {
  final Workbook workbook;
  bool includeSheetNames = true;
  bool includeFormulas = false;

  ExcelExtractor(this.workbook);

  @override
  String getText() {
    final sb = StringBuffer();
    for (var i = 0; i < workbook.numberOfSheets; i++) {
      final sheet = workbook.getSheetAt(i);
      if (includeSheetNames) {
        sb.writeln('=== ${sheet.sheetName} ===');
      }

      for (var r = sheet.firstRowNum; r <= sheet.lastRowNum; r++) {
        final row = sheet.getRow(r);
        if (row == null) continue;

        final cellTexts = <String>[];
        for (var c = row.firstCellNum; c < row.lastCellNum; c++) {
          final cell = row.getCell(c);
          if (cell == null) {
            cellTexts.add('');
          } else {
            cellTexts.add(_formatCell(cell));
          }
        }
        sb.writeln(cellTexts.join('\t'));
      }
      sb.writeln();
    }
    return sb.toString().trim();
  }

  String _formatCell(Cell cell) {
    if (includeFormulas && cell.cellType == CellType.formula) {
      return '=${cell.cellFormula ?? ''}';
    }
    switch (cell.cellType) {
      case CellType.numeric:
        final val = cell.numericCellValue;
        if (val == val.roundToDouble()) {
          return val.toInt().toString();
        }
        return val.toString();
      case CellType.string:
        return cell.stringCellValue;
      case CellType.boolean:
        return cell.booleanCellValue.toString();
      case CellType.formula:
        try {
          return cell.stringCellValue;
        } catch (_) {
          try {
            return cell.numericCellValue.toString();
          } catch (_) {
            return cell.cellFormula ?? '';
          }
        }
      case CellType.blank:
      case CellType.error:
        return '';
    }
  }
}

/// Extractor for Word documents (both DOCX and DOC).
class WordExtractor extends POITextExtractor {
  final XWPFDocument? docx;
  final HWPFDocument? doc;

  WordExtractor.fromDocx(this.docx) : doc = null;
  WordExtractor.fromDoc(this.doc) : docx = null;

  @override
  String getText() {
    if (docx != null) {
      final sb = StringBuffer();
      for (final p in docx!.paragraphs) {
        sb.writeln(p.text);
      }
      for (final tbl in docx!.tables) {
        for (final row in tbl.rows) {
          final cells = row.tableCells.map((c) => c.text.trim()).join('\t');
          sb.writeln(cells);
        }
        sb.writeln();
      }
      return sb.toString().trim();
    } else if (doc != null) {
      return doc!.text.trim();
    }
    return '';
  }
}

/// Extractor for PowerPoint presentations (both PPTX and PPT).
class PowerPointExtractor extends POITextExtractor {
  final XMLSlideShow? pptx;
  final HSLFSlideShow? ppt;

  PowerPointExtractor.fromPptx(this.pptx) : ppt = null;
  PowerPointExtractor.fromPpt(this.ppt) : pptx = null;

  @override
  String getText() {
    final sb = StringBuffer();
    if (pptx != null) {
      for (var i = 0; i < pptx!.slides.length; i++) {
        final slide = pptx!.slides[i];
        sb.writeln('--- Slide ${i + 1} ---');
        for (final shape in slide.shapes) {
          final text = shape.text;
          if (text.isNotEmpty) {
            sb.writeln(text);
          }
        }
        sb.writeln();
      }
    } else if (ppt != null) {
      for (var i = 0; i < ppt!.slides.length; i++) {
        final slide = ppt!.slides[i];
        sb.writeln('--- Slide ${i + 1} ---');
        for (final text in slide.textRuns) {
          if (text.isNotEmpty) {
            sb.writeln(text);
          }
        }
        sb.writeln();
      }
    }
    return sb.toString().trim();
  }
}

/// Extractor for Outlook messages (.msg).
class OutlookExtractor extends POITextExtractor {
  final MAPIMessage msg;

  OutlookExtractor(this.msg);

  @override
  String getText() {
    final sb = StringBuffer();
    if (msg.subject != null) sb.writeln('Subject: ${msg.subject}');
    if (msg.senderName != null) sb.writeln('From: ${msg.senderName}');
    if (msg.displayTo != null) sb.writeln('To: ${msg.displayTo}');
    if (msg.displayCc != null) sb.writeln('CC: ${msg.displayCc}');
    sb.writeln();

    final body = msg.textBody ?? msg.htmlBody;
    if (body != null) {
      sb.writeln(body);
    }

    if (msg.attachments.isNotEmpty) {
      sb.writeln('\nAttachments:');
      for (final a in msg.attachments) {
        sb.writeln(' - ${a.filename}');
      }
    }
    return sb.toString().trim();
  }

  @override
  Map<String, dynamic> getMetadata() => {
        if (msg.subject != null) 'Subject': msg.subject,
        if (msg.senderName != null) 'From': msg.senderName,
        if (msg.displayTo != null) 'To': msg.displayTo,
      };
}

/// Extractor for Visio diagrams (VSDX and VSD).
class VisioExtractor extends POITextExtractor {
  final XmlVisioDocument? vsdx;
  final HDGFDiagram? vsd;

  VisioExtractor.fromVsdx(this.vsdx) : vsd = null;
  VisioExtractor.fromVsd(this.vsd) : vsdx = null;

  @override
  String getText() {
    final sb = StringBuffer();
    if (vsdx != null) {
      for (final p in vsdx!.pages) {
        sb.writeln('=== Page: ${p.name} ===');
        for (final s in p.shapes) {
          if (s.text.isNotEmpty) sb.writeln(s.text);
        }
        sb.writeln();
      }
    } else if (vsd != null) {
      for (final p in vsd!.pages) {
        sb.writeln('=== Page: ${p.name} ===');
      }
    }
    return sb.toString().trim();
  }
}

/// Extractor for Publisher documents (.pub).
class PublisherExtractor extends POITextExtractor {
  final HPBFDocument doc;

  PublisherExtractor(this.doc);

  @override
  String getText() {
    final sb = StringBuffer();
    for (final sec in doc.textSections) {
      sb.writeln(sec.text);
    }
    return sb.toString().trim();
  }
}

/// Extractor for Outlook TNEF messages (`winmail.dat`).
class HMEFExtractor extends POITextExtractor {
  final HMEFMessage msg;

  HMEFExtractor(this.msg);

  @override
  String getText() {
    final sb = StringBuffer();
    if (msg.subject != null) sb.writeln('Subject: ${msg.subject}');
    sb.writeln();

    final body = msg.bodyText ?? msg.bodyRtf;
    if (body != null) {
      sb.writeln(body);
    }

    if (msg.attachments.isNotEmpty) {
      sb.writeln('\nAttachments:');
      for (final a in msg.attachments) {
        sb.writeln(' - ${a.filename ?? 'Attachment'}');
      }
    }
    return sb.toString().trim();
  }
}
