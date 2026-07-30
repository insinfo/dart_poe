# 10 — Riscos e Mitigações

| # | Risco | Prob. | Impacto | Mitigação |
|---|---|:---:|:---:|---|
| R1 | **Recriar o binding do XMLBeans** (modelo `CT*`) é o maior custo e fonte de bugs sutis (ordem de elementos, opcionalidade, defaults) | Alta | Alto | **Abordagem híbrida** ([06](06-ooxml-schema.md) §6.2/§6.8): à mão o subconjunto quente (~40–50 `CT`) + **gerador XSD→Dart** quando escalar; seguir XSD de `poi-ooxml-full` e o filtro `poi-ooxml-lite/missing-xsbs.txt`; gate de schema-valid ([09](09-testes-e-fidelidade.md)) |
| R2 | **Portabilidade web** — algum `dart:io` vazar para o núcleo quebra Dart Web/Flutter Web | Média | Alto | `TempStore` por conditional import ([02](02-arquitetura.md) §2.4); gate de pureza + compilação `dart compile js` no CI |
| R3 | **Desempenho** em 500k–1M linhas (memória/tempo) não atingir metas | Média | Alto | Streaming SXSSF + leitura por eventos desde a Fase 6 ([07](07-performance.md)); grade esparsa + estilo por ID; harness de benchmark com gate de regressão |
| R4 | **Fidelidade numérica/de datas** (renderização de double, bug 1900, formatos) divergir do Excel | Média | Médio | Portar `DateUtil`/`NumberToTextConverter`/`ss/format` fielmente; casos de borda obrigatórios ([09](09-testes-e-fidelidade.md) §9.2); fixtures do POI |
| R5 | **Motor de fórmulas** (346 arquivos, 157 funções) é enorme e pode virar poço sem fundo | Alta | Médio | Não está no MVP (recálculo no Excel); fatiar 7a/7b/7c ([08](08-roadmap.md)); acelerar com `xlsx_editor/formula`; parar em cobertura útil |
| R6 | **`.xls`/BIFF + CFB** quase do zero (só há esqueleto de CFB) | Média | Médio | Fase 9, opcional; terminar CFB portando `poifs`; suíte `test-data` do POI; adiar sem bloquear XLSX |
| R7 | **Criptografia** exige SHA-1/SHA-512 ausentes e modos AES-GCM (agile) | Baixa | Médio | Colher primitivas ([04](04-reuso-codigo.md) §4.5); copiar SHA-1/512 do fonte vendorizado de `package:crypto`; Fase 10, opcional |
| R8 | **Divergência entre `xlsx_editor` e POI** ao usar o editor como oráculo pode induzir a comportamento não-POI | Média | Médio | POI é a **fonte de verdade**; `xlsx_editor` é só validação cruzada; quando divergirem, seguir POI e registrar o motivo |
| R9 | **ZIP64 / limites de ZIP** em arquivos extremos (>65k entradas, >4 GB) | Baixa | Médio | Portar `Zip64Impl` na Fase 6; documentar limites do ZIP copiado do `xlsx_editor` |
| R10 | **Autosize de coluna** depende de métricas de fonte (AWT no POI) — sem equivalente puro | Média | Baixo | Aproximar por tabela de larguras de caractere por fonte; documentar como heurística |
| R11 | **Ausência de `intl`/`java.text`** para formatação localizada | Baixa | Baixo | Reimplementar formatação numérica/data sobre `dart:core` (o `xlsx_editor/numfmt` já faz sem `intl`) |
| R12 | **Escopo** expandir cedo demais (Word/PPT/charts) antes do XLSX sólido | Média | Médio | Congelar escopo nas Fases 1–7 (XLSX); Word/PPT só depois ([08](08-roadmap.md) §8.12) |
| R13 | **Manutenção de fidelidade** ao longo do tempo (drift do porte vs POI) | Baixa | Médio | `tools/coverage_vs_poi.dart` (mapa de paridade); cabeçalho de proveniência por arquivo; portar testes do POI junto do código |
| R14 | **Determinismo de saída** (ordem de partes/atributos) dificultar diff byte-a-byte | Média | Baixo | Ordenar saída canonicamente; comparar semanticamente (parse+diff de modelo) quando byte-a-byte não aplicar |

## Sinais de alerta (quando repensar o plano)

- Se o modelo `CT*` à mão passar de ~60–80 tipos, ou ao entrar em drawingml/chartml/pivot →
  **acionar o gerador** `tools/xsdgen/` (estratégia B, [06](06-ooxml-schema.md) §6.8), já planejado.
- Se o benchmark de 500k linhas não couber em memória mesmo com SXSSF → revisar a janela e o
  formato do spill (gzip/binário) antes de otimizar CPU.
- Se a fidelidade de fórmulas exigir >50% das 157 funções para casos reais → priorizar por uso e
  aceitar cobertura parcial documentada.
