# Documentação do Projeto `poe`

Este diretório centraliza a documentação de arquitetura, paridade e roteiro de portabilidade da biblioteca **`poe`** em relação ao **Apache POI** (`referencias/poi`).

## Documento Principal

- **[Relatório de Portabilidade: O que Falta Portar do Apache POI](RELATORIO_PORTABILIDADE.md)**:
  - Resumo de tudo o que já foi portado com 100% de pureza Dart (usermodel unificado, XSSF, SXSSF, XSSFReader, HSSF BIFF8, POIFS OLE2, motor de fórmulas com ~70 funções, criptografia pura e decriptação com senha).
  - Inventário exaustivo e priorizado do que resta portar:
    - **Prioridade 1 (Essencial para Excel)**: Validação de Dados, Formatação Condicional, Tabelas Nomeadas (`XSSFTable`), Proteção de Planilha com Senha, Cabeçalhos/Rodapés, Configuração de Impressão/Margens e expansão do catálogo de fórmulas (~230 funções adicionais).
    - **Prioridade 2 (Avançado para Excel)**: Escrita Criptografada (`Encryptor`), Gráficos (Charts), Tabelas Dinâmicas (Pivot Tables), Planilhas Binárias (`.xlsb`), Metadados OLE2 (`hpsf`).
    - **Prioridade 3 (Outros Formatos Office)**: Word (`.docx`/`.doc`), PowerPoint (`.pptx`/`.ppt`), Outlook (`.msg`), Visio e Publisher.
  - Matriz comparativa de paridade funcional.
  - Roteiro sequencial recomendado para as próximas fases de desenvolvimento.
