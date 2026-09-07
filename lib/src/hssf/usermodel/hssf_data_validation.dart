// Port of org.apache.poi.hssf.usermodel.HSSFDataValidation
library;

import 'dart:typed_data';

import '../../common/io/little_endian_input.dart';
import '../../common/io/little_endian_output.dart';
import '../../ss/formula/ast.dart';
import '../../ss/formula/parser.dart';
import '../../ss/usermodel/data_validation.dart';
import '../../ss/usermodel/data_validation_constraint.dart';
import '../../ss/util/cell_range_address.dart';
import '../record/dv_record.dart';
import '../record/formula/ptg.dart';
import '../record/formula/ptg_codec.dart';
import 'hssf_data_validation_constraint.dart';

class HSSFDataValidation implements DataValidation {
  final CellRangeAddressList _regions;
  final DataValidationConstraint _constraint;

  int _errorStyle = ErrorStyle.stop;
  bool _emptyCellAllowed = true;
  bool _suppressDropDownArrow = false;
  bool _showPromptBox = true;
  bool _showErrorBox = true;
  String? _promptBoxTitle;
  String? _promptBoxText;
  String? _errorBoxTitle;
  String? _errorBoxText;

  HSSFDataValidation(
    CellRangeAddressList regions,
    DataValidationConstraint constraint,
  )   : _regions = regions,
        _constraint = constraint;

  factory HSSFDataValidation.fromRecord(DVRecord record) {
    DataValidationConstraint constraint;
    if (record.isExplicitList && record.formula1Tokens.isNotEmpty) {
      try {
        final in_ = LittleEndianByteArrayInputStream(record.formula1Tokens);
        final sid = in_.readUByte();
        if (sid == StringPtg.sid) {
          final ptg = StringPtg.read(in_);
          final values = ptg.value.split('\x00');
          constraint = HSSFDataValidationConstraint.fromExplicitList(values);
        } else {
          constraint = HSSFDataValidationConstraint(record.dataType, record.conditionOperator);
        }
      } catch (_) {
        constraint = HSSFDataValidationConstraint(record.dataType, record.conditionOperator);
      }
    } else {
      final f1 = _decodeFormula(record.formula1Tokens);
      final f2 = _decodeFormula(record.formula2Tokens);
      constraint = HSSFDataValidationConstraint(record.dataType, record.conditionOperator, f1, f2);
    }

    final dv = HSSFDataValidation(record.regions, constraint);
    dv.errorStyle = record.errorStyle;
    dv.emptyCellAllowed = record.emptyCellAllowed;
    dv.suppressDropDownArrow = record.suppressDropDownArrow;
    dv.showPromptBox = record.showPromptBox;
    dv.showErrorBox = record.showErrorBox;
    dv._promptBoxTitle = record.promptTitle;
    dv._promptBoxText = record.promptText;
    dv._errorBoxTitle = record.errorTitle;
    dv._errorBoxText = record.errorText;
    return dv;
  }

  DVRecord createDVRecord() {
    final isExplicit = _constraint.validationType == ValidationType.list &&
        _constraint.explicitListValues != null &&
        _constraint.explicitListValues!.isNotEmpty;

    var flags = (_constraint.validationType & 0x0F) |
        ((_errorStyle & 0x07) << 4) |
        (isExplicit ? 0x80 : 0) |
        (_emptyCellAllowed ? 0x100 : 0) |
        (_suppressDropDownArrow ? 0x200 : 0) |
        (_showPromptBox ? 0x40000 : 0) |
        (_showErrorBox ? 0x80000 : 0) |
        ((_constraint.operator & 0x07) << 20);

    Uint8List f1Tokens;
    if (isExplicit) {
      final ptg = StringPtg(_constraint.explicitListValues!.join('\x00'));
      final buf = Uint8List(ptg.size);
      final out = LittleEndianByteArrayOutputStream(buf);
      ptg.write(out);
      f1Tokens = buf;
    } else if (_constraint.formula1 != null && _constraint.formula1!.isNotEmpty) {
      f1Tokens = _encodeFormula(_constraint.formula1!);
    } else {
      f1Tokens = Uint8List(0);
    }

    Uint8List f2Tokens;
    if (_constraint.formula2 != null && _constraint.formula2!.isNotEmpty) {
      f2Tokens = _encodeFormula(_constraint.formula2!);
    } else {
      f2Tokens = Uint8List(0);
    }

    return DVRecord(
      optionFlags: flags,
      promptTitle: _promptBoxTitle,
      errorTitle: _errorBoxTitle,
      promptText: _promptBoxText,
      errorText: _errorBoxText,
      formula1Tokens: f1Tokens,
      formula2Tokens: f2Tokens,
      regions: _regions,
    );
  }

  static Uint8List _encodeFormula(String f) {
    var formula = f.trim();
    if (formula.startsWith('=')) {
      formula = formula.substring(1).trim();
    }
    try {
      final expr = parseFormula(formula);
      return encodeFormulaToPtgBytes(expr);
    } catch (_) {
      return Uint8List(0);
    }
  }

  static String? _decodeFormula(Uint8List bytes) {
    if (bytes.isEmpty) return null;
    try {
      final expr = decodePtgBytesToFormula(bytes);
      return exprToFormula(expr);
    } catch (_) {
      return null;
    }
  }

  @override
  DataValidationConstraint get validationConstraint => _constraint;

  @override
  int get errorStyle => _errorStyle;

  @override
  set errorStyle(int errorStyle) => _errorStyle = errorStyle;

  @override
  bool get emptyCellAllowed => _emptyCellAllowed;

  @override
  set emptyCellAllowed(bool allowed) => _emptyCellAllowed = allowed;

  @override
  bool get suppressDropDownArrow => _suppressDropDownArrow;

  @override
  set suppressDropDownArrow(bool suppress) => _suppressDropDownArrow = suppress;

  @override
  bool get showPromptBox => _showPromptBox;

  @override
  set showPromptBox(bool show) => _showPromptBox = show;

  @override
  bool get showErrorBox => _showErrorBox;

  @override
  set showErrorBox(bool show) => _showErrorBox = show;

  @override
  String? get promptBoxTitle => _promptBoxTitle;

  @override
  String? get promptBoxText => _promptBoxText;

  @override
  void createPromptBox(String title, String text) {
    _promptBoxTitle = title;
    _promptBoxText = text;
    _showPromptBox = true;
  }

  @override
  String? get errorBoxTitle => _errorBoxTitle;

  @override
  String? get errorBoxText => _errorBoxText;

  @override
  void createErrorBox(String title, String text) {
    _errorBoxTitle = title;
    _errorBoxText = text;
    _showErrorBox = true;
  }

  @override
  CellRangeAddressList get regions => _regions;
}
