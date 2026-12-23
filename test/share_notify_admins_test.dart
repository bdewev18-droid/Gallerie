import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gallerie/services/notification_service.dart';
import 'package:gallerie/services/share_service.dart';
import 'package:gallerie/widgets/share_dialog.dart';

void main() {
  test('AdminNotification shared action round-trips and formats summaryText', () {
    final n = AdminNotification(
      id: 'notif_1',
      albumId: 'alb_paris',
      albumName: 'Paris Décembre',
      createdByEmail: 'benjamin@example.com',
      createdByName: 'Benjamin',
      createdAt: DateTime.utc(2026, 12, 23, 17, 0),
      readByEmails: const ['benjamin@example.com'],
      action: 'shared',
    );

    final parsed = AdminNotification.tryParse(jsonEncode(n.toJson()));
    expect(parsed, isNotNull);
    expect(parsed!.isShared, isTrue);
    expect(parsed.summaryText, contains('a partagé l\'album « Paris Décembre »'));
    expect(parsed.summaryText, contains('disponible'));

    final read = parsed.markReadBy('chloe@example.com');
    expect(read.isShared, isTrue);
    final unread = read.markUnreadBy('chloe@example.com');
    expect(unread.isShared, isTrue);
    expect(unread.isUnreadFor('chloe@example.com'), isTrue);
  });

  testWidgets('ShareDialog shows Notify Admins button for albums and invokes callback', (tester) async {
    var notified = false;
    final shareState = ShareState(
      adminsByEmail: {
        'benjamin@example.com': const AdminProfile(email: 'benjamin@example.com', name: 'Benjamin'),
        'chloe@example.com': const AdminProfile(email: 'chloe@example.com', name: 'Chloé'),
        'emeline@example.com': const AdminProfile(email: 'emeline@example.com', name: 'Émeline'),
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ShareDialog(
            targetType: ShareTargetType.album,
            targetId: 'alb_1',
            targetTitle: 'Vacances Rome',
            shareState: shareState,
            currentUserName: 'Benjamin',
            onSaveShare: (_) async {},
            onDeleteShare: (_) async {},
            onAddViewer: (_) async {},
            onNotifyAdmins: () async {
              notified = true;
              return true;
            },
          ),
        ),
      ),
    );

    final btnFinder = find.text('Notifier les admins (Benjamin, Chloé, Émeline)');
    expect(btnFinder, findsOneWidget);

    await tester.tap(btnFinder);
    await tester.pumpAndSettle();

    expect(notified, isTrue);
    expect(find.text('Notification envoyée aux admins !'), findsOneWidget);
  });
}
