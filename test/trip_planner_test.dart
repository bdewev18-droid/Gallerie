import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gallerie/services/cloud_sync_service.dart';
import 'package:gallerie/services/trip_planner_service.dart';
import 'package:gallerie/widgets/trip_planner_screen.dart';

void main() {
  group('TripPlannerService models & storage', () {
    test('detects document kinds for Word, Excel, PDF and Google Docs/Sheets/Slides', () {
      expect(TripDocKindX.detect(fileName: 'billets.pdf'), TripDocKind.pdf);
      expect(TripDocKindX.detect(fileName: 'programme.docx'), TripDocKind.word);
      expect(TripDocKindX.detect(fileName: 'budget.xlsx'), TripDocKind.excel);
      expect(
        TripDocKindX.detect(url: 'https://docs.google.com/document/d/abc/edit'),
        TripDocKind.googleDocs,
      );
      expect(
        TripDocKindX.detect(url: 'https://docs.google.com/spreadsheets/d/xyz/edit'),
        TripDocKind.googleSheets,
      );
      expect(
        TripDocKindX.detect(url: 'https://docs.google.com/presentation/d/123/edit'),
        TripDocKind.googleSlides,
      );
      expect(
        TripDocKindX.detect(url: 'https://drive.google.com/file/d/456/view'),
        TripDocKind.googleDrive,
      );
    });

    test('round-trips TripPlan JSON including items and daily planning', () {
      final plan = TripPlan(
        id: 'trip_1',
        title: 'Japon 2027',
        destination: 'Tokyo · Kyoto',
        emoji: '🇯🇵',
        startDateIso: '2027-04-10',
        endDateIso: '2027-04-24',
        accentColorHex: 0xFF0D9488,
        items: const [
          TripPrepItem(
            id: 'note_1',
            section: TripSection.yAller,
            type: TripItemType.note,
            title: 'Garage voiture Roissy',
            content: 'Parking P3 Eco, code 4829',
            categoryTag: 'Garage voiture',
            createdAtMs: 1000,
            updatedAtMs: 1000,
          ),
          TripPrepItem(
            id: 'link_1',
            section: TripSection.surPlace,
            type: TripItemType.link,
            title: 'Vol interne Tokyo -> Okinawa',
            url: 'https://www.ana.co.jp',
            categoryTag: 'Vol interne',
            dayId: 'day_1',
            createdAtMs: 2000,
            updatedAtMs: 2000,
          ),
          TripPrepItem(
            id: 'doc_1',
            section: TripSection.retour,
            type: TripItemType.document,
            title: 'Billets retour PDF',
            driveId: 'drive_abc',
            fileName: 'retour.pdf',
            docKind: TripDocKind.pdf,
            categoryTag: 'Billet retour',
            createdAtMs: 3000,
            updatedAtMs: 3000,
          ),
        ],
        days: const [
          TripDayPlan(
            id: 'day_1',
            dayNumber: 1,
            dateLabel: 'Sam 10 avr.',
            theme: 'Arrivée & Shibuya',
            emoji: '🏮',
            activities: [
              TripDayActivity(
                id: 'act_1',
                timeLabel: '14:00',
                title: 'Check-in hôtel',
                isDone: true,
              ),
            ],
          ),
        ],
        createdAtMs: 1000,
        updatedAtMs: 4000,
      );

      final raw = TripPlannerStorage.encodeList([plan]);
      final decoded = TripPlannerStorage.decodeList(raw);
      expect(decoded, hasLength(1));
      final p = decoded.first;
      expect(p.title, 'Japon 2027');
      expect(p.itemsForSection(TripSection.yAller), hasLength(1));
      expect(p.itemsForSection(TripSection.surPlace), hasLength(1));
      expect(p.itemsForSection(TripSection.retour), hasLength(1));
      expect(p.itemsForDay('day_1'), hasLength(1));
      expect(p.days.first.theme, 'Arrivée & Shibuya');
      expect(p.days.first.activities.first.isDone, isTrue);
      expect(p.items.last.openableUrl, 'https://drive.google.com/file/d/drive_abc/view');
    });

    test('mergePlans keeps newest updatedAtMs and filters meta records', () {
      final metaRec = CustomAlbumRecord(
        id: TripPlannerStorage.metaRecordId,
        name: '[]',
        parentId: TripPlannerStorage.metaParentId,
        isFolder: false,
      );
      expect(TripPlannerStorage.isMetaRecord(metaRec), isTrue);

      const oldCloud = TripPlan(
        id: 't1',
        title: 'Ancien titre',
        createdAtMs: 100,
        updatedAtMs: 200,
      );
      const newerLocal = TripPlan(
        id: 't1',
        title: 'Nouveau titre',
        createdAtMs: 100,
        updatedAtMs: 500,
      );
      const cloudOnly = TripPlan(
        id: 't2',
        title: 'Grèce',
        createdAtMs: 150,
        updatedAtMs: 300,
      );

      final merged = TripPlannerStorage.mergePlans([newerLocal], [oldCloud, cloudOnly]);
      expect(merged.map((p) => p.id), ['t1', 't2']);
      expect(merged.first.title, 'Nouveau titre');
    });

    test('countdownLabel formats future, today and ongoing trips', () {
      final now = DateTime(2026, 6, 1);
      const future = TripPlan(
        id: 'f',
        title: 'Future',
        startDateIso: '2026-06-11',
        createdAtMs: 1,
        updatedAtMs: 1,
      );
      expect(future.countdownLabel(now: now), 'J-10');

      const today = TripPlan(
        id: 't',
        title: 'Today',
        startDateIso: '2026-06-01',
        createdAtMs: 1,
        updatedAtMs: 1,
      );
      expect(today.countdownLabel(now: now), "C'est aujourd'hui !");

      const ongoing = TripPlan(
        id: 'o',
        title: 'Ongoing',
        startDateIso: '2026-05-28',
        endDateIso: '2026-06-05',
        createdAtMs: 1,
        updatedAtMs: 1,
      );
      expect(ongoing.countdownLabel(now: now), 'En voyage !');
    });
  });

  group('TripPlannerScreen widget', () {
    testWidgets('shows empty state and navigates chapters with daily planning', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: TripPlannerScreen(initialPlans: []),
        ),
      );
      expect(find.text('Prépare ton prochain voyage !'), findsOneWidget);
      expect(find.text('Créer mon premier carnet'), findsOneWidget);

      final plan = TripPlan(
        id: 'trip_demo',
        title: 'Crète en famille',
        destination: 'Héraklion · La Canée',
        emoji: '🇬🇷',
        items: const [
          TripPrepItem(
            id: 'n1',
            section: TripSection.yAller,
            type: TripItemType.note,
            title: 'Parking P3 Roissy',
            content: 'Réservation confirmée',
            categoryTag: 'Garage voiture',
            createdAtMs: 10,
            updatedAtMs: 10,
          ),
          TripPrepItem(
            id: 'r1',
            section: TripSection.retour,
            type: TripItemType.note,
            title: 'Vol retour 18h30',
            content: 'Terminal 2',
            categoryTag: 'Billet retour',
            createdAtMs: 20,
            updatedAtMs: 20,
          ),
        ],
        days: const [
          TripDayPlan(
            id: 'd1',
            dayNumber: 1,
            theme: 'Lagon de Balos',
            emoji: '🏖️',
          ),
        ],
        createdAtMs: 10,
        updatedAtMs: 20,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: TripPlannerScreen(
            key: const ValueKey('populated_trip'),
            initialPlans: [plan],
          ),
        ),
      );

      expect(find.text('Crète en famille'), findsOneWidget);
      expect(find.text('Parking P3 Roissy'), findsOneWidget);

      // Switch to "Sur place" -> shows daily planning with theme
      await tester.tap(find.text('Sur place'));
      await tester.pumpAndSettle();
      expect(find.text('JOUR 1'), findsOneWidget);
      expect(find.text('Lagon de Balos'), findsOneWidget);

      // Switch to "Retour"
      await tester.tap(find.text('Retour'));
      await tester.pumpAndSettle();
      expect(find.text('Vol retour 18h30'), findsOneWidget);
    });
  });
}
