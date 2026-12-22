import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gallerie/widgets/world_wonders.dart';

void main() {
  group('WonderUserState', () {
    test('round-trips assignedPhotoIds and albumUnlinked in JSON', () {
      const state = WonderUserState(
        manualVisited: true,
        assignedAlbumId: 'album_12',
        albumUnlinked: true,
        assignedPhotoIds: [101, 202, 303],
      );

      final json = state.toJson();
      final decoded = WonderUserState.fromJson(json);

      expect(decoded.manualVisited, isTrue);
      expect(decoded.assignedAlbumId, 'album_12');
      expect(decoded.albumUnlinked, isTrue);
      expect(decoded.assignedPhotoIds, [101, 202, 303]);
    });

    test('fromJson remains backwards compatible without assignedPhotoIds', () {
      final decoded = WonderUserState.fromJson({
        'manualVisited': true,
        'assignedAlbumId': 'album_legacy',
      });

      expect(decoded.manualVisited, isTrue);
      expect(decoded.assignedAlbumId, 'album_legacy');
      expect(decoded.albumUnlinked, isFalse);
      expect(decoded.assignedPhotoIds, isEmpty);
    });

    test('copyWith preserves assignedPhotoIds when updating other fields', () {
      const initial = WonderUserState(
        manualVisited: false,
        assignedAlbumId: 'album_1',
        assignedPhotoIds: [42, 99],
      );

      final updated = initial.copyWith(manualVisited: true);

      expect(updated.manualVisited, isTrue);
      expect(updated.assignedAlbumId, 'album_1');
      expect(updated.assignedPhotoIds, [42, 99]);
    });
  });

  group('showAssignWonderDialog', () {
    testWidgets('lists wonders, marks assigned photo, and returns selected wonder id', (tester) async {
      String? selectedId;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  selectedId = await showAssignWonderDialog(
                    context,
                    photoId: 77,
                    photoTitle: 'IMG_0077.JPG',
                    wonderStates: const {
                      'petra': WonderUserState(
                        manualVisited: true,
                        assignedPhotoIds: [77],
                      ),
                    },
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Assigner à une merveille'), findsOneWidget);
      expect(find.text('IMG_0077.JPG'), findsOneWidget);
      expect(find.text('Pétra'), findsOneWidget);
      expect(find.text('Carrousel'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Colisée');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Colisée de Rome'));
      await tester.pumpAndSettle();

      expect(selectedId, 'colosseum');
    });
  });

  group('wonderMatchesAlbumName', () {
    test('uses whole-word matching so Romain does not match Rome/Roma', () {
      final colosseum = kWorldWonders.firstWhere((w) => w.id == 'colosseum');
      expect(wonderMatchesAlbumName(colosseum, '2021-12 Noel chez eme et romain'), isFalse);
      expect(wonderMatchesAlbumName(colosseum, '2021-03 Chez Romain & Eme'), isFalse);
      expect(wonderMatchesAlbumName(colosseum, 'Promenade du dimanche'), isFalse);
      expect(wonderMatchesAlbumName(colosseum, 'Voyage à Rome 2024'), isTrue);
      expect(wonderMatchesAlbumName(colosseum, 'Roma - Colisée'), isTrue);

      final tajMahal = kWorldWonders.firstWhere((w) => w.id == 'taj_mahal');
      expect(wonderMatchesAlbumName(tajMahal, 'Repas dinde de Noël'), isFalse);
      expect(wonderMatchesAlbumName(tajMahal, 'Sagrada Familia'), isFalse);
      expect(wonderMatchesAlbumName(tajMahal, 'Voyage en Inde'), isTrue);
      expect(wonderMatchesAlbumName(tajMahal, 'Taj Mahal Agra'), isTrue);
    });
  });

  group('New7Wonders of Nature', () {
    test('contains all 7 natural wonders with descriptions and images', () {
      final nature = kWorldWonders.where((w) => w.category == WonderCategory.nature).toList();
      expect(nature.length, 7);
      expect(
        nature.map((w) => w.id),
        containsAll([
          'amazon_rainforest',
          'halong_bay',
          'iguazu_falls',
          'jeju_island',
          'komodo_island',
          'puerto_princesa',
          'table_mountain',
        ]),
      );
      for (final w in nature) {
        expect(w.description.length, greaterThan(60));
        expect(w.imageUrl, startsWith('https://commons.wikimedia.org/'));
      }
      for (final w in kWorldWonders) {
        final f = File(w.assetImagePath);
        expect(f.existsSync(), isTrue, reason: 'Missing bundled image for ${w.id}');
        expect(f.lengthSync(), greaterThan(5000), reason: 'Empty bundled image for ${w.id}');
      }
    });

    testWidgets('showAssignWonderToAlbumDialog lists nature wonders and returns picked id', (tester) async {
      String? picked;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  picked = await showAssignWonderToAlbumDialog(
                    context,
                    albumId: 'alb_iguazu',
                    albumName: 'Voyage Brésil & Argentine',
                    wonderStates: const {
                      'iguazu_falls': WonderUserState(manualVisited: true, assignedAlbumId: 'alb_iguazu'),
                    },
                  );
                },
                child: const Text('Assign'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Assign'));
      await tester.pumpAndSettle();

      expect(find.text('7 NOUVELLES MERVEILLES DE LA NATURE'), findsOneWidget);
      expect(find.text('Chutes d\'Iguazú'), findsOneWidget);
      expect(find.text('Associé'), findsOneWidget);

      await tester.tap(find.text('Baie d\'Ha Long'));
      await tester.pumpAndSettle();
      expect(picked, 'halong_bay');
    });
  });
}
