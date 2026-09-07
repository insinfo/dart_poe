// Port of org.apache.poi.xssf.usermodel.XSSFDataValidation
library;

import '../../common/xml/dom.dart';
import '../../ss/usermodel/data_validation.dart';
import '../../ss/usermodel/data_validation_constraint.dart';
import '../../ss/util/cell_range_address.dart';
import 'xssf_data_validation_constraint.dart';

class XSSFDataValidation implements DataValidation {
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

  XSSFDataValidation(
    CellRangeAddressList regions,
    DataValidationConstraint constraint,
  )   : _regions = regions,
        _constraint = constraint;

  factory XSSFDataValidation.fromXml(XmlElement el) {
    final sqref = el.getAttribute('sqref') ?? '';
    final regions = CellRangeAddressList.fromSqref(sqref);

    final typeStr = el.getAttribute('type') ?? 'none';
    final valType = _parseValidationType(typeStr);

    final opStr = el.getAttribute('operator');
    final opType = _parseOperatorType(opStr);

    final f1 = el.firstChild('formula1')?.text;
    final f2 = el.firstChild('formula2')?.text;

    final constraint = XSSFDataValidationConstraint(valType, opType, f1, f2);

    final dv = XSSFDataValidation(regions, constraint);

    final errStyleStr = el.getAttribute('errorStyle');
    if (errStyleStr != null) {
      dv.errorStyle = _parseErrorStyle(errStyleStr);
    }

    final allowBlank = el.getAttribute('allowBlank');
    if (allowBlank != null) {
      dv.emptyCellAllowed = allowBlank == '1' || allowBlank.toLowerCase() == 'true';
    }

    final showDropDown = el.getAttribute('showDropDown');
    if (showDropDown != null) {
      dv.suppressDropDownArrow = showDropDown == '1' || showDropDown.toLowerCase() == 'true';
    }

    final showPrompt = el.getAttribute('showInputMessage');
    if (showPrompt != null) {
      dv.showPromptBox = showPrompt == '1' || showPrompt.toLowerCase() == 'true';
    }

    final showError = el.getAttribute('showErrorMessage');
    if (showError != null) {
      dv.showErrorBox = showError == '1' || showError.toLowerCase() == 'true';
    }

    dv._promptBoxTitle = el.getAttribute('promptTitle');
    dv._promptBoxText = el.getAttribute('prompt');
    dv._errorBoxTitle = el.getAttribute('errorTitle');
    dv._errorBoxText = el.getAttribute('error');

    return dv;
  }

  XmlElement toXmlNode() {
    final attrs = <XmlAttribute>[];

    final typeStr = _validationTypeToString(_constraint.validationType);
    if (typeStr != null) {
      attrs.add(XmlAttribute('type', typeStr));
    }

    if (_errorStyle != ErrorStyle.stop) {
      attrs.add(XmlAttribute('errorStyle', _errorStyleToString(_errorStyle)));
    }

    final opStr = _operatorTypeToString(_constraint.operator);
    if (opStr != null && _constraint.validationType != ValidationType.list && _constraint.validationType != ValidationType.formula) {
      attrs.add(XmlAttribute('operator', opStr));
    }

    if (_emptyCellAllowed) {
      attrs.add(XmlAttribute('allowBlank', '1'));
    }

    if (_suppressDropDownArrow) {
      attrs.add(XmlAttribute('showDropDown', '1'));
    }

    if (_showPromptBox) {
      attrs.add(XmlAttribute('showInputMessage', '1'));
    }

    if (_showErrorBox) {
      attrs.add(XmlAttribute('showErrorMessage', '1'));
    }

    if (_promptBoxTitle != null && _promptBoxTitle!.isNotEmpty) {
      attrs.add(XmlAttribute('promptTitle', _promptBoxTitle!));
    }
    if (_promptBoxText != null && _promptBoxText!.isNotEmpty) {
      attrs.add(XmlAttribute('prompt', _promptBoxText!));
    }
    if (_errorBoxTitle != null && _errorBoxTitle!.isNotEmpty) {
      attrs.add(XmlAttribute('errorTitle', _errorBoxTitle!));
    }
    if (_errorBoxText != null && _errorBoxText!.isNotEmpty) {
      attrs.add(XmlAttribute('error', _errorBoxText!));
    }

    attrs.add(XmlAttribute('sqref', _regions.sqref));

    final children = <XmlNode>[];
    if (_constraint.formula1 != null) {
      children.add(XmlElement('formula1', null, [XmlText(_constraint.formula1!)]));
    }
    if (_constraint.formula2 != null) {
      children.add(XmlElement('formula2', null, [XmlText(_constraint.formula2!)]));
    }

    return XmlElement('dataValidation', attrs, children);
  }


  static int _parseValidationType(String s) {
    switch (s.toLowerCase()) {
      case 'whole':
        return ValidationType.integer;
      case 'decimal':
        return ValidationType.decimal;
      case 'list':
        return ValidationType.list;
      case 'date':
        return ValidationType.date;
      case 'time':
        return ValidationType.time;
      case 'textlength':
        return ValidationType.textLength;
      case 'custom':
        return ValidationType.formula;
      default:
        return ValidationType.any;
    }
  }

  static String? _validationTypeToString(int t) {
    switch (t) {
      case ValidationType.integer:
        return 'whole';
      case ValidationType.decimal:
        return 'decimal';
      case ValidationType.list:
        return 'list';
      case ValidationType.date:
        return 'date';
      case ValidationType.time:
        return 'time';
      case ValidationType.textLength:
        return 'textLength';
      case ValidationType.formula:
        return 'custom';
      default:
        return null;
    }
  }

  static int _parseOperatorType(String? s) {
    if (s == null) return OperatorType.ignored;
    switch (s.toLowerCase()) {
      case 'between':
        return OperatorType.between;
      case 'notbetween':
        return OperatorType.notBetween;
      case 'equal':
        return OperatorType.equal;
      case 'notequal':
        return OperatorType.notEqual;
      case 'greaterthan':
        return OperatorType.greaterThan;
      case 'lessthan':
        return OperatorType.lessThan;
      case 'greaterthanorequal':
        return OperatorType.greaterOrEqual;
      case 'lessthanorequal':
        return OperatorType.lessOrEqual;
      default:
        return OperatorType.ignored;
    }
  }

  static String? _operatorTypeToString(int op) {
    switch (op) {
      case OperatorType.between:
        return 'between';
      case OperatorType.notBetween:
        return 'notBetween';
      case OperatorType.equal:
        return 'equal';
      case OperatorType.notEqual:
        return 'notEqual';
      case OperatorType.greaterThan:
        return 'greaterThan';
      case OperatorType.lessThan:
        return 'lessThan';
      case OperatorType.greaterOrEqual:
        return 'greaterThanOrEqual';
      case OperatorType.lessOrEqual:
        return 'lessThanOrEqual';
      default:
        return null;
    }
  }

  static int _parseErrorStyle(String s) {
    switch (s.toLowerCase()) {
      case 'warning':
        return ErrorStyle.warning;
      case 'information':
        return ErrorStyle.info;
      default:
        return ErrorStyle.stop;
    }
  }

  static String _errorStyleToString(int es) {
    switch (es) {
      case ErrorStyle.warning:
        return 'warning';
      case ErrorStyle.info:
        return 'information';
      default:
        return 'stop';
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
