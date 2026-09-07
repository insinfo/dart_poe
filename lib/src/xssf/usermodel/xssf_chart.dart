// Port of org.apache.poi.xssf.usermodel.XSSFChart
library;

import '../../common/xml/dom.dart';
import '../../ooxml/opc/package_part.dart';
import '../../ss/usermodel/chart.dart';
import '../../ss/usermodel/client_anchor.dart';
import 'xssf_drawing.dart';
import 'xssf_relation.dart';

class ChartSeries {
  String? title;
  String? titleFormula;
  String? categoryFormula;
  String valuesFormula;

  ChartSeries({
    this.title,
    this.titleFormula,
    this.categoryFormula,
    required this.valuesFormula,
  });
}

class XSSFChart implements Chart {
  final XSSFDrawing drawing;
  final PackagePart part;
  final String relId;
  final int chartId;
  ClientAnchor anchor;

  @override
  ChartType chartType;
  @override
  String? title;

  final List<ChartSeries> series = [];

  XSSFChart({
    required this.drawing,
    required this.part,
    required this.relId,
    required this.chartId,
    required this.anchor,
    this.chartType = ChartType.column,
    this.title,
  });

  ChartSeries addSeries({
    String? title,
    String? titleFormula,
    String? categoryFormula,
    required String valuesFormula,
  }) {
    final s = ChartSeries(
      title: title,
      titleFormula: titleFormula,
      categoryFormula: categoryFormula,
      valuesFormula: valuesFormula,
    );
    series.add(s);
    return s;
  }

  String toXmlString() {
    final root = XmlElement('c:chartSpace', [
      XmlAttribute('xmlns:c', 'http://schemas.openxmlformats.org/drawingml/2006/chart'),
      XmlAttribute('xmlns:a', XSSFRelation.nsDrawingMl),
      XmlAttribute('xmlns:r', XSSFRelation.nsRelationships),
    ]);

    final chartEl = XmlElement('c:chart');
    root.add(chartEl);

    if (title != null && title!.isNotEmpty) {
      chartEl.add(XmlElement('c:title', null, [
        XmlElement('c:tx', null, [
          XmlElement('c:rich', null, [
            XmlElement('a:bodyPr'),
            XmlElement('a:lstStyle'),
            XmlElement('a:p', null, [
              XmlElement('a:r', null, [
                XmlElement('a:t', null, [XmlText(title!)]),
              ]),
            ]),
          ]),
        ]),
        XmlElement('c:layout'),
      ]));
    }

    final plotArea = XmlElement('c:plotArea', null, [XmlElement('c:layout')]);
    chartEl.add(plotArea);

    final catAxId = 1000000 + chartId * 2;
    final valAxId = 1000001 + chartId * 2;

    String chartTag;
    switch (chartType) {
      case ChartType.bar:
      case ChartType.column:
        chartTag = 'c:barChart';
      case ChartType.line:
        chartTag = 'c:lineChart';
      case ChartType.pie:
        chartTag = 'c:pieChart';
      case ChartType.scatter:
        chartTag = 'c:scatterChart';
    }

    final typeEl = XmlElement(chartTag);
    plotArea.add(typeEl);

    if (chartType == ChartType.bar) {
      typeEl.add(XmlElement('c:barDir', [XmlAttribute('val', 'bar')]));
      typeEl.add(XmlElement('c:grouping', [XmlAttribute('val', 'standard')]));
    } else if (chartType == ChartType.column) {
      typeEl.add(XmlElement('c:barDir', [XmlAttribute('val', 'col')]));
      typeEl.add(XmlElement('c:grouping', [XmlAttribute('val', 'standard')]));
    } else if (chartType == ChartType.line) {
      typeEl.add(XmlElement('c:grouping', [XmlAttribute('val', 'standard')]));
    }

    for (var i = 0; i < series.length; i++) {
      final s = series[i];
      final serEl = XmlElement('c:ser', null, [
        XmlElement('c:idx', [XmlAttribute('val', '$i')]),
        XmlElement('c:order', [XmlAttribute('val', '$i')]),
      ]);

      if (s.title != null || s.titleFormula != null) {
        final tx = XmlElement('c:tx');
        if (s.titleFormula != null) {
          tx.add(XmlElement('c:strRef', null, [
            XmlElement('c:f', null, [XmlText(s.titleFormula!)]),
          ]));
        } else if (s.title != null) {
          tx.add(XmlElement('c:v', null, [XmlText(s.title!)]));
        }
        serEl.add(tx);
      }

      if (s.categoryFormula != null) {
        serEl.add(XmlElement('c:cat', null, [
          XmlElement('c:strRef', null, [
            XmlElement('c:f', null, [XmlText(s.categoryFormula!)]),
          ]),
        ]));
      }

      serEl.add(XmlElement('c:val', null, [
        XmlElement('c:numRef', null, [
          XmlElement('c:f', null, [XmlText(s.valuesFormula)]),
        ]),
      ]));

      typeEl.add(serEl);
    }

    if (chartType != ChartType.pie) {
      typeEl.add(XmlElement('c:axId', [XmlAttribute('val', '$catAxId')]));
      typeEl.add(XmlElement('c:axId', [XmlAttribute('val', '$valAxId')]));

      plotArea.add(XmlElement('c:catAx', null, [
        XmlElement('c:axId', [XmlAttribute('val', '$catAxId')]),
        XmlElement('c:scaling', null, [XmlElement('c:orientation', [XmlAttribute('val', 'minMax')])]),
        XmlElement('c:delete', [XmlAttribute('val', '0')]),
        XmlElement('c:axPos', [XmlAttribute('val', 'b')]),
        XmlElement('c:crossAx', [XmlAttribute('val', '$valAxId')]),
      ]));

      plotArea.add(XmlElement('c:valAx', null, [
        XmlElement('c:axId', [XmlAttribute('val', '$valAxId')]),
        XmlElement('c:scaling', null, [XmlElement('c:orientation', [XmlAttribute('val', 'minMax')])]),
        XmlElement('c:delete', [XmlAttribute('val', '0')]),
        XmlElement('c:axPos', [XmlAttribute('val', 'l')]),
        XmlElement('c:crossAx', [XmlAttribute('val', '$catAxId')]),
      ]));
    }

    chartEl.add(XmlElement('c:legend', null, [
      XmlElement('c:legendPos', [XmlAttribute('val', 'r')]),
      XmlElement('c:layout'),
    ]));

    chartEl.add(XmlElement('c:plotVisOnly', [XmlAttribute('val', '1')]));

    final doc = XmlDocument(children: [root]);
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n${doc.toXmlString()}';
  }
}
