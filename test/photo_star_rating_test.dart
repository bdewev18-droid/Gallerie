import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gallerie/main.dart';
import 'package:gallerie/widgets/folder_tree_picker.dart';

void main() {
  group('PhotoRatingRecord 2-state star migration', () {
    test('normalizes legacy 1..5 ratings to validated star (1) and 0 to unstarred (0)', () {
      expect(PhotoRatingRecord.parse('0:neutral').rating, 0);
      expect(PhotoRatingRecord.parse('0:neutral').isStarred, isFalse);

      for (final legacy in [1, 2, 3, 4, 5]) {
        final rec = PhotoRatingRecord.parse('$legacy:pick');
        expect(rec.rating, 1, reason: 'legacy $legacy stars should normalize to 1');
        expect(rec.isStarred, isTrue);
        expect(rec.status, PhotoFlagStatus.pick);
      }

      final rejected = PhotoRatingRecord.parse('3:reject');
      expect(rejected.rating, 1);
      expect(rejected.status, PhotoFlagStatus.reject);
    });
  });

  group('HierarchicalFolderPicker duplicate-to-album mode', () {
    testWidgets('hides root row when allowRootSelection is false and allows picking an album', (tester) async {
      String? picked;
      final nodes = const [
        FolderTreeNode(id: 'f_meilleures', name: '01 - Meilleures', parentId: null, isInYearsTree: false, isFolder: true),
        FolderTreeNode(id: 'a_best', name: 'Best Paysage', parentId: 'f_meilleures', isInYearsTree: false, isFolder: false),
        FolderTreeNode(id: 'f_pays', name: '02 - Pays', parentId: null, isInYearsTree: false, isFolder: true),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => HierarchicalFolderPicker(
                folders: nodes,
                yearsRootId: 'years_root',
                selectedFolderId: picked,
                allowRootSelection: false,
                emptySelectionLabel: 'Choisissez un album',
                onChanged: (id) => setState(() => picked = id),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Racine de Thématiques'), findsNothing);
      expect(find.text('Choisissez un album'), findsOneWidget);

      // Tapping parent folder selects it AND expands its children
      await tester.tap(find.text('01 - Meilleures'));
      await tester.pumpAndSettle();
      expect(picked, 'f_meilleures');
      expect(find.text('Best Paysage'), findsOneWidget);

      // Tapping sub-album selects it
      await tester.tap(find.text('Best Paysage'));
      await tester.pumpAndSettle();
      expect(picked, 'a_best');
    });
  });
}
