import 'package:flutter_perf/src/fix/fix.dart';
import 'package:flutter_perf/src/measure/code_scan.dart';
import 'package:test/test.dart';

void main() {
  const String source = '''
a
// flutter_perf: ignore eager_list - five filter chips
b
c // flutter_perf: ignore
d
// flutter_perf: ignore full_size_image
e
''';
  PerfItem at(int line, String rule) =>
      PerfItem(rule: rule, line: line, problem: '');

  test('an ignore comment on the line or the line above hides a finding', () {
    final List<PerfItem> kept = withoutIgnored(<PerfItem>[
      at(3, 'eager_list'),
      at(4, 'full_size_image'),
      at(5, 'eager_list'),
      at(7, 'eager_list'),
      at(1, 'eager_list'),
    ], source);
    // Line 7 is under an ignore for a different rule; line 1 has none.
    expect(kept.map((PerfItem i) => i.line), <int>[7, 1]);
  });
}
