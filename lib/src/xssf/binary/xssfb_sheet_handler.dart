// Port of org.apache.poi.xssf.binary.XSSFBSheetHandler
library;

import 'dart:typed_data';
import '../../common/io/little_endian.dart';
import '../../common/io/little_endian_input.dart';
import '../../hssf/record/cell_records.dart' show decodeRk;
import '../../ss/util/cell_reference.dart';
import 'xssfb_parser.dart';
import 'xssfb_record_type.dart';
import 'xssfb_shared_strings_table.dart';
import 'xssfb_utils.dart';

/// Callback para receber eventos de conteúdo de linhas e células durante o parse de uma planilha XLSB.
abstract class XSSFBSheetContentsHandler {
  void startRow(int rowNum);
  void endRow(int rowNum);
  void cell(String cellRef, dynamic value, {int? styleIndex, String? formula});
}

/// Manipulador e parser de registros de uma planilha binária (.bin) do Excel.
class XSSFBSheetHandler extends XSSFBParser {
  final XSSFBSharedStringsTable? stringsTable;
  final XSSFBSheetContentsHandler handler;

  int _currentRow = -1;
  int _lastStartedRow = -1;

  XSSFBSheetHandler(
    LittleEndianInput input, {
    this.stringsTable,
    required this.handler,
  }) : super(input);

  factory XSSFBSheetHandler.fromBytes(
    Uint8List bytes, {
    XSSFBSharedStringsTable? stringsTable,
    required XSSFBSheetContentsHandler handler,
  }) {
    return XSSFBSheetHandler(
      LittleEndianByteArrayInputStream(bytes),
      stringsTable: stringsTable,
      handler: handler,
    );
  }

  @override
  void handleRecord(int recordType, Uint8List data) {
    final type = XSSFBRecordType.lookup(recordType);

    switch (type) {
      case XSSFBRecordType.brtRowHdr:
        if (data.length >= 4) {
          final rw = LittleEndian.getInt(data, 0);
          if (_lastStartedRow != -1) {
            handler.endRow(_lastStartedRow);
          }
          _currentRow = rw;
          _lastStartedRow = rw;
          handler.startRow(_currentRow);
        }

      case XSSFBRecordType.brtCellBlank:
        if (data.length >= 8) {
          final col = LittleEndian.getInt(data, 0);
          final styleIdx = XSSFBUtils.get24BitInt(data, 4);
          final cellRef = _formatCellRef(_currentRow, col);
          handler.cell(cellRef, null, styleIndex: styleIdx);
        }

      case XSSFBRecordType.brtCellRk:
        if (data.length >= 12) {
          final col = LittleEndian.getInt(data, 0);
          final styleIdx = XSSFBUtils.get24BitInt(data, 4);
          final rkRaw = LittleEndian.getInt(data, 8);
          final val = decodeRk(rkRaw);
          final cellRef = _formatCellRef(_currentRow, col);
          handler.cell(cellRef, val, styleIndex: styleIdx);
        }

      case XSSFBRecordType.brtCellReal:
        if (data.length >= 16) {
          final col = LittleEndian.getInt(data, 0);
          final styleIdx = XSSFBUtils.get24BitInt(data, 4);
          final val = ByteData.sublistView(data, 8, 16).getFloat64(0, Endian.little);
          final cellRef = _formatCellRef(_currentRow, col);
          handler.cell(cellRef, val, styleIndex: styleIdx);
        }

      case XSSFBRecordType.brtCellBool:
      case XSSFBRecordType.brtFmlaBool:
        if (data.length >= 9) {
          final col = LittleEndian.getInt(data, 0);
          final styleIdx = XSSFBUtils.get24BitInt(data, 4);
          final val = data[8] == 1;
          final cellRef = _formatCellRef(_currentRow, col);
          handler.cell(cellRef, val, styleIndex: styleIdx);
        }

      case XSSFBRecordType.brtCellSt:
        if (data.length >= 8) {
          final col = LittleEndian.getInt(data, 0);
          final styleIdx = XSSFBUtils.get24BitInt(data, 4);
          final sb = StringBuffer();
          XSSFBUtils.readXLWideString(data, 8, sb);
          final cellRef = _formatCellRef(_currentRow, col);
          handler.cell(cellRef, sb.toString(), styleIndex: styleIdx);
        }

      case XSSFBRecordType.brtCellIsst:
        if (data.length >= 12) {
          final col = LittleEndian.getInt(data, 0);
          final styleIdx = XSSFBUtils.get24BitInt(data, 4);
          final sstIdx = LittleEndian.getInt(data, 8);
          final val = stringsTable?.getItemAt(sstIdx) ?? '';
          final cellRef = _formatCellRef(_currentRow, col);
          handler.cell(cellRef, val, styleIndex: styleIdx);
        }

      case XSSFBRecordType.brtFmlaString:
        if (data.length >= 8) {
          final col = LittleEndian.getInt(data, 0);
          final styleIdx = XSSFBUtils.get24BitInt(data, 4);
          final sb = StringBuffer();
          XSSFBUtils.readXLWideString(data, 8, sb);
          final cellRef = _formatCellRef(_currentRow, col);
          handler.cell(cellRef, sb.toString(), styleIndex: styleIdx);
        }

      case XSSFBRecordType.brtFmlaNum:
        if (data.length >= 16) {
          final col = LittleEndian.getInt(data, 0);
          final styleIdx = XSSFBUtils.get24BitInt(data, 4);
          final val = ByteData.sublistView(data, 8, 16).getFloat64(0, Endian.little);
          final cellRef = _formatCellRef(_currentRow, col);
          handler.cell(cellRef, val, styleIndex: styleIdx);
        }

      case XSSFBRecordType.brtCellError:
      case XSSFBRecordType.brtFmlaError:
        if (data.length >= 9) {
          final col = LittleEndian.getInt(data, 0);
          final styleIdx = XSSFBUtils.get24BitInt(data, 4);
          final errCode = data[8];
          final cellRef = _formatCellRef(_currentRow, col);
          handler.cell(cellRef, '#ERR($errCode)', styleIndex: styleIdx);
        }

      case XSSFBRecordType.brtEndSheetData:
        if (_lastStartedRow != -1) {
          handler.endRow(_lastStartedRow);
          _lastStartedRow = -1;
        }

      default:
        break;
    }
  }

  String _formatCellRef(int row, int col) {
    return '${CellReference.convertNumToColString(col)}${row + 1}';
  }
}
