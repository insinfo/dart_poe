# 01 — Visão, Escopo e Princípios

## 1.1 Visão

Uma biblioteca Dart **única, pura e portável** para manipular planilhas Microsoft Excel,
que possa ser embarcada em **qualquer runtime Dart**:

- **Dart Web** (compilado para JS/WASM, sem `dart:io`)
- **Backend Dart** (server, CLI — com `dart:io`)
- **Flutter** (mobile/desktop/web)
- **AngularDart** (ngdart)

A API pública espelha o Apache POI (`Workbook`, `Sheet`, `Row`, `Cell`, `CellStyle`, `Font`,
`WorkbookFactory`, `XSSFWorkbook`, …) para que quem conhece POI seja produtivo de imediato e para
que a **fidelidade ao original** seja verificável classe-a-classe. Açúcar idiomático Dart
(indexação A1, `sealed class CellValue`, `Range`) é oferecido **por cima**, sem substituir o
modelo POI. Ver [05-modelo-e-api.md](05-modelo-e-api.md).

## 1.2 Objetivos (nesta ordem de prioridade)

1. **Ler e escrever `.xlsx`** com fidelidade: valores (número, texto, booleano, data, erro),
   fórmulas (string + valor em cache), estilos (fonte, preenchimento, borda, alinhamento,
   formato numérico), shared strings, merges, dimensões de linha/coluna, planilhas nomeadas.
2. **Alto desempenho em planilhas grandes (5.000+ linhas, projetado para 100k+):**
   - **Escrita** com memória limitada (streaming estilo `SXSSF`).
   - **Leitura** por eventos com baixa memória (estilo `XSSFReader`/SAX), além do modo DOM.
3. **Zero dependências externas** — apenas bibliotecas `dart:` do core.
4. **Portabilidade total** — o núcleo não toca `dart:io` nem `dart:html`/`package:web`.
5. **Round-trip preservador** — abrir um `.xlsx`, alterar algumas células e salvar deve preservar
   as partes não modeladas (como o `xlsx_editor` já faz mantendo o ZIP original).
6. **Fidelidade ao POI** — algoritmos e casos de borda portados fielmente, para herdar a
   robustez de 20 anos do POI e evitar reintroduzir bugs conhecidos.

## 1.3 Não-objetivos (por ora)

- **Renderização/UI** — nada de canvas, grid ou widgets. (O `xlsx_editor` tem isso; **não** será
  trazido para `poe`.) `poe` é uma biblioteca de I/O e modelo de dados.
- **Word (`.docx`/`.doc`), PowerPoint (`.pptx`/`.ppt`), Outlook, Visio, Publisher** — fora de
  escopo; a arquitetura reserva espaço mas não implementaremos agora.
- **Motor de cálculo completo de fórmulas** — no MVP as fórmulas são **armazenadas como string +
  valor em cache**, e marcamos recálculo ao abrir (`calcPr fullCalcOnLoad="1"`). O motor
  (`ss/formula`) entra em fase posterior, em fatias. Ver [08-roadmap.md](08-roadmap.md).
- **`.xls` (BIFF8), OLE2/CFB e criptografia** — fases posteriores, opcionais.
- **Gráficos, pivot tables, formatação condicional, validação de dados, imagens/desenhos** —
  camadas opcionais após o núcleo estar sólido.

## 1.4 Princípios inegociáveis

### P1 — Pureza (zero deps, só `dart:`)
Todo código do núcleo importa **apenas** `dart:core`, `dart:typed_data`, `dart:convert`,
`dart:math` (e `dart:async` quando necessário). **Proibido** `package:*` e **proibido**
`dart:io`/`dart:html`/`package:web` no núcleo. Um **gate de CI** (ver
[09-testes-e-fidelidade.md](09-testes-e-fidelidade.md)) reprova qualquer import proibido.

### P2 — Portabilidade por abstração de I/O
O núcleo opera sobre **bytes em memória** (`Uint8List`). Qualquer necessidade de disco (temp files
do streaming de escrita, leitura de arquivo grande) fica atrás de uma **interface** (`TempStore`,
`ByteSource`/`ByteSink`) com implementações trocadas por **conditional import**:
- backend/Flutter → implementação com `dart:io`;
- web → implementação em memória (ou `IndexedDB`/streams do browser via adaptador do consumidor).

Ver [02-arquitetura.md](02-arquitetura.md) §Portabilidade e [07-performance.md](07-performance.md).

### P3 — Infra reutilizada, semântica portada com fidelidade
- **Infra** (ZIP, XML, binário LE, cripto) = **copiada** dos projetos Dart existentes.
- **Semântica de Excel** = **porte fiel do POI**, preservando nomes de classe (dartificados),
  algoritmos e casos de borda. O `xlsx_editor` é **acelerador + oráculo**, não a arquitetura.

### P4 — Streaming como cidadão de primeira classe, separado do modelo in-memory
Seguindo openpyxl/office-kit/excelize: os caminhos **read-only/write-only** de baixa memória são
**módulos separados** do `Workbook` mutável, com o mesmo vocabulário. Não incham o modelo básico.

### P5 — Correção verificável
Cada camada tem testes de unidade + round-trip; a saída é validada e comparada contra o **próprio
POI** (gerando fixtures com o POI/Excel real) e contra o `xlsx_editor`. "Schema-valid como gate,
não por intuição."

## 1.5 Alvo de portabilidade — matriz

| Recurso | Web | Backend | Flutter | Observação |
|---|---|---|---|---|
| Ler/escrever XLSX em memória (`Uint8List`) | ✅ | ✅ | ✅ | núcleo puro |
| Streaming de escrita com overflow p/ disco | memória* | ✅ disco | ✅ disco | `TempStore` conditional |
| Streaming de leitura por eventos | ✅ | ✅ | ✅ | SAX sobre `Uint8List`/`Stream` |
| Criptografia (arquivos protegidos) | ✅ | ✅ | ✅ | cripto pura (fase posterior) |
| `.xls` (BIFF/OLE2) | ✅ | ✅ | ✅ | binário puro (fase posterior) |

\* Na web, sem `dart:io`, o "overflow para disco" degrada para buffer em memória (ou um adaptador
`TempStore` fornecido pelo consumidor, ex.: IndexedDB). O orçamento de memória continua existindo;
apenas o destino do spill muda.
