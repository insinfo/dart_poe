// Gate de pureza (docs/09-testes-e-fidelidade.md §9.4).
//
// Reprova qualquer import proibido no nucleo de lib/:
//   - package:*            (zero dependencias externas)
//   - dart:io / dart:html / package:web  (portabilidade web/backend/flutter)
//
// Excecao: lib/src/common/store/temp_store_io.dart pode usar dart:io — e o
// unico ponto isolado por conditional import (docs/02-arquitetura.md §2.4).
//
// Uso: dart run tools/check_purity.dart   (sai com codigo !=0 se houver violacao)
import 'dart:io';

const _forbidden = <String>[
  "package:",
  "dart:io",
  "dart:html",
  "dart:ui",
];

// Arquivos autorizados a usar dart:io (isolados por conditional import).
const _ioAllowed = <String>[
  "lib/src/common/store/temp_store_io.dart",
];

void main() {
  final libDir = Directory('lib');
  if (!libDir.existsSync()) {
    stderr.writeln('lib/ nao encontrado — rode a partir da raiz do projeto.');
    exit(2);
  }

  final violations = <String>[];
  for (final entity in libDir.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final rel = entity.path.replaceAll('\\', '/');
    final ioAllowed = _ioAllowed.any(rel.endsWith);
    final lines = entity.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (!line.startsWith('import ') && !line.startsWith('export ')) continue;
      for (final bad in _forbidden) {
        if (!line.contains(bad)) continue;
        if (bad == 'dart:io' && ioAllowed) continue;
        violations.add('$rel:${i + 1}: import proibido ($bad) -> $line');
      }
    }
  }

  if (violations.isEmpty) {
    stdout.writeln('OK: nenhum import proibido no nucleo (lib/).');
    return;
  }
  stderr.writeln('FALHA: ${violations.length} import(s) proibido(s):');
  for (final v in violations) {
    stderr.writeln('  $v');
  }
  exit(1);
}
