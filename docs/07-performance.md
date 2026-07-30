# 07 — Desempenho para Planilhas Grandes

Requisito do usuário: **ler e criar planilhas grandes rapidamente (5.000+ linhas)**. Projetamos
para **5.000 como piso e 100.000–1.000.000 como teto**, com **memória limitada**.

## 7.1 Princípio: separar o caminho "grande" do caminho "conveniente"

Como openpyxl, excelize e @office-kit, há **dois caminhos**, com o mesmo vocabulário:

| Caminho | Classe | Memória | Quando |
|---|---|---|---|
| **DOM mutável** | `XSSFWorkbook` | O(células) | edição, planilhas até ~dezenas de milhares de linhas |
| **Streaming write** | `SXSSFWorkbook` | O(janela) | gerar planilhas grandes com memória fixa |
| **Streaming read** | `XSSFReader` + handler | O(1)/linha | ler/ETL planilhas grandes |

O modo streaming **não** materializa o DOM da planilha inteira — é onde ganhamos escala.

## 7.2 Escrita em streaming (`SXSSF`) — porte de `xssf/streaming`

Mecanismo do POI (fiel):

1. `SXSSFWorkbook(rowAccessWindowSize: N)` mantém em memória apenas as **últimas N linhas**
   (janela). Ao criar a linha N+1, a linha mais antiga é **descarregada** (flush) para um
   `SheetDataWriter`.
2. `SheetDataWriter` **serializa `<row>`/`<c>` como texto XML** direto para um `ByteSink`
   (`TempStore`), sem construir `CT*` — custo O(1) por célula, sem acúmulo.
3. No `write()` final, o writer monta o ZIP: costura o cabeçalho do `sheetData`, os dados
   descarregados e o rodapé, e adiciona as partes pequenas (styles, sharedStrings, workbook —
   estas sim via `CT*`).

```dart
final wb = SXSSFWorkbook(rowAccessWindowSize: 100);   // 100 linhas vivas
final sh = wb.createSheet('Grande');
for (var r = 0; r < 1000000; r++) {
  final row = sh.createRow(r);                 // linhas antigas já foram para o TempStore
  row.createCell(0).setCellValue('linha $r');
  row.createCell(1).setCellValue(r.toDouble());
}
await wb.writeTo(sink);                         // memória ~ janela, não ~ planilha
```

**Portabilidade do spill (P2):** o descarregamento vai para `TempStore`:
- backend/Flutter → arquivos temporários (`dart:io`), como o POI (gzipável — porte de
  `GZIPSheetDataWriter`).
- web → buffer em memória (o orçamento de janela continua valendo; só não há disco).

**ZIP64:** para >65.535 entradas ou partes >4 GB, portar `Zip64Impl` (Fase 6). O ZIP do
`xlsx_editor` cobre o caso comum; ZIP64 é acréscimo.

## 7.3 Leitura em streaming — porte de `xssf/eventusermodel`

`XSSFReader` abre o OPC e, para o `sheetData`, usa o **parser SAX** (`common/xml/sax.dart`, já
puro) com um handler equivalente a `XSSFSheetXMLHandler`: emite **callback por linha** resolvendo
shared strings e estilos sob demanda, **sem** construir `CT*`/DOM da planilha.

```dart
final reader = XSSFReader(OPCPackage.open(bytes));
final sst = reader.sharedStringsTable;      // resolvido incrementalmente (ReadOnlySharedStringsTable)
reader.parseSheet('sheet1', onRow: (rowIndex, cells) {
  // cells: List<Cell> apenas desta linha; nada acumula
});
```

Isso mantém memória O(1) por linha — ler 1M de linhas sem estourar RAM.

## 7.4 Estruturas de dados no caminho DOM

Mesmo no modo mutável, minimizamos alocação (ver [05-modelo-e-api.md](05-modelo-e-api.md) §5.3):

- **Grade esparsa** `Map<int, Map<int, Cell>>` — nenhuma alocação para linhas/células vazias.
- **Estilo por `int` (`styleId`)** — um `XSSFCellStyle`/`CTXf` compartilhado por milhões de células
  via `StylesTable.cellXfs`; nunca um objeto de estilo por célula.
- **Shared strings deduplicadas** — texto repetido vira índice; `SharedStringsTable` com
  `Map<String,int>` para dedup O(1) na escrita.
- **Sem boxing de número** — `NumberValue` guarda `double` primitivo.

## 7.5 Otimizações de I/O e parsing

- **SAX sobre `Uint8List`** (não String) — o parser opera sobre bytes/UTF-8 direto, evitando
  materializar a planilha inteira como `String`.
- **Escrita de `<v>` numérico** — usar formatação de double fiel ao Excel só quando necessário; no
  caminho quente, `double.toString()` com normalização mínima (o `NumberToTextConverter` do POI é
  para paridade exata de exibição, não para o valor armazenado).
- **DEFLATE**: o compressor copiado do `xlsx_editor` já é usado em produção; oferecer nível de
  compressão configurável (rápido vs menor) no `SXSSFWorkbook`.
- **Reuso de buffers** nos streams de `common/io` (evitar realocar `Uint8List` por chunk).

## 7.6 Metas e harness de benchmark

`tools/bench/` (Fase 6) com cenários e metas iniciais (a calibrar no hardware-alvo; servem de
regressão, não de contrato):

| Cenário | Linhas × Colunas | Meta escrita | Meta leitura | Memória (streaming) |
|---|---|---|---|---|
| Pequeno | 5.000 × 10 | < 150 ms | < 120 ms | — |
| Médio | 50.000 × 20 | < 1,5 s | < 1,2 s | < 50 MB |
| Grande | 500.000 × 20 | < 15 s | < 12 s | < 80 MB (janela 100) |
| Extremo | 1.000.000 × 10 | streaming obrigatório | streaming obrigatório | < 100 MB |

Comparar contra: (a) POI real (mesmos dados) e (b) `xlsx_editor`. Registrar tempo, pico de
memória e tamanho do arquivo. **Gate de regressão** no CI: falhar se um cenário piorar > 20% vs a
baseline registrada.

## 7.7 Riscos de performance específicos

- **`saveToBytes()` no modo DOM** materializa o ZIP inteiro em memória — ok até dezenas de milhares
  de linhas; acima disso, **exigir `SXSSFWorkbook`**. Documentar o limite.
- **Web sem disco** — planilhas extremas na web ficam limitadas pela RAM da aba; oferecer o
  adaptador `TempStore` plugável (ex.: IndexedDB) para o consumidor que precisar.
- **Compressão** é CPU-bound e single-thread em Dart web; permitir nível "rápido" e, no backend,
  considerar `Isolate` para paralelizar compressão de partes (otimização futura, fora do núcleo
  puro).
