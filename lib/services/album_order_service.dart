import 'dart:convert';
import 'cloud_sync_service.dart';

enum AlbumSortMode {
  captureDateDesc,
  captureDateAsc,
  alphabetical,
  custom,
}

extension AlbumSortModeLabel on AlbumSortMode {
  String get key {
    switch (this) {
      case AlbumSortMode.captureDateDesc:
        return 'captureDateDesc';
      case AlbumSortMode.captureDateAsc:
        return 'captureDateAsc';
      case AlbumSortMode.alphabetical:
        return 'alphabetical';
      case AlbumSortMode.custom:
        return 'custom';
    }
  }

  String get shortLabel {
    switch (this) {
      case AlbumSortMode.captureDateDesc:
        return 'Date (récent)';
      case AlbumSortMode.captureDateAsc:
        return 'Date (ancien)';
      case AlbumSortMode.alphabetical:
        return 'Alphabétique';
      case AlbumSortMode.custom:
        return 'Ordre personnalisé';
    }
  }

  static AlbumSortMode parse(String? raw) {
    switch (raw) {
      case 'captureDateAsc':
        return AlbumSortMode.captureDateAsc;
      case 'alphabetical':
        return AlbumSortMode.alphabetical;
      case 'custom':
        return AlbumSortMode.custom;
      case 'captureDateDesc':
      default:
        return AlbumSortMode.captureDateDesc;
    }
  }
}

class AlbumOrderConfig {
  final AlbumSortMode defaultMode;
  final List<int> customPhotoIds;

  const AlbumOrderConfig({
    this.defaultMode = AlbumSortMode.captureDateDesc,
    this.customPhotoIds = const [],
  });

  AlbumOrderConfig copyWith({
    AlbumSortMode? defaultMode,
    List<int>? customPhotoIds,
  }) {
    return AlbumOrderConfig(
      defaultMode: defaultMode ?? this.defaultMode,
      customPhotoIds: customPhotoIds ?? this.customPhotoIds,
    );
  }

  Map<String, dynamic> toJson() => {
        'mode': defaultMode.key,
        'order': customPhotoIds,
      };

  static AlbumOrderConfig? tryParse(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final mode = AlbumSortModeLabel.parse(decoded['mode'] as String?);
        final rawOrder = decoded['order'];
        final order = <int>[];
        if (rawOrder is List) {
          for (final item in rawOrder) {
            final parsed = item is num ? item.toInt() : int.tryParse(item.toString());
            if (parsed != null) order.add(parsed);
          }
        }
        return AlbumOrderConfig(
          defaultMode: mode,
          customPhotoIds: order,
        );
      }
    } catch (_) {}
    return null;
  }
}

class AlbumOrderService {
  AlbumOrderService._();

  static const String kOrderMetaParentId = '__order_meta__';

  static bool isOrderMetaRecord(CustomAlbumRecord ca) {
    return ca.parentId == kOrderMetaParentId || ca.id.startsWith('__order__');
  }

  static Map<String, AlbumOrderConfig> parseFromCustomAlbums(List<CustomAlbumRecord> records) {
    final result = <String, AlbumOrderConfig>{};
    for (final ca in records) {
      if (!isOrderMetaRecord(ca)) continue;
      final albumId = ca.id.startsWith('__order__')
          ? ca.id.substring('__order__'.length)
          : ca.id;
      if (albumId.isEmpty) continue;
      if (ca.isDeleted) {
        result.remove(albumId);
      } else {
        final parsed = AlbumOrderConfig.tryParse(ca.name);
        if (parsed != null) {
          result[albumId] = parsed;
        }
      }
    }
    return result;
  }

  static Future<bool> saveAlbumOrder(String albumId, AlbumOrderConfig config) {
    return CloudSyncService.createCustomAlbum(
      id: '__order__$albumId',
      name: jsonEncode(config.toJson()),
      parentId: kOrderMetaParentId,
      isFolder: false,
      isDeleted: false,
    );
  }

  static String _sortableDateKey(String captureDate, String dateFolder, String year) {
    final c = captureDate.trim();
    if (c.isNotEmpty) return c;
    final d = dateFolder.trim();
    if (d.isNotEmpty) return d;
    return year.trim();
  }

  static List<T> sortItems<T>({
    required List<T> items,
    required AlbumSortMode mode,
    required List<int> customOrderIds,
    required int Function(T item) getId,
    required String Function(T item) getFilename,
    required String Function(T item) getCaptureDate,
    required String Function(T item) getDateFolder,
    required String Function(T item) getYear,
  }) {
    final list = List<T>.from(items);
    switch (mode) {
      case AlbumSortMode.captureDateDesc:
        list.sort((a, b) {
          final da = _sortableDateKey(getCaptureDate(a), getDateFolder(a), getYear(a));
          final db = _sortableDateKey(getCaptureDate(b), getDateFolder(b), getYear(b));
          final cmp = db.compareTo(da);
          if (cmp != 0) return cmp;
          return getFilename(a).toLowerCase().compareTo(getFilename(b).toLowerCase());
        });
        return list;

      case AlbumSortMode.captureDateAsc:
        list.sort((a, b) {
          final da = _sortableDateKey(getCaptureDate(a), getDateFolder(a), getYear(a));
          final db = _sortableDateKey(getCaptureDate(b), getDateFolder(b), getYear(b));
          final cmp = da.compareTo(db);
          if (cmp != 0) return cmp;
          return getFilename(a).toLowerCase().compareTo(getFilename(b).toLowerCase());
        });
        return list;

      case AlbumSortMode.alphabetical:
        list.sort((a, b) => getFilename(a).toLowerCase().compareTo(getFilename(b).toLowerCase()));
        return list;

      case AlbumSortMode.custom:
        if (customOrderIds.isEmpty) {
          return list;
        }
        final rankById = <int, int>{};
        for (int i = 0; i < customOrderIds.length; i++) {
          rankById.putIfAbsent(customOrderIds[i], () => i);
        }
        final fallbackRank = customOrderIds.length + 100000;
        list.sort((a, b) {
          final ra = rankById[getId(a)] ?? fallbackRank;
          final rb = rankById[getId(b)] ?? fallbackRank;
          if (ra != rb) return ra.compareTo(rb);
          final da = _sortableDateKey(getCaptureDate(a), getDateFolder(a), getYear(a));
          final db = _sortableDateKey(getCaptureDate(b), getDateFolder(b), getYear(b));
          return db.compareTo(da);
        });
        return list;
    }
  }
}
