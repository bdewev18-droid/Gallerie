import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gallerie/services/share_service.dart';
import 'package:gallerie/widgets/photos_by_person_tab.dart';

class _FakePhoto {
  final int id;
  final String captureDate;
  final String? addedByEmail;
  final String? addedByName;

  const _FakePhoto({
    required this.id,
    required this.captureDate,
    this.addedByEmail,
    this.addedByName,
  });
}

void main() {
  group('PhotosByPerson helpers', () {
    test('buildAdminContributors lists admins sorted alphabetically', () {
      final contributors = buildAdminContributors(const [
        AdminProfile(email: 'emeline@example.com', name: 'Emeline'),
        AdminProfile(email: 'chloe@example.com', name: 'Chloé'),
        AdminProfile(email: 'benjamin@example.com', name: 'Benjamin'),
      ]);

      expect(contributors.map((c) => c.name).toList(), ['Benjamin', 'Chloé', 'Emeline']);
      expect(contributors.map((c) => c.initials).toList(), ['B', 'C', 'E']);
    });

    test('doesPhotoBelongToPerson matches email first and accent-insensitive name fallback', () {
      final chloe = buildAdminContributors(const [
        AdminProfile(email: 'chloe@example.com', name: 'Chloé'),
      ]).first;

      expect(
        doesPhotoBelongToPerson(
          addedByEmail: 'CHLOE@example.com',
          addedByName: 'Autre Nom',
          person: chloe,
        ),
        isTrue,
      );
      expect(
        doesPhotoBelongToPerson(
          addedByEmail: 'benjamin@example.com',
          addedByName: 'Chloé',
          person: chloe,
        ),
        isFalse,
      );
      expect(
        doesPhotoBelongToPerson(
          addedByEmail: null,
          addedByName: 'Chloe',
          person: chloe,
        ),
        isTrue,
      );
      expect(
        doesPhotoBelongToPerson(
          addedByEmail: '',
          addedByName: 'Chloé D.',
          person: chloe,
        ),
        isTrue,
      );
    });

    test('extractPhotoDayKey and groupPhotosByDay order days newest-first with unknown last', () {
      final items = const [
        _FakePhoto(id: 1, captureDate: '2026-08-01 10:00:00'),
        _FakePhoto(id: 2, captureDate: '2026:08:03 14:20:00'),
        _FakePhoto(id: 3, captureDate: ''),
        _FakePhoto(id: 4, captureDate: '2026-08-03 09:00:00'),
      ];

      final grouped = groupPhotosByDay<_FakePhoto>(
        items,
        getDayKey: (p) => extractPhotoDayKey(
          captureDate: p.captureDate,
          dateFolder: '',
          year: 'unknown_date',
        ),
      );

      expect(grouped.keys.toList(), ['2026-08-03', '2026-08-01', 'Date inconnue']);
      expect(grouped['2026-08-03']!.length, 2);
      expect(formatFrenchDayLabel('2026-12-22'), 'Mardi 22 déc. 2026');
    });
  });

  group('PhotosByPersonTab widget', () {
    testWidgets('shows admins, counts, switches person and toggles Galerie / Par jour', (tester) async {
      final contributors = buildAdminContributors(const [
        AdminProfile(email: 'benjamin@example.com', name: 'Benjamin'),
        AdminProfile(email: 'chloe@example.com', name: 'Chloé'),
        AdminProfile(email: 'emeline@example.com', name: 'Emeline'),
      ]);

      final chloePhotos = List.generate(
        15,
        (i) => _FakePhoto(
          id: i + 1,
          captureDate: i < 5 ? '2026-08-02 12:00:00' : '2026-08-01 12:00:00',
          addedByEmail: 'chloe@example.com',
          addedByName: 'Chloé',
        ),
      );

      final photosByPersonId = <String, List<_FakePhoto>>{
        'benjamin@example.com': const [],
        'chloe@example.com': chloePhotos,
        'emeline@example.com': const [
          _FakePhoto(id: 100, captureDate: '2026-08-05 18:00:00', addedByEmail: 'emeline@example.com'),
        ],
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PhotosByPersonTab<_FakePhoto>(
              contributors: contributors,
              photosByPersonId: photosByPersonId,
              initialSelectedPersonId: 'chloe@example.com',
              isVideoMode: false,
              getDayKey: (p) => extractPhotoDayKey(
                captureDate: p.captureDate,
                dateFolder: '',
                year: '2026',
              ),
              getThumbnailUrl: (_) => null,
              isVideo: (_) => false,
              galleryBuilder: (_, items, person) => Center(
                child: Text('GALERIE_${person.name}_${items.length}'),
              ),
              onOpenPhoto: (_, __) {},
            ),
          ),
        ),
      );

      expect(find.text('Benjamin'), findsOneWidget);
      expect(find.text('Chloé'), findsOneWidget);
      expect(find.text('Emeline'), findsOneWidget);
      expect(find.text('15 photos'), findsOneWidget);
      expect(find.text('GALERIE_Chloé_15'), findsOneWidget);

      // Switch to Par jour mode
      await tester.tap(find.text('Par jour'));
      await tester.pumpAndSettle();
      expect(find.text('Dimanche 2 août 2026'), findsOneWidget);
      expect(find.text('Samedi 1 août 2026'), findsOneWidget);

      // Switch to Benjamin (0 photos)
      await tester.tap(find.text('Benjamin'));
      await tester.pumpAndSettle();
      expect(find.text('Aucune photo conservée pour Benjamin'), findsOneWidget);
    });
  });
}
