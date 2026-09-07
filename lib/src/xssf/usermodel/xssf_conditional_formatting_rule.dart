// Port of org.apache.poi.xssf.usermodel.XSSFConditionalFormattingRule
library;

import '../../common/xml/dom.dart';
import '../../ss/usermodel/comparison_operator.dart';
import '../../ss/usermodel/condition_type.dart';
import '../../ss/usermodel/conditional_formatting_rule.dart';

class XSSFConditionalFormattingRule implements ConditionalFormattingRule {
  @override
  final int conditionType;
  @override
  final int comparisonOperator;
  @override
  final String? formula1;
  @override
  final String? formula2;

  int priority;
  @override
  final ColorScaleFormatting? colorScaleFormatting;
  @override
  final DataBarFormatting? dataBarFormatting;
  @override
  final IconMultiStateFormatting? iconSetFormatting;

  XSSFConditionalFormattingRule({
    required this.conditionType,
    this.comparisonOperator = ComparisonOperator.noComparison,
    this.formula1,
    this.formula2,
    this.priority = 1,
    this.colorScaleFormatting,
    this.dataBarFormatting,
    this.iconSetFormatting,
  });

  factory XSSFConditionalFormattingRule.fromXml(XmlElement el) {
    final typeStr = el.getAttribute('type') ?? 'cellIs';
    final opStr = el.getAttribute('operator');
    final priority = int.tryParse(el.getAttribute('priority') ?? '1') ?? 1;

    final formulas = <String>[];
    for (final f in el.childrenNamed('formula')) {
      formulas.add(f.text);
    }

    final condType = _parseConditionType(typeStr);
    final compOp = _parseComparisonOperator(opStr);

    ColorScaleFormatting? csFormatting;
    final csEl = el.firstChild('colorScale');
    if (csEl != null) {
      final types = <String>[];
      final vals = <String?>[];
      for (final cfvo in csEl.childrenNamed('cfvo')) {
        types.add(cfvo.getAttribute('type') ?? 'min');
        vals.add(cfvo.getAttribute('val'));
      }
      final colors = <String>[];
      for (final col in csEl.childrenNamed('color')) {
        colors.add(col.getAttribute('rgb') ?? 'FFFFFFFF');
      }
      csFormatting = ColorScaleFormatting(colors: colors, types: types, values: vals);
    }

    DataBarFormatting? dbFormatting;
    final dbEl = el.firstChild('dataBar');
    if (dbEl != null) {
      final cfvos = dbEl.childrenNamed('cfvo').toList();
      final minType = cfvos.isNotEmpty ? (cfvos[0].getAttribute('type') ?? 'min') : 'min';
      final minVal = cfvos.isNotEmpty ? cfvos[0].getAttribute('val') : null;
      final maxType = cfvos.length > 1 ? (cfvos[1].getAttribute('type') ?? 'max') : 'max';
      final maxVal = cfvos.length > 1 ? cfvos[1].getAttribute('val') : null;
      final colEl = dbEl.firstChild('color');
      final color = colEl?.getAttribute('rgb') ?? 'FF638EC6';
      dbFormatting = DataBarFormatting(
        color: color,
        minType: minType,
        minValue: minVal,
        maxType: maxType,
        maxValue: maxVal,
      );
    }

    IconMultiStateFormatting? isFormatting;
    final isEl = el.firstChild('iconSet');
    if (isEl != null) {
      final iconSetName = isEl.getAttribute('iconSet') ?? '3TrafficLights1';
      final types = <String>[];
      final vals = <String?>[];
      for (final cfvo in isEl.childrenNamed('cfvo')) {
        types.add(cfvo.getAttribute('type') ?? 'percent');
        vals.add(cfvo.getAttribute('val'));
      }
      isFormatting = IconMultiStateFormatting(iconSet: iconSetName, types: types, values: vals);
    }

    return XSSFConditionalFormattingRule(
      conditionType: condType,
      comparisonOperator: compOp,
      formula1: formulas.isNotEmpty ? formulas[0] : null,
      formula2: formulas.length > 1 ? formulas[1] : null,
      priority: priority,
      colorScaleFormatting: csFormatting,
      dataBarFormatting: dbFormatting,
      iconSetFormatting: isFormatting,
    );
  }

  XmlElement toXmlNode() {
    final attrs = <XmlAttribute>[
      XmlAttribute('type', _conditionTypeToString(conditionType)),
      XmlAttribute('priority', '$priority'),
    ];

    if (conditionType == ConditionType.cellValueIs) {
      final opStr = _comparisonOperatorToString(comparisonOperator);
      if (opStr != null) {
        attrs.add(XmlAttribute('operator', opStr));
      }
    }

    final children = <XmlNode>[];

    if (formula1 != null) {
      children.add(XmlElement('formula', null, [XmlText(formula1!)]));
    }
    if (formula2 != null) {
      children.add(XmlElement('formula', null, [XmlText(formula2!)]));
    }

    if (colorScaleFormatting != null) {
      final cs = XmlElement('colorScale');
      for (var i = 0; i < colorScaleFormatting!.types.length; i++) {
        final cfvoAttrs = <XmlAttribute>[
          XmlAttribute('type', colorScaleFormatting!.types[i]),
        ];
        if (colorScaleFormatting!.values[i] != null) {
          cfvoAttrs.add(XmlAttribute('val', colorScaleFormatting!.values[i]!));
        }
        cs.add(XmlElement('cfvo', cfvoAttrs));
      }
      for (final col in colorScaleFormatting!.colors) {
        cs.add(XmlElement('color', [XmlAttribute('rgb', col)]));
      }
      children.add(cs);
    }

    if (dataBarFormatting != null) {
      final db = XmlElement('dataBar');
      final minAttrs = [XmlAttribute('type', dataBarFormatting!.minType)];
      if (dataBarFormatting!.minValue != null) {
        minAttrs.add(XmlAttribute('val', dataBarFormatting!.minValue!));
      }
      db.add(XmlElement('cfvo', minAttrs));

      final maxAttrs = [XmlAttribute('type', dataBarFormatting!.maxType)];
      if (dataBarFormatting!.maxValue != null) {
        maxAttrs.add(XmlAttribute('val', dataBarFormatting!.maxValue!));
      }
      db.add(XmlElement('cfvo', maxAttrs));

      db.add(XmlElement('color', [XmlAttribute('rgb', dataBarFormatting!.color)]));
      children.add(db);
    }

    if (iconSetFormatting != null) {
      final isNode = XmlElement('iconSet', [
        XmlAttribute('iconSet', iconSetFormatting!.iconSet),
      ]);
      for (var i = 0; i < iconSetFormatting!.types.length; i++) {
        final cfvoAttrs = <XmlAttribute>[
          XmlAttribute('type', iconSetFormatting!.types[i]),
        ];
        if (iconSetFormatting!.values[i] != null) {
          cfvoAttrs.add(XmlAttribute('val', iconSetFormatting!.values[i]!));
        }
        isNode.add(XmlElement('cfvo', cfvoAttrs));
      }
      children.add(isNode);
    }

    return XmlElement('cfRule', attrs, children);
  }

  static int _parseConditionType(String s) {
    switch (s.toLowerCase()) {
      case 'cellis':
        return ConditionType.cellValueIs;
      case 'expression':
        return ConditionType.formula;
      case 'colorscale':
        return ConditionType.colorScale;
      case 'databar':
        return ConditionType.dataBar;
      case 'iconset':
        return ConditionType.iconSet;
      default:
        return ConditionType.cellValueIs;
    }
  }

  static String _conditionTypeToString(int type) {
    switch (type) {
      case ConditionType.cellValueIs:
        return 'cellIs';
      case ConditionType.formula:
        return 'expression';
      case ConditionType.colorScale:
        return 'colorScale';
      case ConditionType.dataBar:
        return 'dataBar';
      case ConditionType.iconSet:
        return 'iconSet';
      default:
        return 'cellIs';
    }
  }

  static int _parseComparisonOperator(String? s) {
    if (s == null) return ComparisonOperator.noComparison;
    switch (s.toLowerCase()) {
      case 'between':
        return ComparisonOperator.between;
      case 'notbetween':
        return ComparisonOperator.notBetween;
      case 'equal':
        return ComparisonOperator.equal;
      case 'notequal':
        return ComparisonOperator.notEqual;
      case 'greaterthan':
        return ComparisonOperator.greaterThan;
      case 'lessthan':
        return ComparisonOperator.lessThan;
      case 'greaterthanorequal':
        return ComparisonOperator.greaterOrEqual;
      case 'lessthanorequal':
        return ComparisonOperator.lessOrEqual;
      default:
        return ComparisonOperator.noComparison;
    }
  }

  static String? _comparisonOperatorToString(int op) {
    switch (op) {
      case ComparisonOperator.between:
        return 'between';
      case ComparisonOperator.notBetween:
        return 'notBetween';
      case ComparisonOperator.equal:
        return 'equal';
      case ComparisonOperator.notEqual:
        return 'notEqual';
      case ComparisonOperator.greaterThan:
        return 'greaterThan';
      case ComparisonOperator.lessThan:
        return 'lessThan';
      case ComparisonOperator.greaterOrEqual:
        return 'greaterThanOrEqual';
      case ComparisonOperator.lessOrEqual:
        return 'lessThanOrEqual';
      default:
        return null;
    }
  }
}
