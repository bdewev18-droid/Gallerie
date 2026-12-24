import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'cloud_sync_service.dart';

enum TripSection {
  yAller,
  surPlace,
  retour,
}

extension TripSectionX on TripSection {
  String get id {
    switch (this) {
      case TripSection.yAller:
        return 'y_aller';
      case TripSection.surPlace:
        return 'sur_place';
      case TripSection.retour:
        return 'retour';
    }
  }

  String get label {
    switch (this) {
      case TripSection.yAller:
        return 'Y aller';
      case TripSection.surPlace:
        return 'Sur place';
      case TripSection.retour:
        return 'Retour';
    }
  }

  String get emoji {
    switch (this) {
      case TripSection.yAller:
        return '✈️';
      case TripSection.surPlace:
        return '🗺️';
      case TripSection.retour:
        return '🏠';
    }
  }

  String get subtitle {
    switch (this) {
      case TripSection.yAller:
        return 'Garage voiture, train, avion, départ...';
      case TripSection.surPlace:
        return 'Planning par jour, idées, vols internes...';
      case TripSection.retour:
        return 'Billets retour, voiture, checklist...';
    }
  }

  List<String> get suggestedTags {
    switch (this) {
      case TripSection.yAller:
        return const [
          'Garage voiture',
          'Ticket de train',
          "Billet d'avion",
          'Navette / Taxi',
          'Assurance',
          'Checklist départ',
          'Autre',
        ];
      case TripSection.surPlace:
        return const [
          'Idée à faire',
          'Vol interne',
          'Hébergement',
          'Restaurant',
          'Transport local',
          'Billet visite',
          'Autre',
        ];
      case TripSection.retour:
        return const [
          'Billet retour',
          'Récupération voiture',
          'Navette / Train',
          'Souvenirs / Achats',
          'Checklist retour',
          'Autre',
        ];
    }
  }

  static TripSection fromId(String? raw) {
    switch (raw) {
      case 'y_aller':
        return TripSection.yAller;
      case 'sur_place':
        return TripSection.surPlace;
      case 'retour':
        return TripSection.retour;
      default:
        return TripSection.yAller;
    }
  }
}

enum TripItemType {
  note,
  link,
  screenshot,
  document,
}

extension TripItemTypeX on TripItemType {
  String get id {
    switch (this) {
      case TripItemType.note:
        return 'note';
      case TripItemType.link:
        return 'link';
      case TripItemType.screenshot:
        return 'screenshot';
      case TripItemType.document:
        return 'document';
    }
  }

  String get label {
    switch (this) {
      case TripItemType.note:
        return 'Note';
      case TripItemType.link:
        return 'Lien';
      case TripItemType.screenshot:
        return 'Capture';
      case TripItemType.document:
        return 'Fichier';
    }
  }

  String get emoji {
    switch (this) {
      case TripItemType.note:
        return '📝';
      case TripItemType.link:
        return '🔗';
      case TripItemType.screenshot:
        return '📸';
      case TripItemType.document:
        return '📎';
    }
  }

  static TripItemType fromId(String? raw) {
    switch (raw) {
      case 'note':
        return TripItemType.note;
      case 'link':
        return TripItemType.link;
      case 'screenshot':
        return TripItemType.screenshot;
      case 'document':
        return TripItemType.document;
      default:
        return TripItemType.note;
    }
  }
}

enum TripDocKind {
  pdf,
  word,
  excel,
  googleDocs,
  googleSheets,
  googleSlides,
  googleDrive,
  other,
}

extension TripDocKindX on TripDocKind {
  String get id {
    switch (this) {
      case TripDocKind.pdf:
        return 'pdf';
      case TripDocKind.word:
        return 'word';
      case TripDocKind.excel:
        return 'excel';
      case TripDocKind.googleDocs:
        return 'google_docs';
      case TripDocKind.googleSheets:
        return 'google_sheets';
      case TripDocKind.googleSlides:
        return 'google_slides';
      case TripDocKind.googleDrive:
        return 'google_drive';
      case TripDocKind.other:
        return 'other';
    }
  }

  String get shortLabel {
    switch (this) {
      case TripDocKind.pdf:
        return 'PDF';
      case TripDocKind.word:
        return 'Word';
      case TripDocKind.excel:
        return 'Excel';
      case TripDocKind.googleDocs:
        return 'Google Docs';
      case TripDocKind.googleSheets:
        return 'Google Sheets';
      case TripDocKind.googleSlides:
        return 'Google Slides';
      case TripDocKind.googleDrive:
        return 'Google Drive';
      case TripDocKind.other:
        return 'Document';
    }
  }

  static TripDocKind fromId(String? raw) {
    switch (raw) {
      case 'pdf':
        return TripDocKind.pdf;
      case 'word':
        return TripDocKind.word;
      case 'excel':
        return TripDocKind.excel;
      case 'google_docs':
        return TripDocKind.googleDocs;
      case 'google_sheets':
        return TripDocKind.googleSheets;
      case 'google_slides':
        return TripDocKind.googleSlides;
      case 'google_drive':
        return TripDocKind.googleDrive;
      default:
        return TripDocKind.other;
    }
  }

  static TripDocKind detect({String? fileName, String? url}) {
    final lowerUrl = (url ?? '').toLowerCase();
    if (lowerUrl.contains('docs.google.com/document')) {
      return TripDocKind.googleDocs;
    }
    if (lowerUrl.contains('docs.google.com/spreadsheets')) {
      return TripDocKind.googleSheets;
    }
    if (lowerUrl.contains('docs.google.com/presentation')) {
      return TripDocKind.googleSlides;
    }
    if (lowerUrl.contains('drive.google.com') && (fileName == null || fileName.isEmpty)) {
      return TripDocKind.googleDrive;
    }

    final lowerFile = (fileName ?? '').toLowerCase();
    if (lowerFile.endsWith('.pdf')) return TripDocKind.pdf;
    if (lowerFile.endsWith('.doc') || lowerFile.endsWith('.docx') || lowerFile.endsWith('.odt')) {
      return TripDocKind.word;
    }
    if (lowerFile.endsWith('.xls') ||
        lowerFile.endsWith('.xlsx') ||
        lowerFile.endsWith('.csv') ||
        lowerFile.endsWith('.ods')) {
      return TripDocKind.excel;
    }
    if (lowerUrl.contains('drive.google.com')) {
      return TripDocKind.googleDrive;
    }
    return TripDocKind.other;
  }

  static String mimeTypeForFilename(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.doc')) return 'application/msword';
    if (lower.endsWith('.docx')) {
      return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    }
    if (lower.endsWith('.xls')) return 'application/vnd.ms-excel';
    if (lower.endsWith('.xlsx')) {
      return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
    }
    if (lower.endsWith('.csv')) return 'text/csv';
    if (lower.endsWith('.ppt')) return 'application/vnd.ms-powerpoint';
    if (lower.endsWith('.pptx')) {
      return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
    }
    if (lower.endsWith('.odt')) return 'application/vnd.oasis.opendocument.text';
    if (lower.endsWith('.ods')) return 'application/vnd.oasis.opendocument.spreadsheet';
    if (lower.endsWith('.txt')) return 'text/plain';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    return 'application/octet-stream';
  }
}

class TripPrepItem {
  final String id;
  final TripSection section;
  final TripItemType type;
  final String title;
  final String content;
  final String? url;
  final String categoryTag;
  final String? driveId;
  final String? fileName;
  final TripDocKind? docKind;
  final String? localBase64;
  final String? dayId;
  final bool isDone;
  final String? createdByName;
  final int createdAtMs;
  final int updatedAtMs;

  const TripPrepItem({
    required this.id,
    required this.section,
    required this.type,
    required this.title,
    this.content = '',
    this.url,
    this.categoryTag = '',
    this.driveId,
    this.fileName,
    this.docKind,
    this.localBase64,
    this.dayId,
    this.isDone = false,
    this.createdByName,
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  String? get previewImageUrl {
    if (driveId != null && driveId!.isNotEmpty) {
      return 'https://lh3.googleusercontent.com/d/$driveId=w800';
    }
    return null;
  }

  String? get fullImageUrl {
    if (driveId != null && driveId!.isNotEmpty) {
      return 'https://lh3.googleusercontent.com/d/$driveId=w1920';
    }
    return null;
  }

  String? get openableUrl {
    if (url != null && url!.trim().isNotEmpty) {
      final trimmed = url!.trim();
      if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
        return trimmed;
      }
      return 'https://$trimmed';
    }
    if (driveId != null && driveId!.isNotEmpty) {
      return 'https://drive.google.com/file/d/$driveId/view';
    }
    return null;
  }

  TripPrepItem copyWith({
    String? id,
    TripSection? section,
    TripItemType? type,
    String? title,
    String? content,
    String? url,
    bool clearUrl = false,
    String? categoryTag,
    String? driveId,
    bool clearDriveId = false,
    String? fileName,
    bool clearFileName = false,
    TripDocKind? docKind,
    String? localBase64,
    bool clearLocalBase64 = false,
    String? dayId,
    bool clearDayId = false,
    bool? isDone,
    String? createdByName,
    int? createdAtMs,
    int? updatedAtMs,
  }) {
    return TripPrepItem(
      id: id ?? this.id,
      section: section ?? this.section,
      type: type ?? this.type,
      title: title ?? this.title,
      content: content ?? this.content,
      url: clearUrl ? null : (url ?? this.url),
      categoryTag: categoryTag ?? this.categoryTag,
      driveId: clearDriveId ? null : (driveId ?? this.driveId),
      fileName: clearFileName ? null : (fileName ?? this.fileName),
      docKind: docKind ?? this.docKind,
      localBase64: clearLocalBase64 ? null : (localBase64 ?? this.localBase64),
      dayId: clearDayId ? null : (dayId ?? this.dayId),
      isDone: isDone ?? this.isDone,
      createdByName: createdByName ?? this.createdByName,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'section': section.id,
        'type': type.id,
        'title': title,
        'content': content,
        if (url != null && url!.isNotEmpty) 'url': url,
        'categoryTag': categoryTag,
        if (driveId != null && driveId!.isNotEmpty) 'driveId': driveId,
        if (fileName != null && fileName!.isNotEmpty) 'fileName': fileName,
        if (docKind != null) 'docKind': docKind!.id,
        if (localBase64 != null && localBase64!.isNotEmpty) 'localBase64': localBase64,
        if (dayId != null && dayId!.isNotEmpty) 'dayId': dayId,
        'isDone': isDone,
        if (createdByName != null && createdByName!.isNotEmpty) 'createdByName': createdByName,
        'createdAtMs': createdAtMs,
        'updatedAtMs': updatedAtMs,
      };

  factory TripPrepItem.fromJson(Map<String, dynamic> json) {
    final type = TripItemTypeX.fromId(json['type'] as String?);
    final fileName = json['fileName'] as String?;
    final url = json['url'] as String?;
    final rawDocKind = json['docKind'] as String?;
    return TripPrepItem(
      id: json['id'] as String? ?? '',
      section: TripSectionX.fromId(json['section'] as String?),
      type: type,
      title: json['title'] as String? ?? '',
      content: json['content'] as String? ?? '',
      url: url,
      categoryTag: json['categoryTag'] as String? ?? '',
      driveId: json['driveId'] as String?,
      fileName: fileName,
      docKind: rawDocKind != null
          ? TripDocKindX.fromId(rawDocKind)
          : (type == TripItemType.document ? TripDocKindX.detect(fileName: fileName, url: url) : null),
      localBase64: json['localBase64'] as String?,
      dayId: json['dayId'] as String?,
      isDone: json['isDone'] == true,
      createdByName: json['createdByName'] as String?,
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

class TripDayActivity {
  final String id;
  final String timeLabel;
  final String title;
  final String details;
  final bool isDone;

  const TripDayActivity({
    required this.id,
    this.timeLabel = '',
    required this.title,
    this.details = '',
    this.isDone = false,
  });

  TripDayActivity copyWith({
    String? id,
    String? timeLabel,
    String? title,
    String? details,
    bool? isDone,
  }) {
    return TripDayActivity(
      id: id ?? this.id,
      timeLabel: timeLabel ?? this.timeLabel,
      title: title ?? this.title,
      details: details ?? this.details,
      isDone: isDone ?? this.isDone,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'timeLabel': timeLabel,
        'title': title,
        'details': details,
        'isDone': isDone,
      };

  factory TripDayActivity.fromJson(Map<String, dynamic> json) => TripDayActivity(
        id: json['id'] as String? ?? '',
        timeLabel: json['timeLabel'] as String? ?? '',
        title: json['title'] as String? ?? '',
        details: json['details'] as String? ?? '',
        isDone: json['isDone'] == true,
      );
}

class TripDayPlan {
  final String id;
  final int dayNumber;
  final String dateLabel;
  final String theme;
  final String emoji;
  final String notes;
  final List<TripDayActivity> activities;

  const TripDayPlan({
    required this.id,
    required this.dayNumber,
    this.dateLabel = '',
    required this.theme,
    this.emoji = '🗺️',
    this.notes = '',
    this.activities = const [],
  });

  TripDayPlan copyWith({
    String? id,
    int? dayNumber,
    String? dateLabel,
    String? theme,
    String? emoji,
    String? notes,
    List<TripDayActivity>? activities,
  }) {
    return TripDayPlan(
      id: id ?? this.id,
      dayNumber: dayNumber ?? this.dayNumber,
      dateLabel: dateLabel ?? this.dateLabel,
      theme: theme ?? this.theme,
      emoji: emoji ?? this.emoji,
      notes: notes ?? this.notes,
      activities: activities ?? this.activities,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'dayNumber': dayNumber,
        'dateLabel': dateLabel,
        'theme': theme,
        'emoji': emoji,
        'notes': notes,
        'activities': activities.map((a) => a.toJson()).toList(),
      };

  factory TripDayPlan.fromJson(Map<String, dynamic> json) => TripDayPlan(
        id: json['id'] as String? ?? '',
        dayNumber: (json['dayNumber'] as num?)?.toInt() ?? 1,
        dateLabel: json['dateLabel'] as String? ?? '',
        theme: json['theme'] as String? ?? '',
        emoji: json['emoji'] as String? ?? '🗺️',
        notes: json['notes'] as String? ?? '',
        activities: (json['activities'] as List<dynamic>?)
                ?.map((e) => TripDayActivity.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      );
}

class TripPlan {
  final String id;
  final String title;
  final String destination;
  final String emoji;
  final String? startDateIso;
  final String? endDateIso;
  final int accentColorHex;
  final List<TripPrepItem> items;
  final List<TripDayPlan> days;
  final int createdAtMs;
  final int updatedAtMs;

  const TripPlan({
    required this.id,
    required this.title,
    this.destination = '',
    this.emoji = '✈️',
    this.startDateIso,
    this.endDateIso,
    this.accentColorHex = 0xFF0D9488,
    this.items = const [],
    this.days = const [],
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  List<TripPrepItem> itemsForSection(TripSection section) =>
      items.where((i) => i.section == section).toList()
        ..sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));

  List<TripPrepItem> itemsForDay(String dayId) =>
      items.where((i) => i.dayId == dayId).toList()
        ..sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));

  int countByType(TripItemType type) => items.where((i) => i.type == type).length;

  String? countdownLabel({DateTime? now}) {
    if (startDateIso == null || startDateIso!.isEmpty) return null;
    final start = DateTime.tryParse(startDateIso!);
    if (start == null) return null;
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final startDay = DateTime(start.year, start.month, start.day);
    final diff = startDay.difference(today).inDays;
    if (diff > 0) return 'J-$diff';
    if (diff == 0) return "C'est aujourd'hui !";
    if (endDateIso != null && endDateIso!.isNotEmpty) {
      final end = DateTime.tryParse(endDateIso!);
      if (end != null) {
        final endDay = DateTime(end.year, end.month, end.day);
        if (!today.isAfter(endDay)) return 'En voyage !';
      }
    }
    return 'Voyage passé';
  }

  String? formattedDateRange() {
    if (startDateIso == null || startDateIso!.isEmpty) return null;
    final start = DateTime.tryParse(startDateIso!);
    if (start == null) return null;
    String fmt(DateTime d) {
      const months = [
        'janv.',
        'févr.',
        'mars',
        'avr.',
        'mai',
        'juin',
        'juil.',
        'août',
        'sept.',
        'oct.',
        'nov.',
        'déc.',
      ];
      return '${d.day} ${months[d.month - 1]} ${d.year}';
    }

    if (endDateIso != null && endDateIso!.isNotEmpty) {
      final end = DateTime.tryParse(endDateIso!);
      if (end != null) {
        if (start.year == end.year) {
          const months = [
            'janv.',
            'févr.',
            'mars',
            'avr.',
            'mai',
            'juin',
            'juil.',
            'août',
            'sept.',
            'oct.',
            'nov.',
            'déc.',
          ];
          return '${start.day} ${months[start.month - 1]} → ${end.day} ${months[end.month - 1]} ${end.year}';
        }
        return '${fmt(start)} → ${fmt(end)}';
      }
    }
    return fmt(start);
  }

  TripPlan copyWith({
    String? id,
    String? title,
    String? destination,
    String? emoji,
    String? startDateIso,
    bool clearStartDate = false,
    String? endDateIso,
    bool clearEndDate = false,
    int? accentColorHex,
    List<TripPrepItem>? items,
    List<TripDayPlan>? days,
    int? createdAtMs,
    int? updatedAtMs,
  }) {
    return TripPlan(
      id: id ?? this.id,
      title: title ?? this.title,
      destination: destination ?? this.destination,
      emoji: emoji ?? this.emoji,
      startDateIso: clearStartDate ? null : (startDateIso ?? this.startDateIso),
      endDateIso: clearEndDate ? null : (endDateIso ?? this.endDateIso),
      accentColorHex: accentColorHex ?? this.accentColorHex,
      items: items ?? this.items,
      days: days ?? this.days,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'destination': destination,
        'emoji': emoji,
        if (startDateIso != null && startDateIso!.isNotEmpty) 'startDateIso': startDateIso,
        if (endDateIso != null && endDateIso!.isNotEmpty) 'endDateIso': endDateIso,
        'accentColorHex': accentColorHex,
        'items': items.map((i) => i.toJson()).toList(),
        'days': days.map((d) => d.toJson()).toList(),
        'createdAtMs': createdAtMs,
        'updatedAtMs': updatedAtMs,
      };

  factory TripPlan.fromJson(Map<String, dynamic> json) => TripPlan(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        destination: json['destination'] as String? ?? '',
        emoji: json['emoji'] as String? ?? '✈️',
        startDateIso: json['startDateIso'] as String?,
        endDateIso: json['endDateIso'] as String?,
        accentColorHex: (json['accentColorHex'] as num?)?.toInt() ?? 0xFF0D9488,
        items: (json['items'] as List<dynamic>?)
                ?.map((e) => TripPrepItem.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
        days: (json['days'] as List<dynamic>?)
                ?.map((e) => TripDayPlan.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
        createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
        updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
      );
}

class TripPlannerStorage {
  static const String _prefsKey = 'trip_planner_plans_v1';
  static const String metaParentId = '__trip_planner_meta__';
  static const String metaRecordId = '__trip_planner__plans';
  static const String driveFolderName = 'Gallerie_Voyages';

  static bool isMetaRecord(CustomAlbumRecord ca) {
    return ca.parentId == metaParentId ||
        ca.id == metaRecordId ||
        ca.id.startsWith('__trip_planner__');
  }

  static List<TripPlan> decodeList(String raw) {
    if (raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => TripPlan.fromJson(e as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
  }

  static String encodeList(List<TripPlan> plans) {
    return jsonEncode(plans.map((p) => p.toJson()).toList());
  }

  static List<TripPlan> parseFromCustomAlbums(List<CustomAlbumRecord> records) {
    for (final ca in records.reversed) {
      if (ca.id == metaRecordId || ca.parentId == metaParentId) {
        if (ca.isDeleted) return [];
        try {
          return decodeList(ca.name);
        } catch (_) {
          return [];
        }
      }
    }
    return [];
  }

  static List<TripPlan> mergePlans(List<TripPlan> local, List<TripPlan> cloud) {
    final byId = <String, TripPlan>{for (final p in cloud) p.id: p};
    for (final p in local) {
      final existing = byId[p.id];
      if (existing == null || p.updatedAtMs > existing.updatedAtMs) {
        byId[p.id] = p;
      }
    }
    return byId.values.toList()
      ..sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
  }

  static Future<List<TripPlan>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return [];
      return decodeList(raw);
    } catch (_) {
      return [];
    }
  }

  static Future<void> save(List<TripPlan> plans, {bool pushCloud = true}) async {
    final encoded = encodeList(plans);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, encoded);
    } catch (_) {}
    if (pushCloud) {
      try {
        await CloudSyncService.createCustomAlbum(
          id: metaRecordId,
          name: encoded,
          parentId: metaParentId,
          isFolder: false,
          isDeleted: false,
        );
      } catch (_) {}
    }
  }

  static Future<List<TripPlan>> syncFromCloud(List<CustomAlbumRecord> records) async {
    final local = await load();
    final cloud = parseFromCustomAlbums(records);

    if (cloud.isEmpty && local.isNotEmpty) {
      await save(local, pushCloud: true);
      return local;
    }
    if (local.isEmpty && cloud.isNotEmpty) {
      await save(cloud, pushCloud: false);
      return cloud;
    }
    if (local.isEmpty && cloud.isEmpty) {
      return [];
    }

    final merged = mergePlans(local, cloud);
    final cloudById = {for (final p in cloud) p.id: p};
    bool needsCloudPush = merged.length != cloud.length;
    if (!needsCloudPush) {
      for (final p in merged) {
        final cp = cloudById[p.id];
        if (cp == null || p.updatedAtMs > cp.updatedAtMs) {
          needsCloudPush = true;
          break;
        }
      }
    }
    await save(merged, pushCloud: needsCloudPush);
    return merged;
  }
}
