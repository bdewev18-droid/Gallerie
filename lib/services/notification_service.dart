import 'dart:convert';
import 'cloud_sync_service.dart';

class AdminNotification {
  final String id;
  final String albumId;
  final String albumName;
  final bool isFolder;
  final String createdByEmail;
  final String createdByName;
  final DateTime createdAt;
  final List<String> readByEmails;
  final String action; // 'created' | 'shared'

  const AdminNotification({
    required this.id,
    required this.albumId,
    required this.albumName,
    this.isFolder = false,
    required this.createdByEmail,
    required this.createdByName,
    required this.createdAt,
    this.readByEmails = const [],
    this.action = 'created',
  });

  bool get isShared => action == 'shared';

  String get summaryText {
    final kindLabel = isFolder ? 'le dossier' : 'l\'album';
    if (isShared) {
      return '$createdByName a partagé $kindLabel « $albumName » · disponible';
    }
    return '$createdByName a créé $kindLabel « $albumName »';
  }

  bool isVisibleForAdmin(String? currentEmail) {
    final norm = currentEmail?.trim().toLowerCase() ?? '';
    if (norm.isEmpty) return false;
    return createdByEmail.trim().toLowerCase() != norm;
  }

  bool isUnreadFor(String? currentEmail) {
    final norm = currentEmail?.trim().toLowerCase() ?? '';
    if (!isVisibleForAdmin(norm)) return false;
    return !readByEmails.any((e) => e.trim().toLowerCase() == norm);
  }

  AdminNotification markReadBy(String email) {
    final norm = email.trim().toLowerCase();
    final next = Set<String>.from(readByEmails.map((e) => e.trim().toLowerCase()))..add(norm);
    return AdminNotification(
      id: id,
      albumId: albumId,
      albumName: albumName,
      isFolder: isFolder,
      createdByEmail: createdByEmail,
      createdByName: createdByName,
      createdAt: createdAt,
      readByEmails: next.toList(),
      action: action,
    );
  }

  AdminNotification markUnreadBy(String email) {
    final norm = email.trim().toLowerCase();
    final next = readByEmails
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty && e != norm)
        .toSet()
        .toList();
    return AdminNotification(
      id: id,
      albumId: albumId,
      albumName: albumName,
      isFolder: isFolder,
      createdByEmail: createdByEmail,
      createdByName: createdByName,
      createdAt: createdAt,
      readByEmails: next,
      action: action,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'albumId': albumId,
        'albumName': albumName,
        'isFolder': isFolder,
        'createdByEmail': createdByEmail.trim().toLowerCase(),
        'createdByName': createdByName.trim(),
        'createdAt': createdAt.toUtc().toIso8601String(),
        'readByEmails': readByEmails.map((e) => e.trim().toLowerCase()).toSet().toList(),
        'action': action,
      };

  static AdminNotification? tryParse(String raw, {String? fallbackId, DateTime? fallbackDate}) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final albumId = (decoded['albumId'] as String? ?? '').trim();
        final albumName = (decoded['albumName'] as String? ?? '').trim();
        if (albumId.isEmpty || albumName.isEmpty) return null;
        final id = (decoded['id'] as String? ?? fallbackId ?? '').trim();
        if (id.isEmpty) return null;
        final createdByEmail = (decoded['createdByEmail'] as String? ?? '').trim().toLowerCase();
        final createdByName = (decoded['createdByName'] as String? ?? 'Un admin').trim();
        final createdAt = DateTime.tryParse(decoded['createdAt']?.toString() ?? '') ??
            fallbackDate ??
            DateTime.now().toUtc();
        final rawRead = decoded['readByEmails'];
        final readBy = rawRead is List
            ? rawRead.map((e) => e.toString().trim().toLowerCase()).where((e) => e.isNotEmpty).toList()
            : <String>[];
        final rawAction = (decoded['action'] as String? ?? 'created').trim();
        return AdminNotification(
          id: id,
          albumId: albumId,
          albumName: albumName,
          isFolder: decoded['isFolder'] == true,
          createdByEmail: createdByEmail,
          createdByName: createdByName.isNotEmpty ? createdByName : 'Un admin',
          createdAt: createdAt,
          readByEmails: readBy,
          action: rawAction == 'shared' ? 'shared' : 'created',
        );
      }
    } catch (_) {}
    return null;
  }
}

class NotificationService {
  NotificationService._();

  static const String kNotifMetaParentId = '__notif_meta__';

  static bool isNotifMetaRecord(CustomAlbumRecord ca) {
    return ca.parentId == kNotifMetaParentId || ca.id.startsWith('__notif__');
  }

  static List<AdminNotification> parseFromCustomAlbums(List<CustomAlbumRecord> records) {
    final map = <String, AdminNotification>{};
    for (final ca in records) {
      if (!isNotifMetaRecord(ca)) continue;
      final key = ca.id.startsWith('__notif__') ? ca.id.substring('__notif__'.length) : ca.id;
      if (ca.isDeleted) {
        map.remove(key);
      } else {
        final parsed = AdminNotification.tryParse(
          ca.name,
          fallbackId: key,
          fallbackDate: ca.createdAt,
        );
        if (parsed != null) {
          map[parsed.id] = parsed;
        }
      }
    }
    final list = map.values.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  static Future<AdminNotification?> createAlbumNotification({
    required String albumId,
    required String albumName,
    required bool isFolder,
    required String? createdByEmail,
    required String? createdByName,
    String action = 'created',
  }) async {
    final now = DateTime.now().toUtc();
    final email = (createdByEmail ?? '').trim().toLowerCase();
    final name = (createdByName ?? '').trim().isNotEmpty
        ? createdByName!.trim()
        : (email.isNotEmpty ? email.split('@').first : 'Un admin');
    final notifId = 'notif_${now.millisecondsSinceEpoch}_$albumId';
    final notif = AdminNotification(
      id: notifId,
      albumId: albumId,
      albumName: albumName.trim(),
      isFolder: isFolder,
      createdByEmail: email,
      createdByName: name,
      createdAt: now,
      readByEmails: email.isNotEmpty ? [email] : const [],
      action: action,
    );
    final ok = await CloudSyncService.createCustomAlbum(
      id: '__notif__$notifId',
      name: jsonEncode(notif.toJson()),
      parentId: kNotifMetaParentId,
      isFolder: false,
      isDeleted: false,
    );
    return ok ? notif : null;
  }

  static Future<bool> saveNotification(AdminNotification notif) {
    return CloudSyncService.createCustomAlbum(
      id: '__notif__${notif.id}',
      name: jsonEncode(notif.toJson()),
      parentId: kNotifMetaParentId,
      isFolder: false,
      isDeleted: false,
    );
  }

  static String formatRelativeTime(DateTime dt, {DateTime? now}) {
    final ref = (now ?? DateTime.now().toUtc());
    final diff = ref.difference(dt.toUtc());
    if (diff.inSeconds < 60) return "À l'instant";
    if (diff.inMinutes < 60) return "Il y a ${diff.inMinutes} min";
    if (diff.inHours < 24) return "Il y a ${diff.inHours} h";
    if (diff.inDays == 1) return "Hier";
    if (diff.inDays < 7) return "Il y a ${diff.inDays} j";
    final local = dt.toLocal();
    const months = ['jan.', 'fév.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
    return '${local.day} ${months[(local.month - 1).clamp(0, 11)]}';
  }
}
