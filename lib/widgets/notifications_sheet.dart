import 'package:flutter/material.dart';
import '../services/notification_service.dart';

class NotificationsSheet extends StatelessWidget {
  final List<AdminNotification> notifications;
  final String? currentUserEmail;
  final String? Function(String albumId) resolveAlbumCoverUrl;
  final Future<void> Function(AdminNotification notif) onTapNotification;
  final Future<void> Function(AdminNotification notif)? onMarkUnread;
  final Future<void> Function() onMarkAllRead;

  const NotificationsSheet({
    super.key,
    required this.notifications,
    required this.currentUserEmail,
    required this.resolveAlbumCoverUrl,
    required this.onTapNotification,
    this.onMarkUnread,
    required this.onMarkAllRead,
  });

  @override
  Widget build(BuildContext context) {
    final visible = notifications.where((n) => n.isVisibleForAdmin(currentUserEmail)).toList();
    final unreadCount = visible.where((n) => n.isUnreadFor(currentUserEmail)).length;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78,
          maxWidth: 520,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 10, 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF7ED),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.notifications_rounded, color: Color(0xFFF97316), size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Notifications Admins',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF1E293B)),
                        ),
                        Text(
                          unreadCount > 0 ? '$unreadCount non lue(s)' : 'Tout est lu',
                          style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                  if (unreadCount > 0)
                    TextButton(
                      onPressed: () async {
                        await onMarkAllRead();
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      child: const Text('Tout marquer lu', style: TextStyle(fontSize: 12, color: Color(0xFFF97316))),
                    ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20, color: Color(0xFF64748B)),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFF1E6D2)),
            if (visible.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24, vertical: 36),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.notifications_none_rounded, size: 42, color: Color(0xFFCBD5E1)),
                    SizedBox(height: 10),
                    Text(
                      'Aucune notification pour le moment',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Vous serez prévenu ici dès qu\'un autre administrateur crée ou partage un album.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                    ),
                  ],
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: visible.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final n = visible[idx];
                    final unread = n.isUnreadFor(currentUserEmail);
                    final coverUrl = resolveAlbumCoverUrl(n.albumId);
                    final kindLabel = n.isFolder ? 'le dossier' : 'l\'album';

                    return Material(
                      color: unread ? const Color(0xFFFFF7ED) : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () async {
                          Navigator.of(context).pop();
                          await onTapNotification(n);
                        },
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: unread ? const Color(0xFFFDBA74) : const Color(0xFFF1E6D2),
                            ),
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(
                                  width: 48,
                                  height: 48,
                                  child: (coverUrl != null && coverUrl.isNotEmpty)
                                      ? Image.network(
                                          coverUrl,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => _fallbackThumb(n.isFolder),
                                        )
                                      : _fallbackThumb(n.isFolder),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    RichText(
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      text: TextSpan(
                                        style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B), height: 1.3),
                                        children: [
                                          TextSpan(
                                            text: n.createdByName,
                                            style: const TextStyle(fontWeight: FontWeight.w800),
                                          ),
                                          TextSpan(text: n.isShared ? ' a partagé $kindLabel ' : ' a créé $kindLabel '),
                                          TextSpan(
                                            text: '« ${n.albumName} »',
                                            style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFEA580C)),
                                          ),
                                          if (n.isShared)
                                            const TextSpan(
                                              text: ' · disponible',
                                              style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF059669)),
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      NotificationService.formatRelativeTime(n.createdAt),
                                      style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                    ),
                                  ],
                                ),
                              ),
                              if (unread)
                                Container(
                                  width: 9,
                                  height: 9,
                                  margin: const EdgeInsets.only(left: 8),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFF97316),
                                    shape: BoxShape.circle,
                                  ),
                                )
                              else if (onMarkUnread != null)
                                IconButton(
                                  tooltip: 'Marquer comme non lu',
                                  constraints: const BoxConstraints(),
                                  padding: const EdgeInsets.all(6),
                                  icon: const Icon(
                                    Icons.mark_email_unread_outlined,
                                    size: 18,
                                    color: Color(0xFF94A3B8),
                                  ),
                                  onPressed: () async {
                                    await onMarkUnread!(n);
                                    if (context.mounted) Navigator.of(context).pop();
                                  },
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _fallbackThumb(bool isFolder) {
    return Container(
      color: const Color(0xFFF6EFE2),
      child: Icon(
        isFolder ? Icons.folder_rounded : Icons.photo_album_rounded,
        color: const Color(0xFFF97316),
        size: 24,
      ),
    );
  }
}
