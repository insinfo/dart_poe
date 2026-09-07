// Port of org.apache.poi.extractor.ExtractorFactory
library;

import 'dart:typed_data';

import '../common/io/little_endian.dart';
import '../common/zip/zip_archive.dart';
import '../hdgf/hdgf_diagram.dart';
import '../hmef/hmef_message.dart';
import '../hpbf/hpbf_document.dart';
import '../hslf/hslf_slide_show.dart';
import '../hsmf/mapi_message.dart';
import '../hssf/usermodel/hssf_workbook.dart';
import '../hwpf/hwpf_document.dart';
import '../poifs/crypt/decryptor.dart';
import '../poifs/crypt/encryption_info.dart';
import '../poifs/filesystem/file_magic.dart';
import '../poifs/filesystem/poifs_file_system.dart';
import '../xdgf/xml_visio_document.dart';
import '../xslf/usermodel/xml_slide_show.dart';
import '../xssf/usermodel/xssf_workbook.dart';
import '../xwpf/usermodel/xwpf_document.dart';
import 'poi_text_extractor.dart';

/// Central factory for creating the appropriate [POITextExtractor]
/// for any given Microsoft Office or Outlook file bytes.
class ExtractorFactory {
  ExtractorFactory._();

  /// Automatically inspects [bytes] and returns the appropriate text extractor.
  ///
  /// Supports:
  /// - Excel: XLSX (`.xlsx`), XLS (`.xls`), XLSB (`.xlsb`)
  /// - Word: DOCX (`.docx`), DOC (`.doc`)
  /// - PowerPoint: PPTX (`.pptx`), PPT (`.ppt`)
  /// - Outlook: MSG (`.msg`), TNEF (`winmail.dat`)
  /// - Visio: VSDX (`.vsdx`), VSD (`.vsd`)
  /// - Publisher: PUB (`.pub`)
  /// - Encrypted Office files (when [password] is provided)
  static POITextExtractor create(Uint8List bytes, {String? password}) {
    if (bytes.isEmpty) {
      throw FormatException('Cannot create extractor for empty file.');
    }

    // Check for HMEF / winmail.dat (0x223E9F78)
    if (bytes.length >= 4 && LittleEndian.getInt(bytes, 0) == HMEFMessage.headerSignature) {
      return HMEFExtractor(HMEFMessage.fromBytes(bytes));
    }

    final magic = FileMagic.valueOf(bytes);

    if (magic == FileMagic.ooxml) {
      return _createFromOOXML(bytes);
    } else if (magic == FileMagic.ole2) {
      return _createFromOLE2(bytes, password: password);
    }

    throw FormatException('Unsupported file format for text extraction ($magic).');
  }

  static POITextExtractor _createFromOOXML(Uint8List bytes) {
    try {
      final archive = ZipArchive.decodeBytes(bytes);
      final names = archive.entryNames.map((e) => e.toLowerCase()).toSet();

      if (names.any((n) => n.contains('word/document.xml'))) {
        return WordExtractor.fromDocx(XWPFDocument.fromBytes(bytes));
      }
      if (names.any((n) => n.contains('ppt/presentation.xml'))) {
        return PowerPointExtractor.fromPptx(XMLSlideShow.fromBytes(bytes));
      }
      if (names.any((n) => n.contains('visio/pages/pages.xml') || n.contains('visio/document.xml'))) {
        return VisioExtractor.fromVsdx(XmlVisioDocument.fromBytes(bytes));
      }

      // Default OOXML is spreadsheet (worksheet.xml or workbook.xml)
      return ExcelExtractor(XSSFWorkbook.fromBytes(bytes));
    } catch (_) {
      // Fallback to XSSFWorkbook
      return ExcelExtractor(XSSFWorkbook.fromBytes(bytes));
    }
  }

  static POITextExtractor _createFromOLE2(Uint8List bytes, {String? password}) {
    final fs = POIFSFileSystem.open(bytes);

    // Check if encrypted
    if (fs.hasEntry('EncryptedPackage')) {
      final encInfo = EncryptionInfo.fromFileSystem(fs);
      final decryptor = Decryptor.getInstance(encInfo);
      final pw = password ?? Decryptor.DEFAULT_PASSWORD;
      if (!decryptor.verifyPassword(pw)) {
        throw FormatException('Invalid password for encrypted OLE2 document.');
      }
      final decrypted = decryptor.getData(fs);
      return create(decrypted, password: password);
    }

    // Identify OLE2 document type
    if (fs.hasEntry('WordDocument')) {
      return WordExtractor.fromDoc(HWPFDocument.fromBytes(bytes));
    }
    if (fs.hasEntry('PowerPoint Document')) {
      return PowerPointExtractor.fromPpt(HSLFSlideShow.fromBytes(bytes));
    }
    if (fs.hasEntry('VisioDocument')) {
      return VisioExtractor.fromVsd(HDGFDiagram.fromBytes(bytes));
    }
    if (fs.hasEntry('Quill') || fs.hasEntry('Contents')) {
      return PublisherExtractor(HPBFDocument.fromBytes(bytes));
    }

    // Check if Outlook MSG
    for (final child in fs.root.children) {
      if (child.name.startsWith('__substg1.0_')) {
        return OutlookExtractor(MAPIMessage.fromBytes(bytes));
      }
    }

    // Default OLE2 is Excel XLS (Workbook / Book)
    return ExcelExtractor(HSSFWorkbook.fromBytes(bytes));
  }
}
