import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:gallerie/services/cloud_sync_service.dart';
import 'package:gallerie/services/share_service.dart';

void main() {
  group('ShareService & ShareState', () {
    test('parses admins, viewers, groups, and shares from custom_albums records', () {
      final records = <CustomAlbumRecord>[
        CustomAlbumRecord(
          id: '__admin__admin@gmail.com',
          name: jsonEncode({'email': 'admin@gmail.com', 'name': 'Chloé'}),
          parentId: ShareService.kAdminMetaParentId,
          isFolder: false,
        ),
        CustomAlbumRecord(
          id: '__group__grp_famille',
          name: jsonEncode({'id': 'grp_famille', 'name': 'Famille'}),
          parentId: ShareService.kGroupMetaParentId,
          isFolder: false,
        ),
        CustomAlbumRecord(
          id: '__viewer__mamie@gmail.com',
          name: jsonEncode({
            'email': 'mamie@gmail.com',
            'name': 'Mamie',
            'groups': ['grp_famille'],
            'validated': true,
          }),
          parentId: ShareService.kViewerMetaParentId,
          isFolder: false,
        ),
        CustomAlbumRecord(
          id: '__viewer__lucas@gmail.com',
          name: jsonEncode({
            'email': 'lucas@gmail.com',
            'name': 'Lucas',
            'groups': <String>[],
            'validated': true,
          }),
          parentId: ShareService.kViewerMetaParentId,
          isFolder: false,
        ),
        CustomAlbumRecord(
          id: '__viewer__blocked@gmail.com',
          name: jsonEncode({
            'email': 'blocked@gmail.com',
            'name': 'Bloqué',
            'groups': ['grp_famille'],
            'validated': false,
          }),
          parentId: ShareService.kViewerMetaParentId,
          isFolder: false,
        ),
        CustomAlbumRecord(
          id: '__share__album_vacances2026',
          name: jsonEncode({
            'id': 'album_vacances2026',
            'targetType': 'album',
            'targetId': 'vacances2026',
            'viewerEmails': ['lucas@gmail.com'],
            'groupIds': ['grp_famille'],
            'sharedByName': 'Chloé',
          }),
          parentId: ShareService.kShareMetaParentId,
          isFolder: false,
        ),
        CustomAlbumRecord(
          id: '__share__photo_42',
          name: jsonEncode({
            'id': 'photo_42',
            'targetType': 'photo',
            'targetId': '42',
            'viewerEmails': ['lucas@gmail.com'],
            'groupIds': <String>[],
            'sharedByName': 'Chloé',
          }),
          parentId: ShareService.kShareMetaParentId,
          isFolder: false,
        ),
      ];

      final state = ShareService.parseFromCustomAlbums(records);

      expect(state.hasAdmins, isTrue);
      expect(state.adminsByEmail.containsKey('admin@gmail.com'), isTrue);
      expect(state.groupsById['grp_famille']?.name, 'Famille');
      expect(state.viewersByEmail.length, 3);

      // Roles
      expect(
        state.resolveRole(const AuthUserSession(status: AuthStatus.signedIn, email: 'admin@gmail.com')),
        UserAccessRole.admin,
      );
      expect(
        state.resolveRole(const AuthUserSession(status: AuthStatus.signedIn, email: 'mamie@gmail.com')),
        UserAccessRole.viewer,
      );
      expect(
        state.resolveRole(const AuthUserSession(status: AuthStatus.signedIn, email: 'blocked@gmail.com')),
        UserAccessRole.unauthorized,
      );
      expect(
        state.resolveRole(const AuthUserSession(status: AuthStatus.signedIn, email: 'stranger@gmail.com')),
        UserAccessRole.unauthorized,
      );
      expect(
        state.resolveRole(AuthUserSession.signedOut),
        UserAccessRole.signedOut,
      );

      // Group access + direct access + blocked viewer
      expect(state.canViewerAccessAlbum('mamie@gmail.com', 'vacances2026'), isTrue);
      expect(state.canViewerAccessAlbum('lucas@gmail.com', 'vacances2026'), isTrue);
      expect(state.canViewerAccessAlbum('blocked@gmail.com', 'vacances2026'), isFalse);
      expect(state.canViewerAccessAlbum('mamie@gmail.com', 'secret_album'), isFalse);

      // Photo access (direct + via album)
      expect(state.canViewerAccessPhoto('lucas@gmail.com', 42), isTrue);
      expect(state.canViewerAccessPhoto('mamie@gmail.com', 42), isFalse);
      expect(
        state.canViewerAccessPhoto('mamie@gmail.com', 99, photoAlbumIds: ['vacances2026']),
        isTrue,
      );

      // Viewer homepage items
      expect(state.getSharedAlbumsForEmail('mamie@gmail.com').length, 1);
      expect(state.getSharedPhotosForEmail('mamie@gmail.com').length, 0);
      expect(state.getSharedAlbumsForEmail('lucas@gmail.com').length, 1);
      expect(state.getSharedPhotosForEmail('lucas@gmail.com').length, 1);
    });

    test('bootstrap mode treats first signed-in non-viewer as admin when no admins configured', () {
      const emptyState = ShareState();
      expect(emptyState.hasAdmins, isFalse);
      expect(
        emptyState.resolveRole(const AuthUserSession(status: AuthStatus.signedIn, email: 'me@gmail.com')),
        UserAccessRole.admin,
      );
    });

    test('builds valid share and WhatsApp URLs', () {
      final albumUrl = ShareService.buildAlbumShareUrl('abc123');
      expect(albumUrl, contains('?share_album=abc123'));

      final photoUrl = ShareService.buildPhotoShareUrl(777);
      expect(photoUrl, contains('?share_photo=777'));

      final waUrl = ShareService.buildWhatsAppUrl(
        shareUrl: albumUrl,
        label: 'Vacances 2026',
        isPhoto: false,
      );
      expect(waUrl, startsWith('https://wa.me/?text='));
      expect(Uri.decodeQueryComponent(waUrl), contains('Vacances 2026'));
    });
  });
}
