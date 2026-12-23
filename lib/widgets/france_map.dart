import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/cloud_sync_service.dart';

enum FranceZoneKind { region, department }

class FranceZoneGeo {
  final String id; // 'reg_11' or 'dep_85'
  final String code; // '11', '85', '2A'
  final String name;
  final FranceZoneKind kind;
  final String? regionCode;
  final LatLng center;
  final List<List<LatLng>> polygons;
  final double minLat;
  final double maxLat;
  final double minLon;
  final double maxLon;

  const FranceZoneGeo({
    required this.id,
    required this.code,
    required this.name,
    required this.kind,
    this.regionCode,
    required this.center,
    required this.polygons,
    required this.minLat,
    required this.maxLat,
    required this.minLon,
    required this.maxLon,
  });

  String get displayLabel => kind == FranceZoneKind.department ? '$code · $name' : name;

  bool containsPoint(double lat, double lon) {
    if (lat < minLat || lat > maxLat || lon < minLon || lon > maxLon) {
      return false;
    }
    for (final poly in polygons) {
      if (_pointInPolygon(lat, lon, poly)) return true;
    }
    return false;
  }

  static bool _pointInPolygon(double lat, double lon, List<LatLng> poly) {
    var inside = false;
    for (int i = 0, j = poly.length - 1; i < poly.length; j = i++) {
      final xi = poly[i].longitude, yi = poly[i].latitude;
      final xj = poly[j].longitude, yj = poly[j].latitude;
      final intersect = ((yi > lat) != (yj > lat)) &&
          (lon < (xj - xi) * (lat - yi) / ((yj - yi) == 0 ? 1e-9 : (yj - yi)) + xi);
      if (intersect) inside = !inside;
    }
    return inside;
  }

  factory FranceZoneGeo.fromJson(Map<String, dynamic> m, FranceZoneKind kind) {
    final code = m['code'].toString();
    final name = m['name'].toString();
    final centerRaw = m['center'] as List<dynamic>;
    final polysRaw = m['polygons'] as List<dynamic>;

    double minLat = 90.0;
    double maxLat = -90.0;
    double minLon = 180.0;
    double maxLon = -180.0;

    final polys = <List<LatLng>>[];
    for (final pr in polysRaw) {
      final pts = <LatLng>[];
      for (final pt in (pr as List<dynamic>)) {
        final lon = (pt[0] as num).toDouble().clamp(-180.0, 180.0);
        final lat = (pt[1] as num).toDouble().clamp(-85.0, 85.0);
        if (lat < minLat) minLat = lat;
        if (lat > maxLat) maxLat = lat;
        if (lon < minLon) minLon = lon;
        if (lon > maxLon) maxLon = lon;
        pts.add(LatLng(lat, lon));
      }
      if (pts.length >= 3) polys.add(pts);
    }

    return FranceZoneGeo(
      id: kind == FranceZoneKind.region ? 'reg_$code' : 'dep_$code',
      code: code,
      name: name,
      kind: kind,
      regionCode: m['region']?.toString(),
      center: LatLng(
        (centerRaw[1] as num).toDouble().clamp(-85.0, 85.0),
        (centerRaw[0] as num).toDouble().clamp(-180.0, 180.0),
      ),
      polygons: polys,
      minLat: minLat,
      maxLat: maxLat,
      minLon: minLon,
      maxLon: maxLon,
    );
  }
}

class FranceGeoLoader {
  static List<FranceZoneGeo>? _cachedRegions;
  static List<FranceZoneGeo>? _cachedDepartments;

  static Future<List<FranceZoneGeo>> loadRegions() async {
    if (_cachedRegions != null) return _cachedRegions!;
    final raw = await rootBundle.loadString('assets/data/france_regions.json');
    final list = jsonDecode(raw) as List<dynamic>;
    _cachedRegions = list
        .map((e) => FranceZoneGeo.fromJson(e as Map<String, dynamic>, FranceZoneKind.region))
        .where((z) => z.polygons.isNotEmpty)
        .toList(growable: false);
    return _cachedRegions!;
  }

  static Future<List<FranceZoneGeo>> loadDepartments() async {
    if (_cachedDepartments != null) return _cachedDepartments!;
    final raw = await rootBundle.loadString('assets/data/france_departements.json');
    final list = jsonDecode(raw) as List<dynamic>;
    _cachedDepartments = list
        .map((e) => FranceZoneGeo.fromJson(e as Map<String, dynamic>, FranceZoneKind.department))
        .where((z) => z.polygons.isNotEmpty)
        .toList(growable: false);
    return _cachedDepartments!;
  }
}

class FranceFolderOption {
  final String id;
  final String name;
  final String pathLabel;
  final bool isFrench;
  final bool isFolder;
  final int photoCount;
  final int videoCount;

  const FranceFolderOption({
    required this.id,
    required this.name,
    this.pathLabel = '',
    this.isFrench = true,
    this.isFolder = false,
    this.photoCount = 0,
    this.videoCount = 0,
  });

  int get totalCount => photoCount + videoCount;
}

class FranceZoneMediaCounts {
  final int photoCount;
  final int videoCount;
  final int gpsCount;

  const FranceZoneMediaCounts({
    this.photoCount = 0,
    this.videoCount = 0,
    this.gpsCount = 0,
  });

  int get totalCount => photoCount + videoCount;
}

class FranceZoneStats {
  final FranceZoneGeo zone;
  final String? parentRegionName;
  final List<FranceFolderOption> directFolders;
  final List<FranceFolderOption> allFolders;
  final int photoCount;
  final int videoCount;
  final int gpsCount;
  final List<FranceZoneStats> childDepartments;

  const FranceZoneStats({
    required this.zone,
    this.parentRegionName,
    this.directFolders = const [],
    this.allFolders = const [],
    this.photoCount = 0,
    this.videoCount = 0,
    this.gpsCount = 0,
    this.childDepartments = const [],
  });

  int get totalMedia => photoCount + videoCount;
  bool get hasContent => allFolders.isNotEmpty || totalMedia > 0;
}

class FranceAssignmentsStorage {
  static const String _prefsKey = 'france_zone_assignments_v1';
  static const String metaParentId = '__france_meta__';
  static const String metaRecordId = '__france__assignments';

  static bool isMetaRecord(CustomAlbumRecord ca) {
    return ca.parentId == metaParentId || ca.id == metaRecordId || ca.id.startsWith('__france__');
  }

  static Map<String, List<String>> parseFromCustomAlbums(List<CustomAlbumRecord> records) {
    for (final ca in records.reversed) {
      if (ca.id == metaRecordId) {
        if (ca.isDeleted) return {};
        try {
          return decode(ca.name);
        } catch (_) {
          return {};
        }
      }
    }
    return {};
  }

  static Map<String, List<String>> decode(String raw) {
    if (raw.isEmpty) return {};
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final out = <String, List<String>>{};
    for (final entry in decoded.entries) {
      final list = entry.value;
      if (list is List) {
        final ids = list.map((e) => e.toString()).where((e) => e.isNotEmpty).toSet().toList();
        if (ids.isNotEmpty) {
          out[entry.key] = ids;
        }
      }
    }
    return out;
  }

  static String encode(Map<String, List<String>> data) {
    final cleaned = <String, List<String>>{};
    for (final entry in data.entries) {
      final ids = entry.value.where((e) => e.isNotEmpty).toSet().toList();
      if (ids.isNotEmpty) {
        cleaned[entry.key] = ids;
      }
    }
    return jsonEncode(cleaned);
  }

  static Future<Map<String, List<String>>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return {};
      return decode(raw);
    } catch (_) {
      return {};
    }
  }

  static Future<void> save(Map<String, List<String>> assignments, {bool pushCloud = true}) async {
    final encoded = encode(assignments);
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

  static Future<Map<String, List<String>>> syncFromCloud(List<CustomAlbumRecord> records) async {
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
    final merged = <String, List<String>>{
      for (final e in cloud.entries) e.key: List<String>.from(e.value),
    };
    bool needsCloudPush = false;
    for (final entry in local.entries) {
      final existing = merged[entry.key] ?? <String>[];
      final union = <String>{...existing, ...entry.value}.toList();
      if (union.length > existing.length) {
        merged[entry.key] = union;
        needsCloudPush = true;
      }
    }
    await save(merged, pushCloud: needsCloudPush);
    return merged;
  }
}

class FrancePhotoAssignmentsStorage {
  static const String _prefsKey = 'france_zone_photo_assignments_v1';
  static const String metaParentId = '__france_meta__';
  static const String metaRecordId = '__france__photo_assignments';

  static bool isMetaRecord(CustomAlbumRecord ca) {
    return ca.id == metaRecordId || ca.parentId == metaParentId;
  }

  static Map<String, List<int>> decode(String raw) {
    if (raw.isEmpty) return {};
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final out = <String, List<int>>{};
    for (final entry in decoded.entries) {
      final list = entry.value;
      if (list is List) {
        final ids = list
            .map((e) => e is int ? e : int.tryParse('$e'))
            .whereType<int>()
            .toSet()
            .toList();
        if (ids.isNotEmpty) {
          out[entry.key] = ids;
        }
      }
    }
    return out;
  }

  static String encode(Map<String, List<int>> data) {
    final cleaned = <String, List<int>>{};
    for (final entry in data.entries) {
      final ids = entry.value.toSet().toList();
      if (ids.isNotEmpty) {
        cleaned[entry.key] = ids;
      }
    }
    return jsonEncode(cleaned);
  }

  static Map<String, List<int>> parseFromCustomAlbums(List<CustomAlbumRecord> records) {
    for (final ca in records.reversed) {
      if (ca.id == metaRecordId) {
        if (ca.isDeleted) return {};
        try {
          return decode(ca.name);
        } catch (_) {
          return {};
        }
      }
    }
    return {};
  }

  static Future<Map<String, List<int>>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return {};
      return decode(raw);
    } catch (_) {
      return {};
    }
  }

  static Future<void> save(Map<String, List<int>> assignments, {bool pushCloud = true}) async {
    final encoded = encode(assignments);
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

  static Future<Map<String, List<int>>> syncFromCloud(List<CustomAlbumRecord> records) async {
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
    final merged = <String, List<int>>{
      for (final e in cloud.entries) e.key: List<int>.from(e.value),
    };
    bool needsCloudPush = false;
    for (final entry in local.entries) {
      final existing = merged[entry.key] ?? <int>[];
      final union = <int>{...existing, ...entry.value}.toList();
      if (union.length > existing.length) {
        merged[entry.key] = union;
        needsCloudPush = true;
      }
    }
    await save(merged, pushCloud: needsCloudPush);
    return merged;
  }
}

/// Dialog de sélection d'un couple Département / Région de France (pour un album ou des photos).
Future<FranceZoneGeo?> showAssignFranceZoneDialog(
  BuildContext context, {
  required String targetLabel,
  required Set<String> alreadyAssignedZoneIds,
}) async {
  final results = await Future.wait([
    FranceGeoLoader.loadRegions(),
    FranceGeoLoader.loadDepartments(),
  ]);
  if (!context.mounted) return null;

  final regions = List<FranceZoneGeo>.from(results[0])
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  final departments = List<FranceZoneGeo>.from(results[1])
    ..sort((a, b) => a.code.compareTo(b.code));
  final regionByCode = {for (final r in regions) r.code: r};
  final deptsByRegion = <String, List<FranceZoneGeo>>{};
  for (final d in departments) {
    final rCode = d.regionCode ?? '';
    deptsByRegion.putIfAbsent(rCode, () => []).add(d);
  }

  String query = '';
  String? selectedRegionFilter;

  return showDialog<FranceZoneGeo>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final q = query.trim().toLowerCase();
        final rows = <({bool isHeader, String? headerTitle, FranceZoneGeo? zone, String? regionName})>[];

        for (final reg in regions) {
          if (selectedRegionFilter != null && reg.code != selectedRegionFilter) continue;
          final childDepts = deptsByRegion[reg.code] ?? const <FranceZoneGeo>[];
          final regMatches = q.isEmpty || reg.name.toLowerCase().contains(q);
          final matchingDepts = q.isEmpty
              ? childDepts
              : childDepts.where((d) {
                  return d.name.toLowerCase().contains(q) ||
                      d.code.toLowerCase().contains(q) ||
                      reg.name.toLowerCase().contains(q);
                }).toList();

          if (!regMatches && matchingDepts.isEmpty) continue;

          rows.add((isHeader: true, headerTitle: reg.name, zone: reg, regionName: reg.name));
          for (final d in matchingDepts) {
            rows.add((
              isHeader: false,
              headerTitle: null,
              zone: d,
              regionName: regionByCode[d.regionCode]?.name ?? reg.name,
            ));
          }
        }

        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Row(
            children: [
              const Text('🇫🇷', style: TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Associer à un département / région',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF1E293B)),
                    ),
                    Text(
                      targetLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 440,
            height: 430,
            child: Column(
              children: [
                TextField(
                  autofocus: false,
                  onChanged: (v) => setDialogState(() => query = v),
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Rechercher (ex. 75, Paris, Vendée, Bretagne...)',
                    hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 32,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: const Text('Toutes les régions', style: TextStyle(fontSize: 11)),
                          selected: selectedRegionFilter == null,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => setDialogState(() => selectedRegionFilter = null),
                        ),
                      ),
                      ...regions.map(
                        (r) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(r.name, style: const TextStyle(fontSize: 11)),
                            selected: selectedRegionFilter == r.code,
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) => setDialogState(
                              () => selectedRegionFilter = selectedRegionFilter == r.code ? null : r.code,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: rows.isEmpty
                      ? const Center(
                          child: Text(
                            'Aucun département ou région trouvé',
                            style: TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                          ),
                        )
                      : ListView.builder(
                          itemCount: rows.length,
                          itemBuilder: (_, idx) {
                            final row = rows[idx];
                            final zone = row.zone!;
                            final isAssigned = alreadyAssignedZoneIds.contains(zone.id);

                            if (row.isHeader) {
                              return InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => Navigator.of(ctx).pop(zone),
                                child: Container(
                                  margin: const EdgeInsets.only(top: 6, bottom: 2),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: isAssigned ? const Color(0xFFECFDF5) : const Color(0xFFF0F9FF),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: isAssigned ? const Color(0xFF6EE7B7) : const Color(0xFFBAE6FD),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.map_rounded, size: 15, color: Color(0xFF0284C7)),
                                      const SizedBox(width: 7),
                                      Expanded(
                                        child: Text(
                                          'Région · ${zone.name}',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF0369A1),
                                          ),
                                        ),
                                      ),
                                      if (isAssigned)
                                        const Text(
                                          'Associé ✓',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF059669),
                                          ),
                                        )
                                      else
                                        const Text(
                                          'Toute la région',
                                          style: TextStyle(fontSize: 10.5, color: Color(0xFF0284C7)),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            }

                            return ListTile(
                              dense: true,
                              visualDensity: VisualDensity.compact,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              tileColor: isAssigned ? const Color(0xFFECFDF5) : null,
                              leading: Container(
                                width: 32,
                                alignment: Alignment.center,
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                                decoration: BoxDecoration(
                                  color: isAssigned ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  zone.code,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: isAssigned ? Colors.white : const Color(0xFF334155),
                                  ),
                                ),
                              ),
                              title: Text(
                                zone.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                row.regionName ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                              ),
                              trailing: isAssigned
                                  ? const Icon(Icons.check_circle_rounded, size: 18, color: Color(0xFF10B981))
                                  : const Icon(Icons.add_circle_outline_rounded, size: 18, color: Color(0xFF94A3B8)),
                              onTap: () => Navigator.of(ctx).pop(zone),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Fermer'),
            ),
          ],
        );
      },
    ),
  );
}

Future<String?> showPickFranceFolderDialog(
  BuildContext context, {
  required String zoneLabel,
  required List<FranceFolderOption> availableFolders,
  required Set<String> alreadyAssignedIds,
}) {
  String query = '';
  bool frenchOnly = true;

  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final q = query.trim().toLowerCase();
        final filtered = availableFolders.where((f) {
          if (frenchOnly && !f.isFrench) return false;
          if (q.isEmpty) return true;
          return f.name.toLowerCase().contains(q) || f.pathLabel.toLowerCase().contains(q);
        }).toList();

        return AlertDialog(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Row(
                children: [
                  Icon(Icons.folder_special_rounded, color: Color(0xFFF97316), size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Assigner un dossier',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                '🇫🇷 $zoneLabel',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.normal, color: Color(0xFF64748B)),
              ),
            ],
          ),
          content: SizedBox(
            width: 400,
            height: 430,
            child: Column(
              children: [
                TextField(
                  decoration: InputDecoration(
                    hintText: 'Rechercher un dossier ou album...',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onChanged: (v) => setDialogState(() => query = v),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('🇫🇷 Dossiers France'),
                        selected: frenchOnly,
                        onSelected: (_) => setDialogState(() => frenchOnly = true),
                        labelStyle: TextStyle(
                          fontSize: 11.5,
                          fontWeight: frenchOnly ? FontWeight.w700 : FontWeight.w500,
                          color: frenchOnly ? Colors.white : const Color(0xFF475569),
                        ),
                        selectedColor: const Color(0xFF0EA5E9),
                        backgroundColor: const Color(0xFFF1F5F9),
                        visualDensity: VisualDensity.compact,
                      ),
                      ChoiceChip(
                        label: const Text('Tous les dossiers'),
                        selected: !frenchOnly,
                        onSelected: (_) => setDialogState(() => frenchOnly = false),
                        labelStyle: TextStyle(
                          fontSize: 11.5,
                          fontWeight: !frenchOnly ? FontWeight.w700 : FontWeight.w500,
                          color: !frenchOnly ? Colors.white : const Color(0xFF475569),
                        ),
                        selectedColor: const Color(0xFFF97316),
                        backgroundColor: const Color(0xFFF1F5F9),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: filtered.isEmpty
                      ? const Center(
                          child: Text(
                            'Aucun dossier trouvé',
                            style: TextStyle(color: Color(0xFF64748B)),
                          ),
                        )
                      : ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, idx) {
                            final f = filtered[idx];
                            final isAssigned = alreadyAssignedIds.contains(f.id);
                            final counts = <String>[
                              if (f.photoCount > 0) '${f.photoCount} photo${f.photoCount > 1 ? 's' : ''}',
                              if (f.videoCount > 0) '${f.videoCount} vidéo${f.videoCount > 1 ? 's' : ''}',
                            ].join(' · ');
                            return ListTile(
                              dense: true,
                              tileColor: isAssigned ? const Color(0xFFFFF7ED) : null,
                              leading: Icon(
                                f.isFolder ? Icons.folder_rounded : Icons.photo_album_outlined,
                                color: f.isFolder ? const Color(0xFFF59E0B) : const Color(0xFF0EA5E9),
                                size: 20,
                              ),
                              title: Text(
                                f.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: isAssigned ? FontWeight.w700 : FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                [
                                  if (f.pathLabel.isNotEmpty) f.pathLabel,
                                  if (counts.isNotEmpty) counts,
                                ].join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                              ),
                              trailing: isAssigned
                                  ? const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 19)
                                  : const Icon(Icons.add_circle_outline_rounded, color: Color(0xFFF97316), size: 19),
                              onTap: () => Navigator.of(ctx).pop(f.id),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Fermer'),
            ),
          ],
        );
      },
    ),
  );
}

class FranceZoneDetailSheet extends StatelessWidget {
  final FranceZoneStats stats;
  final List<FranceFolderOption> availableFolders;
  final ScrollController scrollController;
  final void Function(String albumId) onToggleFolder;
  final void Function(String albumId) onOpenFolder;
  final VoidCallback? onOpenAllMedia;
  final VoidCallback? onZoomToDepartments;
  final void Function(FranceZoneStats dept)? onSelectDepartment;
  final VoidCallback onClose;

  const FranceZoneDetailSheet({
    super.key,
    required this.stats,
    required this.availableFolders,
    required this.scrollController,
    required this.onToggleFolder,
    required this.onOpenFolder,
    this.onOpenAllMedia,
    this.onZoomToDepartments,
    this.onSelectDepartment,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final zone = stats.zone;
    final isRegion = zone.kind == FranceZoneKind.region;
    final directIds = stats.directFolders.map((f) => f.id).toSet();

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 10, 12),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0xFFF1E6D2))),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isRegion ? const Color(0xFF0EA5E9) : const Color(0xFFF97316),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  isRegion ? 'Région' : 'Dépt ${zone.code}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '🇫🇷 ${zone.name}',
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    if (!isRegion && stats.parentRegionName != null)
                      Text(
                        stats.parentRegionName!,
                        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onClose,
                icon: const Icon(Icons.close, color: Color(0xFF64748B)),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _statPill(Icons.photo_library_outlined, '${stats.photoCount} photo${stats.photoCount > 1 ? 's' : ''}', const Color(0xFFF97316)),
                  _statPill(Icons.videocam_outlined, '${stats.videoCount} vidéo${stats.videoCount > 1 ? 's' : ''}', const Color(0xFF8B5CF6)),
                  _statPill(Icons.folder_outlined, '${stats.allFolders.length} dossier${stats.allFolders.length > 1 ? 's' : ''}', const Color(0xFF0EA5E9)),
                  if (stats.gpsCount > 0)
                    _statPill(Icons.gps_fixed_rounded, '${stats.gpsCount} GPS', const Color(0xFF10B981)),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0EA5E9),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      final pickedId = await showPickFranceFolderDialog(
                        context,
                        zoneLabel: zone.displayLabel,
                        availableFolders: availableFolders,
                        alreadyAssignedIds: directIds,
                      );
                      if (pickedId != null) {
                        onToggleFolder(pickedId);
                      }
                    },
                    icon: const Icon(Icons.create_new_folder_outlined, size: 17),
                    label: const Text('Assigner un dossier', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                  ),
                  if (isRegion && onZoomToDepartments != null)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFF97316),
                        side: const BorderSide(color: Color(0xFFF97316)),
                      ),
                      onPressed: onZoomToDepartments,
                      icon: const Icon(Icons.zoom_in_map_rounded, size: 17),
                      label: Text(
                        'Départements (${stats.childDepartments.length})',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  if (stats.totalMedia > 0 && onOpenAllMedia != null)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFF97316),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: onOpenAllMedia,
                      icon: const Icon(Icons.collections_outlined, size: 17),
                      label: Text(
                        'Voir photos & vidéos (${stats.totalMedia})',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                isRegion ? 'Dossiers assignés à cette région' : 'Dossiers assignés à ce département',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 8),
              if (stats.directFolders.isEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7E8),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFF1E6D2)),
                  ),
                  child: Text(
                    isRegion
                        ? 'Aucun dossier directement assigné à la région. Cliquez sur « Assigner un dossier » ou zoomez sur un département.'
                        : 'Aucun dossier assigné à ce département pour le moment. Cliquez sur « Assigner un dossier » pour y lier vos photos et vidéos.',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                )
              else
                ...stats.directFolders.map((f) {
                  final counts = [
                    if (f.photoCount > 0) '${f.photoCount} photo${f.photoCount > 1 ? 's' : ''}',
                    if (f.videoCount > 0) '${f.videoCount} vidéo${f.videoCount > 1 ? 's' : ''}',
                  ].join(' · ');
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: ListTile(
                      dense: true,
                      leading: Icon(
                        f.isFolder ? Icons.folder_rounded : Icons.photo_album_outlined,
                        color: f.isFolder ? const Color(0xFFF59E0B) : const Color(0xFF0EA5E9),
                      ),
                      title: Text(
                        f.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        counts.isEmpty ? f.pathLabel : (f.pathLabel.isEmpty ? counts : '${f.pathLabel} · $counts'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Dissocier ce dossier',
                            icon: const Icon(Icons.link_off_rounded, color: Color(0xFFDC2626), size: 19),
                            onPressed: () => onToggleFolder(f.id),
                          ),
                          const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
                        ],
                      ),
                      onTap: () => onOpenFolder(f.id),
                    ),
                  );
                }),
              if (isRegion && stats.childDepartments.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'Départements de ${zone.name} (${stats.childDepartments.length})',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 8),
                ...stats.childDepartments.map((dept) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    decoration: BoxDecoration(
                      color: dept.hasContent ? const Color(0xFFFFF7ED) : Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: dept.hasContent ? const Color(0xFFFDBA74) : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        radius: 15,
                        backgroundColor: dept.hasContent
                            ? const Color(0xFFF97316)
                            : const Color(0xFFE2E8F0),
                        child: Text(
                          dept.zone.code,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: dept.hasContent ? Colors.white : const Color(0xFF475569),
                          ),
                        ),
                      ),
                      title: Text(
                        dept.zone.name,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        dept.hasContent
                            ? '${dept.photoCount} photos · ${dept.videoCount} vidéos · ${dept.directFolders.length} dossier(s)'
                            : 'Aucun dossier assigné',
                        style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
                      onTap: () => onSelectDepartment?.call(dept),
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _statPill(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }
}
