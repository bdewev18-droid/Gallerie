import 'package:flutter_test/flutter_test.dart';
import 'package:gallerie/widgets/compare_photos_screen.dart';

void main() {
  group('ComparePhotosHelper', () {
    test('finds only contiguous runs of >= 2 marked items', () {
      final items = ['A', 'B?', 'C?', 'D?', 'E', 'F?', 'G', 'H?', 'I?'];
      final groups = ComparePhotosHelper.findConsecutiveGroups<String>(
        items,
        (s) => s.endsWith('?'),
      );
      expect(groups, [
        ['B?', 'C?', 'D?'],
        ['H?', 'I?'],
      ]);
    });

    test('findConsecutiveGroupAtIndex returns only the adjacent run containing index', () {
      final items = ['A', 'B?', 'C?', 'D?', 'E', 'F?', 'G', 'H?', 'I?'];
      expect(
        ComparePhotosHelper.findConsecutiveGroupAtIndex(items, 2, (s) => s.endsWith('?')),
        ['B?', 'C?', 'D?'],
      );
      // Isolated single '?' returns null
      expect(
        ComparePhotosHelper.findConsecutiveGroupAtIndex(items, 5, (s) => s.endsWith('?')),
        isNull,
      );
      // Unmarked item returns null
      expect(
        ComparePhotosHelper.findConsecutiveGroupAtIndex(items, 4, (s) => s.endsWith('?')),
        isNull,
      );
      // Second separate run only includes H? and I?
      expect(
        ComparePhotosHelper.findConsecutiveGroupAtIndex(items, 8, (s) => s.endsWith('?')),
        ['H?', 'I?'],
      );
    });
  });
}
