import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gallerie/widgets/folder_tree_picker.dart';

void main() {
  const yearsRoot = 'years_root';
  final sampleFolders = const [
    FolderTreeNode(id: 'voyages', name: 'Voyages', parentId: null, isInYearsTree: false),
    FolderTreeNode(id: 'france', name: 'France', parentId: 'voyages', isInYearsTree: false),
    FolderTreeNode(id: 'y2025', name: '2025', parentId: yearsRoot, isInYearsTree: true),
    FolderTreeNode(id: 'dec2025', name: '12 - Décembre', parentId: 'y2025', isInYearsTree: true),
    FolderTreeNode(id: 'y2026', name: '2026', parentId: yearsRoot, isInYearsTree: true),
    FolderTreeNode(id: 'dec2026', name: '12 - Décembre', parentId: 'y2026', isInYearsTree: true),
  ];

  test('buildFolderBreadcrumb returns full hierarchy path', () {
    final map = {for (final f in sampleFolders) f.id: f};
    expect(
      buildFolderBreadcrumb(folderId: null, foldersById: map, yearsRootId: yearsRoot),
      'Thématiques (Racine)',
    );
    expect(
      buildFolderBreadcrumb(folderId: yearsRoot, foldersById: map, yearsRootId: yearsRoot),
      'Années (Racine)',
    );
    expect(
      buildFolderBreadcrumb(folderId: 'france', foldersById: map, yearsRootId: yearsRoot),
      'Thématiques › Voyages › France',
    );
    expect(
      buildFolderBreadcrumb(folderId: 'dec2026', foldersById: map, yearsRootId: yearsRoot),
      'Années › 2026 › 12 - Décembre',
    );
  });

  testWidgets('HierarchicalFolderPicker switches Thématiques/Années, expands levels and shows breadcrumbs',
      (tester) async {
    String? selectedId;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (ctx, setState) => HierarchicalFolderPicker(
              folders: sampleFolders,
              yearsRootId: yearsRoot,
              selectedFolderId: selectedId,
              onChanged: (id) => setState(() => selectedId = id),
            ),
          ),
        ),
      ),
    );

    // Starts on Thématiques
    expect(find.text('Racine de Thématiques'), findsOneWidget);
    expect(find.text('Voyages'), findsOneWidget);
    expect(find.text('France'), findsNothing); // collapsed initially

    // Expand Voyages -> reveals France
    await tester.tap(find.byIcon(Icons.chevron_right_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('France'), findsOneWidget);

    // Switch to Années
    await tester.tap(find.text('Années'));
    await tester.pumpAndSettle();
    expect(find.text('2026'), findsOneWidget);
    expect(find.text('2025'), findsOneWidget);

    // Search "décembre" shows disambiguated full paths for both years
    await tester.enterText(find.byType(TextField), 'décembre');
    await tester.pumpAndSettle();
    expect(find.text('Années › 2026 › 12 - Décembre'), findsOneWidget);
    expect(find.text('Années › 2025 › 12 - Décembre'), findsOneWidget);

    await tester.tap(find.text('Années › 2026 › 12 - Décembre'));
    await tester.pumpAndSettle();
    expect(selectedId, 'dec2026');
  });
}
