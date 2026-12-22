import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gallerie/services/cloud_sync_service.dart';
import 'package:gallerie/services/photo_edit_service.dart';
import 'package:gallerie/widgets/photo_editor_screen.dart';

void main() {
  group('PhotoEditSettings & PhotoEditService', () {
    test('round-trips full geometry and light/color adjustments in JSON', () {
      const settings = PhotoEditSettings(
        cropLeft: 0.1,
        cropTop: 0.15,
        cropRight: 0.85,
        cropBottom: 0.9,
        quarterTurns: 1,
        straightenDegrees: -4.5,
        flipHorizontal: true,
        aspectPreset: '16:9',
        exposure: 0.65,
        contrast: 0.25,
        highlights: -0.3,
        shadows: 0.4,
        temperature: 0.35,
        tint: -0.15,
        vibrance: 0.5,
        saturation: 0.2,
      );

      expect(settings.isIdentity, isFalse);
      expect(settings.hasCrop, isTrue);
      expect(settings.hasGeometry, isTrue);
      expect(settings.hasColorAdjustments, isTrue);

      final restored = PhotoEditSettings.tryParse(settings.encode());
      expect(restored, isNotNull);
      expect(restored!.cropLeft, closeTo(0.1, 0.001));
      expect(restored.cropTop, closeTo(0.15, 0.001));
      expect(restored.cropRight, closeTo(0.85, 0.001));
      expect(restored.cropBottom, closeTo(0.9, 0.001));
      expect(restored.quarterTurns, 1);
      expect(restored.straightenDegrees, closeTo(-4.5, 0.01));
      expect(restored.flipHorizontal, isTrue);
      expect(restored.aspectPreset, '16:9');
      expect(restored.exposure, closeTo(0.65, 0.01));
      expect(restored.contrast, closeTo(0.25, 0.01));
      expect(restored.highlights, closeTo(-0.3, 0.01));
      expect(restored.shadows, closeTo(0.4, 0.01));
      expect(restored.temperature, closeTo(0.35, 0.01));
      expect(restored.tint, closeTo(-0.15, 0.01));
      expect(restored.vibrance, closeTo(0.5, 0.01));
      expect(restored.saturation, closeTo(0.2, 0.01));
    });

    test('buildColorMatrix produces identity for default settings and valid 20-element matrix', () {
      final idMatrix = PhotoEditSettings.identity.buildColorMatrix();
      expect(idMatrix.length, 20);
      expect(idMatrix[0], closeTo(1.0, 0.0001));
      expect(idMatrix[6], closeTo(1.0, 0.0001));
      expect(idMatrix[12], closeTo(1.0, 0.0001));
      expect(idMatrix[18], closeTo(1.0, 0.0001));
      expect(idMatrix[4], closeTo(0.0, 0.0001));

      const bright = PhotoEditSettings(exposure: 1.0);
      final brightMatrix = bright.buildColorMatrix();
      expect(brightMatrix[0], greaterThan(1.3));

      const bw = PhotoEditSettings(saturation: -1.0);
      final bwMatrix = bw.buildColorMatrix();
      // In grayscale, R, G, B rows have identical Rec.709 coefficients
      expect(bwMatrix[0], closeTo(bwMatrix[5], 0.0001));
      expect(bwMatrix[0], closeTo(bwMatrix[10], 0.0001));
    });

    test('parseFromCustomAlbums extracts active edits and removes deleted ones', () {
      const edit42 = PhotoEditSettings(exposure: 0.5, quarterTurns: 2);
      final parsed = PhotoEditService.parseFromCustomAlbums([
        CustomAlbumRecord(
          id: '__edit__42',
          name: edit42.encode(),
          parentId: PhotoEditService.metaParentId,
          isFolder: false,
          isDeleted: false,
        ),
        const CustomAlbumRecord(
          id: '__edit__99',
          name: '{"ex":0.5}',
          parentId: PhotoEditService.metaParentId,
          isFolder: false,
          isDeleted: true,
        ),
        const CustomAlbumRecord(
          id: 'custom_1234',
          name: 'Vacances',
          parentId: null,
          isFolder: false,
          isDeleted: false,
        ),
      ]);

      expect(parsed.keys, [42]);
      expect(parsed[42]!.exposure, closeTo(0.5, 0.01));
      expect(parsed[42]!.quarterTurns, 2);
    });
  });

  group('PhotoEditorScreen widget', () {
    testWidgets('allows aspect preset, rotation, color preset and saves PhotoEditSettings', (tester) async {
      PhotoEditSettings? saved;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () async {
                  saved = await Navigator.of(ctx).push<PhotoEditSettings>(
                    MaterialPageRoute(
                      builder: (_) => const PhotoEditorScreen(
                        imageUrl: 'https://example.com/photo.jpg',
                        filename: 'IMG_2026.jpg',
                        imageWidth: 1600,
                        imageHeight: 1200,
                      ),
                    ),
                  );
                },
                child: const Text('Open Editor'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Editor'));
      await tester.pumpAndSettle();

      // Crop tab controls
      expect(find.text('FORMAT DE CADRAGE'), findsOneWidget);
      await tester.tap(find.text('1:1'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('+90°'));
      await tester.pumpAndSettle();

      // Switch to Light & Color tab
      await tester.tap(find.text('Lumière & Couleur'));
      await tester.pumpAndSettle();
      expect(find.text('PRÉRÉGLAGES RAPIDES'), findsOneWidget);

      await tester.tap(find.text('Noir & Blanc'));
      await tester.pumpAndSettle();

      // Save
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();

      expect(saved, isNotNull);
      expect(saved!.aspectPreset, '1:1');
      expect(saved!.quarterTurns, 1);
      expect(saved!.saturation, closeTo(-1.0, 0.01));
      expect(saved!.hasCrop, isTrue);
    });
  });
}
