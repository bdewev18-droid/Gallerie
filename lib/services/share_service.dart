import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cloud_sync_service.dart';

enum UserAccessRole {
  admin,
  viewer,
  unauthorized,
  signedOut,
}

class AdminProfile {
  final String email;
  final String name;

  const AdminProfile({
    required this.email,
    required this.name,
  });

  String get normalizedEmail => email.trim().toLowerCase();

  Map<String, dynamic> toJson() => {
        'email': normalizedEmail,
        'name': name.trim(),
      };

  static AdminProfile? tryParse(String raw, {String? fallbackEmail}) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final email = (decoded['email'] as String? ?? fallbackEmail ?? '').trim().toLowerCase();
        if (email.isEmpty) return null;
        final name = (decoded['name'] as String? ?? '').trim();
        return AdminProfile(
          email: email,
          name: name.isNotEmpty ? name : email.split('@').first,
        );
      }
    } catch (_) {}
    final email = (fallbackEmail ?? raw).trim().toLowerCase();
    if (email.contains('@')) {
      return AdminProfile(email: email, name: email.split('@').first);
    }
    return null;
  }
}

class ViewerProfile {
  final String email;
  final String name;
  final List<String> groupIds;
  final bool validated;

  const ViewerProfile({
    required this.email,
    required this.name,
    this.groupIds = const [],
    this.validated = true,
  });

  String get normalizedEmail => email.trim().toLowerCase();

  ViewerProfile copyWith({
    String? email,
    String? name,
    List<String>? groupIds,
    bool? validated,
  }) {
    return ViewerProfile(
      email: email ?? this.email,
      name: name ?? this.name,
      groupIds: groupIds ?? this.groupIds,
      validated: validated ?? this.validated,
    );
  }

  Map<String, dynamic> toJson() => {
        'email': normalizedEmail,
        'name': name.trim(),
        'groups': groupIds,
        'validated': validated,
      };

  static ViewerProfile? tryParse(String raw, {String? fallbackEmail}) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final email = (decoded['email'] as String? ?? fallbackEmail ?? '').trim().toLowerCase();
        if (email.isEmpty) return null;
        final name = (decoded['name'] as String? ?? '').trim();
        final rawGroups = decoded['groups'];
        final groups = rawGroups is List ? rawGroups.map((e) => e.toString()).toList() : <String>[];
        final validated = decoded['validated'] != false;
        return ViewerProfile(
          email: email,
          name: name.isNotEmpty ? name : email.split('@').first,
          groupIds: groups,
          validated: validated,
        );
      }
    } catch (_) {}
    return null;
  }
}

class ViewerGroup {
  final String id;
  final String name;

  const ViewerGroup({
    required this.id,
    required this.name,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name.trim(),
      };

  static ViewerGroup? tryParse(String raw, {String? fallbackId}) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final id = (decoded['id'] as String? ?? fallbackId ?? '').trim();
        final name = (decoded['name'] as String? ?? '').trim();
        if (id.isEmpty || name.isEmpty) return null;
        return ViewerGroup(id: id, name: name);
      }
    } catch (_) {}
    if (fallbackId != null && raw.trim().isNotEmpty) {
      return ViewerGroup(id: fallbackId, name: raw.trim());
    }
    return null;
  }
}

enum ShareTargetType { album, photo }

class ShareRecord {
  final String id;
  final ShareTargetType targetType;
  final String targetId;
  final List<String> viewerEmails;
  final List<String> groupIds;
  final String? sharedByName;
  final String? sharedAt;

  const ShareRecord({
    required this.id,
    required this.targetType,
    required this.targetId,
    this.viewerEmails = const [],
    this.groupIds = const [],
    this.sharedByName,
    this.sharedAt,
  });

  bool get hasRecipients => viewerEmails.isNotEmpty || groupIds.isNotEmpty;

  static String makeId(ShareTargetType type, String targetId) =>
      '${type == ShareTargetType.album ? 'album' : 'photo'}_$targetId';

  Map<String, dynamic> toJson() => {
        'id': id,
        'targetType': targetType == ShareTargetType.album ? 'album' : 'photo',
        'targetId': targetId,
        'viewerEmails': viewerEmails.map((e) => e.trim().toLowerCase()).toSet().toList(),
        'groupIds': groupIds.toSet().toList(),
        if (sharedByName != null) 'sharedByName': sharedByName,
        if (sharedAt != null) 'sharedAt': sharedAt,
      };

  static ShareRecord? tryParse(String raw, {String? fallbackId}) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final typeStr = (decoded['targetType'] as String? ?? '').trim();
        final targetId = (decoded['targetId'] as String? ?? '').trim();
        if (targetId.isEmpty) return null;
        final type = typeStr == 'photo' ? ShareTargetType.photo : ShareTargetType.album;
        final id = (decoded['id'] as String? ?? fallbackId ?? makeId(type, targetId)).trim();
        final rawEmails = decoded['viewerEmails'];
        final emails = rawEmails is List
            ? rawEmails.map((e) => e.toString().trim().toLowerCase()).where((e) => e.isNotEmpty).toList()
            : <String>[];
        final rawGroups = decoded['groupIds'];
        final groups = rawGroups is List ? rawGroups.map((e) => e.toString()).where((e) => e.isNotEmpty).toList() : <String>[];
        return ShareRecord(
          id: id,
          targetType: type,
          targetId: targetId,
          viewerEmails: emails,
          groupIds: groups,
          sharedByName: decoded['sharedByName'] as String?,
          sharedAt: decoded['sharedAt'] as String?,
        );
      }
    } catch (_) {}
    return null;
  }
}

class PendingShareTarget {
  final ShareTargetType type;
  final String targetId;

  const PendingShareTarget({
    required this.type,
    required this.targetId,
  });
}

class ShareState {
  final Map<String, AdminProfile> adminsByEmail;
  final Map<String, ViewerProfile> viewersByEmail;
  final Map<String, ViewerGroup> groupsById;
  final Map<String, ShareRecord> sharesById;

  const ShareState({
    this.adminsByEmail = const {},
    this.viewersByEmail = const {},
    this.groupsById = const {},
    this.sharesById = const {},
  });

  bool get hasAdmins => adminsByEmail.isNotEmpty;

  List<AdminProfile> get adminsList =>
      adminsByEmail.values.toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  List<ViewerProfile> get viewersList =>
      viewersByEmail.values.toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  List<ViewerGroup> get groupsList =>
      groupsById.values.toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  List<ShareRecord> get activeShares =>
      sharesById.values.where((s) => s.hasRecipients).toList();

  ShareRecord? getShareForAlbum(String albumId) =>
      sharesById[ShareRecord.makeId(ShareTargetType.album, albumId)];

  ShareRecord? getShareForPhoto(int photoId) =>
      sharesById[ShareRecord.makeId(ShareTargetType.photo, '$photoId')];

  List<String> _equivalentEmails(String email) {
    final norm = email.trim().toLowerCase();
    if (norm.isEmpty) return const [];
    final alt = CloudSyncService.matchAlternativeViewer(norm);
    if (alt == null) return [norm];
    final set = <String>{norm, ...alt.allEmails};
    return set.toList();
  }

  ViewerProfile? findViewerForEmail(String email) {
    for (final candidate in _equivalentEmails(email)) {
      final v = viewersByEmail[candidate];
      if (v != null) return v;
    }
    return null;
  }

  UserAccessRole resolveRole(AuthUserSession auth) {
    final email = auth.email?.trim().toLowerCase() ?? '';
    if (!auth.isSignedIn || email.isEmpty) {
      // Bootstrap: if no admin has been configured yet, allow signed-out pre-home so admin can sign in
      return UserAccessRole.signedOut;
    }
    // Connexion alternative (Véronique / Berthin) : JAMAIS administrateur
    if (auth.isAlternativeViewerAuth) {
      final alt = CloudSyncService.matchAlternativeViewer(email);
      if (alt == null) return UserAccessRole.unauthorized;
      final viewer = findViewerForEmail(email);
      if (viewer != null && !viewer.validated) {
        return UserAccessRole.unauthorized;
      }
      return UserAccessRole.viewer;
    }
    if (!hasAdmins) {
      // Bootstrap mode: first signed-in user is treated as Admin until admin list is configured
      final viewer = findViewerForEmail(email);
      if (viewer != null && viewer.validated) {
        return UserAccessRole.viewer;
      }
      return UserAccessRole.admin;
    }
    if (adminsByEmail.containsKey(email)) {
      return UserAccessRole.admin;
    }
    final viewer = findViewerForEmail(email);
    if (viewer != null && viewer.validated) {
      return UserAccessRole.viewer;
    }
    return UserAccessRole.unauthorized;
  }

  bool _shareMatchesEmail(ShareRecord share, String rawEmail) {
    final emails = _equivalentEmails(rawEmail);
    if (emails.isEmpty) return false;
    final viewer = findViewerForEmail(rawEmail);
    if (viewer != null && !viewer.validated) return false;
    for (final e in emails) {
      if (share.viewerEmails.contains(e)) return true;
    }
    if (viewer != null) {
      for (final gid in share.groupIds) {
        if (viewer.groupIds.contains(gid)) return true;
      }
    }
    return false;
  }

  bool _shareMatchesViewer(ShareRecord share, ViewerProfile viewer) {
    if (!viewer.validated) return false;
    return _shareMatchesEmail(share, viewer.normalizedEmail);
  }

  List<ShareRecord> getSharedAlbumsForEmail(String email) {
    final viewer = findViewerForEmail(email);
    if (viewer != null && !viewer.validated) return const [];
    if (viewer == null && CloudSyncService.matchAlternativeViewer(email) == null) {
      return const [];
    }
    return activeShares
        .where((s) => s.targetType == ShareTargetType.album && _shareMatchesEmail(s, email))
        .toList();
  }

  List<ShareRecord> getSharedPhotosForEmail(String email) {
    final viewer = findViewerForEmail(email);
    if (viewer != null && !viewer.validated) return const [];
    if (viewer == null && CloudSyncService.matchAlternativeViewer(email) == null) {
      return const [];
    }
    return activeShares
        .where((s) => s.targetType == ShareTargetType.photo && _shareMatchesEmail(s, email))
        .toList();
  }

  bool canViewerAccessAlbum(String email, String albumId) {
    final share = getShareForAlbum(albumId);
    if (share == null || !share.hasRecipients) return false;
    final viewer = findViewerForEmail(email);
    if (viewer != null && !viewer.validated) return false;
    if (viewer == null && CloudSyncService.matchAlternativeViewer(email) == null) {
      return false;
    }
    return _shareMatchesEmail(share, email);
  }

  bool canViewerAccessPhoto(String email, int photoId, {List<String> photoAlbumIds = const []}) {
    final viewer = findViewerForEmail(email);
    if (viewer != null && !viewer.validated) return false;
    if (viewer == null && CloudSyncService.matchAlternativeViewer(email) == null) {
      return false;
    }
    final directShare = getShareForPhoto(photoId);
    if (directShare != null && _shareMatchesEmail(directShare, email)) {
      return true;
    }
    for (final aid in photoAlbumIds) {
      if (canViewerAccessAlbum(email, aid)) return true;
    }
    return false;
  }

  int countSharesForViewer(String email) {
    final viewer = viewersByEmail[email.trim().toLowerCase()];
    if (viewer == null) return 0;
    return activeShares.where((s) => _shareMatchesViewer(s, viewer)).length;
  }

  int countMembersInGroup(String groupId) {
    return viewersByEmail.values.where((v) => v.groupIds.contains(groupId)).length;
  }
}

class ShareService {
  ShareService._();

  static const String kAdminMetaParentId = '__admin_meta__';
  static const String kViewerMetaParentId = '__viewer_meta__';
  static const String kGroupMetaParentId = '__group_meta__';
  static const String kShareMetaParentId = '__share_meta__';

  static const String _kPrefPendingShareType = 'pending_share_type';
  static const String _kPrefPendingShareId = 'pending_share_id';

  static const String defaultPublicBaseUrl = 'https://bdewev18-droid.github.io/Gallerie/';

  static bool isShareMetaRecord(CustomAlbumRecord ca) {
    return ca.parentId == kAdminMetaParentId ||
        ca.id.startsWith('__admin__') ||
        ca.parentId == kViewerMetaParentId ||
        ca.id.startsWith('__viewer__') ||
        ca.parentId == kGroupMetaParentId ||
        ca.id.startsWith('__group__') ||
        ca.parentId == kShareMetaParentId ||
        ca.id.startsWith('__share__');
  }

  static ShareState parseFromCustomAlbums(List<CustomAlbumRecord> records) {
    final admins = <String, AdminProfile>{};
    final viewers = <String, ViewerProfile>{};
    final groups = <String, ViewerGroup>{};
    final shares = <String, ShareRecord>{};

    for (final ca in records) {
      if (ca.parentId == kAdminMetaParentId || ca.id.startsWith('__admin__')) {
        final key = ca.id.startsWith('__admin__')
            ? ca.id.substring('__admin__'.length).trim().toLowerCase()
            : ca.id.trim().toLowerCase();
        if (ca.isDeleted) {
          admins.remove(key);
        } else {
          final parsed = AdminProfile.tryParse(ca.name, fallbackEmail: key);
          if (parsed != null) admins[parsed.normalizedEmail] = parsed;
        }
        continue;
      }

      if (ca.parentId == kViewerMetaParentId || ca.id.startsWith('__viewer__')) {
        final key = ca.id.startsWith('__viewer__')
            ? ca.id.substring('__viewer__'.length).trim().toLowerCase()
            : ca.id.trim().toLowerCase();
        if (ca.isDeleted) {
          viewers.remove(key);
        } else {
          final parsed = ViewerProfile.tryParse(ca.name, fallbackEmail: key);
          if (parsed != null) viewers[parsed.normalizedEmail] = parsed;
        }
        continue;
      }

      if (ca.parentId == kGroupMetaParentId || ca.id.startsWith('__group__')) {
        final key = ca.id.startsWith('__group__') ? ca.id.substring('__group__'.length) : ca.id;
        if (ca.isDeleted) {
          groups.remove(key);
        } else {
          final parsed = ViewerGroup.tryParse(ca.name, fallbackId: key);
          if (parsed != null) groups[parsed.id] = parsed;
        }
        continue;
      }

      if (ca.parentId == kShareMetaParentId || ca.id.startsWith('__share__')) {
        final key = ca.id.startsWith('__share__') ? ca.id.substring('__share__'.length) : ca.id;
        if (ca.isDeleted) {
          shares.remove(key);
        } else {
          final parsed = ShareRecord.tryParse(ca.name, fallbackId: key);
          if (parsed != null && parsed.hasRecipients) {
            shares[parsed.id] = parsed;
          } else {
            shares.remove(key);
          }
        }
        continue;
      }
    }

    return ShareState(
      adminsByEmail: admins,
      viewersByEmail: viewers,
      groupsById: groups,
      sharesById: shares,
    );
  }

  static Future<bool> saveAdmin(AdminProfile admin) {
    return CloudSyncService.createCustomAlbum(
      id: '__admin__${admin.normalizedEmail}',
      name: jsonEncode(admin.toJson()),
      parentId: kAdminMetaParentId,
      isFolder: false,
      isDeleted: false,
    );
  }

  static Future<bool> deleteAdmin(String email) {
    final norm = email.trim().toLowerCase();
    return CloudSyncService.createCustomAlbum(
      id: '__admin__$norm',
      name: '',
      parentId: kAdminMetaParentId,
      isFolder: false,
      isDeleted: true,
    );
  }

  static Future<bool> saveViewer(ViewerProfile viewer) {
    return CloudSyncService.createCustomAlbum(
      id: '__viewer__${viewer.normalizedEmail}',
      name: jsonEncode(viewer.toJson()),
      parentId: kViewerMetaParentId,
      isFolder: false,
      isDeleted: false,
    );
  }

  static Future<bool> deleteViewer(String email) {
    final norm = email.trim().toLowerCase();
    return CloudSyncService.createCustomAlbum(
      id: '__viewer__$norm',
      name: '',
      parentId: kViewerMetaParentId,
      isFolder: false,
      isDeleted: true,
    );
  }

  static Future<bool> saveGroup(ViewerGroup group) {
    return CloudSyncService.createCustomAlbum(
      id: '__group__${group.id}',
      name: jsonEncode(group.toJson()),
      parentId: kGroupMetaParentId,
      isFolder: false,
      isDeleted: false,
    );
  }

  static Future<bool> deleteGroup(String groupId) {
    return CloudSyncService.createCustomAlbum(
      id: '__group__$groupId',
      name: '',
      parentId: kGroupMetaParentId,
      isFolder: false,
      isDeleted: true,
    );
  }

  static Future<bool> saveShare(ShareRecord share) {
    return CloudSyncService.createCustomAlbum(
      id: '__share__${share.id}',
      name: jsonEncode(share.toJson()),
      parentId: kShareMetaParentId,
      isFolder: false,
      isDeleted: !share.hasRecipients,
    );
  }

  static Future<bool> deleteShare(String shareId) {
    return CloudSyncService.createCustomAlbum(
      id: '__share__$shareId',
      name: '',
      parentId: kShareMetaParentId,
      isFolder: false,
      isDeleted: true,
    );
  }

  static String getPublicBaseUrl() {
    if (kIsWeb) {
      try {
        final uri = Uri.base;
        if (uri.host.isNotEmpty && uri.host != 'localhost' && uri.host != '127.0.0.1') {
          final origin = '${uri.scheme}://${uri.host}${uri.hasPort ? ':${uri.port}' : ''}';
          final path = uri.path.isEmpty ? '/' : (uri.path.endsWith('/') ? uri.path : '${uri.path}/');
          return '$origin$path';
        }
        if (uri.host == 'localhost' || uri.host == '127.0.0.1') {
          final origin = '${uri.scheme}://${uri.host}${uri.hasPort ? ':${uri.port}' : ''}';
          final path = uri.path.isEmpty ? '/' : (uri.path.endsWith('/') ? uri.path : '${uri.path}/');
          return '$origin$path';
        }
      } catch (_) {}
    }
    return defaultPublicBaseUrl;
  }

  static String buildAlbumShareUrl(String albumId) {
    final base = getPublicBaseUrl();
    return '$base?share_album=${Uri.encodeQueryComponent(albumId)}';
  }

  static String buildPhotoShareUrl(int photoId) {
    final base = getPublicBaseUrl();
    return '$base?share_photo=$photoId';
  }

  static String buildWhatsAppUrl({
    required String shareUrl,
    required String label,
    required bool isPhoto,
  }) {
    final text = isPhoto
        ? 'Je te partage une photo ($label) sur Dewevre Familly :\n$shareUrl'
        : 'Je te partage l\'album "$label" sur Dewevre Familly :\n$shareUrl';
    return 'https://wa.me/?text=${Uri.encodeQueryComponent(text)}';
  }

  /// Lit un éventuel paramètre de partage dans l'URL courante (Web)
  static PendingShareTarget? readShareFromCurrentUrl() {
    if (!kIsWeb) return null;
    try {
      final params = Uri.base.queryParameters;
      final albumId = params['share_album']?.trim();
      if (albumId != null && albumId.isNotEmpty) {
        return PendingShareTarget(type: ShareTargetType.album, targetId: albumId);
      }
      final photoId = params['share_photo']?.trim();
      if (photoId != null && photoId.isNotEmpty) {
        return PendingShareTarget(type: ShareTargetType.photo, targetId: photoId);
      }
    } catch (_) {}
    return null;
  }

  static Future<void> savePendingShare(PendingShareTarget target) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kPrefPendingShareType,
        target.type == ShareTargetType.album ? 'album' : 'photo',
      );
      await prefs.setString(_kPrefPendingShareId, target.targetId);
    } catch (_) {}
  }

  static Future<PendingShareTarget?> loadPendingShare() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final typeStr = prefs.getString(_kPrefPendingShareType);
      final targetId = prefs.getString(_kPrefPendingShareId);
      if (typeStr != null && targetId != null && targetId.isNotEmpty) {
        return PendingShareTarget(
          type: typeStr == 'photo' ? ShareTargetType.photo : ShareTargetType.album,
          targetId: targetId,
        );
      }
    } catch (_) {}
    return null;
  }

  static Future<void> clearPendingShare() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kPrefPendingShareType);
      await prefs.remove(_kPrefPendingShareId);
    } catch (_) {}
  }
}
