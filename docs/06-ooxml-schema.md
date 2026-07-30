# 06 — O Substituto do XMLBeans (o maior risco do projeto)

## 6.1 O problema

**Todo o XSSF do POI é escrito contra classes `org.openxmlformats.schemas.spreadsheetml.x2006.main.*`**
— `CTWorkbook`, `CTWorksheet`, `CTRow`, `CTCell`, `CTSst`, `CTStylesheet`, `CTFont`, `CTFill`, … —
que **não existem no código-fonte do POI**. Elas são **geradas em build-time pelo XMLBeans** a
partir dos XSD do ECMA-376 (em `poi-ooxml-full/src/main/xmlschema/`). Cada `CTxxx` é um **DOM
tipado**: getters/setters que mapeiam 1:1 para elementos/atributos XML, com (de)serialização
automática. `POIXMLTypeLoader` é a ponte de load/save.

**Não há XMLBeans em Dart.** Este é o item que mais consome esforço: precisamos **recriar a ligação
XML tipada** manualmente. A lógica do `XSSFWorkbook`/`Sheet`/`Row`/`Cell` é *fina* — ela delega ao
XML tipado; o custo está em **reconstruir esse XML tipado**.

## 6.2 Decisão: **abordagem híbrida** (à mão no MVP, gerador quando compensar)

Duas estratégias, **não excludentes**:

| Estratégia | Custo inicial | Custo marginal por tipo novo | Cobertura | Papel |
|---|---|---|---|---|
| **(A) Modelo tipado à mão** | Baixo | Médio (digitar cada `CT`) | controlada, cresce sob demanda | **MVP** e tipos "quentes" (worksheet/cell) |
| **(B) Gerador XSD → Dart** (um "XMLBeans-lite") | Alto (escrever o gerador) | ~Zero (regenera do XSD) | ampla, próxima do schema | **quando** o nº de tipos crescer ou buscar cobertura larga |

**Regra de decisão:** começamos por **(A)** para desbloquear o MVP rápido e manter os tipos de
alto volume (`CTWorksheet`/`CTRow`/`CTCell`) sob controle manual (onde performance e fidelidade
importam mais). Assim que o inventário passar de ~**60–80 tipos**, ou quando entrarmos em
drawingml/chartml (dezenas de `CT` cada), **construímos o gerador (B)** e passamos a
**gerar** as partes volumosas do schema, mantendo à mão só os tipos "quentes". Ver §6.8.

O schema completo (spreadsheetml + drawingml + shared) é enorme, mas **um XLSX de células+estilos
usa só ~algumas dezenas de tipos `CT`**. Fonte dos XSD: `referencias/poi/poi-ooxml-full/src/main/xmlschema/`
(schema completo) e `poi-ooxml-lite/missing-xsbs.txt` (o subconjunto que o POI realmente usa —
excelente guia do que gerar primeiro).

## 6.3 Padrão de implementação de um `CT*`

Cada tipo é um POJO Dart puro em `ooxml/schema/spreadsheetml/`, com `parse` (de nó XML DOM) e
`write` (para o serializer). Exemplo condensado (`CTCell` / `<c>`):

```dart
// port of CT_Cell (ECMA-376 spreadsheetml). Elemento <c> em worksheet.xml
class CTCell {
  String? r;          // referência A1 (atributo r="B2")
  int? s;             // índice de estilo (atributo s)
  STCellType t = STCellType.n;   // tipo (n/s/str/b/e/inlineStr/d)
  CTCellFormula? f;   // <f>
  String? v;          // <v> valor (texto bruto)
  CTRst? is_;         // <is> inline string

  static CTCell parse(XmlElement e) => CTCell()
    ..r = e.getAttribute('r')
    ..s = _int(e.getAttribute('s'))
    ..t = STCellType.parse(e.getAttribute('t'))
    ..f = e.child('f').map(CTCellFormula.parse)
    ..v = e.child('v')?.text
    ..is_ = e.child('is').map(CTRst.parse);

  void write(XmlWriter w) {
    w.startElement('c');
    if (r != null) w.attr('r', r!);
    if (s != null && s != 0) w.attr('s', '$s');
    if (t != STCellType.n) w.attr('t', t.token);
    f?.write(w);
    if (v != null) w.element('v', v!);
    is_?.write(w);
    w.endElement();
  }
}
```

Helpers comuns (`ooxml/schema/_xml_binding.dart`): leitura/escrita de atributo opcional, filho
único, lista de filhos, texto, e conversão de tipos primitivos e enums `ST_*`.

**Fidelidade:** os nomes de campo, valores default e opcionalidade seguem os XSD. Ordem de
elementos-filho segue o `<xsd:sequence>` (o Excel é sensível à ordem em várias partes).

## 6.4 Inventário mínimo de tipos `CT*`/`ST*` (Fase 3 — para XLSX de células+estilos)

### `workbook.xml`
- `CTWorkbook` (`<workbook>`) → `CTSheets`/`CTSheet` (`<sheet name r:id sheetId>`),
  `CTWorkbookPr` (date1904), `CTCalcPr` (`fullCalcOnLoad`), `CTDefinedNames`/`CTDefinedName`.

### `worksheet.xml` (o mais importante para volume)
- `CTWorksheet` (`<worksheet>`) → `CTSheetData` (`<sheetData>`) → `CTRow` (`<row r spans ht
  customHeight hidden s customFormat>`) → `CTCell` (`<c r s t>`) → `CTCellFormula` (`<f>`),
  `<v>`, `CTRst` (`<is>`).
- `CTSheetView`/`CTSheetViews`, `CTCol`/`CTCols` (largura/hidden/estilo de coluna),
  `CTMergeCells`/`CTMergeCell`, `CTSheetFormatPr` (`defaultRowHeight`), `CTDimension` (`<dimension ref>`),
  `CTPane`/freeze (opcional), `CTSheetPr`.

### `sharedStrings.xml`
- `CTSst` (`<sst count uniqueCount>`) → `CTRst` (`<si>`) → `CTRElt`/`CTRPrElt` (runs de rich text),
  `CTXstringWhitespace` (preservar `xml:space`).

### `styles.xml`
- `CTStylesheet` (`<styleSheet>`) → `CTNumFmts`/`CTNumFmt`, `CTFonts`/`CTFont` (`sz`, `name`, `b`,
  `i`, `u`, `color`, `family`, `scheme`), `CTFills`/`CTFill`/`CTPatternFill`/`CTGradientFill`,
  `CTBorders`/`CTBorder`/`CTBorderPr`, `CTCellStyleXfs`/`CTCellXfs`/`CTXf` (`numFmtId fontId fillId
  borderId xfId applyX`), `CTCellAlignment`, `CTColor` (rgb/theme/indexed/tint), `CTCellStyles`/`CTCellStyle`,
  `CTDxfs` (diferencial — p/ formatação condicional, opcional).

### Empacotamento (não são `CT` spreadsheetml, mas necessários)
- `[Content_Types].xml` (`<Types>` com `<Default>`/`<Override>`) → `ContentTypeManager` (§OPC).
- `_rels/.rels` e `xl/_rels/workbook.xml.rels` (`<Relationships>`/`<Relationship Id Type Target>`)
  → `PackageRelationship` (§OPC).

### Enums `ST_*` essenciais
`STCellType` (n/s/str/b/e/inlineStr/d), `STHorizontalAlignment`, `STVerticalAlignment`,
`STBorderStyle`, `STPatternType`, `STUnderlineValues`, `STFontScheme`.

> **~40–50 tipos `CT` + ~10 `ST`** cobrem leitura+escrita de um XLSX rico. Charts, pivots,
> drawings, data-validation e conditional-formatting acrescentam seus próprios `CT` **sob demanda**
> em fases posteriores, sem retrabalho no núcleo.

## 6.5 Como o `xssf/usermodel` usa o schema (fidelidade ao POI)

O POI faz, por exemplo, `XSSFCell` encapsular um `CTCell` e traduzir para a API `ss`. Replicamos:

```dart
class XSSFCell implements Cell {
  final CTCell _ct;                  // o modelo tipado (nosso CT*)
  final XSSFRow _row;
  // getCellValue/setCellValue leem/escrevem _ct.v, _ct.t, _ct.f, shared strings, etc.
}
```

Isso mantém o **mesmo desenho do POI** (usermodel sobre XML tipado), só que o "XML tipado" é o
nosso `CT*` à mão em vez do gerado por XMLBeans. A tradução célula↔`CTCell` (tipos, shared strings,
inline strings, fórmula) segue `XSSFCell.java` linha a linha.

## 6.6 (De)serialização e performance

- **Leitura DOM:** `parse(XmlElement)` recursivo — ok para planilhas pequenas/médias.
- **Leitura streaming:** para `sheetData` gigante, **não** construir `CT*` de todas as linhas; o
  `XSSFReader`/handler (Fase 6) emite eventos por `<row>`/`<c>` direto do SAX, sem materializar o
  DOM. Ver [07-performance.md](07-performance.md).
- **Escrita streaming:** o `SheetDataWriter` (SXSSF) **serializa `<row>`/`<c>` como texto**
  diretamente, sem montar `CTWorksheet` inteiro em memória. O `CT*` é usado para as partes pequenas
  (styles, sharedStrings, workbook); só o `sheetData` volumoso usa o caminho de texto.

## 6.7 Validação contra XSD (gate de correção)

Seguindo o `@office-kit/xlsx` ("schema-valid como gate, não intuição"): manter em
`test/fixtures/schema/` os XSD relevantes (copiados de `poi-ooxml-full`) e, no CI, validar a saída
de escrita contra eles (validador XML próprio simples ou comparação estrutural com saída do POI).
Ver [09-testes-e-fidelidade.md](09-testes-e-fidelidade.md).

## 6.8 O gerador XSD → Dart (o "XMLBeans-lite") — estratégia (B)

Quando o modelo à mão deixar de escalar (§6.2), construímos um **gerador de código** que lê os XSD
do ECMA-376 e emite classes `CT*`/`ST*` Dart no **mesmo padrão** da §6.3 — de modo que código
gerado e código à mão sejam intercambiáveis e o `xssf/usermodel` não perceba a diferença. É um
port conceitual, enxuto, do que o XMLBeans faz no build do POI.

### Onde vive
`tools/xsdgen/` — ferramenta de **build-time**, **fora de `lib/`**. Roda offline e cospe
`lib/src/ooxml/schema/generated/`. **Não** é dependência de runtime da biblioteca (mantém a pureza;
o gerador pode até usar utilitários fora do núcleo, pois nunca é compilado para web/Flutter).

### Entrada
Os XSD de `referencias/poi/poi-ooxml-full/src/main/xmlschema/org/apache/poi/xssf/` (e
`schemas/`), com o **filtro** de `poi-ooxml-lite/missing-xsbs.txt` para gerar só o que o POI usa —
evita gerar o schema inteiro de uma vez.

### Pipeline do gerador
1. **Parse do XSD** — reusar `common/xml` (SAX/DOM) para ler `<xsd:complexType>`, `<xsd:element>`,
   `<xsd:attribute>`, `<xsd:sequence>`/`<xsd:choice>`/`<xsd:all>`, `<xsd:simpleType>` (enums
   `ST_*`), `<xsd:extension>`/`<xsd:restriction>`, `xsd:import`/`include` (resolver namespaces).
2. **Modelo intermediário (IR)** — normalizar em: `ComplexType{ name, attributes[], children[]
   (element, min/maxOccurs, ordem), base(extensão), textContent? }` e `SimpleType/Enum{ name,
   values[] }`. Resolver herança (`extension`) e grupos (`xsd:group`/`attributeGroup`).
3. **Mapeamento de tipos** XSD → Dart:
   | XSD | Dart |
   |---|---|
   | `xsd:string`/`ST_Xstring` | `String` |
   | `xsd:boolean` | `bool` (aceitar `1/0/true/false` na leitura) |
   | `xsd:int`/`unsignedInt`/`long` | `int` |
   | `xsd:double`/`decimal` | `double` |
   | `simpleType` enum | `enum ST_x` com `token`/`parse` |
   | elemento `maxOccurs>1` | `List<CTx>` |
   | elemento opcional (`minOccurs=0`) | `CTx?` |
   | atributo opcional | campo anulável; obrigatório → não-anulável com default |
4. **Emissão** — gerar, por tipo, exatamente o padrão da §6.3: campos + `static parse(XmlElement)`
   + `void write(XmlWriter)`, respeitando **ordem do `<xsd:sequence>`**, defaults e opcionalidade.
   Enums geram `token`/`parse`. Nomes reservados de Dart são escapados (ex.: `is` → `is_`).
5. **Escapes e casos especiais** — `xml:space="preserve"`, tipos `mixed` (conteúdo textual +
   filhos), substitution groups, `xsd:any` (guardar XML cru para round-trip), e listas de union.

### Convívio à mão + gerado
- Diretório `schema/spreadsheetml/` (à mão, tipos quentes) e `schema/generated/` (gerado). Ambos
  seguem o mesmo contrato (`parse`/`write`). Um `part`/barrel reexporta os dois.
- Tipos quentes (`CTWorksheet`/`CTRow`/`CTCell`) **permanecem à mão** mesmo com o gerador, porque
  neles otimizamos o caminho de streaming (texto direto, §6.6) — o gerado é para os muitos tipos
  "frios" (styles ricos, drawingml, chartml, pivot).
- Regeneração é **idempotente e versionada**: o código gerado entra no git (revisável em PR) e o
  gate de schema-valid ([09](09-testes-e-fidelidade.md)) prova que gerado + à mão produzem XML
  correto.

### Quando construir (gatilho)
- Inventário à mão > ~60–80 tipos, **ou**
- Entrada em drawingml/chartml/pivot (cada um traz dezenas de `CT`), **ou**
- Necessidade de cobertura ampla do schema para round-trip preservador de partes complexas.

Até lá, **(A)** basta e é mais rápido. O gerador é planejado, com local reservado
(`tools/xsdgen/`, `schema/generated/`), para ser acionado sem retrabalho — a §6.3 já define o
formato-alvo do código, então o gerador só automatiza o que hoje seria digitado à mão.
