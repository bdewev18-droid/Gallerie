import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gallerie/main.dart' show PhotoGridScreen;
import 'package:gallerie/services/cloud_sync_service.dart';
import 'package:gallerie/services/share_service.dart';
import 'package:gallerie/widgets/viewer_home_screen.dart';

void main() {
  group('Alternative viewer accounts & 80% email masking', () {
    test('maskEmail80 masks 80% of characters while preserving length', () {
      const email = 'jmv-genot@orange.fr'; // 19 chars -> 4 visible (indices 0,5,10,15), 15 masked (~79%)
      final masked = CloudSyncService.maskEmail80(email);
      expect(masked.length, email.length);
      expect(masked, 'j••••e••••o••••e•••');

      const exact20 = '12345678901234567890'; // 20 chars -> 4 visible, 16 masked (exact 80%)
      final masked20 = CloudSyncService.maskEmail80(exact20);
      final bulletCount = masked20.split('').where((c) => c == '•').length;
      expect(bulletCount, 16);
    });

    test('matches Veronique and Berthin emails case-insensitively and rejects others', () {
      final vero = CloudSyncService.matchAlternativeViewer('  JMV-GENOT@ORANGE.FR ');
      expect(vero, isNotNull);
      expect(vero!.displayName, 'Véronique');

      final berthin1 = CloudSyncService.matchAlternativeViewer('berthingenot59@icould.com');
      expect(berthin1, isNotNull);
      expect(berthin1!.displayName, 'Berthin');

      final berthin2 = CloudSyncService.matchAlternativeViewer('berthingenot59@icloud.com');
      expect(berthin2, isNotNull);
      expect(berthin2!.displayName, 'Berthin');

      final daniel = CloudSyncService.matchAlternativeViewer('Daniel.Borowczyk@orange.fr');
      expect(daniel, isNotNull);
      expect(daniel!.displayName, 'Daniel');

      expect(CloudSyncService.matchAlternativeViewer('inconnu@gmail.com'), isNull);
    });

    test('alternative viewer auth can NEVER resolve to admin', () {
      const altSession = AuthUserSession(
        status: AuthStatus.signedIn,
        userId: 'alt_jmv-genot@orange.fr',
        email: 'jmv-genot@orange.fr',
        displayName: 'Véronique',
        isAlternativeViewerAuth: true,
      );

      // Even with empty admins (bootstrap mode) -> must be viewer, NOT admin
      const emptyState = ShareState();
      expect(emptyState.resolveRole(altSession), UserAccessRole.viewer);

      // Even if accidentally listed in adminsByEmail -> must STILL be viewer, NOT admin
      final accidentalAdminState = ShareState(
        adminsByEmail: {
          'jmv-genot@orange.fr': const AdminProfile(email: 'jmv-genot@orange.fr', name: 'Véronique'),
        },
      );
      expect(accidentalAdminState.resolveRole(altSession), UserAccessRole.viewer);

      // If explicitly suspended as viewer -> unauthorized
      final suspendedState = ShareState(
        viewersByEmail: {
          'jmv-genot@orange.fr': const ViewerProfile(
            email: 'jmv-genot@orange.fr',
            name: 'Véronique',
            validated: false,
          ),
        },
      );
      expect(suspendedState.resolveRole(altSession), UserAccessRole.unauthorized);
    });

    test('Berthin shares match across icould.com and icloud.com aliases', () {
      final shareId = ShareRecord.makeId(ShareTargetType.album, 'alb_1');
      final state = ShareState(
        viewersByEmail: {
          'berthingenot59@icloud.com': const ViewerProfile(
            email: 'berthingenot59@icloud.com',
            name: 'Berthin',
            validated: true,
          ),
        },
        sharesById: {
          shareId: ShareRecord(
            id: shareId,
            targetType: ShareTargetType.album,
            targetId: 'alb_1',
            viewerEmails: const ['berthingenot59@icloud.com'],
          ),
        },
      );

      expect(state.canViewerAccessAlbum('berthingenot59@icould.com', 'alb_1'), isTrue);
      expect(state.getSharedAlbumsForEmail('berthingenot59@icould.com').length, 1);
    });
  });

  group('AccessGateScreen alternative login UI', () {
    testWidgets('reveals masked email form for Veronique & Berthin and handles submit', (tester) async {
      String? submittedEmail;

      await tester.pumpWidget(
        MaterialApp(
          home: AccessGateScreen(
            auth: AuthUserSession.signedOut,
            hasPendingShare: false,
            isSyncing: false,
            onSignIn: () async {},
            onAlternativeSignIn: (email) async {
              submittedEmail = email;
              if (email == 'wrong@test.com') {
                return 'Adresse email non reconnue.';
              }
              return null;
            },
            onSignOut: () async {},
            onRefresh: () async {},
          ),
        ),
      );

      expect(find.text('Se connecter avec Google'), findsOneWidget);
      expect(find.text('Connexion Véronique, Berthin & Daniel'), findsOneWidget);

      await tester.tap(find.text('Connexion Véronique, Berthin & Daniel'));
      await tester.pumpAndSettle();

      expect(find.text('Accès Véronique, Berthin & Daniel'), findsOneWidget);
      expect(find.text('Accéder à l\'espace privé'), findsOneWidget);
      expect(find.text('Votre adresse email'), findsOneWidget);
      expect(find.byIcon(Icons.alternate_email_rounded), findsNothing);
      expect(find.textContaining('80%'), findsNothing);
      expect(find.textContaining('j••••'), findsNothing);

      // Invalid email displays inline error
      await tester.enterText(find.byType(TextField), 'wrong@test.com');
      await tester.ensureVisible(find.text('Accéder à l\'espace privé'));
      await tester.tap(find.text('Accéder à l\'espace privé'));
      await tester.pumpAndSettle();
      expect(submittedEmail, 'wrong@test.com');
      expect(find.text('Adresse email non reconnue.'), findsOneWidget);

      // Valid email submits cleanly
      await tester.enterText(find.byType(TextField), 'jmv-genot@orange.fr');
      await tester.ensureVisible(find.text('Accéder à l\'espace privé'));
      await tester.tap(find.text('Accéder à l\'espace privé'));
      await tester.pumpAndSettle();
      expect(submittedEmail, 'jmv-genot@orange.fr');
    });

    testWidgets('PhotoGridScreen shows viewer back banner and footer for other shared albums', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () {
                  Navigator.of(ctx).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PhotoGridScreen(
                        title: 'Vacances Corse',
                        albumId: 'alb_1',
                        photos: [],
                        nodesById: {},
                        gdriveUrl: '',
                        viewerOtherAlbumsCount: 3,
                      ),
                    ),
                  );
                },
                child: const Text('Ouvrir album'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Ouvrir album'));
      await tester.pumpAndSettle();

      expect(find.text('Retour à mes albums partagés'), findsOneWidget);
      expect(find.text('3 autres albums'), findsOneWidget);
      expect(find.text('Voir les 3 autres albums liés à votre profil'), findsOneWidget);
      expect(find.text('Voir les 3 autres albums'), findsOneWidget);

      await tester.tap(find.text('Voir les 3 autres albums'));
      await tester.pumpAndSettle();
      expect(find.text('Ouvrir album'), findsOneWidget);
    });

    testWidgets('PhotoGridScreen uses singular wording when 1 other album is linked', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: PhotoGridScreen(
            title: 'Noël 2026',
            albumId: 'alb_2',
            photos: [],
            nodesById: {},
            gdriveUrl: '',
            viewerOtherAlbumsCount: 1,
          ),
        ),
      );

      expect(find.text('1 autre album'), findsOneWidget);
      expect(find.text('Voir l\'autre album lié à votre profil'), findsOneWidget);
      expect(find.text('Voir l\'autre album'), findsOneWidget);
    });
  });
}
