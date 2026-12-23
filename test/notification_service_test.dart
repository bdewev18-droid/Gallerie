import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:gallerie/services/cloud_sync_service.dart';
import 'package:gallerie/services/notification_service.dart';

void main() {
  group('NotificationService', () {
    test('parses admin notifications and computes visibility & unread state per admin', () {
      final records = [
        CustomAlbumRecord(
          id: '__notif__notif_1',
          name: jsonEncode({
            'id': 'notif_1',
            'albumId': 'custom_123',
            'albumName': 'Noël 2026',
            'isFolder': false,
            'createdByEmail': 'chloed59480@gmail.com',
            'createdByName': 'Chloé',
            'createdAt': '2026-12-19T00:00:00.000Z',
            'readByEmails': ['chloed59480@gmail.com'],
          }),
          parentId: NotificationService.kNotifMetaParentId,
          isFolder: false,
        ),
      ];

      final list = NotificationService.parseFromCustomAlbums(records);
      expect(list.length, 1);
      final notif = list.first;

      // Creator does not see their own notification
      expect(notif.isVisibleForAdmin('chloed59480@gmail.com'), isFalse);
      expect(notif.isUnreadFor('chloed59480@gmail.com'), isFalse);

      // Other admins see it as unread
      expect(notif.isVisibleForAdmin('bdewev18@gmail.com'), isTrue);
      expect(notif.isUnreadFor('bdewev18@gmail.com'), isTrue);
      expect(notif.isUnreadFor('emeline.dewevre@gmail.com'), isTrue);

      // Marking read by Benjamin keeps it unread for Emeline
      final afterRead = notif.markReadBy('bdewev18@gmail.com');
      expect(afterRead.isUnreadFor('bdewev18@gmail.com'), isFalse);
      expect(afterRead.isUnreadFor('emeline.dewevre@gmail.com'), isTrue);

      // Marking back as unread restores unread state for Benjamin only
      final afterUnread = afterRead.markUnreadBy('bdewev18@gmail.com');
      expect(afterUnread.isUnreadFor('bdewev18@gmail.com'), isTrue);
      expect(afterUnread.isUnreadFor('emeline.dewevre@gmail.com'), isTrue);
    });
  });
}
