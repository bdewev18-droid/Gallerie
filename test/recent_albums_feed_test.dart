import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gallerie/widgets/recent_albums_feed.dart';

void main() {
  group('News feed start date cutoff (December 2026)', () {
    test('rejects null and dates before 2026-12-01, accepts >= 2026-12-01', () {
      expect(isEligibleForNewsFeed(null), isFalse);
      expect(isEligibleForNewsFeed(DateTime.utc(2026, 11, 30, 23, 59, 59)), isFalse);
      expect(isEligibleForNewsFeed(DateTime.utc(2025, 8, 15)), isFalse);
      expect(isEligibleForNewsFeed(DateTime.utc(2026, 12, 1, 0, 0, 0)), isTrue);
      expect(isEligibleForNewsFeed(DateTime.utc(2026, 12, 22, 10, 0, 0)), isTrue);
    });
  });

  group('RecentAlbumsFeed hide/unhide actions', () {
    testWidgets('triggers onHideAlbum and allows unhiding from hidden dialog', (tester) async {
      String? hiddenId;
      String? unhiddenId;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RecentAlbumsFeed(
              items: [
                RecentAlbumFeedItem(
                  albumId: 'alb_1',
                  title: 'Noël 2026',
                  isFolder: false,
                  mediaCount: 12,
                  createdAt: DateTime.utc(2026, 12, 20),
                ),
              ],
              hiddenItems: [
                RecentAlbumFeedItem(
                  albumId: 'alb_old_rename',
                  title: 'Renommage ancien dossier',
                  isFolder: false,
                  mediaCount: 4,
                  createdAt: DateTime.utc(2026, 12, 10),
                ),
              ],
              onOpenAlbum: (_) {},
              onHideAlbum: (id) => hiddenId = id,
              onUnhideAlbum: (id) => unhiddenId = id,
            ),
          ),
        ),
      );

      expect(find.text('Noël 2026'), findsOneWidget);

      // Tap hide button on visible card
      await tester.tap(find.byTooltip('Masquer cette nouveauté pour tous'));
      await tester.pumpAndSettle();
      expect(hiddenId, 'alb_1');

      // Open hidden items dialog and restore
      await tester.tap(find.byTooltip('Voir les nouveautés masquées'));
      await tester.pumpAndSettle();
      expect(find.text('Renommage ancien dossier'), findsOneWidget);

      await tester.tap(find.text('Réafficher'));
      await tester.pumpAndSettle();
      expect(unhiddenId, 'alb_old_rename');
    });
  });
}
