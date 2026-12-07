import 'dart:io';

import 'package:flutter_perf/src/config.dart';
import 'package:flutter_perf/src/fix/fix.dart';
import 'package:flutter_perf/src/fix/fixer.dart';
import 'package:flutter_perf/src/fix/image_fix.dart';
import 'package:flutter_perf/src/fix/list_fix.dart';

/// [items] minus those a person marked as fine with `// flutter_perf: ignore` (or
/// `// flutter_perf: ignore eager_list`) on the finding's line or the line above.
List<PerfItem> withoutIgnored(List<PerfItem> items, String source) {
  final List<String> lines = source.split('\n');
  bool ignored(PerfItem i) {
    for (final int n in <int>[i.line - 1, i.line - 2]) {
      if (n < 0 || n >= lines.length) continue;
      final RegExpMatch? m = RegExp(
        r'//\s*flutter_perf:\s*ignore\b([ \t]+([a-z_]+))?',
      ).firstMatch(lines[n]);
      if (m != null && (m.group(2) == null || m.group(2) == i.rule))
        return true;
    }
    return false;
  }

  return <PerfItem>[
    for (final PerfItem i in items)
      if (!ignored(i)) i,
  ];
}

/// The code findings for every Dart file under lib/, keyed by path relative to the project.
class CodeScan {
  CodeScan(this.items);

  /// Scans `<root>/lib`, skipping generated files, perf.yaml excludes and the app's own image widget.
  factory CodeScan.run(PerfConfig config) {
    final PerfFixer fixer = PerfFixer(config.imageWidget, config.typesRequired);
    final String? widgetFile = switch (config.imageWidget?.import) {
      final String i when i.startsWith('package:${config.package}/') =>
        'lib/${i.substring('package:${config.package}/'.length)}',
      _ => null,
    };
    final Directory lib = Directory('${config.root}/lib');
    final Map<String, List<PerfItem>> items = <String, List<PerfItem>>{};
    if (!lib.existsSync()) return CodeScan(items);
    final List<File> files =
        lib
            .listSync(recursive: true)
            .whereType<File>()
            .where((File f) => f.path.endsWith('.dart'))
            .toList()
          ..sort((File a, File b) => a.path.compareTo(b.path));
    for (final File f in files) {
      final String rel = f.path
          .substring(config.root.length + 1)
          .replaceAll(r'\', '/');
      if (!config.inScope(rel) || rel == widgetFile) continue;
      final String source = f.readAsStringSync();
      final List<PerfItem> found = withoutIgnored(fixer.plan(source), source);
      if (found.isNotEmpty) items[rel] = found;
    }
    return CodeScan(items);
  }

  final Map<String, List<PerfItem>> items;

  int count(String rule) => items.values
      .expand((List<PerfItem> l) => l)
      .where((PerfItem i) => i.rule == rule)
      .length;

  int get autoCount => items.values
      .expand((List<PerfItem> l) => l)
      .where((PerfItem i) => i.auto)
      .length;

  Map<String, num> get metrics => <String, num>{
    'eager_lists': count(eagerListRule),
    'full_size_images': count(fullSizeImageRule),
  };

  /// One line per finding: `path:line: [rule] problem`.
  List<String> get lines => <String>[
    for (final MapEntry<String, List<PerfItem>> e in items.entries)
      for (final PerfItem i in e.value)
        '${e.key}:${i.line}: [${i.rule}] ${i.problem}',
  ];
}
