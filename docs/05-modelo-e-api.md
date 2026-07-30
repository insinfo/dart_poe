# 05 — Modelo de Dados e API Pública

Síntese das melhores ideias das referências (`sheetjs`, `excelize`, `openpyxl`, `ClosedXML`,
`@office-kit/xlsx`) **adaptadas ao Dart 3** e conciliadas com a **fidelidade ao POI**.

## 5.1 Camadas de API

Oferecemos **duas faces sobre o mesmo modelo**:

1. **API POI-fiel (canônica)** — `Workbook`/`Sheet`/`Row`/`Cell`/`CellStyle`/`Font`,
   `WorkbookFactory`, `XSSFWorkbook`. Quem conhece POI usa igual; garante rastreabilidade e
   fidelidade.
2. **Açúcar idiomático Dart (opcional, por cima)** — `sealed class CellValue`, indexação A1
   (`sheet['A1']`), `Range`, atalhos por coordenada (`sheet.setValue('B2', 100)`). Nunca
   substitui o modelo POI; apenas conveniência.

## 5.2 `CellValue` — união selada (Dart 3)

Do `@office-kit/xlsx` (a melhor referência tipada), mapeado 1:1 para `sealed class`:

```dart
sealed class CellValue { const CellValue(); }

final class NumberValue  extends CellValue { final double value;   const NumberValue(this.value); }
final class TextValue    extends CellValue { final String value;   const TextValue(this.value); }
final class BoolValue    extends CellValue { final bool value;     const BoolValue(this.value); }
final class DateValue    extends CellValue { final DateTime value; final bool date1904;
                                             const DateValue(this.value, {this.date1904 = false}); }
final class ErrorValue   extends CellValue { final String code;    const ErrorValue(this.code); } // '#DIV/0!'...
final class RichTextValue extends CellValue{ final RichTextString rt; const RichTextValue(this.rt); }
final class FormulaValue extends CellValue { final String formula;  final CellValue? cached;
                                             final FormulaKind kind; const FormulaValue(...); }
final class BlankValue   extends CellValue { const BlankValue(); }

enum FormulaKind { normal, array, shared, dataTable }
```

Vantagem Dart: `switch (cell.value) { case NumberValue(:final value): ... }` — exaustivo e sem
casts. O tipo de célula é **explícito** (como o `t` do SheetJS), não inferido do runtime.

> **Fidelidade:** internamente, `Cell.cellType` continua espelhando `CellType` do POI
> (`NUMERIC`, `STRING`, `BOOLEAN`, `ERROR`, `FORMULA`, `BLANK`), e `getNumericCellValue()` /
> `getStringCellValue()` etc. existem com a mesma semântica de erro (lançar em tipo errado). O
> `CellValue` selado é a face ergonômica.

## 5.3 Armazenamento esparso + pool de estilos por ID

Consenso de excelize/office-kit/OOXML: **estilo por índice inteiro** (não objeto por célula) e
**grade esparsa**.

```dart
class Cell {
  int row, col;
  CellValue value;
  int styleId;          // índice em StylesTable.cellXfs  (pool compartilhado)
  int? hyperlinkId, commentId;
}

class Worksheet {
  // esparso em dois níveis (não aloca linhas vazias) — como @office-kit e o xlsx_editor
  final Map<int, Map<int, Cell>> _rows = {};   // row -> (col -> Cell)
  final List<CellRangeAddress> merges = [];
  final Map<int, RowProps> rowProps = {};
  final Map<int, ColProps> colProps = {};
}
```

Para 5.000–500.000 linhas isso evita alocar objetos por célula vazia e mantém o estilo como um
`int` reaproveitado por milhões de células. Ver [07-performance.md](07-performance.md) para a
variante **write-only** (que nem materializa `Cell`).

## 5.4 Endereçamento A1 — `ss/util` fiel ao POI

`CellReference`, `CellAddress`, `AreaReference`, `CellRangeAddress` portados de
`org.apache.poi.ss.util`. Preservar `$` absolutos, nome de sheet com aspas, e a conversão
coluna↔índice (base-26 bijetiva: A=0, Z=25, AA=26).

```dart
final ref = CellReference('B3');      // ref.row == 2, ref.col == 1
CellReference.convertNumToColString(27);  // 'AB'
final area = AreaReference.fromString("Sheet1!\$A\$1:C10");
```

## 5.5 Abstração `Range` (do ClosedXML) — aplicada por cima

`worksheet`, linha, coluna e seleção arbitrária compartilham uma interface de range, então
estilo/merge/limpeza aplicam-se uniformemente:

```dart
sheet.range('A1:C10').setStyle(headerStyle);
sheet.row(1).setStyle(headerStyle);
sheet.range('A1:C1').merge();
```

Implementado como camada fina sobre iteração de `Cell` + `styleId`. Não é do POI (POI faz
`CellRangeAddress` + `RegionUtil`/`CellUtil`), mas é ergonômico; internamente delega a
`RegionUtil`/`CellUtil` portados.

## 5.6 Fachada pública (`poe.dart`)

```dart
// ── Abertura (POI WorkbookFactory) ──
Workbook wb = WorkbookFactory.create(bytes);   // detecta XLSX vs XLS via FileMagic
Workbook wb = XSSFWorkbook.fromBytes(bytes);   // XLSX explícito
Workbook wb = XSSFWorkbook();                   // novo, em branco

// ── Modelo POI-fiel ──
Sheet sheet = wb.createSheet('Dados');
Row row     = sheet.createRow(0);
Cell c      = row.createCell(0)..setCellValue('Nome');
row.createCell(1).setCellValue(42.0);

CellStyle style = wb.createCellStyle();
Font font = wb.createFont()..bold = true;
style.setFont(font);
style.dataFormat = wb.createDataFormat().getFormat('#,##0.00');
c.cellStyle = style;

// ── Açúcar Dart (opcional) ──
sheet['B2'] = 100;                       // operator[]= aceita num/String/bool/DateTime/CellValue
final v = sheet['B2'];                   // CellValue
sheet.setValue('C3', DateTime(2026, 7, 29));

// ── Escrita ──
final Uint8List out = wb.saveToBytes();  // em memória (web/backend/flutter)

// ── Escrita grande (streaming) ──
final sx = SXSSFWorkbook(rowAccessWindowSize: 100);   // ver doc 07
// ... appends ...
await sx.writeTo(sink);                  // memória limitada + spill via TempStore
```

## 5.7 Modos de leitura

| Modo | Classe | Memória | Uso |
|---|---|---|---|
| **DOM** (mutável) | `XSSFWorkbook` | O(planilha) | edição, planilhas pequenas/médias |
| **Evento/streaming** (read-only) | `XSSFReader` + handler | O(1) por linha | ler 100k+ linhas, ETL, extração |

```dart
// leitura por eventos (baixa memória) — porte de xssf/eventusermodel
final reader = XSSFReader(opcPackage);
reader.readSheet('Sheet1', (rowNum, cells) {
  // callback por linha; nada acumula em memória
});
```

## 5.8 Tipos de célula suportados no MVP (consenso das 5 referências)

Número, texto (string/shared string), booleano, data/hora (serial Excel), erro, célula vazia, e
fórmula (**string + valor em cache**, sem avaliação no MVP). Rich text e hyperlink/comment logo em
seguida. Estilos: Font (nome, tamanho, negrito, itálico, sublinhado, cor), Fill (cor de fundo +
padrão), Border (4 lados + estilo), Alignment (h/v, wrap), NumberFormat (built-in + custom).

## 5.9 Conveniências de conversão (do `utils` do SheetJS)

Funções livres, puras e testáveis, separadas do modelo:

```dart
Sheet sheetFromRows(List<List<Object?>> rows);        // aoa_to_sheet
List<Map<String, Object?>> sheetToMaps(Sheet s);      // sheet_to_json (1ª linha = cabeçalho)
Sheet sheetFromMaps(List<Map<String, Object?>> data); // json_to_sheet
```

## 5.10 Convenções de nomenclatura (Dart vs POI)

| POI (Java) | poe (Dart) | Regra |
|---|---|---|
| `getCellValue()`/`setCellValue()` | `value` getter/setter + `setCellValue(...)` sobrecarregado | manter métodos POI **e** propriedade Dart |
| `CellType.NUMERIC` | `CellType.numeric` | enums em lowerCamel |
| `XSSFWorkbook` | `XSSFWorkbook` | manter sigla POI |
| `org.apache.poi.ss.util.CellReference` | `CellReference` em `ss/util/cell_reference.dart` | 1 classe por arquivo, snake_case no arquivo |

Cada classe portada carrega: `// port of org.apache.poi.<pkg>.<Class>` — ver
[03-mapa-poi.md](03-mapa-poi.md) §3.5.
