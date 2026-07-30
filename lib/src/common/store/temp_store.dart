// Ponto de entrada de TempStore. Resolve a implementacao por plataforma sem
// que o nucleo toque dart:io (docs/02-arquitetura.md §2.4).
library;

export 'temp_store_api.dart';

// Em backend/Flutter (dart.library.io) usa a impl. dart:io; caso contrario
// (web/default) usa a impl. em memoria.
import 'temp_store_memory.dart'
    if (dart.library.io) 'temp_store_io.dart';

import 'temp_store_api.dart';

/// Cria o TempStore adequado a plataforma atual.
TempStore createTempStore() => createTempStoreImpl();
