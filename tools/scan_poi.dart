import 'dart:io';

void main() {
  final poiRoot = Directory('referencias/poi');
  if (!poiRoot.existsSync()) {
    print('POI references root not found');
    return;
  }

  print('=== SCANNING APACHE POI PACKAGES ===');
  final javaFiles = poiRoot
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.java') && f.path.contains('src${Platform.pathSeparator}main${Platform.pathSeparator}java'))
      .toList();

  final packageMap = <String, int>{};
  for (final file in javaFiles) {
    // Extract package after org/apache/poi
    final normPath = file.path.replaceAll('\\', '/');
    final match = RegExp(r'org/apache/poi/([^/]+)').firstMatch(normPath);
    if (match != null) {
      final pkg = match.group(1)!;
      packageMap[pkg] = (packageMap[pkg] ?? 0) + 1;
    }
  }

  print('--- TOP LEVEL PACKAGES ---');
  final sortedKeys = packageMap.keys.toList()..sort();
  for (final k in sortedKeys) {
    print('  $k: ${packageMap[k]} files');
  }
}
