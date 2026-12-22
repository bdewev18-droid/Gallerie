import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gallerie/widgets/france_map.dart';

void main() {
  group('FranceAssignmentsStorage', () {
    test('encodes and decodes zone folder assignments cleanly', () {
      final raw = FranceAssignmentsStorage.encode({
        'dep_85': ['alb_1', 'alb_2', 'alb_1'],
        'reg_52': ['alb_3'],
        'dep_empty': [],
      });

      final decoded = FranceAssignmentsStorage.decode(raw);
      expect(decoded.keys, containsAll(['dep_85', 'reg_52']));
      expect(decoded.containsKey('dep_empty'), isFalse);
      expect(decoded['dep_85'], ['alb_1', 'alb_2']);
      expect(decoded['reg_52'], ['alb_3']);
    });
  });

  group('France GeoJSON assets', () {
    test('france_regions.json and france_departements.json parse and contain Paris & Vendee', () {
      final regionsRaw = jsonDecode(File('assets/data/france_regions.json').readAsStringSync()) as List<dynamic>;
      final deptsRaw = jsonDecode(File('assets/data/france_departements.json').readAsStringSync()) as List<dynamic>;

      final regions = regionsRaw
          .map((e) => FranceZoneGeo.fromJson(e as Map<String, dynamic>, FranceZoneKind.region))
          .toList();
      final depts = deptsRaw
          .map((e) => FranceZoneGeo.fromJson(e as Map<String, dynamic>, FranceZoneKind.department))
          .toList();

      expect(regions.length, 13);
      expect(depts.length, 96);

      final idf = regions.firstWhere((r) => r.code == '11');
      final paris = depts.firstWhere((d) => d.code == '75');
      final vendee = depts.firstWhere((d) => d.code == '85');

      expect(idf.containsPoint(48.8566, 2.3522), isTrue);
      expect(paris.containsPoint(48.8566, 2.3522), isTrue);
      expect(vendee.containsPoint(48.8566, 2.3522), isFalse);
      expect(vendee.regionCode, '52');
    });
  });

  group('showPickFranceFolderDialog', () {
    testWidgets('filters French folders by default and can switch to all folders', (tester) async {
      String? picked;
      const folders = [
        FranceFolderOption(
          id: 'fr_vendee',
          name: 'France - Vendée',
          pathLabel: '02 - Pays › France',
          isFrench: true,
          photoCount: 42,
          videoCount: 3,
        ),
        FranceFolderOption(
          id: 'es_barca',
          name: 'Espagne Barcelone',
          pathLabel: '02 - Pays',
          isFrench: false,
          photoCount: 15,
          videoCount: 0,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  picked = await showPickFranceFolderDialog(
                    context,
                    zoneLabel: '85 · Vendée',
                    availableFolders: folders,
                    alreadyAssignedIds: const {},
                  );
                },
                child: const Text('Pick'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Pick'));
      await tester.pumpAndSettle();

      expect(find.text('France - Vendée'), findsOneWidget);
      expect(find.text('Espagne Barcelone'), findsNothing);

      await tester.tap(find.text('Tous les dossiers'));
      await tester.pumpAndSettle();
      expect(find.text('Espagne Barcelone'), findsOneWidget);

      await tester.tap(find.text('France - Vendée'));
      await tester.pumpAndSettle();
      expect(picked, 'fr_vendee');
    });
  });
}
