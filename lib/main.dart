import 'dart:async';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'services/album_order_service.dart';
import 'services/app_update_service.dart';
import 'services/cloud_sync_service.dart';
import 'services/notification_service.dart';
import 'services/photo_edit_service.dart';
import 'services/share_service.dart';
import 'services/trip_planner_service.dart';
import 'services/upload_queue_service.dart';
import 'services/xmp_sidecar_service.dart';
import 'widgets/album_hero_banner.dart';
import 'widgets/compare_photos_screen.dart';
import 'widgets/folder_tree_picker.dart';
import 'widgets/france_map.dart';
import 'widgets/notifications_sheet.dart';
import 'widgets/photo_editor_screen.dart';
import 'widgets/photos_by_person_tab.dart';
import 'widgets/recent_albums_feed.dart';
import 'widgets/share_dialog.dart';
import 'widgets/travel_journal.dart';
import 'widgets/trip_planner_screen.dart';
import 'widgets/upload_queue_banner.dart';
import 'widgets/viewer_home_screen.dart';
import 'widgets/viewer_management_screen.dart';
import 'widgets/world_map_tab.dart';
import 'widgets/world_wonders.dart';

const int appBuildNumber = 58;
const String appVersionLabel = "1.0.57";

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await CloudSyncService.initialize();
  await UploadQueueService.instance.init();
  runApp(const GallerieApp());
}

class GallerieApp extends StatelessWidget {
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  const GallerieApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Medias Familly',
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        return Column(
          children: [
            Expanded(child: child ?? const SizedBox.shrink()),
            UploadQueueBanner(navigatorKey: navigatorKey),
          ],
        );
      },
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFF97316),
          primary: const Color(0xFFF97316),
          secondary: const Color(0xFF0EA5E9),
          tertiary: const Color(0xFF10B981),
          brightness: Brightness.light,
          surface: const Color(0xFFFFFFFF),
        ),
        scaffoldBackgroundColor: const Color(0xFFFFFBF2),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFFFFFFF),
          foregroundColor: Color(0xFF1E293B),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: const Color(0xFFFFFFFF),
          indicatorColor: const Color(0xFFF97316).withValues(alpha: 0.16),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

enum PhotoFlagStatus { neutral, pick, reject, choose }

class PhotoRatingRecord {
  final int rating; // 0 (sans étoile) ou 1 (étoilée)
  final PhotoFlagStatus status;

  const PhotoRatingRecord({this.rating = 0, this.status = PhotoFlagStatus.neutral});

  bool get isStarred => rating > 0;

  static PhotoRatingRecord parse(String raw) {
    final parts = raw.split(':');
    final rawRating = int.tryParse(parts.isNotEmpty ? parts[0] : '0') ?? 0;
    final r = rawRating > 0 ? 1 : 0;
    final stName = parts.length > 1 ? parts[1] : 'neutral';
    final st = PhotoFlagStatus.values.firstWhere(
      (e) => e.name == stName,
      orElse: () => PhotoFlagStatus.neutral,
    );
    return PhotoRatingRecord(rating: r, status: st);
  }
}

/// Hierarchical album/folder picker dialog for in-app photo duplication
/// (no Google Drive file copy — only links the photo into an additional album).
Future<String?> showDuplicateToAlbumPickerDialog({
  required BuildContext context,
  required Map<String, AlbumNode> nodesById,
  required String title,
  String? subtitle,
  String? initialAlbumId,
}) async {
  bool isInsideYears(String? nodeId) {
    var cur = nodeId;
    final seen = <String>{};
    while (cur != null && seen.add(cur)) {
      if (cur == _HomeScreenState._kYearsRootId) return true;
      cur = nodesById[cur]?.parentId;
    }
    return false;
  }

  final treeNodes = nodesById.values
      .where((n) =>
          n.id != _HomeScreenState._kYearsRootId &&
          n.id != _HomeScreenState._kPhotosWrapperId &&
          n.id != _HomeScreenState._kCollabTripAlbumId)
      .map((n) => FolderTreeNode(
            id: n.id,
            name: n.name,
            parentId: n.parentId == _HomeScreenState._kPhotosWrapperId ? null : n.parentId,
            isInYearsTree: isInsideYears(n.id),
            isFolder: n.isFolder,
          ))
      .toList();

  String? selectedId = initialAlbumId;
  return showDialog<String>(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        backgroundColor: const Color(0xFFFFFFFF),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFEBDDC6)),
        ),
        title: Row(
          children: [
            const Icon(Icons.copy_all_rounded, size: 20, color: Color(0xFFF97316)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                subtitle ?? 'Duplication dans l\'app uniquement (aucune copie sur Google Drive).',
                style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 10),
              HierarchicalFolderPicker(
                folders: treeNodes,
                yearsRootId: _HomeScreenState._kYearsRootId,
                selectedFolderId: selectedId,
                allowRootSelection: false,
                emptySelectionLabel: 'Choisissez un album de destination (Meilleures, Pays...)',
                height: 300,
                onChanged: (val) => setDialogState(() => selectedId = val),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Annuler', style: TextStyle(color: Color(0xFF64748B))),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFF97316),
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.copy_all_rounded, size: 17),
            label: const Text('Dupliquer ici'),
            onPressed: selectedId == null ? null : () => Navigator.of(dialogCtx).pop(selectedId),
          ),
        ],
      ),
    ),
  );
}

class PhotoItem {
  final int id;
  final String filename;
  final String year;
  final String dateFolder;
  final String captureDate;
  final int width;
  final int height;
  final int fileSize;
  final bool isVideo;
  final String? driveId;
  final String? cameraModel;
  final String? country;
  final String? city;
  final double? latitude;
  final double? longitude;
  final List<String> albums;
  final String? addedByName;
  final String? addedByEmail;

  PhotoItem({
    required this.id,
    required this.filename,
    required this.year,
    required this.dateFolder,
    required this.captureDate,
    required this.width,
    required this.height,
    required this.fileSize,
    required this.isVideo,
    this.driveId,
    this.cameraModel,
    this.country,
    this.city,
    this.latitude,
    this.longitude,
    required this.albums,
    this.addedByName,
    this.addedByEmail,
  });

  factory PhotoItem.fromJson(Map<String, dynamic> json) {
    return PhotoItem(
      id: (json['id'] as num).toInt(),
      filename: json['fn'] as String? ?? '',
      year: json['y'] as String? ?? 'unknown_date',
      dateFolder: json['d'] as String? ?? '',
      captureDate: json['dt'] as String? ?? '',
      width: (json['w'] as num?)?.toInt() ?? 0,
      height: (json['h'] as num?)?.toInt() ?? 0,
      fileSize: (json['s'] as num?)?.toInt() ?? 0,
      isVideo: (json['m'] as String? ?? 'p') == 'v',
      driveId: json['gid'] as String?,
      cameraModel: json['cam'] as String?,
      country: json['co'] as String?,
      city: json['ci'] as String?,
      latitude: (json['lat'] as num?)?.toDouble(),
      longitude: (json['lon'] as num?)?.toDouble(),
      albums: (json['al'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
    );
  }

  String? get thumbnailUrl => driveId != null
      ? 'https://lh3.googleusercontent.com/d/$driveId=w400'
      : null;

  String? get largePreviewUrl => driveId != null
      ? 'https://lh3.googleusercontent.com/d/$driveId=w1920'
      : null;

  String getDriveViewUrl(String defaultFolderUrl) {
    if (driveId != null) {
      return 'https://drive.google.com/file/d/$driveId/view';
    }
    return defaultFolderUrl;
  }
}

class AlbumNode {
  final String id;
  final String name;
  final String? parentId;
  final bool isFolder;
  final int directCount;
  final int totalCount;
  final int directVideoCount;
  final int totalVideoCount;
  final String? createdByName;

  AlbumNode({
    required this.id,
    required this.name,
    this.parentId,
    required this.isFolder,
    required this.directCount,
    required this.totalCount,
    this.directVideoCount = 0,
    this.totalVideoCount = 0,
    this.createdByName,
  });

  factory AlbumNode.fromJson(Map<String, dynamic> json) {
    final rawFolder = json['is_folder'];
    final isFolder = rawFolder is bool ? rawFolder : (rawFolder == 1 || rawFolder == '1');
    return AlbumNode(
      id: json['id'].toString(),
      name: json['name'] as String? ?? '',
      parentId: json['parent_id']?.toString(),
      isFolder: isFolder,
      directCount: (json['direct_count'] as num?)?.toInt() ?? 0,
      totalCount: (json['count'] as num?)?.toInt() ?? 0,
    );
  }
}

class ActiveTripConfig {
  final String title;
  final String countryIso;
  final String countryName;
  final String countryFlag;
  final String startDate; // YYYY-MM-DD
  final String endDate;   // YYYY-MM-DD
  final String? createdBy;

  const ActiveTripConfig({
    required this.title,
    required this.countryIso,
    required this.countryName,
    required this.countryFlag,
    required this.startDate,
    required this.endDate,
    this.createdBy,
  });

  String toJsonString() => jsonEncode({
        'title': title,
        'countryIso': countryIso,
        'countryName': countryName,
        'countryFlag': countryFlag,
        'startDate': startDate,
        'endDate': endDate,
        if (createdBy != null) 'createdBy': createdBy,
      });

  static ActiveTripConfig? tryParse(String raw) {
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return ActiveTripConfig(
        title: m['title'] as String? ?? 'Voyage en cours',
        countryIso: m['countryIso'] as String? ?? 'FRA',
        countryName: m['countryName'] as String? ?? 'France',
        countryFlag: m['countryFlag'] as String? ?? '🌍',
        startDate: m['startDate'] as String? ?? '',
        endDate: m['endDate'] as String? ?? '',
        createdBy: m['createdBy'] as String?,
      );
    } catch (_) {
      return null;
    }
  }
}

class YearItem {
  final String year;
  final int count;

  YearItem({
    required this.year,
    required this.count,
  });

  factory YearItem.fromJson(Map<String, dynamic> json) {
    return YearItem(
      year: json['year'] as String,
      count: json['count'] as int? ?? 0,
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isLoading = true;
  String _gdriveUrl = "https://drive.google.com/drive/folders/1w_szSK4yKM_j0Trk8lT5Zcpcxae_0_iO";
  List<PhotoItem> _allPhotos = [];
  List<PhotoItem> _photosOnly = [];
  List<PhotoItem> _videosOnly = [];
  Map<String, AlbumNode> _nodesById = {};
  Map<String?, List<AlbumNode>> _childrenByParent = {};
  List<YearItem> _photoYears = [];
  List<YearItem> _videoYears = [];

  int _mediaMode = 0; // 0 = Photos, 1 = Vidéos
  int _currentIndex = 0; // 0 = La carte, 1 = Galerie, 2 = Thématiques, 3 = Années, 4 = Recherche
  String? _mapFilterYear;
  bool _showPreHome = true;
  RemoteAppVersion? _pendingUpdate;
  bool _isCheckingUpdate = true;
  bool _updateSkipped = false;
  final List<AlbumNode> _navHistory = [];
  String _albumSearch = '';
  final TextEditingController _albumSearchController = TextEditingController();
  final List<AlbumNode> _yearsNavHistory = [];
  String _yearsSearch = '';
  final TextEditingController _yearsSearchController = TextEditingController();
  bool _isSyncingCloud = false;
  bool _cloudTableReady = true;
  final Map<int, PhotoOverrideRecord> _overridesByPhotoId = {};
  final Map<int, List<PhotoLikeRecord>> _likesByPhotoId = {};
  final Set<String> _customAlbumIds = {};
  final Set<String> _deletedAlbumIds = {};
  final Map<String, String> _albumCountryIsoById = {};
  Map<String, WonderUserState> _wonderStates = {};
  Map<String, List<String>> _franceAlbumAssignments = {};
  Map<String, List<int>> _francePhotoAssignments = {};
  List<TripPlan> _tripPlans = [];

  static const String _kPhotosWrapperId = '6cda9b888a514233bc7edbe3753a3c4a';
  static const String _kYearsRootId = '11335cb33a134da79410f393dc77c9b2';
  static const String _kYear2026Id = '8a27a7356de54a4fa7aae6fdea783597';
  static const String _kPaysFolderId = '2956c2bdbaf04c7984849dbacdb605ab';
  static const String _kMeilleuresFolderId = '3b596ae34ae94b0eb8618c039ed8bb2f';
  static const String _kBenjaminAdminEmail = 'bdewev18@gmail.com';
  static const String _kCountryMetaParentId = '__country_meta__';
  static const String _kCoverMetaParentId = '__cover_meta__';
  static const String _kRateMetaParentId = '__rate_meta__';
  static const String _kTrashMetaParentId = '__trash_meta__';
  static const String _kPurgeMetaParentId = '__purge_meta__';
  static const String _kFeedHiddenMetaParentId = '__feed_hidden_meta__';
  static const String _kTripMetaParentId = '__trip_meta__';
  static const String _kActiveTripNodeId = '__active_trip__';
  static const String _kCollabTripAlbumId = 'collab_voyage_en_cours';
  final Map<String, int> _albumCoverPhotoIdById = {};
  final Set<String> _hiddenFeedAlbumIds = {};
  Map<String, AlbumOrderConfig> _albumOrderById = {};
  List<AdminNotification> _adminNotifications = [];
  final Map<String, DateTime> _customAlbumCreatedAtById = {};
  bool _showPreHomeSettings = false;
  bool _dismissedNotifBanner = false;
  final Map<int, PhotoRatingRecord> _ratingsByPhotoId = {};
  Map<int, PhotoEditSettings> _editsByPhotoId = {};
  final Map<int, DateTime> _trashedAtByPhotoId = {};
  final Set<int> _purgedPhotoIds = {};
  final List<PhotoItem> _trashedPhotos = [];
  ActiveTripConfig? _activeTrip;
  AuthUserSession _auth = CloudSyncService.currentAuth;
  StreamSubscription<AuthUserSession>? _authSub;
  ShareState _shareState = const ShareState();
  PendingShareTarget? _pendingShare;
  bool _initialCloudSyncDone = false;
  bool _pendingShareNavigating = false;

  @override
  void initState() {
    super.initState();
    _initPendingShare();
    _authSub = CloudSyncService.authStream.listen((session) {
      if (mounted) {
        final wasSignedIn = _auth.isSignedIn;
        setState(() => _auth = session);
        if (session.isSignedIn && _initialCloudSyncDone) {
          if (!wasSignedIn || !_cloudTableReady) {
            _syncWithCloud(silent: true);
          }
          WidgetsBinding.instance.addPostFrameCallback((_) => _tryConsumePendingShare());
        }
      }
    });
    _loadCatalog();
    _loadWonderStates();
    _loadTripPlans();
    _checkLaunchUpdate();
    UploadQueueService.instance.addOnRecordUploadedListener(_onBackgroundRecordUploaded);
  }

  void _onBackgroundRecordUploaded(CustomPhotoRecord rec) {
    if (!mounted) return;
    if (_allPhotos.any((p) => p.id == rec.id)) return;
    final item = PhotoItem(
      id: rec.id,
      filename: rec.filename,
      year: rec.year,
      dateFolder: rec.dateFolder,
      captureDate: rec.captureDate,
      width: rec.width,
      height: rec.height,
      fileSize: rec.fileSize,
      isVideo: rec.isVideo,
      driveId: rec.driveId,
      country: rec.country,
      city: rec.city,
      albums: rec.albums,
      addedByName: rec.addedByName,
      addedByEmail: rec.addedByEmail,
    );
    setState(() {
      _allPhotos.insert(0, item);
      if (item.isVideo) {
        _videosOnly.insert(0, item);
      } else {
        _photosOnly.insert(0, item);
      }
      _recalculateAlbumCounts();
    });
  }

  Future<void> _initPendingShare() async {
    final fromUrl = ShareService.readShareFromCurrentUrl();
    if (fromUrl != null) {
      await ShareService.savePendingShare(fromUrl);
      if (mounted) {
        setState(() => _pendingShare = fromUrl);
      }
      return;
    }
    final saved = await ShareService.loadPendingShare();
    if (saved != null && mounted) {
      setState(() => _pendingShare = saved);
    }
  }

  Future<void> _loadWonderStates() async {
    final loaded = await WondersStorage.load();
    if (!mounted) return;
    setState(() => _wonderStates = loaded);
  }

  Future<void> _loadTripPlans() async {
    final loaded = await TripPlannerStorage.load();
    if (!mounted) return;
    setState(() => _tripPlans = loaded);
  }

  Future<void> _openTripPlannerScreen({
    TripSection initialSection = TripSection.yAller,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TripPlannerScreen(
          initialPlans: _tripPlans,
          initialSection: initialSection,
          currentUserName: _auth.shortLabel,
          onPlansChanged: (updated) {
            if (!mounted) return;
            setState(() => _tripPlans = updated);
          },
        ),
      ),
    );
    await _loadTripPlans();
  }

  List<WorldWonder> _getAssignedWondersForPhoto(int photoId) {
    return kWorldWonders
        .where((w) => _wonderStates[w.id]?.assignedPhotoIds.contains(photoId) ?? false)
        .toList(growable: false);
  }

  void _navigateToFolderInTree(String? folderId, {required bool isYearsTree}) {
    final chain = <AlbumNode>[];
    if (folderId != null && folderId != _kYearsRootId && folderId != _kPhotosWrapperId) {
      AlbumNode? cur = _nodesById[folderId];
      final seen = <String>{};
      while (cur != null && seen.add(cur.id)) {
        if (cur.id == _kYearsRootId || cur.id == _kPhotosWrapperId) break;
        chain.add(cur);
        final pid = cur.parentId;
        if (pid == null || pid == _kYearsRootId || pid == _kPhotosWrapperId) break;
        cur = _nodesById[pid];
      }
    }
    final ordered = chain.reversed.toList();
    setState(() {
      _showPreHome = false;
      _currentIndex = isYearsTree ? 3 : 2; // 2 = Thématiques, 3 = Années
      if (isYearsTree) {
        _yearsNavHistory
          ..clear()
          ..addAll(ordered);
      } else {
        _navHistory
          ..clear()
          ..addAll(ordered);
      }
    });
  }

  Set<String> _getFranceZoneIdsForAlbum(String albumId) {
    final out = <String>{};
    for (final entry in _franceAlbumAssignments.entries) {
      if (entry.value.contains(albumId)) out.add(entry.key);
    }
    return out;
  }

  Set<String> _getFranceZoneIdsForPhoto(int photoId) {
    final out = <String>{};
    for (final entry in _francePhotoAssignments.entries) {
      if (entry.value.contains(photoId)) out.add(entry.key);
    }
    return out;
  }

  Future<void> _promptAssignAlbumToFranceZone(AlbumNode node) async {
    final existing = _getFranceZoneIdsForAlbum(node.id);
    final picked = await showAssignFranceZoneDialog(
      context,
      targetLabel: '${node.isFolder ? '📁' : '🖼️'} ${node.name}',
      alreadyAssignedZoneIds: existing,
    );
    if (picked == null) return;

    final next = <String, List<String>>{
      for (final e in _franceAlbumAssignments.entries) e.key: List<String>.from(e.value),
    };
    final list = next.putIfAbsent(picked.id, () => <String>[]);
    final bool added;
    if (list.contains(node.id)) {
      list.remove(node.id);
      if (list.isEmpty) next.remove(picked.id);
      added = false;
    } else {
      list.add(node.id);
      added = true;
    }

    if (mounted) {
      setState(() => _franceAlbumAssignments = next);
    } else {
      _franceAlbumAssignments = next;
    }
    await FranceAssignmentsStorage.save(next);
    if (!mounted) return;
    final zoneLabel = picked.kind == FranceZoneKind.department
        ? '${picked.code} · ${picked.name}'
        : 'Région ${picked.name}';
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF0F172A),
        content: Text(
          added
              ? '🇫🇷 "${node.name}" associé à $zoneLabel'
              : '🇫🇷 "${node.name}" dissocié de $zoneLabel',
          style: const TextStyle(color: Colors.white),
        ),
      ),
    );
  }

  Future<bool> _promptAssignPhotosToFranceZone(BuildContext ctx, List<PhotoItem> photos) async {
    if (photos.isEmpty) return false;
    final existing = photos.length == 1
        ? _getFranceZoneIdsForPhoto(photos.first.id)
        : const <String>{};
    final picked = await showAssignFranceZoneDialog(
      ctx,
      targetLabel: photos.length == 1
          ? photos.first.filename
          : '${photos.length} média(s) sélectionné(s)',
      alreadyAssignedZoneIds: existing,
    );
    if (picked == null) return false;

    final next = <String, List<int>>{
      for (final e in _francePhotoAssignments.entries) e.key: List<int>.from(e.value),
    };
    final list = next.putIfAbsent(picked.id, () => <int>[]);
    int addedCount = 0;
    bool removedSingle = false;
    if (photos.length == 1 && list.contains(photos.first.id)) {
      list.remove(photos.first.id);
      if (list.isEmpty) next.remove(picked.id);
      removedSingle = true;
    } else {
      for (final p in photos) {
        if (!list.contains(p.id)) {
          list.add(p.id);
          addedCount++;
        }
      }
    }

    if (mounted) {
      setState(() => _francePhotoAssignments = next);
    } else {
      _francePhotoAssignments = next;
    }
    await FrancePhotoAssignmentsStorage.save(next);
    if (ctx.mounted) {
      final zoneLabel = picked.kind == FranceZoneKind.department
          ? '${picked.code} · ${picked.name}'
          : 'Région ${picked.name}';
      ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF0F172A),
          content: Text(
            removedSingle
                ? '🇫🇷 Photo retirée de $zoneLabel'
                : (addedCount > 0
                    ? '🇫🇷 $addedCount média(s) associé(s) à $zoneLabel'
                    : '🇫🇷 Déjà associé(s) à $zoneLabel'),
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }
    return true;
  }

  Future<void> _openPhotoEditor(BuildContext ctx, PhotoItem photo) async {
    if (photo.isVideo) return;
    final url = photo.largePreviewUrl ?? photo.thumbnailUrl;
    if (url == null || url.isEmpty) return;
    final initial = _editsByPhotoId[photo.id] ?? PhotoEditSettings.identity;
    final result = await Navigator.of(ctx).push<PhotoEditSettings>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => PhotoEditorScreen(
          imageUrl: url,
          filename: photo.filename,
          imageWidth: photo.width,
          imageHeight: photo.height,
          initialSettings: initial,
        ),
      ),
    );
    if (result == null) return;
    final nextMap = Map<int, PhotoEditSettings>.from(_editsByPhotoId);
    if (result.isIdentity) {
      nextMap.remove(photo.id);
    } else {
      nextMap[photo.id] = result;
    }
    if (mounted) {
      setState(() => _editsByPhotoId = nextMap);
    } else {
      _editsByPhotoId = nextMap;
    }
    await PhotoEditService.save(photo.id, result);
    if (ctx.mounted) {
      ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF0F172A),
          content: Text(
            result.isIdentity
                ? 'Retouches réinitialisées pour ${photo.filename}'
                : 'Retouches enregistrées pour ${photo.filename}',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }
  }

  Future<void> _promptAssignPhotoToWonder(BuildContext ctx, PhotoItem photo) async {
    final pickedWonderId = await showAssignWonderDialog(
      ctx,
      photoId: photo.id,
      wonderStates: _wonderStates,
      photoTitle: photo.filename,
    );
    if (pickedWonderId == null) return;

    final wonder = kWorldWonders.firstWhere((w) => w.id == pickedWonderId);
    final prev = _wonderStates[pickedWonderId] ?? const WonderUserState();
    final nextIds = List<int>.from(prev.assignedPhotoIds);
    final bool added;
    if (nextIds.contains(photo.id)) {
      nextIds.remove(photo.id);
      added = false;
    } else {
      nextIds.insert(0, photo.id);
      added = true;
    }

    final nextStates = Map<String, WonderUserState>.from(_wonderStates);
    nextStates[pickedWonderId] = prev.copyWith(
      manualVisited: added ? true : prev.manualVisited,
      assignedPhotoIds: nextIds,
    );

    if (mounted) {
      setState(() => _wonderStates = nextStates);
    } else {
      _wonderStates = nextStates;
    }
    await WondersStorage.save(nextStates);

    if (ctx.mounted) {
      ScaffoldMessenger.of(ctx).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF0F172A),
          content: Text(
            added
                ? '🏛️ Photo ajoutée au carrousel de ${wonder.name}'
                : 'Photo retirée du carrousel de ${wonder.name}',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }
  }

  Future<bool> _promptBulkAssignPhotosToWonder(BuildContext ctx, List<PhotoItem> photos) async {
    final imagePhotos = photos.where((p) => !p.isVideo).toList();
    if (imagePhotos.isEmpty) {
      if (ctx.mounted) {
        ScaffoldMessenger.of(ctx).showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFF0F172A),
            content: Text(
              'Sélectionnez au moins une photo pour le carrousel de la merveille.',
              style: TextStyle(color: Colors.white),
            ),
          ),
        );
      }
      return false;
    }

    final pickedWonderId = await showAssignWonderDialog(
      ctx,
      photoId: -1,
      wonderStates: _wonderStates,
      photoTitle: '${imagePhotos.length} photo(s) sélectionnée(s)',
    );
    if (pickedWonderId == null) return false;

    final wonder = kWorldWonders.firstWhere((w) => w.id == pickedWonderId);
    final prev = _wonderStates[pickedWonderId] ?? const WonderUserState();
    final nextIds = List<int>.from(prev.assignedPhotoIds);
    int addedCount = 0;
    for (final p in imagePhotos.reversed) {
      if (!nextIds.contains(p.id)) {
        nextIds.insert(0, p.id);
        addedCount++;
      }
    }

    final nextStates = Map<String, WonderUserState>.from(_wonderStates);
    nextStates[pickedWonderId] = prev.copyWith(
      manualVisited: true,
      assignedPhotoIds: nextIds,
    );

    if (mounted) {
      setState(() => _wonderStates = nextStates);
    } else {
      _wonderStates = nextStates;
    }
    await WondersStorage.save(nextStates);

    if (ctx.mounted) {
      final emoji = wonder.category == WonderCategory.nature ? '🌿' : '🏛️';
      ScaffoldMessenger.of(ctx).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF0F172A),
          content: Text(
            addedCount > 0
                ? '$emoji $addedCount photo(s) ajoutée(s) au carrousel de ${wonder.name}'
                : '$emoji Ces photos sont déjà dans le carrousel de ${wonder.name}',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }
    return true;
  }

  Future<void> _promptAssignAlbumToWonder(AlbumNode node) async {
    final pickedWonderId = await showAssignWonderToAlbumDialog(
      context,
      albumId: node.id,
      albumName: node.name,
      wonderStates: _wonderStates,
    );
    if (pickedWonderId == null) return;

    final wonder = kWorldWonders.firstWhere((w) => w.id == pickedWonderId);
    final prev = _wonderStates[pickedWonderId] ?? const WonderUserState();
    final isAlreadyAssigned = prev.assignedAlbumId == node.id;

    final nextStates = Map<String, WonderUserState>.from(_wonderStates);
    if (isAlreadyAssigned) {
      nextStates[pickedWonderId] = prev.copyWith(
        clearAssignedAlbumId: true,
        albumUnlinked: true,
        manualVisited: prev.assignedPhotoIds.isNotEmpty,
      );
    } else {
      nextStates[pickedWonderId] = prev.copyWith(
        assignedAlbumId: node.id,
        albumUnlinked: false,
        manualVisited: true,
      );
    }

    if (mounted) {
      setState(() => _wonderStates = nextStates);
    } else {
      _wonderStates = nextStates;
    }
    await WondersStorage.save(nextStates);

    if (!mounted) return;
    final emoji = wonder.category == WonderCategory.nature ? '🌿' : '🏛️';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF0F172A),
        content: Text(
          isAlreadyAssigned
              ? 'Album dissocié de ${wonder.name}'
              : '$emoji "${node.name}" associé à ${wonder.name}',
          style: const TextStyle(color: Colors.white),
        ),
      ),
    );
  }

  Future<void> _checkLaunchUpdate() async {
    if (mounted) setState(() => _isCheckingUpdate = true);
    final update = await AppUpdateService.checkUpdate();
    if (!mounted) return;
    setState(() {
      _pendingUpdate = update;
      _isCheckingUpdate = false;
    });
  }

  @override
  void dispose() {
    UploadQueueService.instance.removeOnRecordUploadedListener(_onBackgroundRecordUploaded);
    _authSub?.cancel();
    _albumSearchController.dispose();
    _yearsSearchController.dispose();
    super.dispose();
  }

  Future<void> _handleGoogleSignIn() async {
    try {
      await CloudSyncService.signInWithGoogle();
      if (!mounted) return;
      if (_auth.isSignedIn) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFFFFFFF),
            content: Text(
              '✔ Connecté en tant que ${_auth.shortLabel} (${_auth.email})',
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          backgroundColor: const Color(0xFFFFFFFF),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: Color(0xFFEBDDC6)),
          ),
          title: const Text('Connexion Google impossible', style: TextStyle(color: const Color(0xFF1E293B), fontSize: 16)),
          content: SingleChildScrollView(
            child: Text('$error', style: const TextStyle(color: Color(0xFF475569), fontSize: 12)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  Future<String?> _handleAlternativeViewerSignIn(String email) async {
    final session = await CloudSyncService.signInAsAlternativeViewer(email);
    if (session == null) {
      return 'Adresse email non reconnue. Vérifiez votre saisie.';
    }
    if (!mounted) return null;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF1E293B),
        content: Text(
          '✔ Bienvenue ${session.shortLabel} !',
          style: const TextStyle(color: Colors.white, fontSize: 12.5),
        ),
      ),
    );
    return null;
  }

  Future<void> _handleSignOut() async {
    await CloudSyncService.signOut();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: Color(0xFFFFFFFF),
        content: Text('Déconnecté.', style: TextStyle(color: Colors.white, fontSize: 12)),
      ),
    );
  }

  void _showUserAccountSheet() {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: const Color(0xFFFFFFFF),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFEBDDC6)),
        ),
        title: Row(
          children: [
            Icon(
              _auth.isSignedIn ? Icons.verified_user_outlined : Icons.account_circle_outlined,
              color: _auth.isSignedIn ? const Color(0xFF4ADE80) : const Color(0xFF0EA5E9),
              size: 24,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _auth.isSignedIn ? 'Compte connecté' : 'Connexion Google Famille',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
              ),
            ),
          ],
        ),
        content: _auth.isSignedIn
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: const Color(0xFFF97316),
                        backgroundImage:
                            (_auth.avatarUrl != null && _auth.avatarUrl!.isNotEmpty) ? NetworkImage(_auth.avatarUrl!) : null,
                        child: (_auth.avatarUrl == null || _auth.avatarUrl!.isEmpty)
                            ? Text(
                                _auth.shortLabel.substring(0, 1).toUpperCase(),
                                style: const TextStyle(fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
                              )
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _auth.shortLabel,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
                            ),
                            Text(
                              _auth.email ?? '',
                              style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF6EFE2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Vos "J\'aime" (❤️), nouveaux dossiers et ajouts de photos sont automatiquement associés à votre prénom pour toute la famille.',
                      style: TextStyle(fontSize: 11, color: Color(0xFF475569)),
                    ),
                  ),
                ],
              )
            : const Text(
                'Connectez-vous avec votre compte Google pour aimer des photos (❤️), créer des dossiers ou ajouter des photos associées à votre nom.',
                style: TextStyle(fontSize: 12, color: Color(0xFF475569)),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Fermer', style: TextStyle(color: Color(0xFF64748B))),
          ),
          if (_auth.isSignedIn)
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444),
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.logout, size: 17),
              label: const Text('Se déconnecter'),
              onPressed: () async {
                Navigator.of(dialogCtx).pop();
                await _handleSignOut();
              },
            )
          else
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF97316),
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.login, size: 17),
              label: const Text('Se connecter avec Google'),
              onPressed: () async {
                Navigator.of(dialogCtx).pop();
                await _handleGoogleSignIn();
              },
            ),
        ],
      ),
    );
  }

  Widget _buildAuthHeaderChip({bool compact = false}) {
    final isSigningIn = _auth.status == AuthStatus.signingIn;
    if (isSigningIn) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Chip(
          backgroundColor: const Color(0xFFF6EFE2),
          avatar: const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0EA5E9)),
          ),
          label: Text(compact ? '...' : 'Connexion...', style: const TextStyle(fontSize: 11)),
        ),
      );
    }

    if (_auth.isSignedIn) {
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xFFECFDF5),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF10B981)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Color(0xFF059669),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                _auth.shortLabel,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF065F46)),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF0EA5E9),
          backgroundColor: const Color(0xFFF6EFE2),
          side: const BorderSide(color: Color(0xFFF97316)),
          visualDensity: VisualDensity.compact,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12, vertical: 6),
        ),
        onPressed: _handleGoogleSignIn,
        icon: const Icon(Icons.login, size: 15),
        label: Text(compact ? 'Connexion' : 'Connexion Google', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
      ),
    );
  }

  Future<void> _loadCatalog() async {
    try {
      final jsonString = await rootBundle.loadString('assets/data/catalog.json');
      final data = json.decode(jsonString) as Map<String, dynamic>;
      await _applyCatalogData(data);

      // Charger immédiatement les modifications collaboratives Supabase
      await _syncWithCloud(silent: true);

      // Vérifier silencieusement si le catalog.json sur GitHub a reçu de nouveaux exports Lightroom
      final remoteData = await CloudSyncService.fetchRemoteCatalogIfUpdated(_allPhotos.length);
      if (remoteData != null && mounted) {
        await _applyCatalogData(remoteData);
        await _syncWithCloud(silent: true);
      }
    } catch (e) {
      debugPrint("Error loading catalog: $e");
    } finally {
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _applyCatalogData(Map<String, dynamic> data) async {
    _gdriveUrl = data['gdrive_url'] ?? _gdriveUrl;

    final rawAlbums = data['albums'] as List<dynamic>;
    final albumsList = rawAlbums.map((e) => AlbumNode.fromJson(e)).toList();

    _nodesById = {for (var a in albumsList) a.id: a};
    _normalizeAlbumHierarchy();
    _rebuildChildrenTree();

    final rawYears = data['years'] as List<dynamic>;
    _photoYears = rawYears.map((e) => YearItem.fromJson(e)).toList();

    final rawVideoYears = (data['video_years'] as List<dynamic>?) ?? [];
    _videoYears = rawVideoYears.map((e) => YearItem.fromJson(e)).toList();

    final rawPhotos = data['photos'] as List<dynamic>;

    // Chargement progressif : afficher immédiatement les 60 premiers médias
    const int initialBatchSize = 60;
    const int chunkBatchSize = 1500;
    final int totalCount = rawPhotos.length;
    final int firstEnd = totalCount < initialBatchSize ? totalCount : initialBatchSize;

    final initialItems = <PhotoItem>[];
    final initialPhotos = <PhotoItem>[];
    final initialVideos = <PhotoItem>[];

    for (int i = 0; i < firstEnd; i++) {
      final item = PhotoItem.fromJson(rawPhotos[i] as Map<String, dynamic>);
      initialItems.add(item);
      if (item.isVideo) {
        initialVideos.add(item);
      } else {
        initialPhotos.add(item);
      }
    }

    _allPhotos = initialItems;
    _photosOnly = initialPhotos;
    _videosOnly = initialVideos;

    if (mounted) {
      setState(() => _isLoading = false);
    }

    // Parser le reste en arrière-plan par lots pour ne pas bloquer l'interface
    int currentIdx = firstEnd;
    while (currentIdx < totalCount) {
      await Future<void>.delayed(const Duration(milliseconds: 16));
      if (!mounted) return;
      final int nextEnd = (currentIdx + chunkBatchSize) < totalCount
          ? (currentIdx + chunkBatchSize)
          : totalCount;
      for (int i = currentIdx; i < nextEnd; i++) {
        final item = PhotoItem.fromJson(rawPhotos[i] as Map<String, dynamic>);
        _allPhotos.add(item);
        if (item.isVideo) {
          _videosOnly.add(item);
        } else {
          _photosOnly.add(item);
        }
      }
      currentIdx = nextEnd;
      if (mounted) {
        setState(() {});
      }
    }
    _attachOrphanVideosToYears();
    _rebuildChildrenTree();
    _recalculateAlbumCounts();
    if (mounted) {
      setState(() {});
    }
  }

  void _attachOrphanVideosToYears() {
    if (!_nodesById.containsKey(_kYearsRootId)) return;
    bool nodesAdded = false;

    for (final v in _videosOnly) {
      if (v.albums.any((aid) => _nodesById.containsKey(aid))) continue;

      final hasYear = RegExp(r'^\d{4}$').hasMatch(v.year);
      if (!hasYear) {
        const unknownAlbumId = 'video_unassigned_unknown';
        if (!_nodesById.containsKey(unknownAlbumId)) {
          _nodesById[unknownAlbumId] = AlbumNode(
            id: unknownAlbumId,
            name: 'Vidéos sans date',
            parentId: _kYearsRootId,
            isFolder: false,
            directCount: 0,
            totalCount: 0,
          );
          nodesAdded = true;
        }
        v.albums.add(unknownAlbumId);
        continue;
      }

      final yearStr = v.year;
      final yearCandidates = _nodesById.values
          .where((n) => n.parentId == _kYearsRootId && n.isFolder && n.name == yearStr)
          .toList();
      AlbumNode? targetYearNode;
      if (yearCandidates.isNotEmpty) {
        targetYearNode = yearCandidates.firstWhere(
          (n) => n.totalVideoCount > 0,
          orElse: () => yearCandidates.first,
        );
      } else {
        final newYearId = 'video_year_$yearStr';
        targetYearNode = _nodesById[newYearId] ??
            AlbumNode(
              id: newYearId,
              name: yearStr,
              parentId: _kYearsRootId,
              isFolder: true,
              directCount: 0,
              totalCount: 0,
            );
        if (!_nodesById.containsKey(newYearId)) {
          _nodesById[newYearId] = targetYearNode;
          nodesAdded = true;
        }
      }

      final leafAlbumId = 'video_unassigned_$yearStr';
      if (!_nodesById.containsKey(leafAlbumId)) {
        _nodesById[leafAlbumId] = AlbumNode(
          id: leafAlbumId,
          name: 'Vidéos non classées ($yearStr)',
          parentId: targetYearNode.id,
          isFolder: false,
          directCount: 0,
          totalCount: 0,
        );
        nodesAdded = true;
      }
      v.albums.add(leafAlbumId);
    }

    if (nodesAdded) {
      _rebuildChildrenTree();
    }
  }

  void _normalizeAlbumHierarchy() {
    // 1. Supprimer les dossiers marqués comme supprimés dans Supabase
    for (final delId in _deletedAlbumIds) {
      _nodesById.remove(delId);
    }

    // 2. Supprimer le niveau inutile "Photos" (6cda9b888a514233bc7edbe3753a3c4a)
    //    et remonter ses enfants directs (01 - Meilleures, 02 - Pays, Print, etc.) à la racine (parentId = null)
    _nodesById.remove(_kPhotosWrapperId);
    final updated = <String, AlbumNode>{};
    for (final entry in _nodesById.entries) {
      final node = entry.value;
      String? newParentId = node.parentId;
      if (newParentId == _kPhotosWrapperId) {
        newParentId = null;
      }
      // 3. Placer le dossier "2026" dans "00 - Années" s'il était à la racine
      if (node.id == _kYear2026Id && (newParentId == null || newParentId == _kPhotosWrapperId)) {
        newParentId = _kYearsRootId;
      }
      // 4. Rattacher les dossiers d'années vidéo orphelins (ex-racine Vidéos) à "00 - Années"
      if (newParentId == 'bb3d36f6161042d4a2ba6a500c4fe504') {
        newParentId = _kYearsRootId;
      }
      updated[node.id] = AlbumNode(
        id: node.id,
        name: node.name,
        parentId: newParentId,
        isFolder: node.isFolder,
        directCount: node.directCount,
        totalCount: node.totalCount,
        createdByName: node.createdByName,
      );
    }
    _nodesById = updated;
  }

  bool _isInsideYearsTree(String? nodeId) {
    String? cur = nodeId;
    final visited = <String>{};
    while (cur != null && visited.add(cur)) {
      if (cur == _kYearsRootId) return true;
      cur = _nodesById[cur]?.parentId;
    }
    return false;
  }

  void _rebuildChildrenTree() {
    _childrenByParent = {};
    for (var a in _nodesById.values) {
      // Ne pas afficher le conteneur "00 - Années" dans la racine de Thématiques
      if (a.id == _kYearsRootId) continue;
      _childrenByParent.putIfAbsent(a.parentId, () => []).add(a);
    }
    for (var entry in _childrenByParent.entries) {
      final parentId = entry.key;
      final list = entry.value;
      list.sort((a, b) {
        // Pour la racine de "00 - Années", trier les années de la plus récente (2026) à la plus ancienne (2004)
        if (parentId == _kYearsRootId) {
          return b.name.toLowerCase().compareTo(a.name.toLowerCase());
        }
        if (a.isFolder != b.isFolder) {
          return a.isFolder ? -1 : 1;
        }
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    }
  }

  void _recalculateAlbumCounts() {
    final directCounts = <String, int>{};
    for (final p in _photosOnly) {
      for (final aId in p.albums) {
        directCounts[aId] = (directCounts[aId] ?? 0) + 1;
      }
    }
    final directVideoCounts = <String, int>{};
    for (final v in _videosOnly) {
      for (final aId in v.albums) {
        directVideoCounts[aId] = (directVideoCounts[aId] ?? 0) + 1;
      }
    }

    int computeTotal(String nodeId, Map<String, int> map, Set<String> visited) {
      if (!visited.add(nodeId)) return 0;
      int sum = map[nodeId] ?? 0;
      for (final child in _childrenByParent[nodeId] ?? const <AlbumNode>[]) {
        sum += computeTotal(child.id, map, visited);
      }
      return sum;
    }

    final updatedNodes = <String, AlbumNode>{};
    for (final entry in _nodesById.entries) {
      final node = entry.value;
      final dCount = directCounts[node.id] ?? 0;
      final tCount = node.isFolder ? computeTotal(node.id, directCounts, {}) : dCount;
      final dvCount = directVideoCounts[node.id] ?? 0;
      final tvCount = node.isFolder ? computeTotal(node.id, directVideoCounts, {}) : dvCount;
      updatedNodes[node.id] = AlbumNode(
        id: node.id,
        name: node.name,
        parentId: node.parentId,
        isFolder: node.isFolder,
        directCount: dCount,
        totalCount: tCount,
        directVideoCount: dvCount,
        totalVideoCount: tvCount,
        createdByName: node.createdByName,
      );
    }
    _nodesById = updatedNodes;
    _rebuildChildrenTree();
    _applyAutoStarsForPaysAndMeilleures();
  }

  bool get _isBenjaminAdmin =>
      (_auth.email?.trim().toLowerCase() ?? '') == _kBenjaminAdminEmail;

  Set<String> _getAutoStarAlbumIds() {
    final ids = <String>{};
    if (_nodesById.containsKey(_kPaysFolderId)) {
      ids.addAll(_getAllDescendantAlbumIds(_kPaysFolderId));
    } else {
      ids.add(_kPaysFolderId);
    }
    if (_nodesById.containsKey(_kMeilleuresFolderId)) {
      ids.addAll(_getAllDescendantAlbumIds(_kMeilleuresFolderId));
    } else {
      ids.add(_kMeilleuresFolderId);
    }
    for (final node in _nodesById.values) {
      if (node.name.toLowerCase().contains('meilleur')) {
        ids.addAll(_getAllDescendantAlbumIds(node.id));
      }
    }
    return ids;
  }

  void _applyAutoStarsForPaysAndMeilleures() {
    final autoStarIds = _getAutoStarAlbumIds();
    if (autoStarIds.isEmpty) return;
    for (final p in _allPhotos) {
      if (p.albums.any(autoStarIds.contains)) {
        final existing = _ratingsByPhotoId[p.id];
        if (existing == null || existing.rating <= 0) {
          _ratingsByPhotoId[p.id] = PhotoRatingRecord(
            rating: 1,
            status: existing?.status ?? PhotoFlagStatus.neutral,
          );
        }
      }
    }
  }

  Set<String> _getThematicAlbumIds() {
    final ids = <String>{};
    for (final node in _nodesById.values) {
      if (node.id == _kYearsRootId ||
          node.id == _kPhotosWrapperId ||
          node.id == _kCollabTripAlbumId) {
        continue;
      }
      if (!_isInsideYearsTree(node.id)) {
        ids.add(node.id);
      }
    }
    return ids;
  }

  List<PhotoItem> _getPhotosToOrganize() {
    final thematicIds = _getThematicAlbumIds();
    final list = _photosOnly.where((p) {
      if (!_isPhotoConserved(p)) return false;
      final rate = _ratingsByPhotoId[p.id];
      if (rate == null || !rate.isStarred) return false;
      return !p.albums.any(thematicIds.contains);
    }).toList();
    list.sort((a, b) {
      final da = _parsePhotoCaptureDate(a);
      final db = _parsePhotoCaptureDate(b);
      if (da != null && db != null) return db.compareTo(da);
      if (db != null) return 1;
      if (da != null) return -1;
      return b.id.compareTo(a.id);
    });
    return list;
  }

  Future<void> _syncWithCloud({bool silent = false}) async {
    if (_isSyncingCloud) return;
    setState(() => _isSyncingCloud = true);
    try {
      final delta = await CloudSyncService.fetchCloudDeltas();
      if (!mounted) return;
      _cloudTableReady = delta.tableReady;
      if (delta.tableReady) {
        _shareState = ShareService.parseFromCustomAlbums(delta.customAlbums);
        _albumOrderById = AlbumOrderService.parseFromCustomAlbums(delta.customAlbums);
        _adminNotifications = NotificationService.parseFromCustomAlbums(delta.customAlbums);
        _editsByPhotoId = PhotoEditService.parseFromCustomAlbums(delta.customAlbums);
        final syncedWonders = await WondersStorage.syncFromCloud(delta.customAlbums);
        await TravelJournalStorage.syncFromCloud(delta.customAlbums);
        final syncedTripPlans = await TripPlannerStorage.syncFromCloud(delta.customAlbums);
        final syncedFranceAlbums = await FranceAssignmentsStorage.syncFromCloud(delta.customAlbums);
        final syncedFrancePhotos = await FrancePhotoAssignmentsStorage.syncFromCloud(delta.customAlbums);
        if (mounted) {
          _wonderStates = syncedWonders;
          _tripPlans = syncedTripPlans;
          _franceAlbumAssignments = syncedFranceAlbums;
          _francePhotoAssignments = syncedFrancePhotos;
        }
      }

      // 1. Appliquer les nouveaux dossiers & albums (ainsi que déplacements, suppressions, pays, couvertures, notes, corbeille et voyage actif)
      for (final ca in delta.customAlbums) {
        if (ShareService.isShareMetaRecord(ca) ||
            AlbumOrderService.isOrderMetaRecord(ca) ||
            NotificationService.isNotifMetaRecord(ca) ||
            PhotoEditService.isEditMetaRecord(ca) ||
            WondersStorage.isMetaRecord(ca) ||
            TravelJournalStorage.isMetaRecord(ca) ||
            TripPlannerStorage.isMetaRecord(ca) ||
            FranceAssignmentsStorage.isMetaRecord(ca) ||
            FrancePhotoAssignmentsStorage.isMetaRecord(ca)) {
          continue;
        }
        if (ca.parentId == _kPurgeMetaParentId || ca.id.startsWith('__purged__')) {
          final idStr = ca.id.startsWith('__purged__') ? ca.id.substring('__purged__'.length) : ca.id;
          final pid = int.tryParse(idStr);
          if (pid != null && !ca.isDeleted) _purgedPhotoIds.add(pid);
          continue;
        }
        if (ca.parentId == _kFeedHiddenMetaParentId || ca.id.startsWith('__feed_hidden__')) {
          final targetAlbumId = ca.id.startsWith('__feed_hidden__')
              ? ca.id.substring('__feed_hidden__'.length)
              : ca.id;
          if (ca.isDeleted) {
            _hiddenFeedAlbumIds.remove(targetAlbumId);
          } else {
            _hiddenFeedAlbumIds.add(targetAlbumId);
          }
          continue;
        }
        if (ca.parentId == _kTrashMetaParentId || ca.id.startsWith('__trash__')) {
          final idStr = ca.id.startsWith('__trash__') ? ca.id.substring('__trash__'.length) : ca.id;
          final pid = int.tryParse(idStr);
          if (pid != null) {
            if (ca.isDeleted) {
              _trashedAtByPhotoId.remove(pid);
            } else {
              final dt = DateTime.tryParse(ca.name.trim());
              if (dt != null) _trashedAtByPhotoId[pid] = dt;
            }
          }
          continue;
        }
        if (ca.parentId == _kRateMetaParentId || ca.id.startsWith('__rate__')) {
          final targetIdStr = ca.id.startsWith('__rate__') ? ca.id.substring('__rate__'.length) : ca.id;
          final targetPhotoId = int.tryParse(targetIdStr);
          if (targetPhotoId != null) {
            if (ca.isDeleted) {
              _ratingsByPhotoId.remove(targetPhotoId);
            } else {
              _ratingsByPhotoId[targetPhotoId] = PhotoRatingRecord.parse(ca.name);
            }
          }
          continue;
        }
        if (ca.parentId == _kCoverMetaParentId || ca.id.startsWith('__cover__')) {
          final targetAlbumId = ca.id.startsWith('__cover__') ? ca.id.substring('__cover__'.length) : ca.id;
          final parsedId = int.tryParse(ca.name.trim());
          if (ca.isDeleted || parsedId == null) {
            _albumCoverPhotoIdById.remove(targetAlbumId);
          } else {
            _albumCoverPhotoIdById[targetAlbumId] = parsedId;
          }
          continue;
        }
        if (ca.parentId == _kTripMetaParentId || ca.id == _kActiveTripNodeId) {
          if (ca.isDeleted) {
            _activeTrip = null;
          } else {
            _activeTrip = ActiveTripConfig.tryParse(ca.name);
          }
          continue;
        }
        if (ca.parentId == _kCountryMetaParentId || ca.id.startsWith('__country__')) {
          final targetAlbumId = ca.id.startsWith('__country__') ? ca.id.substring('__country__'.length) : ca.id;
          if (ca.isDeleted || ca.name.trim().isEmpty) {
            _albumCountryIsoById.remove(targetAlbumId);
          } else {
            _albumCountryIsoById[targetAlbumId] = ca.name.trim();
          }
          continue;
        }
        if (ca.isDeleted) {
          _deletedAlbumIds.add(ca.id);
          _nodesById.remove(ca.id);
          _customAlbumIds.remove(ca.id);
        } else {
          _deletedAlbumIds.remove(ca.id);
          _customAlbumIds.add(ca.id);
          if (ca.createdAt != null) {
            _customAlbumCreatedAtById[ca.id] = ca.createdAt!;
          } else if (ca.id.startsWith('custom_')) {
            final ts = int.tryParse(ca.id.substring('custom_'.length));
            if (ts != null) {
              _customAlbumCreatedAtById[ca.id] = DateTime.fromMillisecondsSinceEpoch(ts, isUtc: true);
            }
          } else if (ca.id.startsWith('trip_')) {
            final ts = int.tryParse(ca.id.substring('trip_'.length));
            if (ts != null) {
              _customAlbumCreatedAtById[ca.id] = DateTime.fromMillisecondsSinceEpoch(ts, isUtc: true);
            }
          }
          final existing = _nodesById[ca.id];
          _nodesById[ca.id] = AlbumNode(
            id: ca.id,
            name: ca.name,
            parentId: ca.parentId == _kPhotosWrapperId ? null : ca.parentId,
            isFolder: ca.isFolder,
            directCount: existing?.directCount ?? 0,
            totalCount: existing?.totalCount ?? 0,
            createdByName: ca.createdByName ?? existing?.createdByName,
          );
        }
      }
      _normalizeAlbumHierarchy();
      _rebuildChildrenTree();

      // 2. Appliquer les nouvelles photos ajoutées depuis l'app
      final existingIds = _allPhotos.map((p) => p.id).toSet();
      final newCustomItems = <PhotoItem>[];
      for (final cp in delta.customPhotos) {
        if (!existingIds.contains(cp.id)) {
          newCustomItems.add(
            PhotoItem(
              id: cp.id,
              filename: cp.filename,
              year: cp.year,
              dateFolder: cp.dateFolder,
              captureDate: cp.captureDate,
              width: cp.width,
              height: cp.height,
              fileSize: cp.fileSize,
              isVideo: cp.isVideo,
              driveId: cp.driveId,
              cameraModel: cp.cameraModel,
              country: cp.country,
              city: cp.city,
              albums: List<String>.from(cp.albums),
              addedByName: cp.addedByName,
              addedByEmail: cp.addedByEmail,
            ),
          );
        }
      }
      if (newCustomItems.isNotEmpty) {
        _allPhotos.insertAll(0, newCustomItems);
      }

      // 3. Appliquer les overrides (ajout/retrait d'albums, suppression) et les likes
      _overridesByPhotoId
        ..clear()
        ..addAll(delta.overridesByPhotoId);
      _likesByPhotoId
        ..clear()
        ..addAll(delta.likesByPhotoId);

      _trashedPhotos.clear();
      final expiredToPurge = <PhotoItem>[];
      final updatedAll = <PhotoItem>[];
      for (final p in _allPhotos) {
        if (_purgedPhotoIds.contains(p.id)) continue;
        final ov = _overridesByPhotoId[p.id];
        if (ov == null) {
          updatedAll.add(p);
          continue;
        }
        if (ov.isDeleted) {
          final trashedAt = _trashedAtByPhotoId[p.id] ?? DateTime.now();
          _trashedAtByPhotoId.putIfAbsent(p.id, () => trashedAt);
          if (DateTime.now().difference(trashedAt).inDays >= 30) {
            expiredToPurge.add(p);
          } else {
            _trashedPhotos.add(p);
          }
          continue;
        }
        final albumSet = p.albums.toSet()
          ..addAll(ov.addedAlbums)
          ..removeAll(ov.removedAlbums);
        updatedAll.add(
          PhotoItem(
            id: p.id,
            filename: p.filename,
            year: p.year,
            dateFolder: p.dateFolder,
            captureDate: p.captureDate,
            width: p.width,
            height: p.height,
            fileSize: p.fileSize,
            isVideo: p.isVideo,
            driveId: p.driveId,
            cameraModel: p.cameraModel,
            country: p.country,
            city: p.city,
            latitude: p.latitude,
            longitude: p.longitude,
            albums: albumSet.toList(),
            addedByName: p.addedByName,
            addedByEmail: p.addedByEmail,
          ),
        );
      }

      _allPhotos = updatedAll;
      _photosOnly = _allPhotos.where((p) => !p.isVideo).toList();
      _videosOnly = _allPhotos.where((p) => p.isVideo).toList();
      _attachOrphanVideosToYears();
      _rebuildChildrenTree();
      _recalculateAlbumCounts();

      if (expiredToPurge.isNotEmpty) {
        Future<void>.microtask(() => _permanentlyPurgePhotos(expiredToPurge));
      }

      if (!silent && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF1E293B),
            content: Text(
              _cloudTableReady
                  ? 'Synchronisé avec le cloud familial Supabase (${delta.customAlbums.length} dossiers créés, ${delta.customPhotos.length} médias ajoutés).'
                  : 'Tables Supabase non initialisées : exécutez scripts/supabase_schema.sql dans votre SQL Editor Supabase.',
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSyncingCloud = false;
          _initialCloudSyncDone = true;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) => _tryConsumePendingShare());
      }
    }
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _saveAdminProfile(AdminProfile admin) async {
    final next = Map<String, AdminProfile>.from(_shareState.adminsByEmail);
    next[admin.normalizedEmail] = admin;
    setState(() {
      _shareState = ShareState(
        adminsByEmail: next,
        viewersByEmail: _shareState.viewersByEmail,
        groupsById: _shareState.groupsById,
        sharesById: _shareState.sharesById,
      );
    });
    await ShareService.saveAdmin(admin);
  }

  Future<void> _deleteAdminProfile(String email) async {
    final norm = email.trim().toLowerCase();
    final next = Map<String, AdminProfile>.from(_shareState.adminsByEmail)..remove(norm);
    setState(() {
      _shareState = ShareState(
        adminsByEmail: next,
        viewersByEmail: _shareState.viewersByEmail,
        groupsById: _shareState.groupsById,
        sharesById: _shareState.sharesById,
      );
    });
    await ShareService.deleteAdmin(norm);
  }

  Future<void> _saveViewerProfile(ViewerProfile viewer) async {
    final next = Map<String, ViewerProfile>.from(_shareState.viewersByEmail);
    next[viewer.normalizedEmail] = viewer;
    setState(() {
      _shareState = ShareState(
        adminsByEmail: _shareState.adminsByEmail,
        viewersByEmail: next,
        groupsById: _shareState.groupsById,
        sharesById: _shareState.sharesById,
      );
    });
    await ShareService.saveViewer(viewer);
  }

  Future<void> _deleteViewerProfile(String email) async {
    final norm = email.trim().toLowerCase();
    final next = Map<String, ViewerProfile>.from(_shareState.viewersByEmail)..remove(norm);
    setState(() {
      _shareState = ShareState(
        adminsByEmail: _shareState.adminsByEmail,
        viewersByEmail: next,
        groupsById: _shareState.groupsById,
        sharesById: _shareState.sharesById,
      );
    });
    await ShareService.deleteViewer(norm);
  }

  Future<void> _saveViewerGroup(ViewerGroup group) async {
    final next = Map<String, ViewerGroup>.from(_shareState.groupsById);
    next[group.id] = group;
    setState(() {
      _shareState = ShareState(
        adminsByEmail: _shareState.adminsByEmail,
        viewersByEmail: _shareState.viewersByEmail,
        groupsById: next,
        sharesById: _shareState.sharesById,
      );
    });
    await ShareService.saveGroup(group);
  }

  Future<void> _deleteViewerGroup(String groupId) async {
    final nextGroups = Map<String, ViewerGroup>.from(_shareState.groupsById)..remove(groupId);
    final nextViewers = Map<String, ViewerProfile>.from(_shareState.viewersByEmail);
    final updatedViewers = <ViewerProfile>[];
    for (final entry in _shareState.viewersByEmail.entries) {
      if (entry.value.groupIds.contains(groupId)) {
        final updated = entry.value.copyWith(
          groupIds: entry.value.groupIds.where((id) => id != groupId).toList(),
        );
        nextViewers[entry.key] = updated;
        updatedViewers.add(updated);
      }
    }
    setState(() {
      _shareState = ShareState(
        adminsByEmail: _shareState.adminsByEmail,
        viewersByEmail: nextViewers,
        groupsById: nextGroups,
        sharesById: _shareState.sharesById,
      );
    });
    await ShareService.deleteGroup(groupId);
    for (final v in updatedViewers) {
      await ShareService.saveViewer(v);
    }
  }

  Future<void> _saveShareRecord(ShareRecord record) async {
    final next = Map<String, ShareRecord>.from(_shareState.sharesById);
    if (record.hasRecipients) {
      next[record.id] = record;
    } else {
      next.remove(record.id);
    }
    setState(() {
      _shareState = ShareState(
        adminsByEmail: _shareState.adminsByEmail,
        viewersByEmail: _shareState.viewersByEmail,
        groupsById: _shareState.groupsById,
        sharesById: next,
      );
    });
    await ShareService.saveShare(record);
  }

  Future<void> _deleteShareRecord(String shareId) async {
    final next = Map<String, ShareRecord>.from(_shareState.sharesById)..remove(shareId);
    setState(() {
      _shareState = ShareState(
        adminsByEmail: _shareState.adminsByEmail,
        viewersByEmail: _shareState.viewersByEmail,
        groupsById: _shareState.groupsById,
        sharesById: next,
      );
    });
    await ShareService.deleteShare(shareId);
  }

  Future<bool> _notifyAdminsAlbumAvailable(AlbumNode node) async {
    final notif = await NotificationService.createAlbumNotification(
      albumId: node.id,
      albumName: node.name,
      isFolder: node.isFolder,
      createdByEmail: _auth.email,
      createdByName: _auth.shortLabel,
      action: 'shared',
    );
    if (notif != null && mounted) {
      setState(() {
        _adminNotifications = [
          notif,
          ..._adminNotifications.where((n) => n.id != notif.id),
        ];
      });
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1E293B),
          content: Text(
            notif != null
                ? '🔔 Notification envoyée aux administrateurs : « ${node.name} » est disponible !'
                : '⚠ Impossible d\'envoyer la notification (vérifiez la connexion Supabase).',
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
        ),
      );
    }
    return notif != null;
  }

  void _openShareDialogForAlbum(AlbumNode node) {
    final cover = _getCoverPhotoForNode(node, isVideoMode: false) ?? _getCoverPhotoForNode(node, isVideoMode: true);
    showDialog<void>(
      context: context,
      builder: (_) => ShareDialog(
        targetType: ShareTargetType.album,
        targetId: node.id,
        targetTitle: node.name,
        previewImageUrl: cover?.thumbnailUrl,
        shareState: _shareState,
        currentUserName: _auth.shortLabel,
        onSaveShare: _saveShareRecord,
        onDeleteShare: _deleteShareRecord,
        onAddViewer: _saveViewerProfile,
        onNotifyAdmins: () => _notifyAdminsAlbumAvailable(node),
      ),
    );
  }

  void _openShareDialogForPhoto(PhotoItem photo) {
    showDialog<void>(
      context: context,
      builder: (_) => ShareDialog(
        targetType: ShareTargetType.photo,
        targetId: '${photo.id}',
        targetTitle: photo.filename,
        previewImageUrl: photo.thumbnailUrl ?? photo.largePreviewUrl,
        shareState: _shareState,
        currentUserName: _auth.shortLabel,
        onSaveShare: _saveShareRecord,
        onDeleteShare: _deleteShareRecord,
        onAddViewer: _saveViewerProfile,
      ),
    );
  }

  void _openViewerManagementScreen() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ViewerManagementScreen(
          getShareState: () => _shareState,
          currentUserEmail: _auth.email,
          currentUserName: _auth.shortLabel,
          resolveAlbumTitle: (albumId) => _nodesById[albumId]?.name ?? 'Album ($albumId)',
          resolvePhotoTitle: (photoId) {
            for (final p in _allPhotos) {
              if (p.id == photoId) return p.filename;
            }
            return 'Photo #$photoId';
          },
          onSaveAdmin: _saveAdminProfile,
          onDeleteAdmin: _deleteAdminProfile,
          onSaveViewer: _saveViewerProfile,
          onDeleteViewer: _deleteViewerProfile,
          onSaveGroup: _saveViewerGroup,
          onDeleteGroup: _deleteViewerGroup,
          onDeleteShare: _deleteShareRecord,
        ),
      ),
    );
  }

  Future<void> _tryConsumePendingShare() async {
    if (!mounted || _isLoading || !_initialCloudSyncDone || _pendingShareNavigating) return;
    final target = _pendingShare;
    if (target == null) return;

    final role = _shareState.resolveRole(_auth);
    if (role == UserAccessRole.signedOut || role == UserAccessRole.unauthorized) {
      return;
    }

    _pendingShareNavigating = true;
    _pendingShare = null;
    await ShareService.clearPendingShare();

    try {
      final isViewer = role == UserAccessRole.viewer;
      final email = _auth.email?.trim().toLowerCase() ?? '';

      if (target.type == ShareTargetType.album) {
        final node = _nodesById[target.targetId];
        if (node == null) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                backgroundColor: Color(0xFF1E293B),
                content: Text('Cet album partagé est introuvable.', style: TextStyle(color: Colors.white)),
              ),
            );
          }
          return;
        }
        if (isViewer && !_shareState.canViewerAccessAlbum(email, node.id)) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                backgroundColor: Color(0xFF1E293B),
                content: Text('Vous n\'avez pas accès à cet album.', style: TextStyle(color: Colors.white)),
              ),
            );
          }
          return;
        }
        if (isViewer) {
          _openAlbumForViewer(node);
        } else {
          _openPhotosForNode(node);
        }
      } else {
        final photoId = int.tryParse(target.targetId);
        PhotoItem? found;
        if (photoId != null) {
          for (final p in _allPhotos) {
            if (p.id == photoId) {
              found = p;
              break;
            }
          }
        }
        if (found == null) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                backgroundColor: Color(0xFF1E293B),
                content: Text('Cette photo partagée est introuvable.', style: TextStyle(color: Colors.white)),
              ),
            );
          }
          return;
        }
        if (isViewer && !_shareState.canViewerAccessPhoto(email, found.id, photoAlbumIds: found.albums)) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                backgroundColor: Color(0xFF1E293B),
                content: Text('Vous n\'avez pas accès à cette photo.', style: TextStyle(color: Colors.white)),
              ),
            );
          }
          return;
        }
        _openSinglePhotoFullScreen(found, viewerMode: isViewer);
      }
    } finally {
      _pendingShareNavigating = false;
    }
  }

  Future<void> _handleSaveAlbumOrder(String albumId, AlbumOrderConfig config) async {
    setState(() {
      _albumOrderById = Map<String, AlbumOrderConfig>.from(_albumOrderById)..[albumId] = config;
    });
    final ok = await AlbumOrderService.saveAlbumOrder(albumId, config);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF1E293B),
        content: Text(
          ok
              ? '✔ Ordre de l\'album enregistré et synchronisé !'
              : '⚠ Ordre enregistré localement.',
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
      ),
    );
  }

  List<String> _buildHeroBadgesForNode(AlbumNode node) {
    final badges = <String>[];
    final iso = _getEffectiveCountryIsoForNode(node.id);
    if (iso != null) {
      final country = kCountriesByIso[iso];
      if (country != null) {
        badges.add('${country.flag} ${country.nameFr}');
      }
    }
    for (final wonder in kWorldWonders) {
      if (_wonderStates[wonder.id]?.assignedAlbumId == node.id) {
        final emoji = wonder.category == WonderCategory.nature ? '🌿' : '🏛️';
        badges.add('$emoji ${wonder.name}');
      }
    }
    return badges;
  }

  void _openAlbumForViewer(AlbumNode node) {
    final targetIds = node.isFolder ? _getAllDescendantAlbumIds(node.id) : {node.id};
    final albumPhotos = _allPhotos.where((p) => p.albums.any((aId) => targetIds.contains(aId))).toList();
    final cover = _getCoverPhotoForNode(node, isVideoMode: false) ?? _getCoverPhotoForNode(node, isVideoMode: true);
    final email = _auth.email?.trim().toLowerCase() ?? '';
    final otherSharedAlbumsCount = _shareState
        .getSharedAlbumsForEmail(email)
        .where((rec) => rec.targetId != node.id && _nodesById.containsKey(rec.targetId))
        .length;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PhotoGridScreen(
          title: node.name,
          albumId: node.id,
          photos: albumPhotos,
          nodesById: _nodesById,
          gdriveUrl: _gdriveUrl,
          coverImageUrl: cover?.largePreviewUrl ?? cover?.thumbnailUrl,
          heroBadges: _buildHeroBadgesForNode(node),
          initialOrderConfig: _albumOrderById[node.id],
          onSaveAlbumOrder: null,
          likesByPhotoId: _likesByPhotoId,
          ratingsByPhotoId: null, // Les viewers ne voient pas et ne modifient pas les notes
          currentUserEmail: _auth.email,
          onToggleLike: _handleTogglePhotoLike,
          onUpdateRating: null,
          onAssignAlbum: null,
          onDeletePhoto: null,
          onBulkAssignAlbum: null,
          onBulkDeletePhotos: null,
          onSetAlbumCover: null,
          onUploadToAlbum: null,
          onShareAlbum: null,
          onSharePhoto: null,
          getEditForPhoto: (id) => _editsByPhotoId[id],
          viewerOtherAlbumsCount: otherSharedAlbumsCount,
        ),
      ),
    );
  }

  void _openSinglePhotoFullScreen(PhotoItem photo, {required bool viewerMode}) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black.withValues(alpha: 0.96),
        pageBuilder: (_, __, ___) => _FullScreenPhotoViewer(
          photos: [photo],
          initialIndex: 0,
          defaultGdriveUrl: _gdriveUrl,
          onLaunchDrive: (ctx, url) => _openUrl(url),
          likesByPhotoId: _likesByPhotoId,
          ratingsByPhotoId: viewerMode ? null : _ratingsByPhotoId,
          currentUserEmail: _auth.email,
          onToggleLike: _handleTogglePhotoLike,
          onUpdateRating: viewerMode ? null : _handleUpdatePhotoRating,
          onSharePhoto: viewerMode ? null : _openShareDialogForPhoto,
          getAssignedWondersForPhoto: viewerMode ? null : _getAssignedWondersForPhoto,
          onAssignWonder: viewerMode ? null : _promptAssignPhotoToWonder,
          getEditForPhoto: (id) => _editsByPhotoId[id],
          onEditPhoto: viewerMode ? null : _openPhotoEditor,
          onDuplicateToAlbum: viewerMode ? null : _promptDuplicateSinglePhotoToAlbum,
        ),
      ),
    );
  }

  Widget _buildViewerHomeScreen() {
    final email = _auth.email?.trim().toLowerCase() ?? '';
    final viewer = _shareState.findViewerForEmail(email);
    final sharedAlbumRecs = _shareState.getSharedAlbumsForEmail(email);
    final sharedPhotoRecs = _shareState.getSharedPhotosForEmail(email);

    final cards = <ViewerSharedCardItem>[];

    for (final rec in sharedAlbumRecs) {
      final node = _nodesById[rec.targetId];
      if (node == null) continue;
      final targetIds = node.isFolder ? _getAllDescendantAlbumIds(node.id) : {node.id};
      final mediaCount = _allPhotos.where((p) => p.albums.any((aId) => targetIds.contains(aId))).length;
      final cover = _getCoverPhotoForNode(node, isVideoMode: false) ?? _getCoverPhotoForNode(node, isVideoMode: true);
      cards.add(
        ViewerSharedCardItem(
          type: ShareTargetType.album,
          targetId: node.id,
          title: node.name,
          subtitle: '$mediaCount élément(s)',
          thumbnailUrl: cover?.thumbnailUrl,
          sharedByName: rec.sharedByName,
        ),
      );
    }

    for (final rec in sharedPhotoRecs) {
      final pid = int.tryParse(rec.targetId);
      if (pid == null) continue;
      PhotoItem? photo;
      for (final p in _allPhotos) {
        if (p.id == pid) {
          photo = p;
          break;
        }
      }
      if (photo == null) continue;
      cards.add(
        ViewerSharedCardItem(
          type: ShareTargetType.photo,
          targetId: '${photo.id}',
          title: photo.filename,
          subtitle: photo.captureDate.isNotEmpty ? photo.captureDate.split(' ').first : photo.year,
          thumbnailUrl: photo.thumbnailUrl ?? photo.largePreviewUrl,
          sharedByName: rec.sharedByName,
          isVideo: photo.isVideo,
        ),
      );
    }

    return ViewerHomeScreen(
      auth: _auth,
      viewerProfile: viewer,
      items: cards,
      isSyncing: _isSyncingCloud,
      onRefresh: () => _syncWithCloud(silent: false),
      onSignOut: _handleSignOut,
      onOpenItem: (item) {
        if (item.type == ShareTargetType.album) {
          final node = _nodesById[item.targetId];
          if (node != null) _openAlbumForViewer(node);
        } else {
          final pid = int.tryParse(item.targetId);
          if (pid == null) return;
          for (final p in _allPhotos) {
            if (p.id == pid) {
              _openSinglePhotoFullScreen(p, viewerMode: true);
              break;
            }
          }
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || !_initialCloudSyncDone) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Color(0xFF0EA5E9)),
              SizedBox(height: 16),
              Text("Chargement de Medias Familly...", style: TextStyle(color: Color(0xFF475569))),
            ],
          ),
        ),
      );
    }

    final role = _shareState.resolveRole(_auth);
    final mustGate = _shareState.hasAdmins
        ? (role == UserAccessRole.signedOut || role == UserAccessRole.unauthorized)
        : (role == UserAccessRole.signedOut && _pendingShare != null);

    if (mustGate) {
      return AccessGateScreen(
        auth: _auth,
        hasPendingShare: _pendingShare != null,
        isSyncing: _isSyncingCloud,
        onSignIn: _handleGoogleSignIn,
        onAlternativeSignIn: _handleAlternativeViewerSignIn,
        onSignOut: _handleSignOut,
        onRefresh: () => _syncWithCloud(silent: false),
      );
    }

    if (role == UserAccessRole.viewer) {
      return _buildViewerHomeScreen();
    }

    if (_showPreHome) {
      return _buildPreHomeScreen();
    }

    final screenWidth = MediaQuery.of(context).size.width;
    final isWide = screenWidth >= 900;

    if (isWide) {
      return _buildDesktopScaffold();
    }
    return _buildMobileScaffold();
  }

  Future<void> _openCollaborativeTripAlbum() async {
    if (_activeTrip == null) {
      await _showCreateActiveTripDialog();
      return;
    }
    await _openActiveTripScreen();
  }

  Future<void> _showCreateActiveTripDialog() async {
    if (_activeTrip != null) return;
    final titleCtrl = TextEditingController();
    WorldCountryMeta selectedCountry = kCountriesByIso['ESP'] ?? kWorldCountries.first;
    DateTimeRange selectedRange = DateTimeRange(
      start: DateTime.now(),
      end: DateTime.now().add(const Duration(days: 7)),
    );
    String fmtDate(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    final sortedCountries = List<WorldCountryMeta>.from(kWorldCountries)
      ..sort((a, b) => a.nameFr.toLowerCase().compareTo(b.nameFr.toLowerCase()));

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.flight_takeoff_rounded, color: Color(0xFF10B981)),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Créer un voyage en cours',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Un seul voyage peut être actif à la fois pour toute la famille.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: titleCtrl,
                    decoration: InputDecoration(
                      labelText: 'Nom du voyage',
                      hintText: 'Ex: Vacances Espagne',
                      filled: true,
                      fillColor: const Color(0xFFF6EFE2),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<WorldCountryMeta>(
                    value: selectedCountry,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Pays de destination',
                      filled: true,
                      fillColor: const Color(0xFFF6EFE2),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    items: sortedCountries
                        .map(
                          (c) => DropdownMenuItem<WorldCountryMeta>(
                            value: c,
                            child: Text('${c.flag}  ${c.nameFr}'),
                          ),
                        )
                        .toList(),
                    onChanged: (c) {
                      if (c != null) setDialogState(() => selectedCountry = c);
                    },
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () async {
                      final picked = await showDateRangePicker(
                        context: ctx,
                        initialDateRange: selectedRange,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) {
                        setDialogState(() => selectedRange = picked);
                      }
                    },
                    icon: const Icon(Icons.date_range_rounded, color: Color(0xFFF97316)),
                    label: Text(
                      'Dates : ${fmtDate(selectedRange.start)} → ${fmtDate(selectedRange.end)}',
                      style: const TextStyle(color: Color(0xFF1E293B), fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text('Annuler'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
              onPressed: () async {
                final title = titleCtrl.text.trim().isEmpty
                    ? 'Voyage ${selectedCountry.nameFr}'
                    : titleCtrl.text.trim();
                final cfg = ActiveTripConfig(
                  title: title,
                  countryIso: selectedCountry.iso3,
                  countryName: selectedCountry.nameFr,
                  countryFlag: selectedCountry.flag,
                  startDate: fmtDate(selectedRange.start),
                  endDate: fmtDate(selectedRange.end),
                  createdBy: _auth.isSignedIn ? _auth.shortLabel : null,
                );
                Navigator.of(dialogCtx).pop();
                setState(() => _activeTrip = cfg);
                await CloudSyncService.createCustomAlbum(
                  id: _kActiveTripNodeId,
                  name: cfg.toJsonString(),
                  parentId: _kTripMetaParentId,
                  isFolder: false,
                );
                if (!mounted) return;
                await _openActiveTripScreen();
              },
              icon: const Icon(Icons.check),
              label: const Text('Démarrer le voyage'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openActiveTripScreen() async {
    final trip = _activeTrip;
    if (trip == null) return;

    if (!_nodesById.containsKey(_kCollabTripAlbumId)) {
      _nodesById[_kCollabTripAlbumId] = AlbumNode(
        id: _kCollabTripAlbumId,
        name: trip.title,
        parentId: _kYearsRootId,
        isFolder: false,
        directCount: 0,
        totalCount: 0,
      );
      _customAlbumIds.add(_kCollabTripAlbumId);
      _recalculateAlbumCounts();
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ActiveTripScreen(
          trip: trip,
          getTripMedia: () => _allPhotos
              .where((p) => p.albums.contains(_kCollabTripAlbumId))
              .toList(),
          currentUserName: _auth.shortLabel,
          currentUserEmail: _auth.email,
          gdriveUrl: _gdriveUrl,
          onUploadSelectedFiles: (files, onProgress) async {
            final existingNames = _allPhotos
                .where((p) => p.albums.contains(_kCollabTripAlbumId))
                .map((p) => p.filename)
                .toSet();
            final res = await UploadQueueService.instance.enqueuePlatformFiles(
              files: files,
              albumId: _kCollabTripAlbumId,
              albumName: trip.title,
              driveFolderName: 'Medias Familly - ${trip.title}',
              countryName: trip.countryName,
              addedByName: _auth.isSignedIn ? _auth.shortLabel : 'Invité',
              addedByEmail: _auth.email,
              existingFilenames: existingNames,
            );
            onProgress(files.length, files.length);
            return res;
          },
          onAddViaLink: () => _showAddPhotoDialog(defaultAlbumId: _kCollabTripAlbumId),
          initialOrderConfig: _albumOrderById[_kCollabTripAlbumId],
          onSaveTripOrder: (cfg) => _handleSaveAlbumOrder(_kCollabTripAlbumId, cfg),
          destinationFolders: _buildFolderTreeNodes(),
          yearsRootId: _kYearsRootId,
          onArchiveAndFinishTrip: (albumName, parentFolderId) async {
            final newAlbumId = 'trip_${DateTime.now().millisecondsSinceEpoch}';
            final tripPhotos = _allPhotos.where((p) => p.albums.contains(_kCollabTripAlbumId)).toList();
            final newNode = AlbumNode(
              id: newAlbumId,
              name: albumName,
              parentId: parentFolderId,
              isFolder: false,
              directCount: tripPhotos.length,
              totalCount: tripPhotos.length,
              createdByName: _auth.isSignedIn ? _auth.shortLabel : null,
            );
            final existingOrder = _albumOrderById[_kCollabTripAlbumId];

            setState(() {
              _nodesById[newAlbumId] = newNode;
              _customAlbumIds.add(newAlbumId);
              _customAlbumCreatedAtById[newAlbumId] = DateTime.now().toUtc();
              if (trip.countryIso.isNotEmpty) {
                _albumCountryIsoById[newAlbumId] = trip.countryIso;
              }
              if (existingOrder != null) {
                _albumOrderById[newAlbumId] = existingOrder;
              }
              for (final p in tripPhotos) {
                p.albums.remove(_kCollabTripAlbumId);
                if (!p.albums.contains(newAlbumId)) {
                  p.albums.add(newAlbumId);
                }
              }
              _activeTrip = null;
              _recalculateAlbumCounts();
            });

            await CloudSyncService.createCustomAlbum(
              id: newAlbumId,
              name: albumName,
              parentId: parentFolderId,
              isFolder: false,
            );
            if (trip.countryIso.isNotEmpty) {
              await CloudSyncService.createCustomAlbum(
                id: '__country__$newAlbumId',
                name: trip.countryIso,
                parentId: _kCountryMetaParentId,
                isFolder: false,
              );
            }
            for (final p in tripPhotos) {
              final existing = _overridesByPhotoId[p.id];
              final added = <String>{...(existing?.addedAlbums ?? []), newAlbumId}..remove(_kCollabTripAlbumId);
              final removed = <String>{...(existing?.removedAlbums ?? []), _kCollabTripAlbumId}..remove(newAlbumId);
              final rec = PhotoOverrideRecord(
                photoId: p.id,
                addedAlbums: added.toList(),
                removedAlbums: removed.toList(),
                isDeleted: existing?.isDeleted ?? false,
              );
              _overridesByPhotoId[p.id] = rec;
              await CloudSyncService.savePhotoOverride(rec);
            }
            if (existingOrder != null) {
              await _handleSaveAlbumOrder(newAlbumId, existingOrder);
            }
            await CloudSyncService.createCustomAlbum(
              id: _kActiveTripNodeId,
              name: '',
              parentId: _kTripMetaParentId,
              isFolder: false,
              isDeleted: true,
            );
            if (!mounted) return;
            final folderMap = {for (final f in _buildFolderTreeNodes()) f.id: f};
            final parentLabel = buildFolderBreadcrumb(
              folderId: parentFolderId,
              foldersById: folderMap,
              yearsRootId: _kYearsRootId,
            );
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: const Color(0xFF0F172A),
                content: Text(
                  '✅ Voyage terminé et archivé dans "$albumName" ($parentLabel) · ${tripPhotos.length} média(s)',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            );
          },
          onTerminateTrip: () async {
            setState(() {
              _activeTrip = null;
              for (final p in _allPhotos) {
                p.albums.remove(_kCollabTripAlbumId);
              }
              _recalculateAlbumCounts();
            });
            await CloudSyncService.createCustomAlbum(
              id: _kActiveTripNodeId,
              name: '',
              parentId: _kTripMetaParentId,
              isFolder: false,
              isDeleted: true,
            );
          },
          onBulkDeleteTripPhotos: _handleBulkDeletePhotos,
          onBulkAssignWonder: _promptBulkAssignPhotosToWonder,
          onBulkDuplicateToAlbum: (ctx, selectedPhotos) async {
            final albumId = await showDuplicateToAlbumPickerDialog(
              context: ctx,
              nodesById: _nodesById,
              title: 'Dupliquer ${selectedPhotos.length} média(s) vers un album',
            );
            if (albumId == null) return false;
            await _handleBulkAssignAlbumToPhotos(selectedPhotos, albumId);
            return true;
          },
          likesByPhotoId: _likesByPhotoId,
          ratingsByPhotoId: _ratingsByPhotoId,
          onToggleLike: _handleTogglePhotoLike,
          onUpdateRating: _handleUpdatePhotoRating,
          onOpenPhoto: (photo, allTripMedia) async {
            final idx = allTripMedia.indexWhere((p) => p.id == photo.id);
            await Navigator.of(context).push(
              PageRouteBuilder<void>(
                opaque: false,
                barrierColor: Colors.black.withValues(alpha: 0.96),
                pageBuilder: (_, __, ___) => _FullScreenPhotoViewer(
                  photos: allTripMedia,
                  initialIndex: idx < 0 ? 0 : idx,
                  defaultGdriveUrl: _gdriveUrl,
                  onLaunchDrive: (ctx, url) => _openUrl(url),
                  likesByPhotoId: _likesByPhotoId,
                  ratingsByPhotoId: _ratingsByPhotoId,
                  currentUserEmail: _auth.email,
                  onToggleLike: _handleTogglePhotoLike,
                  onUpdateRating: _handleUpdatePhotoRating,
                  onSharePhoto: _openShareDialogForPhoto,
                  getAssignedWondersForPhoto: _getAssignedWondersForPhoto,
                  onAssignWonder: _promptAssignPhotoToWonder,
                  getEditForPhoto: (id) => _editsByPhotoId[id],
                  onEditPhoto: _openPhotoEditor,
                  onAssignFranceZone: _promptAssignPhotosToFranceZone,
                  getFranceZoneIdsForPhoto: _getFranceZoneIdsForPhoto,
                  onDuplicateToAlbum: _promptDuplicateSinglePhotoToAlbum,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  List<AdminNotification> get _unreadAdminNotifs =>
      _adminNotifications.where((n) => n.isUnreadFor(_auth.email)).toList();

  Future<void> _markNotificationRead(AdminNotification notif) async {
    final email = _auth.email;
    if (email == null || email.isEmpty) return;
    final updated = notif.markReadBy(email);
    setState(() {
      _adminNotifications = _adminNotifications.map((n) => n.id == notif.id ? updated : n).toList();
    });
    await NotificationService.saveNotification(updated);
  }

  Future<void> _markNotificationUnread(AdminNotification notif) async {
    final email = _auth.email;
    if (email == null || email.isEmpty) return;
    final updated = notif.markUnreadBy(email);
    setState(() {
      _dismissedNotifBanner = false;
      _adminNotifications = _adminNotifications.map((n) => n.id == notif.id ? updated : n).toList();
    });
    await NotificationService.saveNotification(updated);
  }

  Future<void> _markAlbumNotificationsRead(String albumId) async {
    final email = _auth.email;
    if (email == null || email.isEmpty) return;
    final matching = _adminNotifications
        .where((n) => n.albumId == albumId && n.isUnreadFor(email))
        .toList();
    if (matching.isEmpty) return;
    final nextList = _adminNotifications.map((n) {
      if (n.albumId == albumId && n.isUnreadFor(email)) {
        return n.markReadBy(email);
      }
      return n;
    }).toList();
    setState(() => _adminNotifications = nextList);
    for (final n in matching) {
      await NotificationService.saveNotification(n.markReadBy(email));
    }
  }

  Future<void> _markAllNotificationsRead() async {
    final email = _auth.email;
    if (email == null || email.isEmpty) return;
    final toSave = <AdminNotification>[];
    final nextList = _adminNotifications.map((n) {
      if (n.isUnreadFor(email)) {
        final upd = n.markReadBy(email);
        toSave.add(upd);
        return upd;
      }
      return n;
    }).toList();
    setState(() {
      _dismissedNotifBanner = true;
      _adminNotifications = nextList;
    });
    for (final n in toSave) {
      await NotificationService.saveNotification(n);
    }
  }

  void _openNotificationsSheet() {
    // Dès l'ouverture du panneau de notifications, on marque tout comme lu pour effacer le badge rouge.
    // L'utilisateur peut ensuite marquer une notification spécifique comme « non lue » s'il le souhaite.
    if (_unreadAdminNotifs.isNotEmpty) {
      _markAllNotificationsRead();
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => NotificationsSheet(
        notifications: _adminNotifications,
        currentUserEmail: _auth.email,
        resolveAlbumCoverUrl: (albumId) {
          final node = _nodesById[albumId];
          if (node == null) return null;
          final cover = _getCoverPhotoForNode(node, isVideoMode: false) ??
              _getCoverPhotoForNode(node, isVideoMode: true);
          return cover?.thumbnailUrl;
        },
        onTapNotification: (notif) async {
          await _markNotificationRead(notif);
          final node = _nodesById[notif.albumId];
          if (node != null && mounted) {
            _openPhotosForNode(node);
          }
        },
        onMarkUnread: _markNotificationUnread,
        onMarkAllRead: _markAllNotificationsRead,
      ),
    );
  }

  Widget _buildNotificationBellButton({Color iconColor = const Color(0xFF475569)}) {
    final unread = _unreadAdminNotifs.length;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: unread > 0 ? '$unread nouvelle(s) notification(s)' : 'Notifications Admins',
          icon: Icon(
            unread > 0 ? Icons.notifications_active_rounded : Icons.notifications_outlined,
            color: unread > 0 ? const Color(0xFFF97316) : iconColor,
            size: 22,
          ),
          onPressed: _openNotificationsSheet,
        ),
        if (unread > 0)
          Positioned(
            right: 6,
            top: 6,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: Text(
                  unread > 9 ? '9+' : '$unread',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _handleHideFeedAlbum(String albumId) async {
    setState(() => _hiddenFeedAlbumIds.add(albumId));
    await CloudSyncService.createCustomAlbum(
      id: '__feed_hidden__$albumId',
      name: 'hidden',
      parentId: _kFeedHiddenMetaParentId,
      isFolder: false,
      isDeleted: false,
    );
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    final controller = messenger?.showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF0F172A),
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        content: const Text(
          'Nouveauté masquée du flux pour tout le monde',
          style: TextStyle(color: Colors.white),
        ),
        action: SnackBarAction(
          label: 'Annuler',
          textColor: const Color(0xFFFDBA74),
          onPressed: () => _handleUnhideFeedAlbum(albumId),
        ),
      ),
    );
    if (controller != null) {
      Future<void>.delayed(const Duration(seconds: 4), () {
        if (mounted) {
          controller.close();
        }
      });
    }
  }

  Future<void> _handleUnhideFeedAlbum(String albumId) async {
    setState(() => _hiddenFeedAlbumIds.remove(albumId));
    await CloudSyncService.createCustomAlbum(
      id: '__feed_hidden__$albumId',
      name: 'hidden',
      parentId: _kFeedHiddenMetaParentId,
      isFolder: false,
      isDeleted: true,
    );
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      const SnackBar(
        backgroundColor: Color(0xFF0F172A),
        content: Text(
          'Nouveauté réaffichée dans le flux',
          style: TextStyle(color: Colors.white),
        ),
      ),
    );
  }

  List<RecentAlbumFeedItem> _buildRecentAlbumFeedItems({int? limit, bool onlyHidden = false}) {
    final candidates = <AlbumNode>[];
    final seenIds = <String>{};

    DateTime? resolveDate(AlbumNode n) {
      final explicit = _customAlbumCreatedAtById[n.id];
      if (explicit != null) return explicit;
      if (n.id.startsWith('custom_')) {
        final ts = int.tryParse(n.id.substring('custom_'.length));
        if (ts != null) return DateTime.fromMillisecondsSinceEpoch(ts, isUtc: true);
      }
      if (n.id.startsWith('trip_')) {
        final ts = int.tryParse(n.id.substring('trip_'.length));
        if (ts != null) return DateTime.fromMillisecondsSinceEpoch(ts, isUtc: true);
      }
      return null;
    }

    // Albums créés/modifiés depuis décembre 2026 uniquement, triés du plus récent au plus ancien
    final customNodes = _customAlbumIds
        .map((id) => _nodesById[id])
        .whereType<AlbumNode>()
        .where((n) => n.id != _kCollabTripAlbumId && n.id != _kYearsRootId && n.id != _kPhotosWrapperId)
        .where((n) => isEligibleForNewsFeed(resolveDate(n)))
        .where((n) => onlyHidden ? _hiddenFeedAlbumIds.contains(n.id) : !_hiddenFeedAlbumIds.contains(n.id))
        .toList();

    customNodes.sort((a, b) {
      final da = resolveDate(a);
      final db = resolveDate(b);
      if (da != null && db != null) return db.compareTo(da);
      if (da != null) return -1;
      if (db != null) return 1;
      return b.id.compareTo(a.id);
    });

    for (final n in customNodes) {
      if (seenIds.add(n.id)) candidates.add(n);
    }

    final sliced = limit != null && candidates.length > limit
        ? candidates.sublist(0, limit)
        : candidates;

    return sliced.map((node) {
      final targetIds = node.isFolder ? _getAllDescendantAlbumIds(node.id) : {node.id};
      final matching = _allPhotos.where((p) => p.albums.any((a) => targetIds.contains(a))).toList();
      final cover = _getCoverPhotoForNode(node, isVideoMode: false) ??
          _getCoverPhotoForNode(node, isVideoMode: true);
      final coverUrl = cover?.largePreviewUrl ?? cover?.thumbnailUrl;
      final previewThumbs = <String>[];
      for (final p in matching) {
        if (cover != null && p.id == cover.id) continue;
        final t = p.thumbnailUrl;
        if (t != null && t.isNotEmpty) {
          previewThumbs.add(t);
          if (previewThumbs.length >= 4) break;
        }
      }
      return RecentAlbumFeedItem(
        albumId: node.id,
        title: node.name,
        isFolder: node.isFolder,
        mediaCount: matching.length,
        coverUrl: coverUrl,
        previewThumbUrls: previewThumbs,
        createdByName: node.createdByName,
        createdAt: resolveDate(node),
        badges: _buildHeroBadgesForNode(node),
      );
    }).toList();
  }

  Widget _buildPreHomeScreen() {
    final collabCount = _allPhotos.where((p) => p.albums.contains(_kCollabTripAlbumId)).length;
    final hasPendingUpdate = _pendingUpdate != null && !_updateSkipped;
    final unreadNotifs = _unreadAdminNotifs;
    final latestFeed = _buildRecentAlbumFeedItems(limit: 1);
    final latestAlbum = latestFeed.isNotEmpty ? latestFeed.first : null;

    return Scaffold(
      backgroundColor: const Color(0xFFFFFBF5),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header Famille compact + Cloche Notifications + Paramètres
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFF97316), Color(0xFFFB923C)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFF97316).withValues(alpha: 0.24),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.photo_library_rounded, color: Colors.white, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Dewevre Familly',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            Text(
                              '${_allPhotos.length} souvenirs · v$appVersionLabel',
                              style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                      _buildNotificationBellButton(),
                      IconButton(
                        tooltip: _showPreHomeSettings ? 'Fermer les paramètres' : 'Compte & Paramètres',
                        style: IconButton.styleFrom(
                          backgroundColor: _showPreHomeSettings ? const Color(0xFFFFEDD5) : const Color(0xFFF6EFE2),
                        ),
                        icon: Icon(
                          _showPreHomeSettings ? Icons.close_rounded : Icons.settings_rounded,
                          size: 20,
                          color: _showPreHomeSettings ? const Color(0xFFEA580C) : const Color(0xFF475569),
                        ),
                        onPressed: () => setState(() => _showPreHomeSettings = !_showPreHomeSettings),
                      ),
                    ],
                  ),

                  // Panneau Paramètres / Compte / Mise à jour (repliable via la croix ✕)
                  if (_showPreHomeSettings || !_auth.isSignedIn) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 10, 10, 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFEBDDC6)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.settings_outlined, size: 16, color: Color(0xFF64748B)),
                              const SizedBox(width: 6),
                              const Expanded(
                                child: Text(
                                  'COMPTE & PARAMÈTRES',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.9,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              if (_auth.isSignedIn)
                                IconButton(
                                  tooltip: 'Fermer',
                                  constraints: const BoxConstraints(),
                                  padding: const EdgeInsets.all(4),
                                  icon: const Icon(Icons.close_rounded, size: 18, color: Color(0xFF64748B)),
                                  onPressed: () => setState(() => _showPreHomeSettings = false),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: _auth.isSignedIn
                                    ? const Color(0xFF4ADE80).withValues(alpha: 0.2)
                                    : const Color(0xFFF6EFE2),
                                child: Icon(
                                  _auth.isSignedIn ? Icons.verified_user_rounded : Icons.person_outline_rounded,
                                  size: 18,
                                  color: _auth.isSignedIn ? const Color(0xFF16A34A) : const Color(0xFF64748B),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _auth.isSignedIn ? _auth.shortLabel : 'Non connecté',
                                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                                    ),
                                    Text(
                                      _auth.isSignedIn
                                          ? (_auth.email ?? 'Connecté avec Google')
                                          : 'Connectez-vous pour synchroniser',
                                      style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              if (_auth.status == AuthStatus.signingIn)
                                const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0EA5E9)),
                                )
                              else if (_auth.isSignedIn)
                                TextButton(
                                  onPressed: _handleSignOut,
                                  child: const Text('Déconnexion', style: TextStyle(fontSize: 12, color: Color(0xFFEF4444))),
                                )
                              else
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFFF97316),
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  ),
                                  onPressed: _handleGoogleSignIn,
                                  icon: const Icon(Icons.login, size: 15),
                                  label: const Text('Connexion', style: TextStyle(fontSize: 12)),
                                ),
                            ],
                          ),
                          const Divider(height: 18, color: Color(0xFFF1E6D2)),
                          Row(
                            children: [
                              Icon(
                                hasPendingUpdate ? Icons.system_update_alt_rounded : Icons.check_circle_outline_rounded,
                                size: 16,
                                color: hasPendingUpdate ? const Color(0xFF0EA5E9) : const Color(0xFF16A34A),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _isCheckingUpdate
                                      ? 'Vérification des mises à jour...'
                                      : hasPendingUpdate
                                          ? 'Mise à jour v${_pendingUpdate!.version} disponible'
                                          : 'Application à jour (v$appVersionLabel)',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Vérifier les mises à jour',
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(4),
                                icon: const Icon(Icons.refresh_rounded, size: 17, color: Color(0xFF64748B)),
                                onPressed: () {
                                  setState(() => _updateSkipped = false);
                                  _checkLaunchUpdate();
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: _openViewerManagementScreen,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF5F3FF),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFDDD6FE)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.share_rounded, size: 18, color: Color(0xFF7C3AED)),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Partages & Profils Viewer',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF5B21B6),
                                          ),
                                        ),
                                        Text(
                                          !_shareState.hasAdmins
                                              ? '⚠️ Configurez vos emails Admin · ${_shareState.viewersList.length} viewer(s)'
                                              : '${_shareState.viewersList.length} viewer(s) · ${_shareState.groupsList.length} groupe(s) · ${_shareState.activeShares.length} partage(s)',
                                          style: const TextStyle(fontSize: 11, color: Color(0xFF6D28D9)),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right_rounded, color: Color(0xFF7C3AED), size: 20),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFDC2626),
                              side: const BorderSide(color: Color(0xFFFECACA)),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                            ),
                            onPressed: _openTrashScreen,
                            icon: const Icon(Icons.delete_outline_rounded, size: 16),
                            label: Text(
                              'Corbeille (${_trashedPhotos.length})',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Bannière compacte de mise à jour uniquement si une MAJ est disponible (fermable via ✕)
                  if (hasPendingUpdate) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0F2FE),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFF7DD3FC)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.system_update_alt_rounded, size: 18, color: Color(0xFF0284C7)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Nouvelle version v${_pendingUpdate!.version} disponible',
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF0C4A6E)),
                            ),
                          ),
                          TextButton(
                            onPressed: () => AppUpdateService.promptUpdate(context, _pendingUpdate!, isForced: true),
                            child: const Text('Installer', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          ),
                          IconButton(
                            tooltip: 'Fermer',
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.all(4),
                            icon: const Icon(Icons.close_rounded, size: 17, color: Color(0xFF0369A1)),
                            onPressed: () => setState(() => _updateSkipped = true),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Bannière in-app de notification si un autre admin a créé un album (fermable via ✕)
                  if (unreadNotifs.isNotEmpty && !_dismissedNotifBanner) ...[
                    const SizedBox(height: 10),
                    Material(
                      color: const Color(0xFFFFF7ED),
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () async {
                          final first = unreadNotifs.first;
                          await _markAllNotificationsRead();
                          final node = _nodesById[first.albumId];
                          if (node != null && mounted) {
                            _openPhotosForNode(node);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFFDBA74)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.notifications_active_rounded, size: 19, color: Color(0xFFF97316)),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  unreadNotifs.length == 1
                                      ? unreadNotifs.first.summaryText
                                      : '${unreadNotifs.length} nouvelles notifications admins',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF9A3412)),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Fermer et marquer comme lu',
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(4),
                                icon: const Icon(Icons.close_rounded, size: 17, color: Color(0xFF9A3412)),
                                onPressed: _markAllNotificationsRead,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],

                  // ALBUM EN COURS MIS EN AVANT AVEC PHOTO DE COUVERTURE
                  if (_activeTrip != null) ...[
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFF10B981),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'ALBUM EN COURS',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                            color: Color(0xFF047857),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Builder(
                      builder: (_) {
                        final tripPhotos = _allPhotos
                            .where((p) => p.albums.contains(_kCollabTripAlbumId))
                            .toList();
                        PhotoItem? coverPhoto;
                        if (tripPhotos.isNotEmpty) {
                          // Préfère une photo validée/mieux notée, sinon la plus récente avec miniature
                          tripPhotos.sort((a, b) {
                            final ra = _ratingsByPhotoId[a.id];
                            final rb = _ratingsByPhotoId[b.id];
                            final pickCmp = ((rb?.status == PhotoFlagStatus.pick) ? 1 : 0)
                                .compareTo((ra?.status == PhotoFlagStatus.pick) ? 1 : 0);
                            if (pickCmp != 0) return pickCmp;
                            final starCmp = (rb?.rating ?? 0).compareTo(ra?.rating ?? 0);
                            if (starCmp != 0) return starCmp;
                            return b.id.compareTo(a.id);
                          });
                          coverPhoto = tripPhotos.firstWhere(
                            (p) => (p.largePreviewUrl ?? p.thumbnailUrl) != null,
                            orElse: () => tripPhotos.first,
                          );
                        }
                        final coverUrl = coverPhoto?.largePreviewUrl ?? coverPhoto?.thumbnailUrl;
                        return Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(22),
                          elevation: 4,
                          shadowColor: const Color(0xFF059669).withValues(alpha: 0.25),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(22),
                            onTap: _openCollaborativeTripAlbum,
                            child: Container(
                              height: 178,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(22),
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [Color(0xFF047857), Color(0xFF10B981)],
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  if (coverUrl != null)
                                    Image.network(
                                      coverUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                                    ),
                                  Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.black.withValues(alpha: coverUrl != null ? 0.18 : 0.05),
                                          Colors.black.withValues(alpha: coverUrl != null ? 0.78 : 0.35),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: 12,
                                    left: 14,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF10B981).withValues(alpha: 0.92),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.auto_stories_rounded, size: 13, color: Colors.white),
                                          const SizedBox(width: 5),
                                          Text(
                                            '$collabCount souvenir${collabCount > 1 ? 's' : ''}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    left: 16,
                                    right: 16,
                                    bottom: 14,
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                '${_activeTrip!.countryFlag} ${_activeTrip!.title}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 20,
                                                  fontWeight: FontWeight.w800,
                                                  color: Colors.white,
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                '${_activeTrip!.countryName} · Du ${_activeTrip!.startDate} au ${_activeTrip!.endDate}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.white.withValues(alpha: 0.88),
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Container(
                                          padding: const EdgeInsets.all(9),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(alpha: 0.22),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 20),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],

                  // NEWS : Dernier album créé en avant sur la HP
                  if (latestAlbum != null) ...[
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        const Text(
                          'À LA UNE · DERNIER ALBUM',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                            color: Color(0xFF64748B),
                          ),
                        ),
                        const Spacer(),
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () => setState(() {
                            _mediaMode = 0;
                            _currentIndex = 0; // Flux
                            _showPreHome = false;
                          }),
                          child: const Text(
                            'Voir le flux →',
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFFF97316)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Material(
                      color: Colors.white,
                      elevation: 3,
                      shadowColor: Colors.black.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(20),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          final node = _nodesById[latestAlbum.albumId];
                          if (node != null) _openPhotosForNode(node);
                        },
                        child: SizedBox(
                          height: 195,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (latestAlbum.coverUrl != null && latestAlbum.coverUrl!.isNotEmpty)
                                Image.network(
                                  latestAlbum.coverUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    decoration: const BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [Color(0xFFEA580C), Color(0xFFF97316), Color(0xFFFBBF24)],
                                      ),
                                    ),
                                  ),
                                )
                              else
                                Container(
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [Color(0xFFEA580C), Color(0xFFF97316), Color(0xFFFBBF24)],
                                    ),
                                  ),
                                ),
                              Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.black.withValues(alpha: 0.08),
                                      Colors.black.withValues(alpha: 0.78),
                                    ],
                                    stops: const [0.35, 1.0],
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 12,
                                left: 12,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF97316),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Text(
                                    '✨ NOUVEAUTÉ',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 10,
                                right: 10,
                                child: Material(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(20),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(20),
                                    onTap: () {
                                      final node = _nodesById[latestAlbum.albumId];
                                      if (node != null) _openShareDialogForAlbum(node);
                                    },
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.share_rounded, color: Colors.white, size: 15),
                                          SizedBox(width: 5),
                                          Text(
                                            'Partager',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 16,
                                right: 16,
                                bottom: 14,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            latestAlbum.title,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 20,
                                              fontWeight: FontWeight.w800,
                                              shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            [
                                              '${latestAlbum.mediaCount} souvenir${latestAlbum.mediaCount > 1 ? 's' : ''}',
                                              if (latestAlbum.createdByName?.isNotEmpty == true)
                                                'Par ${latestAlbum.createdByName}',
                                              if (latestAlbum.createdAt != null)
                                                NotificationService.formatRelativeTime(latestAlbum.createdAt!),
                                            ].join(' · '),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: Colors.white.withValues(alpha: 0.90),
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.24),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 18),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 18),
                  const Text(
                    'NOS ESPACES FAMILLE',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Grille 2x2 : Photos / Vidéos / Album du moment / Mes photos
                  Row(
                    children: [
                      Expanded(
                        child: _buildPreHomeGridCard(
                          icon: Icons.photo_camera_rounded,
                          badgeIcon: Icons.favorite_rounded,
                          color: const Color(0xFFF97316),
                          gradientColors: const [Color(0xFFF97316), Color(0xFFFBBF24)],
                          title: 'Photos',
                          subtitle: '${_photosOnly.length} photos',
                          onTap: () => setState(() {
                            _mediaMode = 0;
                            _currentIndex = 0;
                            _showPreHome = false;
                          }),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildPreHomeGridCard(
                          icon: Icons.videocam_rounded,
                          badgeIcon: Icons.play_arrow_rounded,
                          color: const Color(0xFF0EA5E9),
                          gradientColors: const [Color(0xFF0284C7), Color(0xFF22D3EE)],
                          title: 'Vidéos',
                          subtitle: '${_videosOnly.length} vidéos',
                          onTap: () => setState(() {
                            _mediaMode = 1;
                            _currentIndex = 0;
                            _showPreHome = false;
                          }),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _buildPreHomeGridCard(
                          icon: Icons.auto_stories_rounded,
                          badgeIcon: Icons.group_rounded,
                          color: const Color(0xFF10B981),
                          gradientColors: const [Color(0xFF059669), Color(0xFF34D399)],
                          title: 'Album du moment',
                          subtitle: _activeTrip != null
                              ? '${_activeTrip!.countryFlag} ${_activeTrip!.title} ($collabCount)'
                              : 'Créer un album partagé',
                          onTap: _openCollaborativeTripAlbum,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildPreHomeGridCard(
                          icon: Icons.people_rounded,
                          badgeIcon: Icons.photo_library_rounded,
                          color: const Color(0xFF8B5CF6),
                          gradientColors: const [Color(0xFF7C3AED), Color(0xFFA78BFA)],
                          title: 'Mes photos',
                          subtitle: '${_countPhotosByAdmins()} · Par personne',
                          onTap: _openPhotosByPersonScreen,
                        ),
                      ),
                    ],
                  ),

                  // SECTION PRÉPARATION DU PROCHAIN VOYAGE (Carnet de voyage)
                  const SizedBox(height: 18),
                  const Row(
                    children: [
                      Icon(Icons.luggage_rounded, size: 15, color: Color(0xFF0D9488)),
                      SizedBox(width: 5),
                      Text(
                        'CARNET · PROCHAIN VOYAGE',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                          color: Color(0xFF0F766E),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _buildPreHomeTripPlannerCard(),

                  // SECTION ADMIN BENJAMIN : Photos à ranger (étoilées hors Thématiques)
                  if (_isBenjaminAdmin) ...[
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        const Icon(Icons.star_rounded, size: 15, color: Color(0xFFF59E0B)),
                        const SizedBox(width: 5),
                        const Text(
                          'ADMIN · PHOTOS À RANGER',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                            color: Color(0xFFB45309),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Builder(
                      builder: (_) {
                        final toOrganize = _getPhotosToOrganize();
                        final previews = toOrganize
                            .where((p) => (p.thumbnailUrl ?? p.largePreviewUrl) != null)
                            .take(4)
                            .toList();
                        return Material(
                          color: Colors.white,
                          elevation: 2,
                          shadowColor: const Color(0xFFF59E0B).withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(18),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: _openPhotosToOrganizeScreen,
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: const Color(0xFFFDE68A)),
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [Color(0xFFFFFBEB), Color(0xFFFFFFFF)],
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          gradient: const LinearGradient(
                                            colors: [Color(0xFFD97706), Color(0xFFFBBF24)],
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                          ),
                                          borderRadius: BorderRadius.circular(13),
                                        ),
                                        child: const Icon(Icons.star_rounded, color: Colors.white, size: 24),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              'Photos à ranger',
                                              style: TextStyle(
                                                fontSize: 15.5,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFF1E293B),
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              toOrganize.isEmpty
                                                  ? 'Toutes vos photos étoilées sont rangées dans Thématiques !'
                                                  : '${toOrganize.length} photo${toOrganize.length > 1 ? 's' : ''} étoilée${toOrganize.length > 1 ? 's' : ''} hors Thématiques · Dupliquer en lot',
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                color: Color(0xFF92400E),
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFEF3C7),
                                          borderRadius: BorderRadius.circular(20),
                                          border: Border.all(color: const Color(0xFFFCD34D)),
                                        ),
                                        child: Text(
                                          '${toOrganize.length}',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFFB45309),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const Icon(Icons.chevron_right_rounded, color: Color(0xFFD97706), size: 22),
                                    ],
                                  ),
                                  if (previews.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    SizedBox(
                                      height: 54,
                                      child: Row(
                                        children: [
                                          for (int i = 0; i < previews.length; i++) ...[
                                            if (i > 0) const SizedBox(width: 6),
                                            Expanded(
                                              child: ClipRRect(
                                                borderRadius: BorderRadius.circular(9),
                                                child: Image.network(
                                                  previews[i].thumbnailUrl ?? previews[i].largePreviewUrl!,
                                                  fit: BoxFit.cover,
                                                  height: 54,
                                                  errorBuilder: (_, _, _) => Container(
                                                    color: const Color(0xFFFEF3C7),
                                                    child: const Icon(Icons.photo, size: 18, color: Color(0xFFD97706)),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openPhotosToOrganizeScreen() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StatefulBuilder(
          builder: (routeCtx, setRouteState) {
            final photos = _getPhotosToOrganize();
            return PhotoGridScreen(
              title: '★ Photos à ranger (${photos.length})',
              photos: photos,
              nodesById: _nodesById,
              gdriveUrl: _gdriveUrl,
              likesByPhotoId: _likesByPhotoId,
              ratingsByPhotoId: _ratingsByPhotoId,
              currentUserEmail: _auth.email,
              onToggleLike: (p) async {
                await _handleTogglePhotoLike(p);
                if (routeCtx.mounted) setRouteState(() {});
              },
              onUpdateRating: (p, rating, status) async {
                await _handleUpdatePhotoRating(p, rating, status);
                if (routeCtx.mounted) setRouteState(() {});
              },
              onAssignAlbum: (p, albumId) async {
                await _handleAssignAlbumToPhoto(p, albumId);
                if (routeCtx.mounted) setRouteState(() {});
              },
              onBulkAssignAlbum: (list, albumId) async {
                await _handleBulkAssignAlbumToPhotos(list, albumId);
                if (routeCtx.mounted) setRouteState(() {});
              },
              onDeletePhoto: (p) async {
                await _handleDeletePhoto(p);
                if (routeCtx.mounted) setRouteState(() {});
              },
              onBulkDeletePhotos: (list) async {
                await _handleBulkDeletePhotos(list);
                if (routeCtx.mounted) setRouteState(() {});
              },
              onSharePhoto: _openShareDialogForPhoto,
              getAssignedWondersForPhoto: _getAssignedWondersForPhoto,
              onAssignWonder: _promptAssignPhotoToWonder,
              onBulkAssignWonder: _promptBulkAssignPhotosToWonder,
              getEditForPhoto: (id) => _editsByPhotoId[id],
              onEditPhoto: _openPhotoEditor,
              onAssignFranceZone: _promptAssignPhotosToFranceZone,
              getFranceZoneIdsForPhoto: _getFranceZoneIdsForPhoto,
            );
          },
        ),
      ),
    );
  }

  Future<void> _promptDuplicateSinglePhotoToAlbum(BuildContext ctx, PhotoItem photo) async {
    final chosenAlbumId = await showDuplicateToAlbumPickerDialog(
      context: ctx,
      nodesById: _nodesById,
      title: 'Dupliquer vers un album',
    );
    if (chosenAlbumId != null) {
      await _handleAssignAlbumToPhoto(photo, chosenAlbumId);
    }
  }

  void _openPhotosByPersonScreen() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: const Color(0xFFFFFBF2),
          appBar: AppBar(
            backgroundColor: Colors.white,
            title: const Text(
              'Mes photos · Par personne',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
            ),
          ),
          body: _buildPhotosByPersonTab(videosOnly: false),
        ),
      ),
    );
  }

  Widget _buildPreHomeTripPlannerCard() {
    final activePlan = _tripPlans.isNotEmpty ? _tripPlans.first : null;
    final accent = activePlan != null
        ? Color(activePlan.accentColorHex)
        : const Color(0xFF0D9488);
    final countdown = activePlan?.countdownLabel();
    final yAllerCount = activePlan?.itemsForSection(TripSection.yAller).length ?? 0;
    final surPlaceCount = activePlan == null
        ? 0
        : activePlan.itemsForSection(TripSection.surPlace).length +
            activePlan.days.length;
    final retourCount = activePlan?.itemsForSection(TripSection.retour).length ?? 0;

    return Material(
      color: Colors.white,
      elevation: 2,
      shadowColor: accent.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _openTripPlannerScreen(),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFF99F6E4)),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFAF6EE), Color(0xFFF0FDFA)],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          accent,
                          Color.lerp(accent, const Color(0xFF38BDF8), 0.35) ?? accent,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      activePlan?.emoji ?? '✈️',
                      style: const TextStyle(fontSize: 22),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activePlan != null
                              ? activePlan.title
                              : 'Préparer le prochain voyage',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          activePlan != null
                              ? [
                                  if (activePlan.destination.isNotEmpty)
                                    activePlan.destination,
                                  if (activePlan.days.isNotEmpty)
                                    '${activePlan.days.length} jour${activePlan.days.length > 1 ? 's' : ''}',
                                  '${activePlan.items.length} élément${activePlan.items.length > 1 ? 's' : ''}',
                                ].join(' · ')
                              : 'Notes, liens, captures, Word/Excel/Google/PDF & planning',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF0F766E),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (countdown != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFCCFBF1),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFF5EEAD4)),
                      ),
                      child: Text(
                        countdown,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F766E),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 15,
                    color: Color(0xFF0F766E),
                  ),
                ],
              ),
              const SizedBox(height: 11),
              Row(
                children: [
                  Expanded(
                    child: _buildPreHomeTripSectionPill(
                      emoji: '✈️',
                      label: 'Y aller',
                      count: yAllerCount,
                      color: const Color(0xFF0284C7),
                      bgColor: const Color(0xFFE0F2FE),
                      onTap: () => _openTripPlannerScreen(
                        initialSection: TripSection.yAller,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _buildPreHomeTripSectionPill(
                      emoji: '🗺️',
                      label: 'Sur place',
                      count: surPlaceCount,
                      color: const Color(0xFF0D9488),
                      bgColor: const Color(0xFFCCFBF1),
                      onTap: () => _openTripPlannerScreen(
                        initialSection: TripSection.surPlace,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _buildPreHomeTripSectionPill(
                      emoji: '🏠',
                      label: 'Retour',
                      count: retourCount,
                      color: const Color(0xFFD97706),
                      bgColor: const Color(0xFFFEF3C7),
                      onTap: () => _openTripPlannerScreen(
                        initialSection: TripSection.retour,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreHomeTripSectionPill({
    required String emoji,
    required String label,
    required int count,
    required Color color,
    required Color bgColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 13)),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
            if (count > 0) ...[
              const SizedBox(width: 4),
              Text(
                '($count)',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: color.withValues(alpha: 0.85),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPreHomeGridCard({
    required IconData icon,
    required IconData badgeIcon,
    required Color color,
    required List<Color> gradientColors,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      elevation: 2,
      shadowColor: color.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: 0.22)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: gradientColors,
                          ),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(icon, color: Colors.white, size: 22),
                      ),
                      Positioned(
                        right: -4,
                        bottom: -4,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.12),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                          child: Icon(badgeIcon, size: 11, color: color),
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.10),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.arrow_forward_rounded, size: 15, color: color),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopScaffold() {
    final activeNavIndex = _currentIndex;
    final isVideos = _mediaMode == 1;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFFFFF),
        surfaceTintColor: Colors.transparent,
        toolbarHeight: 64,
        titleSpacing: 16,
        shape: const Border(bottom: BorderSide(color: Color(0xFFF1E6D2))),
        title: Row(
          children: [
            IconButton(
              tooltip: 'Retour à l\'accueil',
              icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFFF97316)),
              onPressed: () => setState(() => _showPreHome = true),
            ),
            const SizedBox(width: 4),
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFF97316), Color(0xFF0EA5E9)],
                  begin: Alignment.bottomLeft,
                  end: Alignment.topRight,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                isVideos ? Icons.videocam_rounded : Icons.photo_camera_rounded,
                color: Colors.white,
                size: 19,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isVideos ? "Films & Vidéos" : "Galerie Photos",
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, letterSpacing: -0.3),
                ),
                Text(
                  "${isVideos ? _videosOnly.length : _photosOnly.length} ${isVideos ? 'vidéos' : 'photos'}",
                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ],
        ),
        actions: [
          _buildNotificationBellButton(),
          _buildAuthHeaderChip(compact: false),
          IconButton(
            tooltip: "Ajouter un média Google Drive",
            icon: const Icon(Icons.add_photo_alternate_outlined, color: Color(0xFF059669), size: 22),
            onPressed: () => _showAddPhotoDialog(defaultIsVideo: isVideos),
          ),
          IconButton(
            tooltip: "Forcer la synchronisation (Supabase Cloud)",
            icon: _isSyncingCloud
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0EA5E9)),
                  )
                : const Icon(Icons.sync, color: Color(0xFF0EA5E9), size: 20),
            onPressed: () => _syncWithCloud(silent: false),
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: Row(
        children: [
          Container(
            width: 220,
            decoration: const BoxDecoration(
              color: Color(0xFFFFFFFF),
              border: Border(right: BorderSide(color: Color(0xFFF1E6D2))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text(
                    isVideos ? "NAVIGATION VIDÉOS" : "NAVIGATION PHOTOS",
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.1,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
                ),
                _buildDesktopNavItem(
                  index: 0,
                  activeIndex: activeNavIndex,
                  icon: Icons.dynamic_feed_outlined,
                  selectedIcon: Icons.dynamic_feed_rounded,
                  label: "Flux",
                ),
                _buildDesktopNavItem(
                  index: 1,
                  activeIndex: activeNavIndex,
                  icon: Icons.explore_outlined,
                  selectedIcon: Icons.explore_rounded,
                  label: "La carte",
                ),
                _buildDesktopNavItem(
                  index: 2,
                  activeIndex: activeNavIndex,
                  icon: Icons.backpack_outlined,
                  selectedIcon: Icons.backpack_rounded,
                  label: "Thématiques",
                  badge: "${_countPhotosInTree(yearsTree: false, videosOnly: isVideos)}",
                ),
                _buildDesktopNavItem(
                  index: 3,
                  activeIndex: activeNavIndex,
                  icon: Icons.event_note_outlined,
                  selectedIcon: Icons.event_note_rounded,
                  label: "Années",
                  badge: "${_countPhotosInTree(yearsTree: true, videosOnly: isVideos)}",
                ),
                const Spacer(),
                Container(
                  margin: const EdgeInsets.all(12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6EFE2).withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Color(0xFFF1E6D2)),
                  ),
                  child: Text(
                    "v$appVersionLabel • Build $appBuildNumber",
                    style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _currentIndex.clamp(0, 3),
              children: [
                _buildSearchTab(),
                _buildWorldMapTab(videosOnly: isVideos),
                _buildAlbumsTab(),
                _buildPhotoYearsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopNavItem({
    required int index,
    required int activeIndex,
    required IconData icon,
    required IconData selectedIcon,
    required String label,
    String? badge,
  }) {
    final isSelected = index == activeIndex;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _currentIndex = index),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFF97316).withValues(alpha: 0.14) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? const Color(0xFFF97316).withValues(alpha: 0.35) : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Icon(
                isSelected ? selectedIcon : icon,
                size: 19,
                color: isSelected ? const Color(0xFFF97316) : const Color(0xFF64748B),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    color: isSelected ? const Color(0xFFEA580C) : const Color(0xFF475569),
                  ),
                ),
              ),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: isSelected ? const Color(0xFFF97316).withValues(alpha: 0.18) : const Color(0xFFF6EFE2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    badge,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? const Color(0xFFEA580C) : const Color(0xFF64748B),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMobileScaffold() {
    final isVideos = _mediaMode == 1;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFFFFF),
        leading: IconButton(
          tooltip: 'Retour à l\'accueil',
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFFF97316)),
          onPressed: () => setState(() => _showPreHome = true),
        ),
        title: Text(
          isVideos ? "Films & Vidéos" : "Galerie Photos",
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        actions: [
          _buildNotificationBellButton(),
          _buildAuthHeaderChip(compact: true),
          IconButton(
            tooltip: "Ajouter un média Google Drive",
            icon: const Icon(Icons.add_photo_alternate_outlined, color: Color(0xFF059669)),
            onPressed: () => _showAddPhotoDialog(defaultIsVideo: isVideos),
          ),
          IconButton(
            tooltip: "Forcer la synchronisation (Supabase Cloud)",
            icon: _isSyncingCloud
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0EA5E9)),
                  )
                : const Icon(Icons.sync, color: Color(0xFF0EA5E9)),
            onPressed: () => _syncWithCloud(silent: false),
          ),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex.clamp(0, 3),
        children: [
          _buildSearchTab(),
          _buildWorldMapTab(videosOnly: isVideos),
          _buildAlbumsTab(),
          _buildPhotoYearsTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex.clamp(0, 3),
        onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
        backgroundColor: const Color(0xFFFFFFFF),
        indicatorColor: const Color(0xFFF97316).withValues(alpha: 0.2),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dynamic_feed_outlined),
            selectedIcon: Icon(Icons.dynamic_feed_rounded, color: Color(0xFFF97316)),
            label: "Flux",
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore_rounded, color: Color(0xFFF97316)),
            label: "La carte",
          ),
          NavigationDestination(
            icon: Icon(Icons.backpack_outlined),
            selectedIcon: Icon(Icons.backpack_rounded, color: Color(0xFFF97316)),
            label: "Thématiques",
          ),
          NavigationDestination(
            icon: Icon(Icons.event_note_outlined),
            selectedIcon: Icon(Icons.event_note_rounded, color: Color(0xFFF97316)),
            label: "Années",
          ),
        ],
      ),
    );
  }

  int _countPhotosInTree({required bool yearsTree, bool videosOnly = false}) {
    final targetAlbumIds = <String>{};
    for (final node in _nodesById.values) {
      if (node.id == _kYearsRootId) continue;
      if (_isInsideYearsTree(node.id) == yearsTree) {
        targetAlbumIds.add(node.id);
      }
    }
    int count = 0;
    final pool = videosOnly ? _videosOnly : _photosOnly;
    for (final p in pool) {
      if (p.albums.any((a) => targetAlbumIds.contains(a))) {
        count++;
      }
    }
    return count;
  }

  String? _getEffectiveCountryIsoForNode(String nodeId) {
    String? cur = nodeId;
    final visited = <String>{};
    while (cur != null && visited.add(cur)) {
      if (_albumCountryIsoById.containsKey(cur)) {
        return _albumCountryIsoById[cur];
      }
      cur = _nodesById[cur]?.parentId;
    }
    if (_isInsideYearsTree(nodeId)) {
      return 'FRA';
    }
    return null;
  }

  Future<void> _showAssignCountryToAlbumDialog(AlbumNode node) async {
    final searchCtrl = TextEditingController();
    String query = '';
    final sortedCountries = List<WorldCountryMeta>.from(kWorldCountries)
      ..sort((a, b) => a.nameFr.toLowerCase().compareTo(b.nameFr.toLowerCase()));
    final usedIsos = _computeVisitedCountryStats().map((c) => c.meta.iso3).toSet();
    final currentIso = _getEffectiveCountryIsoForNode(node.id);

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final normQ = normalizeCountryKey(query);
          final filtered = normQ.isEmpty
              ? sortedCountries
              : sortedCountries
                  .where((c) => normalizeCountryKey(c.nameFr).contains(normQ))
                  .toList();
          return AlertDialog(
            backgroundColor: const Color(0xFFFFFFFF),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFEBDDC6)),
            ),
            title: Row(
              children: [
                const Icon(Icons.public_rounded, color: Color(0xFF0EA5E9), size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Pays pour "${node.name}"',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 400,
              height: 400,
              child: Column(
                children: [
                  TextField(
                    controller: searchCtrl,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: 'Rechercher un pays...',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      filled: true,
                      fillColor: const Color(0xFFF6EFE2),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                      isDense: true,
                    ),
                    onChanged: (v) => setDialogState(() => query = v),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (_, idx) {
                        final c = filtered[idx];
                        final isSelected = c.iso3 == currentIso;
                        final isUsed = usedIsos.contains(c.iso3);
                        return ListTile(
                          dense: true,
                          selected: isSelected,
                          selectedTileColor: const Color(0xFF0EA5E9).withOpacity(0.18),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          leading: Text(c.flag, style: const TextStyle(fontSize: 22)),
                          title: Text(
                            c.nameFr,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                              color: const Color(0xFF1E293B),
                            ),
                          ),
                          subtitle: Text(
                            '${c.continent} · ${c.capital}',
                            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isUsed)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0EA5E9).withOpacity(0.16),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'Visité',
                                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF0369A1)),
                                  ),
                                ),
                              if (isSelected) ...[
                                const SizedBox(width: 6),
                                const Icon(Icons.check_circle, color: Color(0xFF0EA5E9), size: 18),
                              ],
                            ],
                          ),
                          onTap: () async {
                            Navigator.of(dialogCtx).pop();
                            setState(() {
                              _albumCountryIsoById[node.id] = c.iso3;
                            });
                            final ok = await CloudSyncService.createCustomAlbum(
                              id: '__country__${node.id}',
                              name: c.iso3,
                              parentId: _kCountryMetaParentId,
                              isFolder: false,
                            );
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: const Color(0xFFFFFFFF),
                                content: Text(
                                  ok
                                      ? '✔ "${node.name}" associé à ${c.flag} ${c.nameFr} sur la carte !'
                                      : '⚠ Associé localement à ${c.flag} ${c.nameFr}.',
                                  style: const TextStyle(color: Colors.white, fontSize: 12),
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(),
                child: const Text("Fermer", style: TextStyle(color: Color(0xFF64748B))),
              ),
            ],
          );
        },
      ),
    );
  }

  // --- LA CARTE: World Map Tab ---
  String? _extractDateHint(String name) {
    final mY = RegExp(r'\b(19\d{2}|20\d{2})\b').firstMatch(name);
    final mMY = RegExp(r'\b(\d{1,2}/20\d{2})\b').firstMatch(name);
    return mMY?.group(1) ?? mY?.group(1);
  }

  DateTime? _parseMediaDate(PhotoItem m) {
    if (m.captureDate.isNotEmpty) {
      final dt = DateTime.tryParse(m.captureDate);
      if (dt != null) return dt;
    }
    if (m.dateFolder.isNotEmpty) {
      final dt = DateTime.tryParse(m.dateFolder);
      if (dt != null) return dt;
    }
    return null;
  }

  String _fmtFrDate(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd/$mm/${d.year}';
  }

  List<String> _computeTravelDateRanges(Iterable<PhotoItem> media) {
    final Map<int, List<DateTime>> byYear = {};
    for (final m in media) {
      final dt = _parseMediaDate(m);
      if (dt != null && dt.year >= 1980 && dt.year <= 2035) {
        byYear.putIfAbsent(dt.year, () => []).add(dt);
      }
    }
    if (byYear.isEmpty) return const [];
    final years = byYear.keys.toList()..sort((a, b) => b.compareTo(a));
    final ranges = <String>[];
    for (final y in years.take(6)) {
      final list = byYear[y]!..sort();
      final first = list.first;
      final last = list.last;
      if (first.year == last.year && first.month == last.month && first.day == last.day) {
        ranges.add(_fmtFrDate(first));
      } else {
        ranges.add('Du ${_fmtFrDate(first)} au ${_fmtFrDate(last)}');
      }
    }
    return ranges;
  }

  List<CountryVisitStats> _computeVisitedCountryStats({
    bool videosOnly = false,
    String? filterYear,
  }) {
    final basePool = videosOnly ? _videosOnly : _photosOnly;
    final mediaPool = filterYear == null
        ? basePool
        : basePool.where((m) => m.year == filterYear).toList();
    final Map<String, Set<int>> photoIdsByIso = {};
    final Map<String, Set<int>> videoIdsByIso = {};
    final Map<String, CountryAlbumSummary> discoveryByIso = {};
    final Map<String, List<CountryAlbumSummary>> albumsByIso = {};
    final Map<String, List<CountrySlideshowPhoto>> slidesByIso = {};
    final Map<String, Set<int>> slideSeenIds = {};
    final Map<String, Set<String>> addedAlbumIdsByIso = {};

    void ensureIso(String iso) {
      photoIdsByIso.putIfAbsent(iso, () => <int>{});
      videoIdsByIso.putIfAbsent(iso, () => <int>{});
      albumsByIso.putIfAbsent(iso, () => <CountryAlbumSummary>[]);
      slidesByIso.putIfAbsent(iso, () => <CountrySlideshowPhoto>[]);
      slideSeenIds.putIfAbsent(iso, () => <int>{});
      addedAlbumIdsByIso.putIfAbsent(iso, () => <String>{});
    }

    ({String? range, int latestTs, String? coverThumb}) computeAlbumStats(
      String albumId,
      Iterable<PhotoItem> items,
      String iso,
    ) {
      int latestTs = 0;
      DateTime? minDt;
      DateTime? maxDt;
      String? coverThumb;
      final customCoverId = _albumCoverPhotoIdById[albumId];
      for (final m in items) {
        if (customCoverId != null && m.id == customCoverId && m.thumbnailUrl != null) {
          coverThumb = m.thumbnailUrl;
        } else if (coverThumb == null && m.thumbnailUrl != null) {
          coverThumb = m.thumbnailUrl;
        }
        final dt = _parseMediaDate(m);
        if (dt != null && dt.year >= 1980 && dt.year <= 2035) {
          final ms = dt.millisecondsSinceEpoch;
          if (ms > latestTs) latestTs = ms;
          if (minDt == null || dt.isBefore(minDt)) minDt = dt;
          if (maxDt == null || dt.isAfter(maxDt)) maxDt = dt;
        }
      }
      String? range;
      if (iso != 'FRA' && minDt != null && maxDt != null) {
        range = (minDt.year == maxDt.year && minDt.month == maxDt.month && minDt.day == maxDt.day)
            ? _fmtFrDate(minDt)
            : 'Du ${_fmtFrDate(minDt)} au ${_fmtFrDate(maxDt)}';
      }
      return (range: range, latestTs: latestTs, coverThumb: coverThumb);
    }

    // 1. Scan all direct children of "02 - Pays" (_kPaysFolderId) -> populates slideshowPhotos + separate discoveryAlbum!
    final paysChildren = _childrenByParent[_kPaysFolderId] ?? const <AlbumNode>[];
    for (final child in paysChildren) {
      final meta = matchCountryMeta(child.name);
      if (meta == null) continue;
      ensureIso(meta.iso3);

      final descendantIds = _getAllDescendantAlbumIds(child.id);
      int pDisc = 0;
      int vDisc = 0;
      for (final m in mediaPool) {
        if (m.albums.any((a) => descendantIds.contains(a))) {
          if (m.isVideo) {
            vDisc++;
            videoIdsByIso[meta.iso3]!.add(m.id);
          } else {
            pDisc++;
            photoIdsByIso[meta.iso3]!.add(m.id);
            if ((m.largePreviewUrl ?? m.thumbnailUrl) != null &&
                slideSeenIds[meta.iso3]!.add(m.id) &&
                slidesByIso[meta.iso3]!.length < 30) {
              slidesByIso[meta.iso3]!.add(
                CountrySlideshowPhoto(
                  id: m.id,
                  filename: m.filename,
                  thumbnailUrl: m.thumbnailUrl,
                  largePreviewUrl: m.largePreviewUrl,
                  captureDate: m.captureDate,
                ),
              );
            }
          }
        }
      }
      if (!videosOnly && pDisc > 0) {
        discoveryByIso[meta.iso3] = CountryAlbumSummary(
          albumId: child.id,
          name: child.name,
          sourceLabel: 'Pays',
          photoCount: pDisc,
          videoCount: vDisc,
          isFolder: child.isFolder,
        );
      }
    }

    // 2. Scan all Années albums (default FRA, or overridden via _albumCountryIsoById)
    //    plus any Thématiques album (outside 02 - Pays) with an explicit _albumCountryIsoById override
    final Map<String, List<PhotoItem>> photosByAlbumId = {};
    for (final m in mediaPool) {
      for (final aId in m.albums) {
        photosByAlbumId.putIfAbsent(aId, () => []).add(m);
      }
    }

    for (final node in _nodesById.values) {
      if (node.id == _kYearsRootId || node.id == _kPaysFolderId || node.parentId == _kPaysFolderId) continue;
      final inYears = _isInsideYearsTree(node.id);
      final hasExplicit = _albumCountryIsoById.containsKey(node.id);
      if (!inYears && !hasExplicit) continue;
      final directMedia = photosByAlbumId[node.id] ?? const <PhotoItem>[];
      if (node.isFolder && directMedia.isEmpty && !hasExplicit) continue;

      final iso = _getEffectiveCountryIsoForNode(node.id);
      if (iso == null || !kCountriesByIso.containsKey(iso)) continue;
      ensureIso(iso);

      final targetIds = node.isFolder ? _getAllDescendantAlbumIds(node.id) : {node.id};
      final Set<int> seenInAlb = {};
      final List<PhotoItem> albItems = [];
      int pCount = 0;
      int vCount = 0;
      for (final aId in targetIds) {
        for (final m in (photosByAlbumId[aId] ?? const <PhotoItem>[])) {
          if (!seenInAlb.add(m.id)) continue;
          albItems.add(m);
          if (m.isVideo) {
            vCount++;
            videoIdsByIso[iso]!.add(m.id);
          } else {
            pCount++;
            photoIdsByIso[iso]!.add(m.id);
          }
        }
      }
      if ((pCount > 0 || vCount > 0) && addedAlbumIdsByIso[iso]!.add(node.id)) {
        final metaStats = computeAlbumStats(node.id, albItems, iso);
        final yearHint = _extractDateHint(node.name);
        final fallbackYearTs = int.tryParse((yearHint ?? '').replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
        final sortTs = metaStats.latestTs > 0
            ? metaStats.latestTs
            : (fallbackYearTs > 1900 ? DateTime(fallbackYearTs).millisecondsSinceEpoch : 0);

        albumsByIso[iso]!.add(
          CountryAlbumSummary(
            albumId: node.id,
            name: node.name,
            dateHint: yearHint,
            dateRange: metaStats.range,
            coverThumbUrl: metaStats.coverThumb,
            sortTimestamp: sortTs,
            sourceLabel: inYears ? 'Années' : 'Thématiques',
            photoCount: pCount,
            videoCount: vCount,
            isFolder: node.isFolder,
          ),
        );
      }
    }

    // 3. Also include photo/video `country` metadata without double counting
    for (final m in mediaPool) {
      final rawCountry = m.country?.trim();
      if (rawCountry == null || rawCountry.isEmpty) continue;
      final meta = matchCountryMeta(rawCountry);
      if (meta == null) continue;
      ensureIso(meta.iso3);
      if (m.isVideo) {
        videoIdsByIso[meta.iso3]!.add(m.id);
      } else {
        photoIdsByIso[meta.iso3]!.add(m.id);
        if (slidesByIso[meta.iso3]!.length < 15 &&
            (m.largePreviewUrl ?? m.thumbnailUrl) != null &&
            slideSeenIds[meta.iso3]!.add(m.id)) {
          slidesByIso[meta.iso3]!.add(
            CountrySlideshowPhoto(
              id: m.id,
              filename: m.filename,
              thumbnailUrl: m.thumbnailUrl,
              largePreviewUrl: m.largePreviewUrl,
              captureDate: m.captureDate,
            ),
          );
        }
      }
    }

    final result = <CountryVisitStats>[];
    for (final iso in photoIdsByIso.keys) {
      final meta = kCountriesByIso[iso];
      if (meta == null) continue;
      final pSet = photoIdsByIso[iso]!;
      final vSet = videoIdsByIso[iso]!;
      if (videosOnly && vSet.isEmpty) continue;
      if (!videosOnly && pSet.isEmpty) continue;
      final albums = albumsByIso[iso]!
        ..sort((a, b) => b.sortTimestamp.compareTo(a.sortTimestamp));

      result.add(
        CountryVisitStats(
          meta: meta,
          photoCount: videosOnly ? 0 : pSet.length,
          videoCount: videosOnly ? vSet.length : 0,
          discoveryAlbum: discoveryByIso[iso],
          albums: albums,
          slideshowPhotos: slidesByIso[iso] ?? const [],
        ),
      );
    }

    result.sort((a, b) => b.totalMedia.compareTo(a.totalMedia));
    return result;
  }

  Widget _buildWorldMapTab({bool videosOnly = false}) {
    final visited = _computeVisitedCountryStats(
      videosOnly: videosOnly,
      filterYear: _mapFilterYear,
    );
    final totalP = visited.fold<int>(0, (acc, c) => acc + c.photoCount);
    final totalV = visited.fold<int>(0, (acc, c) => acc + c.videoCount);
    final basePool = videosOnly ? _videosOnly : _photosOnly;
    final availableYears = basePool
        .map((m) => m.year)
        .where((y) => y.isNotEmpty && y != 'unknown_date' && int.tryParse(y) != null)
        .toSet()
        .toList()
      ..sort();
    final filteredPool = _mapFilterYear == null
        ? basePool
        : basePool.where((m) => m.year == _mapFilterYear).toList();
    final geoPhotos = filteredPool
        .where((m) => m.latitude != null && m.longitude != null)
        .map(
          (m) => MapGeoPhoto(
            id: m.id,
            latitude: m.latitude!,
            longitude: m.longitude!,
            country: m.country,
            city: m.city,
            captureDate: m.captureDate,
            thumbnailUrl: m.thumbnailUrl,
          ),
        )
        .toList(growable: false);
    final wonderAlbums = _nodesById.values
        .where((n) => n.totalCount > 0)
        .map((n) => WonderAlbumOption(id: n.id, name: n.name, count: n.totalCount))
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    String buildFolderPath(AlbumNode node) {
      final parts = <String>[];
      var parentId = node.parentId;
      int guard = 0;
      while (parentId != null && guard < 6) {
        final parent = _nodesById[parentId];
        if (parent == null) break;
        parts.add(parent.name);
        parentId = parent.parentId;
        guard++;
      }
      return parts.reversed.join(' › ');
    }

    bool isFrenchNode(AlbumNode node) {
      final effIso = _getEffectiveCountryIsoForNode(node.id);
      if (effIso == 'FRA') return true;
      AlbumNode? cur = node;
      int guard = 0;
      while (cur != null && guard < 8) {
        if (matchCountryMeta(cur.name)?.iso3 == 'FRA') return true;
        cur = cur.parentId != null ? _nodesById[cur.parentId] : null;
        guard++;
      }
      return false;
    }

    final franceFolders = _nodesById.values
        .where((n) => n.id != _kYearsRootId && n.id != _kPaysFolderId)
        .where((n) => n.totalCount > 0 || n.totalVideoCount > 0)
        .map(
          (n) => FranceFolderOption(
            id: n.id,
            name: n.name,
            pathLabel: buildFolderPath(n),
            isFrench: isFrenchNode(n),
            isFolder: n.isFolder,
            photoCount: (n.totalCount - n.totalVideoCount).clamp(0, n.totalCount),
            videoCount: n.totalVideoCount,
          ),
        )
        .toList()
      ..sort((a, b) {
        if (a.isFrench != b.isFrench) return a.isFrench ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    final franceGeoPool = _allPhotos
        .where(
          (m) =>
              m.latitude != null &&
              m.longitude != null &&
              m.latitude! >= 41.0 &&
              m.latitude! <= 51.5 &&
              m.longitude! >= -5.5 &&
              m.longitude! <= 10.0,
        )
        .toList(growable: false);

    Set<String> expandAlbumIds(List<String> albumIds) {
      return albumIds
          .expand((id) {
            final node = _nodesById[id];
            return node != null && node.isFolder ? _getAllDescendantAlbumIds(id) : {id};
          })
          .toSet();
    }

    return WorldMapTab(
      visitedCountries: visited,
      geoPhotos: geoPhotos,
      availableYears: availableYears,
      selectedYear: _mapFilterYear,
      onYearChanged: (y) => setState(() => _mapFilterYear = y),
      wonderAlbums: wonderAlbums,
      wonderStates: _wonderStates,
      onFetchWonderPhotos: (albumIds, assignedPhotoIds, wonder) {
        final expandedIds = albumIds
            .expand((id) {
              final node = _nodesById[id];
              return node != null && node.isFolder ? _getAllDescendantAlbumIds(id) : {id};
            })
            .toSet();
        final matched = <WonderPhotoPreview>[];
        final seenIds = <int>{};

        if (assignedPhotoIds.isNotEmpty) {
          final allById = {for (final m in _allPhotos) m.id: m};
          for (final pid in assignedPhotoIds) {
            final m = allById[pid];
            if (m != null && seenIds.add(m.id)) {
              matched.add(
                WonderPhotoPreview(
                  id: m.id,
                  filename: m.filename,
                  thumbnailUrl: m.thumbnailUrl,
                  largePreviewUrl: m.largePreviewUrl,
                  captureDate: m.captureDate,
                ),
              );
            }
          }
        }

        for (final m in basePool) {
          if (seenIds.contains(m.id)) continue;
          final inAlbum = expandedIds.isNotEmpty && m.albums.any((a) => expandedIds.contains(a));
          final nearGps = m.latitude != null &&
              m.longitude != null &&
              haversineKm(m.latitude!, m.longitude!, wonder.lat, wonder.lon) <= 25.0;
          if (inAlbum || nearGps) {
            seenIds.add(m.id);
            matched.add(
              WonderPhotoPreview(
                id: m.id,
                filename: m.filename,
                thumbnailUrl: m.thumbnailUrl,
                largePreviewUrl: m.largePreviewUrl,
                captureDate: m.captureDate,
              ),
            );
            if (matched.length >= 25) break;
          }
        }
        return matched;
      },
      totalPhotos: totalP,
      totalVideos: totalV,
      isVideoMode: videosOnly,
      onAddCountryFolder: () => _showCreateAlbumDialog(defaultParentId: _kPaysFolderId),
      onDeleteCountry: _confirmDeleteCountryFromMap,
      onWonderStatesChanged: _loadWonderStates,
      franceFolders: franceFolders,
      onResolveFranceZoneCounts: (albumIds, zone) {
        final expanded = expandAlbumIds(albumIds);
        final directPhotoIds = <int>{...(_francePhotoAssignments[zone.id] ?? const <int>[])};
        final seenIds = <int>{};
        int pCount = 0;
        int vCount = 0;
        int gpsCount = 0;

        if (expanded.isNotEmpty || directPhotoIds.isNotEmpty) {
          for (final m in _allPhotos) {
            final matchesAlbum = expanded.isNotEmpty && m.albums.any((a) => expanded.contains(a));
            final matchesPhoto = directPhotoIds.contains(m.id);
            if ((matchesAlbum || matchesPhoto) && seenIds.add(m.id)) {
              if (m.isVideo) {
                vCount++;
              } else {
                pCount++;
              }
            }
          }
        }

        for (final m in franceGeoPool) {
          if (zone.containsPoint(m.latitude!, m.longitude!)) {
            gpsCount++;
            if (seenIds.add(m.id)) {
              if (m.isVideo) {
                vCount++;
              } else {
                pCount++;
              }
            }
          }
        }

        return FranceZoneMediaCounts(
          photoCount: pCount,
          videoCount: vCount,
          gpsCount: gpsCount,
        );
      },
      onOpenFranceZoneMedia: (title, albumIds, zone) {
        final expanded = expandAlbumIds(albumIds);
        final directPhotoIds = <int>{...(_francePhotoAssignments[zone.id] ?? const <int>[])};
        final seenIds = <int>{};
        final zoneMedia = <PhotoItem>[];

        if (expanded.isNotEmpty || directPhotoIds.isNotEmpty) {
          for (final m in _allPhotos) {
            final matchesAlbum = expanded.isNotEmpty && m.albums.any((a) => expanded.contains(a));
            final matchesPhoto = directPhotoIds.contains(m.id);
            if ((matchesAlbum || matchesPhoto) && seenIds.add(m.id)) {
              zoneMedia.add(m);
            }
          }
        }
        for (final m in franceGeoPool) {
          if (zone.containsPoint(m.latitude!, m.longitude!) && seenIds.add(m.id)) {
            zoneMedia.add(m);
          }
        }

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PhotoGridScreen(
              title: title,
              photos: zoneMedia,
              nodesById: _nodesById,
              gdriveUrl: _gdriveUrl,
              likesByPhotoId: _likesByPhotoId,
              ratingsByPhotoId: _ratingsByPhotoId,
              currentUserEmail: _auth.email,
              onToggleLike: _handleTogglePhotoLike,
              onUpdateRating: _handleUpdatePhotoRating,
              onAssignAlbum: _handleAssignAlbumToPhoto,
              onDeletePhoto: _handleDeletePhoto,
              onBulkAssignAlbum: _handleBulkAssignAlbumToPhotos,
              onBulkDeletePhotos: _handleBulkDeletePhotos,
              onSharePhoto: _openShareDialogForPhoto,
              getAssignedWondersForPhoto: _getAssignedWondersForPhoto,
              onAssignWonder: _promptAssignPhotoToWonder,
              onBulkAssignWonder: _promptBulkAssignPhotosToWonder,
              getEditForPhoto: (id) => _editsByPhotoId[id],
              onEditPhoto: _openPhotoEditor,
            ),
          ),
        );
      },
      onOpenFranceFolder: (albumId) {
        final node = _nodesById[albumId];
        if (node == null) return;
        final targetIds = node.isFolder ? _getAllDescendantAlbumIds(node.id) : {node.id};
        final folderMedia = _allPhotos.where((p) => p.albums.any((a) => targetIds.contains(a))).toList();
        final cover = _getCoverPhotoForNode(node, isVideoMode: false) ?? _getCoverPhotoForNode(node, isVideoMode: true);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PhotoGridScreen(
              title: node.name,
              albumId: node.id,
              photos: folderMedia,
              nodesById: _nodesById,
              gdriveUrl: _gdriveUrl,
              coverImageUrl: cover?.largePreviewUrl ?? cover?.thumbnailUrl,
              heroBadges: _buildHeroBadgesForNode(node),
              initialOrderConfig: _albumOrderById[node.id],
              onSaveAlbumOrder: (cfg) => _handleSaveAlbumOrder(node.id, cfg),
              likesByPhotoId: _likesByPhotoId,
              ratingsByPhotoId: _ratingsByPhotoId,
              currentUserEmail: _auth.email,
              onToggleLike: _handleTogglePhotoLike,
              onUpdateRating: _handleUpdatePhotoRating,
              onAssignAlbum: _handleAssignAlbumToPhoto,
              onDeletePhoto: _handleDeletePhoto,
              onBulkAssignAlbum: _handleBulkAssignAlbumToPhotos,
              onBulkDeletePhotos: _handleBulkDeletePhotos,
              onSetAlbumCover: (photo) => _handleSetAlbumCover(photo, preferredAlbumId: node.id),
              onUploadToAlbum: ({onProgress, onItemUploaded}) => _pickAndUploadFilesToAlbum(
                node,
                onProgress: onProgress,
                onItemUploaded: onItemUploaded,
              ),
              onShareAlbum: () => _openShareDialogForAlbum(node),
              onSharePhoto: _openShareDialogForPhoto,
              getAssignedWondersForPhoto: _getAssignedWondersForPhoto,
              onAssignWonder: _promptAssignPhotoToWonder,
              onBulkAssignWonder: _promptBulkAssignPhotosToWonder,
              getEditForPhoto: (id) => _editsByPhotoId[id],
              onEditPhoto: _openPhotoEditor,
              onNavigateToFolder: _navigateToFolderInTree,
              onAssignFranceZone: _promptAssignPhotosToFranceZone,
              getFranceZoneIdsForPhoto: _getFranceZoneIdsForPhoto,
            ),
          ),
        );
      },
      onOpenAlbum: (albumId) {
        final node = _nodesById[albumId];
        if (node != null) {
          _openPhotosForNode(node);
        }
      },
      onOpenCountryMedia: (stats) {
        final matchingAlbumIds = <String>{
          if (stats.discoveryAlbum != null) stats.discoveryAlbum!.albumId,
          ...stats.albums.map((a) => a.albumId),
        }.expand((id) {
          final n = _nodesById[id];
          return n != null && n.isFolder ? _getAllDescendantAlbumIds(id) : {id};
        }).toSet();

        final countryMedia = basePool.where((m) {
          if (m.albums.any((a) => matchingAlbumIds.contains(a))) return true;
          final rawCountry = m.country?.trim();
          if (rawCountry != null && rawCountry.isNotEmpty) {
            return matchCountryMeta(rawCountry)?.iso3 == stats.meta.iso3;
          }
          return false;
        }).toList();

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PhotoGridScreen(
              title: '${stats.meta.flag} ${stats.meta.nameFr}',
              photos: countryMedia,
              nodesById: _nodesById,
              gdriveUrl: _gdriveUrl,
              likesByPhotoId: _likesByPhotoId,
              ratingsByPhotoId: _ratingsByPhotoId,
              currentUserEmail: _auth.email,
              onToggleLike: _handleTogglePhotoLike,
              onUpdateRating: _handleUpdatePhotoRating,
              onAssignAlbum: _handleAssignAlbumToPhoto,
              onDeletePhoto: _handleDeletePhoto,
              onBulkAssignAlbum: _handleBulkAssignAlbumToPhotos,
              onBulkDeletePhotos: _handleBulkDeletePhotos,
              getAssignedWondersForPhoto: _getAssignedWondersForPhoto,
              onAssignWonder: _promptAssignPhotoToWonder,
              onBulkAssignWonder: _promptBulkAssignPhotosToWonder,
              getEditForPhoto: (id) => _editsByPhotoId[id],
              onEditPhoto: _openPhotoEditor,
            ),
          ),
        );
      },
    );
  }

  // --- GALERIE: Direct Photo Grid Tab ---
  Widget _buildGalleryTab(List<PhotoItem> photos, {required bool isVideo}) {
    final header = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: Color(0xFFFFFFFF),
        border: Border(bottom: BorderSide(color: Color(0xFFF1E6D2))),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF97316).withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              isVideo ? Icons.movie_outlined : Icons.photo_library_outlined,
              size: 20,
              color: const Color(0xFF0EA5E9),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isVideo ? "Toutes les vidéos" : "Derniers ajouts (Maroc 10/2026)",
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  "${photos.length} ${isVideo ? 'vidéos' : 'photos'} • Google Drive HD & Cloud Familial",
                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF4ADE80),
              backgroundColor: const Color(0xFFF6EFE2),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => _showAddPhotoDialog(defaultIsVideo: isVideo),
            icon: const Icon(Icons.add_photo_alternate_outlined, size: 16),
            label: const Text("Ajouter", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    return PhotoGridBody(
      photos: photos,
      nodesById: _nodesById,
      gdriveUrl: _gdriveUrl,
      header: header,
      likesByPhotoId: _likesByPhotoId,
      currentUserEmail: _auth.email,
      onToggleLike: _handleTogglePhotoLike,
      onAssignAlbum: _handleAssignAlbumToPhoto,
      onDeletePhoto: _handleDeletePhoto,
      onBulkAssignAlbum: _handleBulkAssignAlbumToPhotos,
      onBulkDeletePhotos: _handleBulkDeletePhotos,
      getAssignedWondersForPhoto: _getAssignedWondersForPhoto,
      onAssignWonder: _promptAssignPhotoToWonder,
      onBulkAssignWonder: _promptBulkAssignPhotosToWonder,
      getEditForPhoto: (id) => _editsByPhotoId[id],
      onEditPhoto: _openPhotoEditor,
    );
  }

  // --- PHOTOS / VIDEOS: Lightroom Thematics Tab ---
  Widget _buildAlbumsTab() {
    return _buildTreeExplorer(
      rootParentId: null,
      rootTitle: "Thématiques",
      history: _navHistory,
      searchQuery: _albumSearch,
      searchController: _albumSearchController,
      onSearchChanged: (val) => setState(() => _albumSearch = val),
      isYearsTab: false,
    );
  }

  // --- PHOTOS: Years Tab (Arborescence de 00 - Années + 2026) ---
  Widget _buildPhotoYearsTab() {
    return _buildTreeExplorer(
      rootParentId: _kYearsRootId,
      rootTitle: "Années",
      history: _yearsNavHistory,
      searchQuery: _yearsSearch,
      searchController: _yearsSearchController,
      onSearchChanged: (val) => setState(() => _yearsSearch = val),
      isYearsTab: true,
    );
  }

  Widget _buildTreeExplorer({
    required String? rootParentId,
    required String rootTitle,
    required List<AlbumNode> history,
    required String searchQuery,
    required TextEditingController searchController,
    required ValueChanged<String> onSearchChanged,
    required bool isYearsTab,
  }) {
    final isVideoMode = _mediaMode == 1;
    final currentParentId = history.isEmpty ? rootParentId : history.last.id;
    final currentChildren = _childrenByParent[currentParentId] ?? [];

    final baseFiltered = searchQuery.isEmpty
        ? currentChildren
        : _nodesById.values.where((a) {
            if (a.id == _kYearsRootId) return false;
            final inYears = _isInsideYearsTree(a.id);
            if (isYearsTab != inYears) return false;
            return a.name.toLowerCase().contains(searchQuery.toLowerCase());
          }).toList();

    final filtered = isVideoMode
        ? baseFiltered.where((n) => n.totalVideoCount > 0).toList()
        : baseFiltered.where((n) => !(n.totalCount == 0 && n.totalVideoCount > 0)).toList();

    return Column(
      children: [
        // Breadcrumb bar + Nouveau dossier/album
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          color: const Color(0xFFFFFFFF),
          child: Row(
            children: [
              if (history.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.arrow_back, size: 20, color: Color(0xFF0EA5E9)),
                  onPressed: () => setState(() => history.removeLast()),
                  tooltip: "Retour au dossier parent",
                ),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () => setState(() => history.clear()),
                        child: Text(
                          rootTitle,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: history.isEmpty ? FontWeight.bold : FontWeight.normal,
                            color: history.isEmpty ? const Color(0xFF0EA5E9) : Color(0xFF64748B),
                          ),
                        ),
                      ),
                      for (int i = 0; i < history.length; i++) ...[
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4),
                          child: Icon(Icons.chevron_right, size: 16, color: Color(0xFF94A3B8)),
                        ),
                        InkWell(
                          onTap: () => setState(() {
                            while (history.length > i + 1) {
                              history.removeLast();
                            }
                          }),
                          child: Text(
                            history[i].name,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: i == history.length - 1 ? FontWeight.bold : FontWeight.normal,
                              color: i == history.length - 1 ? const Color(0xFF0EA5E9) : Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF97316),
                  foregroundColor: Colors.white,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () => _showCreateAlbumDialog(defaultParentId: currentParentId),
                icon: const Icon(Icons.create_new_folder_outlined, size: 16),
                label: const Text("Nouveau dossier / album", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),

        // Search in folders/albums
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: TextField(
            controller: searchController,
            decoration: InputDecoration(
              hintText: searchQuery.isEmpty && history.isNotEmpty
                  ? "Filtrer dans ${history.last.name}..."
                  : (isYearsTab ? "Rechercher une année, un mois ou événement..." : "Rechercher une thématique..."),
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        searchController.clear();
                        onSearchChanged('');
                      },
                    )
                  : null,
              filled: true,
              fillColor: const Color(0xFFF6EFE2),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
            ),
            onChanged: onSearchChanged,
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              "💡 Astuce : maintenez appuyé sur un dossier/album (ou cliquez sur ⋮) pour le déplacer, le renommer ou le supprimer.",
              style: TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
            ),
          ),
        ),

        // List
        Expanded(
          child: filtered.isEmpty
              ? const Center(
                  child: Text("Aucun dossier ou album trouvé", style: TextStyle(color: Color(0xFF94A3B8))),
                )
              : ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (context, idx) {
                    final node = filtered[idx];
                    final children = (_childrenByParent[node.id] ?? []).where((c) => !isVideoMode || c.totalVideoCount > 0).toList();
                    final hasChildren = children.isNotEmpty;
                    final displayTotal = isVideoMode ? node.totalVideoCount : node.totalCount;
                    final displayDirect = isVideoMode ? node.directVideoCount : node.directCount;
                    final unitLabel = isVideoMode ? 'vidéos' : 'photos';
                    final coverPhoto = _getCoverPhotoForNode(node, isVideoMode: isVideoMode);
                    final coverThumb = coverPhoto?.thumbnailUrl;
                    final assignedIso = _albumCountryIsoById[node.id];
                    final assignedCountry = (assignedIso != null && assignedIso.isNotEmpty)
                        ? kWorldCountries.cast<WorldCountryMeta?>().firstWhere(
                              (c) => c!.iso3 == assignedIso,
                              orElse: () => null,
                            )
                        : null;
                    final assignedWonder = kWorldWonders.cast<WorldWonder?>().firstWhere(
                          (w) => _wonderStates[w!.id]?.assignedAlbumId == node.id,
                          orElse: () => null,
                        );
                    final subtitleText =
                        "${node.isFolder ? '${children.length} sous-dossiers/albums • $displayTotal $unitLabel' : '$displayDirect $unitLabel'}"
                        "${node.createdByName != null && node.createdByName!.isNotEmpty ? ' • par ${node.createdByName}' : ''}";

                    return ListTile(
                      leading: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF6EFE2),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFEBDDC6)),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: coverThumb != null
                                ? Image.network(coverThumb, fit: BoxFit.cover, cacheWidth: 120)
                                : Icon(
                                    node.isFolder
                                        ? (isYearsTab && history.isEmpty ? Icons.calendar_month_outlined : Icons.folder_outlined)
                                        : (isVideoMode ? Icons.movie_outlined : Icons.photo_library_outlined),
                                    color: node.isFolder ? const Color(0xFFFBBF24) : const Color(0xFF0EA5E9),
                                    size: 24,
                                  ),
                          ),
                          if (node.isFolder && coverThumb != null)
                            Positioned(
                              right: -3,
                              bottom: -3,
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: const Color(0xFFEBDDC6)),
                                ),
                                child: const Icon(Icons.folder_rounded, size: 11, color: Color(0xFFF59E0B)),
                              ),
                            ),
                        ],
                      ),
                      title: Text(
                        node.name,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: node.isFolder ? FontWeight.bold : FontWeight.w500,
                        ),
                      ),
                      subtitle: (assignedCountry == null && assignedWonder == null)
                          ? Text(
                              subtitleText,
                              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  subtitleText,
                                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                ),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    if (assignedCountry != null)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF0EA5E9).withOpacity(0.10),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: const Color(0xFF0EA5E9).withOpacity(0.30)),
                                        ),
                                        child: Text(
                                          '${assignedCountry.flag} ${assignedCountry.nameFr}',
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF0369A1),
                                          ),
                                        ),
                                      ),
                                    if (assignedWonder != null)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFD97706).withOpacity(0.12),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: const Color(0xFFD97706).withOpacity(0.32)),
                                        ),
                                        child: Text(
                                          '${assignedWonder.category == WonderCategory.nature ? '🌿' : '🏛️'} ${assignedWonder.name}',
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFFB45309),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: Icon(
                              Icons.share_rounded,
                              size: 18,
                              color: (_shareState.getShareForAlbum(node.id)?.hasRecipients ?? false)
                                  ? const Color(0xFF7C3AED)
                                  : const Color(0xFF64748B),
                            ),
                            tooltip: "Partager cet album",
                            onPressed: () => _openShareDialogForAlbum(node),
                          ),
                          if (node.isFolder && displayTotal > 0)
                            IconButton(
                              icon: const Icon(Icons.grid_view, size: 18, color: Color(0xFF64748B)),
                              tooltip: "Voir tous les médias du dossier",
                              onPressed: () => _openPhotosForNode(node),
                            ),
                          IconButton(
                            icon: const Icon(Icons.more_vert, size: 18, color: Color(0xFF64748B)),
                            tooltip: "Actions (Partager, Déplacer, Renommer, Supprimer)",
                            onPressed: () => _showNodeActionsSheet(node),
                          ),
                          if (hasChildren)
                            const Icon(Icons.chevron_right, size: 20, color: Color(0xFF94A3B8)),
                        ],
                      ),
                      onLongPress: () => _showNodeActionsSheet(node),
                      onTap: () {
                        if (hasChildren || node.isFolder) {
                          setState(() {
                            history.add(node);
                            searchController.clear();
                            onSearchChanged('');
                          });
                        } else {
                          _openPhotosForNode(node);
                        }
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }

  Set<String> _getAllDescendantAlbumIds(String nodeId) {
    final ids = <String>{nodeId};
    final children = _childrenByParent[nodeId] ?? [];
    for (final child in children) {
      ids.addAll(_getAllDescendantAlbumIds(child.id));
    }
    return ids;
  }

  PhotoItem? _getCoverPhotoForNode(AlbumNode node, {bool isVideoMode = false}) {
    final customId = _albumCoverPhotoIdById[node.id];
    if (customId != null) {
      for (final p in _allPhotos) {
        if (p.id == customId && p.thumbnailUrl != null) return p;
      }
    }
    final targetIds = node.isFolder ? _getAllDescendantAlbumIds(node.id) : {node.id};
    final pool = isVideoMode ? _videosOnly : _photosOnly;
    for (final p in pool) {
      if (p.thumbnailUrl != null && p.albums.any((a) => targetIds.contains(a))) {
        return p;
      }
    }
    return null;
  }

  Future<void> _handleSetAlbumCover(PhotoItem photo, {String? preferredAlbumId}) async {
    String? targetAlbumId = preferredAlbumId;
    if (targetAlbumId == null && photo.albums.isNotEmpty) {
      targetAlbumId = photo.albums.first;
    }
    if (targetAlbumId == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFF1E293B),
            content: Text('Cette photo n\'appartient à aucun album.', style: TextStyle(color: Colors.white)),
          ),
        );
      }
      return;
    }
    setState(() {
      _albumCoverPhotoIdById[targetAlbumId!] = photo.id;
    });
    final ok = await CloudSyncService.createCustomAlbum(
      id: '__cover__$targetAlbumId',
      name: '${photo.id}',
      parentId: _kCoverMetaParentId,
      isFolder: false,
    );
    if (!mounted) return;
    final albumName = _nodesById[targetAlbumId]?.name ?? 'album';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF1E293B),
        content: Text(
          ok
              ? '✔ Photo définie comme couverture de "$albumName" !'
              : '⚠ Couverture définie localement.',
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
      ),
    );
  }

  Future<List<PhotoItem>> _pickAndUploadFilesToAlbum(
    AlbumNode node, {
    void Function(int done, int total, String currentFilename)? onProgress,
    void Function(PhotoItem item)? onItemUploaded,
  }) async {
    try {
      final results = await Connectivity().checkConnectivity();
      final hasWifi = results.contains(ConnectivityResult.wifi) ||
          results.contains(ConnectivityResult.ethernet);
      if (!hasWifi && mounted) {
        final proceed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: const Row(
              children: [
                Icon(Icons.wifi_off_rounded, color: Color(0xFFF97316)),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Protection Wi-Fi',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                  ),
                ),
              ],
            ),
            content: const Text(
              'Vous n\'êtes pas connecté en Wi-Fi.\nL\'envoi vers Google Drive peut consommer vos données mobiles. Continuer quand même ?',
              style: TextStyle(fontSize: 13, color: Color(0xFF475569)),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Attendre le Wi-Fi')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF97316)),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Envoyer quand même'),
              ),
            ],
          ),
        );
        if (proceed != true) return const [];
      }
    } catch (_) {}

    final picked = await FilePicker.platform.pickFiles(
      type: FileType.media,
      allowMultiple: true,
      withData: kIsWeb,
    );
    if (picked == null || picked.files.isEmpty) return const [];

    final effectiveIso = _getEffectiveCountryIsoForNode(node.id);
    final countryName = effectiveIso != null ? kCountriesByIso[effectiveIso]?.nameFr : null;
    final existingNames = _allPhotos
        .where((p) => p.albums.contains(node.id))
        .map((p) => p.filename)
        .toSet();
    final result = await UploadQueueService.instance.enqueuePlatformFiles(
      files: picked.files,
      albumId: node.id,
      albumName: node.name,
      driveFolderName: 'Medias Familly - ${node.name}',
      countryName: countryName,
      addedByName: _auth.isSignedIn ? _auth.shortLabel : 'Invité',
      addedByEmail: _auth.email,
      existingFilenames: existingNames,
    );
    if (mounted) {
      await _showUploadEnqueueFeedback(context, result, node.name);
    }
    return const [];
  }

  void _openPhotosForNode(AlbumNode node) {
    _markAlbumNotificationsRead(node.id);
    final targetIds = node.isFolder ? _getAllDescendantAlbumIds(node.id) : {node.id};
    final pool = _mediaMode == 1 ? _videosOnly : _photosOnly;
    final albumPhotos = pool.where((p) => p.albums.any((aId) => targetIds.contains(aId))).toList();
    final cover = _getCoverPhotoForNode(node, isVideoMode: _mediaMode == 1) ??
        _getCoverPhotoForNode(node, isVideoMode: _mediaMode != 1);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PhotoGridScreen(
          title: node.name,
          albumId: node.id,
          photos: albumPhotos,
          nodesById: _nodesById,
          gdriveUrl: _gdriveUrl,
          coverImageUrl: cover?.largePreviewUrl ?? cover?.thumbnailUrl,
          heroBadges: _buildHeroBadgesForNode(node),
          initialOrderConfig: _albumOrderById[node.id],
          onSaveAlbumOrder: (cfg) => _handleSaveAlbumOrder(node.id, cfg),
          likesByPhotoId: _likesByPhotoId,
          ratingsByPhotoId: _ratingsByPhotoId,
          currentUserEmail: _auth.email,
          onToggleLike: _handleTogglePhotoLike,
          onUpdateRating: _handleUpdatePhotoRating,
          onAssignAlbum: _handleAssignAlbumToPhoto,
          onDeletePhoto: _handleDeletePhoto,
          onBulkAssignAlbum: _handleBulkAssignAlbumToPhotos,
          onBulkDeletePhotos: _handleBulkDeletePhotos,
          onSetAlbumCover: (photo) => _handleSetAlbumCover(photo, preferredAlbumId: node.id),
          onUploadToAlbum: ({onProgress, onItemUploaded}) => _pickAndUploadFilesToAlbum(
            node,
            onProgress: onProgress,
            onItemUploaded: onItemUploaded,
          ),
          onShareAlbum: () => _openShareDialogForAlbum(node),
          onSharePhoto: _openShareDialogForPhoto,
          getAssignedWondersForPhoto: _getAssignedWondersForPhoto,
          onAssignWonder: _promptAssignPhotoToWonder,
          onBulkAssignWonder: _promptBulkAssignPhotosToWonder,
          getEditForPhoto: (id) => _editsByPhotoId[id],
          onEditPhoto: _openPhotoEditor,
          onNavigateToFolder: _navigateToFolderInTree,
          onAssignFranceZone: _promptAssignPhotosToFranceZone,
          getFranceZoneIdsForPhoto: _getFranceZoneIdsForPhoto,
        ),
      ),
    );
  }

  void _showNodeActionsSheet(AlbumNode node) {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: const Color(0xFFFFFFFF),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFEBDDC6)),
        ),
        title: Row(
          children: [
            Icon(
              node.isFolder ? Icons.folder_outlined : Icons.photo_library_outlined,
              color: node.isFolder ? const Color(0xFFFBBF24) : const Color(0xFF0EA5E9),
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                node.name,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.share_rounded, color: Color(0xFF7C3AED)),
              title: const Text("Partager cet album", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              subtitle: const Text("Choisir des viewers / groupes · WhatsApp ou lien", style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
              onTap: () {
                Navigator.of(dialogCtx).pop();
                _openShareDialogForAlbum(node);
              },
            ),
            ListTile(
              leading: const Icon(Icons.grid_view, color: Color(0xFF0EA5E9)),
              title: const Text("Voir toutes les photos", style: TextStyle(fontSize: 14)),
              subtitle: Text("${node.totalCount} photos", style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
              onTap: () {
                Navigator.of(dialogCtx).pop();
                _openPhotosForNode(node);
              },
            ),
            ListTile(
              leading: const Icon(Icons.public_rounded, color: Color(0xFF0EA5E9)),
              title: const Text("Pays sur la carte", style: TextStyle(fontSize: 14)),
              subtitle: Builder(
                builder: (_) {
                  final iso = _getEffectiveCountryIsoForNode(node.id);
                  final meta = iso != null ? kCountriesByIso[iso] : null;
                  final label = meta != null
                      ? '${meta.flag} ${meta.nameFr}${_albumCountryIsoById.containsKey(node.id) ? '' : ' (par défaut)'}'
                      : 'Aucun pays assigné';
                  return Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)));
                },
              ),
              onTap: () {
                Navigator.of(dialogCtx).pop();
                _showAssignCountryToAlbumDialog(node);
              },
            ),
            ListTile(
              leading: const Icon(Icons.account_balance_rounded, color: Color(0xFF059669)),
              title: const Text("Merveille du monde / Nature", style: TextStyle(fontSize: 14)),
              subtitle: Builder(
                builder: (_) {
                  final linked = kWorldWonders
                      .where((w) => _wonderStates[w.id]?.assignedAlbumId == node.id)
                      .toList();
                  final label = linked.isNotEmpty
                      ? linked
                          .map((w) => '${w.category == WonderCategory.nature ? '🌿' : '🏛️'} ${w.name}')
                          .join(', ')
                      : 'Aucune merveille assignée';
                  return Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)));
                },
              ),
              onTap: () {
                Navigator.of(dialogCtx).pop();
                _promptAssignAlbumToWonder(node);
              },
            ),
            ListTile(
              leading: const Icon(Icons.map_outlined, color: Color(0xFF0284C7)),
              title: const Text("Département / Région (France)", style: TextStyle(fontSize: 14)),
              subtitle: Builder(
                builder: (_) {
                  final zones = _getFranceZoneIdsForAlbum(node.id);
                  final label = zones.isNotEmpty
                      ? '🇫🇷 ${zones.length} zone(s) assignée(s)'
                      : 'Aucun département / région assigné';
                  return Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)));
                },
              ),
              onTap: () {
                Navigator.of(dialogCtx).pop();
                _promptAssignAlbumToFranceZone(node);
              },
            ),
            ListTile(
              leading: const Icon(Icons.drive_file_move_outlined, color: Color(0xFFFBBF24)),
              title: const Text("Déplacer vers un autre niveau / dossier", style: TextStyle(fontSize: 14)),
              onTap: () {
                Navigator.of(dialogCtx).pop();
                _showMoveNodeDialog(node);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined, color: Color(0xFF475569)),
              title: const Text("Renommer", style: TextStyle(fontSize: 14)),
              onTap: () {
                Navigator.of(dialogCtx).pop();
                _showRenameNodeDialog(node);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Color(0xFFF87171)),
              title: const Text("Supprimer ce dossier / album", style: TextStyle(fontSize: 14, color: Color(0xFFF87171))),
              onTap: () {
                Navigator.of(dialogCtx).pop();
                _confirmDeleteNodeDialog(node);
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text("Fermer", style: TextStyle(color: Color(0xFF64748B))),
          ),
        ],
      ),
    );
  }

  List<FolderTreeNode> _buildFolderTreeNodes({Set<String> excludeIds = const {}}) {
    return _nodesById.values
        .where((f) => f.isFolder && !excludeIds.contains(f.id) && f.id != _kPhotosWrapperId)
        .map(
          (f) => FolderTreeNode(
            id: f.id,
            name: f.name,
            parentId: f.parentId == _kPhotosWrapperId ? null : f.parentId,
            isInYearsTree: _isInsideYearsTree(f.id),
          ),
        )
        .toList();
  }

  Future<void> _showMoveNodeDialog(AlbumNode node) async {
    final descendants = _getAllDescendantAlbumIds(node.id);
    final folderTreeNodes = _buildFolderTreeNodes(excludeIds: descendants);
    String? selectedParentId = node.parentId == _kPhotosWrapperId ? null : node.parentId;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFFFFFFFF),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFEBDDC6)),
          ),
          title: Text(
            'Déplacer "${node.name}"',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
          ),
          content: SizedBox(
            width: 440,
            child: HierarchicalFolderPicker(
              folders: folderTreeNodes,
              yearsRootId: _kYearsRootId,
              selectedFolderId: selectedParentId,
              onChanged: (val) => setDialogState(() => selectedParentId = val),
              height: 310,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text("Annuler", style: TextStyle(color: Color(0xFF64748B))),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF97316),
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.check, size: 18),
              label: const Text("Déplacer"),
              onPressed: () async {
                Navigator.of(dialogCtx).pop();
                setState(() {
                  _nodesById[node.id] = AlbumNode(
                    id: node.id,
                    name: node.name,
                    parentId: selectedParentId,
                    isFolder: node.isFolder,
                    directCount: node.directCount,
                    totalCount: node.totalCount,
                    createdByName: node.createdByName,
                  );
                  _recalculateAlbumCounts();
                });

                final ok = await CloudSyncService.createCustomAlbum(
                  id: node.id,
                  name: node.name,
                  parentId: selectedParentId,
                  isFolder: node.isFolder,
                );
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: const Color(0xFF1E293B),
                    content: Text(
                      ok
                          ? '✔ "${node.name}" déplacé et synchronisé pour tout le monde !'
                          : '⚠ Déplacé localement.',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showRenameNodeDialog(AlbumNode node) async {
    final nameController = TextEditingController(text: node.name);
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: const Color(0xFFFFFFFF),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFEBDDC6)),
        ),
        title: const Text(
          "Renommer le dossier / album",
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
        ),
        content: TextField(
          controller: nameController,
          autofocus: true,
          decoration: InputDecoration(
            labelText: "Nouveau nom",
            filled: true,
            fillColor: const Color(0xFFF6EFE2),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text("Annuler", style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF97316),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final newName = nameController.text.trim();
              if (newName.isEmpty) return;
              Navigator.of(dialogCtx).pop();
              setState(() {
                _nodesById[node.id] = AlbumNode(
                  id: node.id,
                  name: newName,
                  parentId: node.parentId,
                  isFolder: node.isFolder,
                  directCount: node.directCount,
                  totalCount: node.totalCount,
                  createdByName: node.createdByName,
                );
                _rebuildChildrenTree();
              });
              await CloudSyncService.createCustomAlbum(
                id: node.id,
                name: newName,
                parentId: node.parentId,
                isFolder: node.isFolder,
              );
            },
            child: const Text("Enregistrer"),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteCountryFromMap(CountryVisitStats stats) async {
    final iso = stats.meta.iso3;
    final paysChildren = (_childrenByParent[_kPaysFolderId] ?? const <AlbumNode>[])
        .where((child) => matchCountryMeta(child.name)?.iso3 == iso)
        .toList();
    final assignedAlbumIds = _albumCountryIsoById.entries
        .where((e) => e.value == iso)
        .map((e) => e.key)
        .toList();

    if (paysChildren.isEmpty && assignedAlbumIds.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          backgroundColor: const Color(0xFFFFFFFF),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFEBDDC6)),
          ),
          title: Text(
            '${stats.meta.flag} ${stats.meta.nameFr}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
          ),
          content: const Text(
            'Ce pays apparaît automatiquement grâce aux coordonnées GPS des photos ou par défaut sur les albums Années (France). Aucun dossier pays manuel n\'est à supprimer.',
            style: TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text('Fermer', style: TextStyle(color: Color(0xFF64748B))),
            ),
          ],
        ),
      );
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: const Color(0xFFFFFFFF),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFEBDDC6)),
        ),
        title: Text(
          'Supprimer ${stats.meta.flag} ${stats.meta.nameFr} de la carte ?',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
        ),
        content: Text(
          [
            if (paysChildren.isNotEmpty)
              '• Le dossier "${paysChildren.map((c) => c.name).join('", "')}" sera supprimé de "02 - Pays".',
            if (assignedAlbumIds.isNotEmpty)
              '• Le lien vers ce pays sera retiré de ${assignedAlbumIds.length} album(s) : ${assignedAlbumIds.map((id) => '"${_nodesById[id]?.name ?? id}"').join(', ')}.',
            'Les photos restent conservées dans la Galerie.',
          ].join('\n'),
          style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Annuler', style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text('Supprimer'),
            onPressed: () async {
              Navigator.of(dialogCtx).pop();
              final allDeleteIds = <String>{};
              for (final child in paysChildren) {
                allDeleteIds.addAll(_getAllDescendantAlbumIds(child.id));
              }
              final nodesToDelete = allDeleteIds
                  .map((id) => _nodesById[id])
                  .whereType<AlbumNode>()
                  .toList();

              setState(() {
                for (final id in allDeleteIds) {
                  _deletedAlbumIds.add(id);
                  _nodesById.remove(id);
                }
                for (final aId in assignedAlbumIds) {
                  _albumCountryIsoById.remove(aId);
                }
                _navHistory.removeWhere((n) => allDeleteIds.contains(n.id));
                _yearsNavHistory.removeWhere((n) => allDeleteIds.contains(n.id));
                _recalculateAlbumCounts();
              });

              bool allOk = true;
              for (final target in nodesToDelete) {
                final ok = await CloudSyncService.createCustomAlbum(
                  id: target.id,
                  name: target.name,
                  parentId: target.parentId,
                  isFolder: target.isFolder,
                  isDeleted: true,
                );
                if (!ok) allOk = false;
              }
              for (final aId in assignedAlbumIds) {
                final ok = await CloudSyncService.createCustomAlbum(
                  id: '__country__$aId',
                  name: '',
                  parentId: _kCountryMetaParentId,
                  isFolder: false,
                  isDeleted: true,
                );
                if (!ok) allOk = false;
              }
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: const Color(0xFF1E293B),
                  content: Text(
                    allOk
                        ? '✔ ${stats.meta.flag} ${stats.meta.nameFr} supprimé de la carte.'
                        : '⚠ Supprimé localement (synchro cloud en attente).',
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteNodeDialog(AlbumNode node) async {
    final descendantIds = _getAllDescendantAlbumIds(node.id);
    final subCount = descendantIds.length - 1;
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: const Color(0xFFFFFFFF),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFEBDDC6)),
        ),
        title: Text(
          'Supprimer "${node.name}" ?',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
        ),
        content: Text(
          subCount > 0
              ? 'Attention : ce dossier contient $subCount sous-dossier(s) ou sous-album(s). Tout ce qui se trouve en dessous sera également supprimé de l\'arborescence pour tous les utilisateurs (les photos elles-mêmes restent dans la Galerie).'
              : 'Ce dossier ou album sera supprimé de l\'arborescence pour tous les utilisateurs (les photos elles-mêmes restent dans la Galerie).',
          style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text("Annuler", style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: Text(subCount > 0 ? "Tout supprimer ($subCount + 1)" : "Supprimer"),
            onPressed: () async {
              Navigator.of(dialogCtx).pop();
              final nodesToDelete = descendantIds
                  .map((id) => _nodesById[id])
                  .whereType<AlbumNode>()
                  .toList();
              setState(() {
                for (final id in descendantIds) {
                  _deletedAlbumIds.add(id);
                  _nodesById.remove(id);
                }
                _navHistory.removeWhere((n) => descendantIds.contains(n.id));
                _yearsNavHistory.removeWhere((n) => descendantIds.contains(n.id));
                _recalculateAlbumCounts();
              });
              bool allOk = true;
              for (final target in nodesToDelete) {
                final ok = await CloudSyncService.createCustomAlbum(
                  id: target.id,
                  name: target.name,
                  parentId: target.parentId,
                  isFolder: target.isFolder,
                  isDeleted: true,
                );
                if (!ok) allOk = false;
              }
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: const Color(0xFF1E293B),
                  content: Text(
                    allOk
                        ? '✔ "${node.name}"${subCount > 0 ? ' et $subCount sous-élément(s)' : ''} supprimé(s).'
                        : '⚠ Supprimé localement.',
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // --- VIDEOS: Only by Year Tab ---
  Widget _buildVideoYearsTab() {
    return Column(
      children: [
        // "Toutes les vidéos" Tile
        ListTile(
          tileColor: const Color(0xFFF6EFE2).withValues(alpha: 0.5),
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFF97316).withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.movie_filter_outlined, color: Color(0xFF0EA5E9), size: 24),
          ),
          title: const Text("Toutes les vidéos", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFF97316).withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text("${_videosOnly.length}", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0EA5E9))),
          ),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PhotoGridScreen(
                  title: "Toutes les vidéos",
                  photos: _videosOnly,
                  nodesById: _nodesById,
                  gdriveUrl: _gdriveUrl,
                  likesByPhotoId: _likesByPhotoId,
                  currentUserEmail: _auth.email,
                  onToggleLike: _handleTogglePhotoLike,
                  onAssignAlbum: _handleAssignAlbumToPhoto,
                  onDeletePhoto: _handleDeletePhoto,
                ),
              ),
            );
          },
        ),
        const Divider(height: 1, color: Color(0xFFF1E6D2)),
        // List of Video Years
        Expanded(
          child: ListView.builder(
            itemCount: _videoYears.length,
            itemBuilder: (context, idx) {
              final vy = _videoYears[idx];
              final label = vy.year == 'unknown_date' ? 'Vidéos sans date' : "Vidéos ${vy.year}";
              return ListTile(
                leading: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6EFE2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.movie_outlined, color: Color(0xFFFBBF24), size: 22),
                ),
                title: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6EFE2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text("${vy.count}", style: const TextStyle(fontSize: 11, color: Color(0xFF475569))),
                ),
                onTap: () {
                  final yearVideos = _videosOnly.where((p) => p.year == vy.year).toList();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PhotoGridScreen(
                        title: label,
                        photos: yearVideos,
                        nodesById: _nodesById,
                        gdriveUrl: _gdriveUrl,
                        likesByPhotoId: _likesByPhotoId,
                        currentUserEmail: _auth.email,
                        onToggleLike: _handleTogglePhotoLike,
                        onAssignAlbum: _handleAssignAlbumToPhoto,
                        onDeletePhoto: _handleDeletePhoto,
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSearchTab() {
    final feedItems = _buildRecentAlbumFeedItems();
    final hiddenItems = _buildRecentAlbumFeedItems(onlyHidden: true);
    return RecentAlbumsFeed(
      items: feedItems,
      hiddenItems: hiddenItems,
      onOpenAlbum: (albumId) {
        final node = _nodesById[albumId];
        if (node != null) _openPhotosForNode(node);
      },
      onShareAlbum: (albumId) {
        final node = _nodesById[albumId];
        if (node != null) _openShareDialogForAlbum(node);
      },
      onHideAlbum: _handleHideFeedAlbum,
      onUnhideAlbum: _handleUnhideFeedAlbum,
      onOpenPhotoSearch: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => Scaffold(
              appBar: AppBar(
                backgroundColor: const Color(0xFFFFFFFF),
                title: const Text('Rechercher un média', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              body: PhotoSearchScreen(
                allPhotos: _mediaMode == 1 ? _videosOnly : _photosOnly,
                nodesById: _nodesById,
                gdriveUrl: _gdriveUrl,
                likesByPhotoId: _likesByPhotoId,
                ratingsByPhotoId: _ratingsByPhotoId,
                currentUserEmail: _auth.email,
                onToggleLike: _handleTogglePhotoLike,
                onUpdateRating: _handleUpdatePhotoRating,
                onAssignAlbum: _handleAssignAlbumToPhoto,
                onDeletePhoto: _handleDeletePhoto,
                getAssignedWondersForPhoto: _getAssignedWondersForPhoto,
                onAssignWonder: _promptAssignPhotoToWonder,
                onBulkAssignWonder: _promptBulkAssignPhotosToWonder,
                getEditForPhoto: (id) => _editsByPhotoId[id],
                onEditPhoto: _openPhotoEditor,
              ),
            ),
          ),
        );
      },
    );
  }

  bool _isPhotoConserved(PhotoItem p) {
    if (_trashedAtByPhotoId.containsKey(p.id) || _purgedPhotoIds.contains(p.id)) {
      return false;
    }
    final status = _ratingsByPhotoId[p.id]?.status ?? PhotoFlagStatus.neutral;
    return status != PhotoFlagStatus.reject;
  }

  int _countPhotosByAdmins({bool videosOnly = false}) {
    final contributors = buildAdminContributors(
      _shareState.adminsList,
      currentUserEmail: _auth.email,
      currentUserName: _auth.shortLabel,
    );
    if (contributors.isEmpty) return 0;
    final pool = videosOnly ? _videosOnly : _photosOnly;
    int count = 0;
    for (final p in pool) {
      if (!_isPhotoConserved(p)) continue;
      if (contributors.any(
        (c) => doesPhotoBelongToPerson(
          addedByEmail: p.addedByEmail,
          addedByName: p.addedByName,
          person: c,
        ),
      )) {
        count++;
      }
    }
    return count;
  }

  Widget _buildPhotosByPersonTab({required bool videosOnly}) {
    final contributors = buildAdminContributors(
      _shareState.adminsList,
      currentUserEmail: _auth.email,
      currentUserName: _auth.shortLabel,
    );
    final pool = videosOnly ? _videosOnly : _photosOnly;
    final photosByPersonId = <String, List<PhotoItem>>{
      for (final c in contributors) c.id: <PhotoItem>[],
    };
    for (final p in pool) {
      if (!_isPhotoConserved(p)) continue;
      for (final c in contributors) {
        if (doesPhotoBelongToPerson(
          addedByEmail: p.addedByEmail,
          addedByName: p.addedByName,
          person: c,
        )) {
          photosByPersonId[c.id]!.add(p);
          break;
        }
      }
    }
    for (final list in photosByPersonId.values) {
      list.sort((a, b) {
        final cmp = b.captureDate.compareTo(a.captureDate);
        if (cmp != 0) return cmp;
        return b.id.compareTo(a.id);
      });
    }

    return PhotosByPersonTab<PhotoItem>(
      contributors: contributors,
      photosByPersonId: photosByPersonId,
      initialSelectedPersonId: _auth.email?.trim().toLowerCase(),
      isVideoMode: videosOnly,
      getDayKey: (p) => extractPhotoDayKey(
        captureDate: p.captureDate,
        dateFolder: p.dateFolder,
        year: p.year,
      ),
      getThumbnailUrl: (p) => p.thumbnailUrl,
      isVideo: (p) => p.isVideo,
      galleryBuilder: (ctx, personPhotos, person) => PhotoGridBody(
        photos: personPhotos,
        nodesById: _nodesById,
        gdriveUrl: _gdriveUrl,
        likesByPhotoId: _likesByPhotoId,
        ratingsByPhotoId: _ratingsByPhotoId,
        currentUserEmail: _auth.email,
        onToggleLike: _handleTogglePhotoLike,
        onUpdateRating: _handleUpdatePhotoRating,
        onAssignAlbum: _handleAssignAlbumToPhoto,
        onDeletePhoto: _handleDeletePhoto,
        onBulkAssignAlbum: _handleBulkAssignAlbumToPhotos,
        onBulkDeletePhotos: _handleBulkDeletePhotos,
        onSharePhoto: _openShareDialogForPhoto,
        getAssignedWondersForPhoto: _getAssignedWondersForPhoto,
        onAssignWonder: _promptAssignPhotoToWonder,
        onBulkAssignWonder: _promptBulkAssignPhotosToWonder,
        getEditForPhoto: (id) => _editsByPhotoId[id],
        onEditPhoto: _openPhotoEditor,
        onAssignFranceZone: _promptAssignPhotosToFranceZone,
        getFranceZoneIdsForPhoto: _getFranceZoneIdsForPhoto,
      ),
      onOpenPhoto: (photo, allPersonPhotos) {
        final idx = allPersonPhotos.indexWhere((p) => p.id == photo.id);
        Navigator.of(context).push(
          PageRouteBuilder<void>(
            opaque: false,
            barrierColor: Colors.black.withValues(alpha: 0.96),
            pageBuilder: (_, __, ___) => _FullScreenPhotoViewer(
              photos: allPersonPhotos,
              initialIndex: idx < 0 ? 0 : idx,
              defaultGdriveUrl: _gdriveUrl,
              onLaunchDrive: (ctx, url) => _openUrl(url),
              likesByPhotoId: _likesByPhotoId,
              ratingsByPhotoId: _ratingsByPhotoId,
              currentUserEmail: _auth.email,
              onToggleLike: _handleTogglePhotoLike,
              onUpdateRating: _handleUpdatePhotoRating,
              onSharePhoto: _openShareDialogForPhoto,
              getAssignedWondersForPhoto: _getAssignedWondersForPhoto,
              onAssignWonder: _promptAssignPhotoToWonder,
              getEditForPhoto: (id) => _editsByPhotoId[id],
              onEditPhoto: _openPhotoEditor,
              onAssignFranceZone: _promptAssignPhotosToFranceZone,
              getFranceZoneIdsForPhoto: _getFranceZoneIdsForPhoto,
              onDuplicateToAlbum: _promptDuplicateSinglePhotoToAlbum,
            ),
          ),
        );
      },
    );
  }

  Future<void> _showCreateAlbumDialog({String? defaultParentId}) async {
    final nameController = TextEditingController();
    bool isFolder = defaultParentId == _kPaysFolderId;
    String? selectedParentId = defaultParentId;
    WorldCountryMeta? selectedCountry;
    final folderNodes = _nodesById.values.where((n) => n.isFolder && n.id != _kYearsRootId).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final isPaysParent = selectedParentId == _kPaysFolderId;
          return AlertDialog(
            backgroundColor: const Color(0xFFFFFFFF),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFEBDDC6)),
            ),
            title: Row(
              children: [
                Icon(
                  isPaysParent ? Icons.public_rounded : Icons.create_new_folder_outlined,
                  color: isPaysParent ? const Color(0xFF0EA5E9) : const Color(0xFFFBBF24),
                  size: 24,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isPaysParent ? "Ajouter un pays (lié à La carte)" : "Nouveau dossier ou album",
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isPaysParent) ...[
                      DropdownButtonFormField<WorldCountryMeta>(
                        value: selectedCountry,
                        isExpanded: true,
                        dropdownColor: const Color(0xFFF6EFE2),
                        decoration: InputDecoration(
                          labelText: "Choisir un pays (connecté à La carte)",
                          filled: true,
                          fillColor: const Color(0xFFF6EFE2),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        items: kWorldCountries
                            .map(
                              (c) => DropdownMenuItem<WorldCountryMeta>(
                                value: c,
                                child: Text('${c.flag}  ${c.nameFr} (${c.continent})'),
                              ),
                            )
                            .toList(),
                        onChanged: (c) {
                          setDialogState(() {
                            selectedCountry = c;
                            if (c != null) {
                              nameController.text = c.nameFr;
                            }
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: nameController,
                      autofocus: !isPaysParent,
                      decoration: InputDecoration(
                        labelText: isPaysParent ? "Nom du dossier pays (modifiable)" : "Nom du dossier ou de l'album",
                        hintText: isPaysParent ? "Ex: Japon" : "Ex: Vacances Été 2027",
                        filled: true,
                        fillColor: const Color(0xFFF6EFE2),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String?>(
                      value: selectedParentId == null ||
                              selectedParentId == _kYearsRootId ||
                              folderNodes.any((f) => f.id == selectedParentId)
                          ? selectedParentId
                          : null,
                      isExpanded: true,
                      dropdownColor: const Color(0xFFF6EFE2),
                      decoration: InputDecoration(
                        labelText: "Emplacement (Dossier parent)",
                        filled: true,
                        fillColor: const Color(0xFFF6EFE2),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text("📁 Racine de Thématiques"),
                        ),
                        const DropdownMenuItem<String?>(
                          value: _kYearsRootId,
                          child: Text("📅 Racine de Années (00 - Années)"),
                        ),
                        ...folderNodes.map(
                          (f) => DropdownMenuItem<String?>(
                            value: f.id,
                            child: Text(
                              "${f.id == _kPaysFolderId ? '🌍' : (_isInsideYearsTree(f.id) ? '📅' : '📁')} ${f.name}",
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (val) => setDialogState(() {
                        selectedParentId = val;
                        if (val == _kPaysFolderId) {
                          isFolder = true;
                        }
                      }),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text("Créer comme Dossier (peut contenir des sous-albums)", style: TextStyle(fontSize: 13)),
                      subtitle: Text(
                        isFolder ? "Type : Dossier parent 📁" : "Type : Album photo 🖼️",
                        style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                      ),
                      value: isFolder,
                      activeThumbColor: const Color(0xFFFBBF24),
                      onChanged: (val) => setDialogState(() => isFolder = val),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text("Annuler", style: TextStyle(color: Color(0xFF64748B))),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF97316),
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.check, size: 18),
              label: const Text("Créer et partager"),
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isEmpty) return;
                Navigator.of(dialogCtx).pop();

                final newId = 'custom_${DateTime.now().millisecondsSinceEpoch}';
                final createdAtNow = DateTime.now().toUtc();
                setState(() {
                  _nodesById[newId] = AlbumNode(
                    id: newId,
                    name: name,
                    parentId: selectedParentId,
                    isFolder: isFolder,
                    directCount: 0,
                    totalCount: 0,
                    createdByName: _auth.isSignedIn ? _auth.shortLabel : null,
                  );
                  _customAlbumIds.add(newId);
                  _customAlbumCreatedAtById[newId] = createdAtNow;
                  _rebuildChildrenTree();
                });

                final ok = await CloudSyncService.createCustomAlbum(
                  id: newId,
                  name: name,
                  parentId: selectedParentId,
                  isFolder: isFolder,
                );
                if (ok) {
                  final notif = await NotificationService.createAlbumNotification(
                    albumId: newId,
                    albumName: name,
                    isFolder: isFolder,
                    createdByEmail: _auth.email,
                    createdByName: _auth.shortLabel,
                  );
                  if (notif != null && mounted) {
                    setState(() {
                      _adminNotifications = [notif, ..._adminNotifications];
                    });
                  }
                }
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: const Color(0xFF1E293B),
                    content: Text(
                      ok
                          ? '✔ "$name" créé ! Les autres administrateurs ont été notifiés.'
                          : '⚠ Créé localement (exécutez scripts/supabase_schema.sql dans Supabase pour activer la sauvegarde cloud).',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
      ),
    );
  }

  Future<void> _showAddPhotoDialog({bool defaultIsVideo = false, String? defaultAlbumId}) async {
    final driveLinkController = TextEditingController();
    final filenameController = TextEditingController();
    final yearController = TextEditingController(text: DateTime.now().year.toString());
    final countryController = TextEditingController();
    final cityController = TextEditingController();
    bool isVideo = defaultIsVideo;
    String? selectedAlbumId = defaultAlbumId ?? (_navHistory.isNotEmpty ? _navHistory.last.id : null);

    final allAlbumsSorted = _nodesById.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFFFFFFFF),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFEBDDC6)),
          ),
          title: const Row(
            children: [
              Icon(Icons.add_photo_alternate_outlined, color: Color(0xFF4ADE80), size: 24),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  "Ajouter une photo / vidéo Google Drive",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "1. Uploadez votre fichier dans le dossier Google Drive partagé.\n2. Collez ci-dessous son lien de partage Google Drive (ou son ID) :",
                    style: TextStyle(fontSize: 11, color: Color(0xFF475569)),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: driveLinkController,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: "Lien Google Drive ou File ID *",
                      hintText: "https://drive.google.com/file/d/.../view",
                      filled: true,
                      fillColor: const Color(0xFFF6EFE2),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: filenameController,
                    decoration: InputDecoration(
                      labelText: "Titre / Nom du fichier *",
                      hintText: "Ex: vacances-maroc-200.jpg",
                      filled: true,
                      fillColor: const Color(0xFFF6EFE2),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: yearController,
                          decoration: InputDecoration(
                            labelText: "Année",
                            filled: true,
                            fillColor: const Color(0xFFF6EFE2),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: countryController,
                          decoration: InputDecoration(
                            labelText: "Pays (optionnel)",
                            filled: true,
                            fillColor: const Color(0xFFF6EFE2),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    value: allAlbumsSorted.any((a) => a.id == selectedAlbumId) ? selectedAlbumId : null,
                    isExpanded: true,
                    dropdownColor: const Color(0xFFF6EFE2),
                    decoration: InputDecoration(
                      labelText: "Ranger dans l'album / dossier",
                      filled: true,
                      fillColor: const Color(0xFFF6EFE2),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text("Aucun album spécifique"),
                      ),
                      ...allAlbumsSorted.map(
                        (a) => DropdownMenuItem<String?>(
                          value: a.id,
                          child: Text(
                            "${a.isFolder ? '📁' : '🖼️'} ${a.name}",
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (val) => setDialogState(() => selectedAlbumId = val),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text("C'est une vidéo", style: TextStyle(fontSize: 13)),
                    value: isVideo,
                    activeThumbColor: const Color(0xFFFBBF24),
                    onChanged: (val) => setDialogState(() => isVideo = val),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text("Annuler", style: TextStyle(color: Color(0xFF64748B))),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF97316),
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.cloud_upload_outlined, size: 18),
              label: const Text("Ajouter et synchroniser"),
              onPressed: () async {
                final driveId = CloudSyncService.extractDriveId(driveLinkController.text);
                final fn = filenameController.text.trim().isEmpty
                    ? 'media-${DateTime.now().millisecondsSinceEpoch}.jpg'
                    : filenameController.text.trim();
                final yr = yearController.text.trim().isEmpty ? '2026' : yearController.text.trim();
                Navigator.of(dialogCtx).pop();

                final newId = DateTime.now().millisecondsSinceEpoch;
                final nowIso = DateTime.now().toUtc().toIso8601String();
                final albums = selectedAlbumId != null ? [selectedAlbumId!] : <String>[];

                final record = CustomPhotoRecord(
                  id: newId,
                  filename: fn,
                  year: yr,
                  dateFolder: yr,
                  captureDate: nowIso,
                  isVideo: isVideo,
                  driveId: driveId,
                  country: countryController.text.trim().isEmpty ? null : countryController.text.trim(),
                  city: cityController.text.trim().isEmpty ? null : cityController.text.trim(),
                  albums: albums,
                );

                final newItem = PhotoItem(
                  id: newId,
                  filename: fn,
                  year: yr,
                  dateFolder: yr,
                  captureDate: nowIso,
                  width: 0,
                  height: 0,
                  fileSize: 0,
                  isVideo: isVideo,
                  driveId: driveId,
                  country: record.country,
                  city: record.city,
                  albums: albums,
                  addedByName: _auth.isSignedIn ? _auth.shortLabel : null,
                  addedByEmail: _auth.isSignedIn ? _auth.email : null,
                );

                setState(() {
                  _allPhotos.insert(0, newItem);
                  if (isVideo) {
                    _videosOnly.insert(0, newItem);
                  } else {
                    _photosOnly.insert(0, newItem);
                  }
                  _recalculateAlbumCounts();
                });

                final ok = await CloudSyncService.addCustomPhoto(record);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: const Color(0xFF1E293B),
                    content: Text(
                      ok
                          ? '✔ Média "$fn" ajouté et partagé en temps réel avec toute la famille !'
                          : '⚠ Média ajouté localement (exécutez scripts/supabase_schema.sql dans Supabase).',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleAssignAlbumToPhoto(PhotoItem photo, String albumId) async {
    final isAutoStarTarget = _getAutoStarAlbumIds().contains(albumId);
    final wasStarred = _ratingsByPhotoId[photo.id]?.isStarred ?? false;
    if (!photo.albums.contains(albumId)) {
      setState(() {
        photo.albums.add(albumId);
        _recalculateAlbumCounts();
      });
    } else if (isAutoStarTarget && !wasStarred) {
      setState(() {
        _applyAutoStarsForPaysAndMeilleures();
      });
    }
    if (isAutoStarTarget && !wasStarred) {
      final curStatus = _ratingsByPhotoId[photo.id]?.status ?? PhotoFlagStatus.neutral;
      unawaited(_handleUpdatePhotoRating(photo, 1, curStatus));
    }
    final existing = _overridesByPhotoId[photo.id];
    final added = <String>{...(existing?.addedAlbums ?? []), albumId}.toList();
    final removed = <String>{...(existing?.removedAlbums ?? [])}..remove(albumId);
    final rec = PhotoOverrideRecord(
      photoId: photo.id,
      addedAlbums: added,
      removedAlbums: removed.toList(),
      isDeleted: existing?.isDeleted ?? false,
      updatedByEmail: existing?.updatedByEmail,
      updatedByName: existing?.updatedByName,
    );
    _overridesByPhotoId[photo.id] = rec;
    final ok = await CloudSyncService.savePhotoOverride(rec);
    if (!mounted) return;
    final albumName = _nodesById[albumId]?.name ?? albumId;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF1E293B),
        content: Text(
          ok
              ? '✔ Photo dupliquée dans « $albumName » (dans l\'app, sans copie Drive).'
              : '⚠ Dupliquée localement (vérifiez la table photo_overrides dans Supabase).',
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
      ),
    );
  }

  Future<void> _handleBulkAssignAlbumToPhotos(List<PhotoItem> photos, String albumId) async {
    if (photos.isEmpty) return;
    final isAutoStarTarget = _getAutoStarAlbumIds().contains(albumId);
    final newlyStarred = <PhotoItem>[];
    if (isAutoStarTarget) {
      for (final photo in photos) {
        if (!(_ratingsByPhotoId[photo.id]?.isStarred ?? false)) {
          newlyStarred.add(photo);
        }
      }
    }
    setState(() {
      for (final photo in photos) {
        if (!photo.albums.contains(albumId)) {
          photo.albums.add(albumId);
        }
      }
      _recalculateAlbumCounts();
    });
    for (final photo in newlyStarred) {
      final curStatus = _ratingsByPhotoId[photo.id]?.status ?? PhotoFlagStatus.neutral;
      unawaited(_handleUpdatePhotoRating(photo, 1, curStatus));
    }
    bool allOk = true;
    for (final photo in photos) {
      final existing = _overridesByPhotoId[photo.id];
      final added = <String>{...(existing?.addedAlbums ?? []), albumId}.toList();
      final removed = <String>{...(existing?.removedAlbums ?? [])}..remove(albumId);
      final rec = PhotoOverrideRecord(
        photoId: photo.id,
        addedAlbums: added,
        removedAlbums: removed.toList(),
        isDeleted: existing?.isDeleted ?? false,
        updatedByEmail: existing?.updatedByEmail,
        updatedByName: existing?.updatedByName,
      );
      _overridesByPhotoId[photo.id] = rec;
      final ok = await CloudSyncService.savePhotoOverride(rec);
      if (!ok) allOk = false;
    }
    if (!mounted) return;
    final albumName = _nodesById[albumId]?.name ?? albumId;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF1E293B),
        content: Text(
          allOk
              ? '✔ ${photos.length} média(s) dupliqué(s) dans « $albumName » (dans l\'app, sans copie Drive).'
              : '⚠ ${photos.length} média(s) dupliqué(s) localement.',
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
      ),
    );
  }

  Future<void> _handleBulkDeletePhotos(List<PhotoItem> photos) async {
    if (photos.isEmpty) return;
    final ids = photos.map((p) => p.id).toSet();
    final now = DateTime.now();
    setState(() {
      _allPhotos.removeWhere((p) => ids.contains(p.id));
      _photosOnly.removeWhere((p) => ids.contains(p.id));
      _videosOnly.removeWhere((p) => ids.contains(p.id));
      for (final p in photos) {
        if (!_trashedPhotos.any((t) => t.id == p.id)) {
          _trashedPhotos.insert(0, p);
        }
        _trashedAtByPhotoId[p.id] = now;
      }
      _recalculateAlbumCounts();
    });
    bool allOk = true;
    int driveTrashedCount = 0;
    for (final photo in photos) {
      final existing = _overridesByPhotoId[photo.id];
      final rec = PhotoOverrideRecord(
        photoId: photo.id,
        addedAlbums: existing?.addedAlbums ?? [],
        removedAlbums: existing?.removedAlbums ?? [],
        isDeleted: true,
      );
      _overridesByPhotoId[photo.id] = rec;
      final ok = await CloudSyncService.savePhotoOverride(rec);
      await CloudSyncService.createCustomAlbum(
        id: '__trash__${photo.id}',
        name: now.toIso8601String(),
        parentId: _kTrashMetaParentId,
        isFolder: false,
      );
      if (photo.driveId != null && photo.driveId!.isNotEmpty) {
        final driveOk = await CloudSyncService.setGoogleDriveFileTrashed(photo.driveId!, trashed: true);
        if (driveOk) driveTrashedCount++;
      }
      if (!ok) allOk = false;
    }
    if (!mounted) return;
    final driveNote = driveTrashedCount > 0 ? ' + $driveTrashedCount original(aux) en corbeille Drive' : '';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF1E293B),
        content: Text(
          allOk
              ? '✔ ${photos.length} média(s) mis à la corbeille$driveNote (purgés à J+30 ou manuellement).'
              : '⚠ ${photos.length} média(s) mis à la corbeille localement.',
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
      ),
    );
  }

  Future<void> _handleDeletePhoto(PhotoItem photo) async {
    final now = DateTime.now();
    setState(() {
      _allPhotos.removeWhere((p) => p.id == photo.id);
      _photosOnly.removeWhere((p) => p.id == photo.id);
      _videosOnly.removeWhere((p) => p.id == photo.id);
      if (!_trashedPhotos.any((t) => t.id == photo.id)) {
        _trashedPhotos.insert(0, photo);
      }
      _trashedAtByPhotoId[photo.id] = now;
      _recalculateAlbumCounts();
    });
    final existing = _overridesByPhotoId[photo.id];
    final rec = PhotoOverrideRecord(
      photoId: photo.id,
      addedAlbums: existing?.addedAlbums ?? [],
      removedAlbums: existing?.removedAlbums ?? [],
      isDeleted: true,
    );
    _overridesByPhotoId[photo.id] = rec;
    final ok = await CloudSyncService.savePhotoOverride(rec);
    await CloudSyncService.createCustomAlbum(
      id: '__trash__${photo.id}',
      name: now.toIso8601String(),
      parentId: _kTrashMetaParentId,
      isFolder: false,
    );
    bool driveTrashed = false;
    if (photo.driveId != null && photo.driveId!.isNotEmpty) {
      driveTrashed = await CloudSyncService.setGoogleDriveFileTrashed(photo.driveId!, trashed: true);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF1E293B),
        content: Text(
          ok
              ? '✔ "${photo.filename}" mise à la corbeille${driveTrashed ? ' (app + Drive)' : ''} — purgée à J+30 ou manuellement.'
              : '⚠ Mise à la corbeille localement.',
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
      ),
    );
  }

  Future<void> _restoreFromTrash(PhotoItem photo) async {
    setState(() {
      _trashedPhotos.removeWhere((t) => t.id == photo.id);
      _trashedAtByPhotoId.remove(photo.id);
      if (!_allPhotos.any((p) => p.id == photo.id)) {
        _allPhotos.insert(0, photo);
        if (photo.isVideo) {
          _videosOnly.insert(0, photo);
        } else {
          _photosOnly.insert(0, photo);
        }
      }
      _recalculateAlbumCounts();
    });
    final existing = _overridesByPhotoId[photo.id];
    final rec = PhotoOverrideRecord(
      photoId: photo.id,
      addedAlbums: existing?.addedAlbums ?? [],
      removedAlbums: existing?.removedAlbums ?? [],
      isDeleted: false,
    );
    _overridesByPhotoId[photo.id] = rec;
    await CloudSyncService.savePhotoOverride(rec);
    await CloudSyncService.createCustomAlbum(
      id: '__trash__${photo.id}',
      name: '',
      parentId: _kTrashMetaParentId,
      isFolder: false,
      isDeleted: true,
    );
    if (photo.driveId != null && photo.driveId!.isNotEmpty) {
      await CloudSyncService.setGoogleDriveFileTrashed(photo.driveId!, trashed: false);
    }
  }

  Future<void> _permanentlyPurgePhotos(List<PhotoItem> photos) async {
    if (photos.isEmpty) return;
    final ids = photos.map((p) => p.id).toSet();
    setState(() {
      _trashedPhotos.removeWhere((p) => ids.contains(p.id));
      _purgedPhotoIds.addAll(ids);
      for (final id in ids) {
        _trashedAtByPhotoId.remove(id);
      }
    });
    for (final p in photos) {
      if (p.driveId != null && p.driveId!.isNotEmpty) {
        await CloudSyncService.deleteFileFromGoogleDrive(p.driveId!);
      }
      await CloudSyncService.createCustomAlbum(
        id: '__purged__${p.id}',
        name: 'purged',
        parentId: _kPurgeMetaParentId,
        isFolder: false,
      );
      await CloudSyncService.createCustomAlbum(
        id: '__trash__${p.id}',
        name: '',
        parentId: _kTrashMetaParentId,
        isFolder: false,
        isDeleted: true,
      );
    }
  }

  Future<({int synced, int total})> _syncTrashedPhotosToDrive(List<PhotoItem> items) async {
    final withDrive = items.where((p) => p.driveId != null && p.driveId!.isNotEmpty).toList();
    int synced = 0;
    for (final p in withDrive) {
      final ok = await CloudSyncService.setGoogleDriveFileTrashed(p.driveId!, trashed: true);
      if (ok) synced++;
    }
    return (synced: synced, total: withDrive.length);
  }

  Future<void> _openTrashScreen() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _TrashScreen(
          getTrashedPhotos: () => _trashedPhotos,
          trashedAtByPhotoId: _trashedAtByPhotoId,
          onRestore: _restoreFromTrash,
          onEmptyOrDeletePermanent: _permanentlyPurgePhotos,
          onSyncDriveTrash: _syncTrashedPhotosToDrive,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  void _scheduleXmpSyncForPhoto(PhotoItem photo) {
    final rate = _ratingsByPhotoId[photo.id] ?? const PhotoRatingRecord();
    final likes = _likesByPhotoId[photo.id] ?? const <PhotoLikeRecord>[];
    final likedByNames = likes
        .map((l) => l.userName.trim().isNotEmpty ? l.userName.trim() : l.userEmail)
        .toList();
    XmpSidecarService.instance.scheduleSync(
      photoId: photo.id,
      driveId: photo.driveId,
      filename: photo.filename,
      rating: rate.rating,
      flagStatus: rate.status.name,
      likedByNames: likedByNames,
    );
  }

  Future<void> _handleUpdatePhotoRating(PhotoItem photo, int rating, PhotoFlagStatus status) async {
    final normalizedRating = rating > 0 ? 1 : 0;
    final rec = PhotoRatingRecord(rating: normalizedRating, status: status);
    setState(() {
      _ratingsByPhotoId[photo.id] = rec;
    });
    // Synchro asynchrone (Supabase + sidecar .xmp Google Drive) pour une UI instantanée
    unawaited(
      CloudSyncService.createCustomAlbum(
        id: '__rate__${photo.id}',
        name: '${rec.rating}:${rec.status.name}',
        parentId: _kRateMetaParentId,
        isFolder: false,
      ),
    );
    _scheduleXmpSyncForPhoto(photo);
  }

  Future<void> _handleTogglePhotoLike(PhotoItem photo) async {
    if (!_auth.isSignedIn || _auth.email == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1E293B),
          content: const Text(
            'Connectez-vous avec Google (en haut à droite) pour aimer des photos ❤️',
            style: TextStyle(color: Colors.white, fontSize: 12),
          ),
          action: SnackBarAction(
            label: 'Connexion',
            textColor: const Color(0xFF0EA5E9),
            onPressed: _handleGoogleSignIn,
          ),
        ),
      );
      return;
    }

    final email = _auth.email!;
    final name = _auth.shortLabel;
    final list = List<PhotoLikeRecord>.from(_likesByPhotoId[photo.id] ?? []);
    final alreadyLiked = list.any((l) => l.userEmail == email);

    setState(() {
      if (alreadyLiked) {
        list.removeWhere((l) => l.userEmail == email);
      } else {
        list.add(PhotoLikeRecord(photoId: photo.id, userEmail: email, userName: name));
      }
      _likesByPhotoId[photo.id] = list;
    });

    unawaited(
      CloudSyncService.togglePhotoLike(
        photoId: photo.id,
        isCurrentlyLiked: alreadyLiked,
      ),
    );
    _scheduleXmpSyncForPhoto(photo);
  }
}

class PhotoGridScreen extends StatefulWidget {
  final String title;
  final String? albumId;
  final List<PhotoItem> photos;
  final Map<String, AlbumNode> nodesById;
  final String gdriveUrl;
  final String? coverImageUrl;
  final List<String> heroBadges;
  final AlbumOrderConfig? initialOrderConfig;
  final Future<void> Function(AlbumOrderConfig config)? onSaveAlbumOrder;
  final Map<int, List<PhotoLikeRecord>>? likesByPhotoId;
  final Map<int, PhotoRatingRecord>? ratingsByPhotoId;
  final String? currentUserEmail;
  final Future<void> Function(PhotoItem photo)? onToggleLike;
  final Future<void> Function(PhotoItem photo, int rating, PhotoFlagStatus status)? onUpdateRating;
  final Future<void> Function(PhotoItem photo, String albumId)? onAssignAlbum;
  final Future<void> Function(PhotoItem photo)? onDeletePhoto;
  final Future<void> Function(List<PhotoItem> photos, String albumId)? onBulkAssignAlbum;
  final Future<void> Function(List<PhotoItem> photos)? onBulkDeletePhotos;
  final Future<void> Function(PhotoItem photo)? onSetAlbumCover;
  final Future<List<PhotoItem>> Function({
    void Function(int done, int total, String currentFilename)? onProgress,
    void Function(PhotoItem item)? onItemUploaded,
  })? onUploadToAlbum;
  final VoidCallback? onShareAlbum;
  final void Function(PhotoItem photo)? onSharePhoto;
  final List<WorldWonder> Function(int photoId)? getAssignedWondersForPhoto;
  final Future<void> Function(BuildContext context, PhotoItem photo)? onAssignWonder;
  final Future<bool> Function(BuildContext context, List<PhotoItem> photos)? onBulkAssignWonder;
  final PhotoEditSettings? Function(int photoId)? getEditForPhoto;
  final Future<void> Function(BuildContext context, PhotoItem photo)? onEditPhoto;
  final void Function(String? folderId, {required bool isYearsTree})? onNavigateToFolder;
  final Future<bool> Function(BuildContext context, List<PhotoItem> photos)? onAssignFranceZone;
  final Set<String> Function(int photoId)? getFranceZoneIdsForPhoto;
  final int? viewerOtherAlbumsCount;

  const PhotoGridScreen({
    super.key,
    required this.title,
    this.albumId,
    required this.photos,
    required this.nodesById,
    required this.gdriveUrl,
    this.coverImageUrl,
    this.heroBadges = const [],
    this.initialOrderConfig,
    this.onSaveAlbumOrder,
    this.likesByPhotoId,
    this.ratingsByPhotoId,
    this.currentUserEmail,
    this.onToggleLike,
    this.onUpdateRating,
    this.onAssignAlbum,
    this.onDeletePhoto,
    this.onBulkAssignAlbum,
    this.onBulkDeletePhotos,
    this.onSetAlbumCover,
    this.onUploadToAlbum,
    this.onShareAlbum,
    this.onSharePhoto,
    this.getAssignedWondersForPhoto,
    this.onAssignWonder,
    this.onBulkAssignWonder,
    this.getEditForPhoto,
    this.onEditPhoto,
    this.onNavigateToFolder,
    this.onAssignFranceZone,
    this.getFranceZoneIdsForPhoto,
    this.viewerOtherAlbumsCount,
  });

  @override
  State<PhotoGridScreen> createState() => _PhotoGridScreenState();
}

class _PhotoGridScreenState extends State<PhotoGridScreen> {
  bool _isUploading = false;
  int _uploadDone = 0;
  int _uploadTotal = 0;
  String _uploadCurrentFile = '';
  String? _coverImageUrl;

  @override
  void initState() {
    super.initState();
    _coverImageUrl = widget.coverImageUrl;
    UploadQueueService.instance.addOnRecordUploadedListener(_onQueuedRecordUploaded);
  }

  @override
  void dispose() {
    UploadQueueService.instance.removeOnRecordUploadedListener(_onQueuedRecordUploaded);
    super.dispose();
  }

  void _onQueuedRecordUploaded(CustomPhotoRecord rec) {
    if (!mounted) return;
    final targetAlbumId = widget.albumId;
    if (targetAlbumId == null || !rec.albums.contains(targetAlbumId)) return;
    if (widget.photos.any((p) => p.id == rec.id)) return;
    final item = PhotoItem(
      id: rec.id,
      filename: rec.filename,
      year: rec.year,
      dateFolder: rec.dateFolder,
      captureDate: rec.captureDate,
      width: rec.width,
      height: rec.height,
      fileSize: rec.fileSize,
      isVideo: rec.isVideo,
      driveId: rec.driveId,
      country: rec.country,
      city: rec.city,
      albums: rec.albums,
      addedByName: rec.addedByName,
      addedByEmail: rec.addedByEmail,
    );
    setState(() {
      widget.photos.insert(0, item);
    });
  }

  String? _resolveCoverUrl() {
    if (_coverImageUrl != null && _coverImageUrl!.isNotEmpty) return _coverImageUrl;
    for (final p in widget.photos) {
      final url = p.largePreviewUrl ?? p.thumbnailUrl;
      if (url != null && url.isNotEmpty) return url;
    }
    return null;
  }

  Future<void> _handleUpload() async {
    if (widget.onUploadToAlbum == null || _isUploading) return;
    setState(() {
      _isUploading = true;
      _uploadDone = 0;
      _uploadTotal = 0;
      _uploadCurrentFile = '';
    });
    try {
      final added = await widget.onUploadToAlbum!(
        onProgress: (done, total, currentFilename) {
          if (!mounted) return;
          setState(() {
            _uploadDone = done;
            _uploadTotal = total;
            _uploadCurrentFile = currentFilename;
          });
        },
        onItemUploaded: (item) {
          if (!mounted) return;
          setState(() {
            widget.photos.insert(0, item);
          });
        },
      );
      if (added.isNotEmpty && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF1E293B),
            content: Text(
              '✔ ${added.length} média(s) envoyé(s) sur Drive et ajouté(s) à l\'album !',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF1E293B),
            content: Text('Erreur envoi Drive : $e', style: const TextStyle(color: Colors.white, fontSize: 12)),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
          _uploadDone = 0;
          _uploadTotal = 0;
          _uploadCurrentFile = '';
        });
      }
    }
  }

  Future<void> _downloadAlbum({required bool hd}) async {
    final items = widget.photos.where((p) => p.driveId != null).toList();
    if (items.isEmpty) return;
    for (final p in items) {
      final urlStr = hd
          ? 'https://drive.google.com/uc?export=download&id=${p.driveId}'
          : (p.largePreviewUrl ?? 'https://lh3.googleusercontent.com/d/${p.driveId}=w1920');
      await launchUrl(Uri.parse(urlStr), mode: LaunchMode.externalApplication);
    }
  }

  Widget _buildAlbumBreadcrumbBar(BuildContext context) {
    final albumId = widget.albumId;
    if (albumId == null) return const SizedBox.shrink();
    final current = widget.nodesById[albumId];
    if (current == null) return const SizedBox.shrink();

    const yearsRootId = '11335cb33a134da79410f393dc77c9b2';
    const photosWrapperId = '6cda9b888a514233bc7edbe3753a3c4a';

    final ancestors = <AlbumNode>[];
    bool isYearsTree = false;
    AlbumNode? cur = current;
    final seen = <String>{};
    while (cur != null && seen.add(cur.id)) {
      if (cur.id == yearsRootId) {
        isYearsTree = true;
        break;
      }
      if (cur.id != albumId && cur.id != photosWrapperId) {
        ancestors.add(cur);
      }
      final pid = cur.parentId;
      if (pid == null) break;
      if (pid == yearsRootId) {
        isYearsTree = true;
        break;
      }
      if (pid == photosWrapperId) break;
      cur = widget.nodesById[pid];
    }
    final orderedAncestors = ancestors.reversed.toList();
    final canNavigate = widget.onNavigateToFolder != null;

    Widget buildCrumb({
      required String label,
      IconData? icon,
      bool isCurrent = false,
      VoidCallback? onTap,
    }) {
      return InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            color: isCurrent ? const Color(0xFFFFF7ED) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: isCurrent ? Border.all(color: const Color(0xFFFDBA74)) : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 13.5,
                  color: isCurrent ? const Color(0xFFEA580C) : const Color(0xFF64748B),
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w600,
                  color: isCurrent
                      ? const Color(0xFFEA580C)
                      : (onTap != null ? const Color(0xFF0369A1) : const Color(0xFF475569)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: const BoxDecoration(
        color: Color(0xFFFFFBF2),
        border: Border(bottom: BorderSide(color: Color(0xFFF1E6D2))),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            buildCrumb(
              label: isYearsTree ? 'Années' : 'Thématiques',
              icon: isYearsTree ? Icons.calendar_month_outlined : Icons.backpack_outlined,
              onTap: canNavigate
                  ? () {
                      Navigator.of(context).pop();
                      widget.onNavigateToFolder!(null, isYearsTree: isYearsTree);
                    }
                  : null,
            ),
            for (final parent in orderedAncestors) ...[
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 2),
                child: Icon(Icons.chevron_right_rounded, size: 15, color: Color(0xFF94A3B8)),
              ),
              buildCrumb(
                label: parent.name,
                icon: Icons.folder_outlined,
                onTap: canNavigate
                    ? () {
                        Navigator.of(context).pop();
                        widget.onNavigateToFolder!(parent.id, isYearsTree: isYearsTree);
                      }
                    : null,
              ),
            ],
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 2),
              child: Icon(Icons.chevron_right_rounded, size: 15, color: Color(0xFF94A3B8)),
            ),
            buildCrumb(label: current.name, isCurrent: true),
          ],
        ),
      ),
    );
  }

  Widget _buildViewerBackBanner(BuildContext context) {
    final otherCount = widget.viewerOtherAlbumsCount;
    if (otherCount == null) return const SizedBox.shrink();
    final otherLabel = otherCount > 0
        ? '$otherCount autre${otherCount > 1 ? 's' : ''} album${otherCount > 1 ? 's' : ''}'
        : 'Mon espace';
    return Material(
      color: const Color(0xFFFFF7ED),
      child: InkWell(
        onTap: () => Navigator.of(context).pop(),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: Color(0xFFFED7AA)),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: const Color(0xFFF97316),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.arrow_back_rounded, size: 16, color: Colors.white),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Retour à mes albums partagés',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF9A3412),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFFDBA74)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      otherLabel,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFEA580C),
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(Icons.chevron_right_rounded, size: 16, color: Color(0xFFEA580C)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget? _buildViewerFooterCard(BuildContext context) {
    final otherCount = widget.viewerOtherAlbumsCount;
    if (otherCount == null) return null;
    final hasOthers = otherCount > 0;
    final title = otherCount == 1
        ? 'Voir l\'autre album lié à votre profil'
        : hasOthers
            ? 'Voir les $otherCount autres albums liés à votre profil'
            : 'Retour à votre espace privé';
    final subtitle = hasOthers
        ? 'Retrouvez tous les albums et photos partagés avec vous.'
        : 'Accédez à l\'ensemble de vos partages depuis votre espace.';
    final buttonLabel = otherCount == 1
        ? 'Voir l\'autre album'
        : hasOthers
            ? 'Voir les $otherCount autres albums'
            : 'Retour à mon espace privé';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFFDBA74)),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFF97316).withValues(alpha: 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7ED),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.collections_bookmark_rounded, size: 26, color: Color(0xFFF97316)),
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFF97316),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: Text(
                      buttonLabel,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isViewerAlbum = widget.viewerOtherAlbumsCount != null;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFFFFF),
        leading: isViewerAlbum
            ? Padding(
                padding: const EdgeInsets.all(8),
                child: Material(
                  color: const Color(0xFFFFF7ED),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: Color(0xFFFDBA74)),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(context).pop(),
                    child: const Tooltip(
                      message: 'Retour à mes albums partagés',
                      child: Icon(Icons.arrow_back_rounded, color: Color(0xFFEA580C), size: 21),
                    ),
                  ),
                ),
              )
            : null,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
            Text("${widget.photos.length} éléments", style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
          ],
        ),
        actions: [
          if (widget.onShareAlbum != null)
            IconButton(
              tooltip: 'Partager cet album',
              icon: const Icon(Icons.share_rounded, color: Color(0xFF7C3AED)),
              onPressed: widget.onShareAlbum,
            ),
          if (widget.onUploadToAlbum != null)
            _isUploading
                ? const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF059669)),
                    ),
                  )
                : IconButton(
                    tooltip: 'Envoyer des photos dans cet album (Wi-Fi)',
                    icon: const Icon(Icons.add_photo_alternate_outlined, color: Color(0xFF059669)),
                    onPressed: _handleUpload,
                  ),
          PopupMenuButton<String>(
            tooltip: 'Télécharger l\'album',
            icon: const Icon(Icons.download_rounded, color: Color(0xFF0EA5E9)),
            onSelected: (val) => _downloadAlbum(hd: val == 'hd'),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'light',
                child: Row(
                  children: [
                    Icon(Icons.photo_size_select_large_rounded, size: 18, color: Color(0xFF0EA5E9)),
                    SizedBox(width: 8),
                    Text('Télécharger version Light (aperçu)'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'hd',
                child: Row(
                  children: [
                    Icon(Icons.hd_rounded, size: 18, color: Color(0xFFF97316)),
                    SizedBox(width: 8),
                    Text('Télécharger version HD originale'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          if (_isUploading)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: const BoxDecoration(
                color: Color(0xFFECFDF5),
                border: Border(bottom: BorderSide(color: Color(0xFFA7F3D0))),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF059669)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _uploadTotal > 0
                              ? 'Envoi en cours : $_uploadDone / $_uploadTotal (${((_uploadDone / _uploadTotal) * 100).round()}%)'
                              : 'Préparation de l\'envoi...',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF065F46),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_uploadCurrentFile.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Fichier : $_uploadCurrentFile · Les photos s\'affichent automatiquement au fur et à mesure.',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF047857)),
                    ),
                  ],
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      minHeight: 6,
                      value: (_uploadTotal > 0 && _uploadDone > 0) ? (_uploadDone / _uploadTotal) : null,
                      backgroundColor: const Color(0xFFD1FAE5),
                      valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF059669)),
                    ),
                  ),
                ],
              ),
            ),
          if (widget.viewerOtherAlbumsCount != null)
            _buildViewerBackBanner(context)
          else
            _buildAlbumBreadcrumbBar(context),
          Expanded(
            child: PhotoGridBody(
              photos: widget.photos,
              nodesById: widget.nodesById,
              gdriveUrl: widget.gdriveUrl,
              heroBanner: AlbumHeroBanner(
                title: widget.title,
                coverImageUrl: _resolveCoverUrl(),
                photoCount: widget.photos.where((p) => !p.isVideo).length,
                videoCount: widget.photos.where((p) => p.isVideo).length,
                badges: widget.heroBadges,
              ),
              footerWidget: _buildViewerFooterCard(context),
              initialOrderConfig: widget.initialOrderConfig,
              onSaveAlbumOrder: widget.onSaveAlbumOrder,
              likesByPhotoId: widget.likesByPhotoId,
              ratingsByPhotoId: widget.ratingsByPhotoId,
              currentUserEmail: widget.currentUserEmail,
              onToggleLike: widget.onToggleLike,
              onUpdateRating: widget.onUpdateRating,
              onAssignAlbum: widget.onAssignAlbum,
              onDeletePhoto: widget.onDeletePhoto,
              onBulkAssignAlbum: widget.onBulkAssignAlbum,
              onBulkDeletePhotos: widget.onBulkDeletePhotos,
              onSetAlbumCover: widget.onSetAlbumCover == null
                  ? null
                  : (photo) async {
                      await widget.onSetAlbumCover!(photo);
                      if (mounted) {
                        setState(() {
                          _coverImageUrl = photo.largePreviewUrl ?? photo.thumbnailUrl;
                        });
                      }
                    },
              onSharePhoto: widget.onSharePhoto,
              getAssignedWondersForPhoto: widget.getAssignedWondersForPhoto,
              onAssignWonder: widget.onAssignWonder,
              onBulkAssignWonder: widget.onBulkAssignWonder,
              getEditForPhoto: widget.getEditForPhoto,
              onEditPhoto: widget.onEditPhoto,
              onAssignFranceZone: widget.onAssignFranceZone,
              getFranceZoneIdsForPhoto: widget.getFranceZoneIdsForPhoto,
            ),
          ),
        ],
      ),
    );
  }
}

class PhotoGridBody extends StatefulWidget {
  final List<PhotoItem> photos;
  final Map<String, AlbumNode> nodesById;
  final String gdriveUrl;
  final Widget? header;
  final Widget? heroBanner;
  final Widget? footerWidget;
  final AlbumOrderConfig? initialOrderConfig;
  final Future<void> Function(AlbumOrderConfig config)? onSaveAlbumOrder;
  final Map<int, List<PhotoLikeRecord>>? likesByPhotoId;
  final Map<int, PhotoRatingRecord>? ratingsByPhotoId;
  final String? currentUserEmail;
  final Future<void> Function(PhotoItem photo)? onToggleLike;
  final Future<void> Function(PhotoItem photo, int rating, PhotoFlagStatus status)? onUpdateRating;
  final Future<void> Function(PhotoItem photo, String albumId)? onAssignAlbum;
  final Future<void> Function(PhotoItem photo)? onDeletePhoto;
  final Future<void> Function(List<PhotoItem> photos, String albumId)? onBulkAssignAlbum;
  final Future<void> Function(List<PhotoItem> photos)? onBulkDeletePhotos;
  final Future<void> Function(PhotoItem photo)? onSetAlbumCover;
  final void Function(PhotoItem photo)? onSharePhoto;
  final List<WorldWonder> Function(int photoId)? getAssignedWondersForPhoto;
  final Future<void> Function(BuildContext context, PhotoItem photo)? onAssignWonder;
  final Future<bool> Function(BuildContext context, List<PhotoItem> photos)? onBulkAssignWonder;
  final PhotoEditSettings? Function(int photoId)? getEditForPhoto;
  final Future<void> Function(BuildContext context, PhotoItem photo)? onEditPhoto;
  final Future<bool> Function(BuildContext context, List<PhotoItem> photos)? onAssignFranceZone;
  final Set<String> Function(int photoId)? getFranceZoneIdsForPhoto;

  const PhotoGridBody({
    super.key,
    required this.photos,
    required this.nodesById,
    required this.gdriveUrl,
    this.header,
    this.heroBanner,
    this.footerWidget,
    this.initialOrderConfig,
    this.onSaveAlbumOrder,
    this.likesByPhotoId,
    this.ratingsByPhotoId,
    this.currentUserEmail,
    this.onToggleLike,
    this.onUpdateRating,
    this.onAssignAlbum,
    this.onDeletePhoto,
    this.onBulkAssignAlbum,
    this.onBulkDeletePhotos,
    this.onSetAlbumCover,
    this.onSharePhoto,
    this.getAssignedWondersForPhoto,
    this.onAssignWonder,
    this.onBulkAssignWonder,
    this.getEditForPhoto,
    this.onEditPhoto,
    this.onAssignFranceZone,
    this.getFranceZoneIdsForPhoto,
  });

  @override
  State<PhotoGridBody> createState() => _PhotoGridBodyState();
}

class _PhotoGridBodyState extends State<PhotoGridBody> {
  static const int _pageSize = 60;
  int _visibleCount = _pageSize;
  final ScrollController _scrollController = ScrollController();
  bool _isSelectionMode = false;
  final Set<int> _selectedPhotoIds = {};
  bool _filterLikedOnly = false;
  int _filterMinRating = 0;
  PhotoFlagStatus? _filterStatus;

  late AlbumSortMode _sortMode;
  late List<int> _customOrderIds;
  bool _isReorderMode = false;
  List<int> _draftCustomOrderIds = [];
  bool _isSavingOrder = false;

  @override
  void initState() {
    super.initState();
    _sortMode = widget.initialOrderConfig?.defaultMode ?? AlbumSortMode.captureDateDesc;
    _customOrderIds = List<int>.from(widget.initialOrderConfig?.customPhotoIds ?? const []);
    _scrollController.addListener(_onScroll);
  }

  List<PhotoItem> _getSortedAndFilteredPhotos() {
    final activeMode = _isReorderMode ? AlbumSortMode.custom : _sortMode;
    final activeOrder = _isReorderMode ? _draftCustomOrderIds : _customOrderIds;
    final sorted = AlbumOrderService.sortItems<PhotoItem>(
      items: widget.photos,
      mode: activeMode,
      customOrderIds: activeOrder,
      getId: (p) => p.id,
      getFilename: (p) => p.filename,
      getCaptureDate: (p) => p.captureDate,
      getDateFolder: (p) => p.dateFolder,
      getYear: (p) => p.year,
    );
    if (_isReorderMode) return sorted;

    final hasActiveFilter = _filterLikedOnly || _filterMinRating > 0 || _filterStatus != null;
    if (!hasActiveFilter) return sorted;

    return sorted.where((p) {
      if (_filterLikedOnly) {
        final likes = widget.likesByPhotoId?[p.id] ?? const <PhotoLikeRecord>[];
        if (likes.isEmpty) return false;
      }
      final rec = widget.ratingsByPhotoId?[p.id] ?? const PhotoRatingRecord();
      if (_filterMinRating > 0 && rec.rating < _filterMinRating) return false;
      if (_filterStatus != null && rec.status != _filterStatus) return false;
      return true;
    }).toList();
  }

  void _enterReorderMode() {
    final currentSorted = _getSortedAndFilteredPhotos();
    final allSorted = AlbumOrderService.sortItems<PhotoItem>(
      items: widget.photos,
      mode: _sortMode,
      customOrderIds: _customOrderIds,
      getId: (p) => p.id,
      getFilename: (p) => p.filename,
      getCaptureDate: (p) => p.captureDate,
      getDateFolder: (p) => p.dateFolder,
      getYear: (p) => p.year,
    );
    final baseIds = allSorted.isNotEmpty ? allSorted.map((p) => p.id).toList() : currentSorted.map((p) => p.id).toList();
    setState(() {
      _isSelectionMode = false;
      _selectedPhotoIds.clear();
      _filterLikedOnly = false;
      _filterMinRating = 0;
      _filterStatus = null;
      _draftCustomOrderIds = baseIds;
      _isReorderMode = true;
      _visibleCount = widget.photos.length;
    });
  }

  void _moveDraftPhoto(int draggedPhotoId, int targetIndex) {
    final fromIdx = _draftCustomOrderIds.indexOf(draggedPhotoId);
    if (fromIdx < 0 || fromIdx == targetIndex) return;
    setState(() {
      final moved = _draftCustomOrderIds.removeAt(fromIdx);
      final clampedTarget = targetIndex.clamp(0, _draftCustomOrderIds.length);
      _draftCustomOrderIds.insert(clampedTarget, moved);
    });
  }

  Future<void> _saveReorderChanges() async {
    if (widget.onSaveAlbumOrder == null || _isSavingOrder) return;
    setState(() => _isSavingOrder = true);
    try {
      final nextConfig = AlbumOrderConfig(
        defaultMode: AlbumSortMode.custom,
        customPhotoIds: List<int>.from(_draftCustomOrderIds),
      );
      await widget.onSaveAlbumOrder!(nextConfig);
      if (!mounted) return;
      setState(() {
        _sortMode = AlbumSortMode.custom;
        _customOrderIds = List<int>.from(_draftCustomOrderIds);
        _isReorderMode = false;
      });
    } finally {
      if (mounted) setState(() => _isSavingOrder = false);
    }
  }

  @override
  void didUpdateWidget(covariant PhotoGridBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photos != widget.photos) {
      if (_visibleCount > widget.photos.length && widget.photos.length > _pageSize) {
        _visibleCount = _pageSize;
      } else if (_visibleCount < _pageSize) {
        _visibleCount = _pageSize;
      }
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 600) {
      _loadMore();
    }
  }

  void _loadMore() {
    if (_visibleCount >= widget.photos.length) return;
    setState(() {
      _visibleCount = (_visibleCount + _pageSize).clamp(0, widget.photos.length);
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _toggleSelection(int photoId) {
    setState(() {
      if (_selectedPhotoIds.contains(photoId)) {
        _selectedPhotoIds.remove(photoId);
        if (_selectedPhotoIds.isEmpty) {
          _isSelectionMode = false;
        }
      } else {
        _isSelectionMode = true;
        _selectedPhotoIds.add(photoId);
      }
    });
  }

  Future<void> _promptBulkAssignAlbum(BuildContext context, List<PhotoItem> selectedPhotos) async {
    if (selectedPhotos.isEmpty) return;
    final selectedAlbumId = await showDuplicateToAlbumPickerDialog(
      context: context,
      nodesById: widget.nodesById,
      title: 'Dupliquer ${selectedPhotos.length} média(s) vers un album',
    );
    if (selectedAlbumId == null) return;
    if (widget.onBulkAssignAlbum != null) {
      await widget.onBulkAssignAlbum!(selectedPhotos, selectedAlbumId);
    } else if (widget.onAssignAlbum != null) {
      for (final p in selectedPhotos) {
        await widget.onAssignAlbum!(p, selectedAlbumId);
      }
    }
    if (mounted) {
      setState(() {
        _isSelectionMode = false;
        _selectedPhotoIds.clear();
      });
    }
  }

  Future<void> _confirmBulkDelete(BuildContext context, List<PhotoItem> selectedPhotos) async {
    if (selectedPhotos.isEmpty) return;
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: const Color(0xFFFFFFFF),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFEBDDC6)),
        ),
        title: Text(
          'Mettre ${selectedPhotos.length} média(s) à la corbeille ?',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
        ),
        content: const Text(
          'Ces photos/vidéos seront masquées de la galerie et des albums pour toute la famille.',
          style: TextStyle(fontSize: 12, color: Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text("Annuler", style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.delete_outline, size: 17),
            label: Text('Supprimer (${selectedPhotos.length})'),
            onPressed: () async {
              Navigator.of(dialogCtx).pop();
              if (widget.onBulkDeletePhotos != null) {
                await widget.onBulkDeletePhotos!(selectedPhotos);
              } else if (widget.onDeletePhoto != null) {
                for (final p in selectedPhotos) {
                  await widget.onDeletePhoto!(p);
                }
              }
              if (mounted) {
                setState(() {
                  final deletedIds = selectedPhotos.map((p) => p.id).toSet();
                  widget.photos.removeWhere((p) => deletedIds.contains(p.id));
                  _isSelectionMode = false;
                  _selectedPhotoIds.clear();
                });
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildReorderTile({
    required PhotoItem photo,
    required int index,
    required bool isWide,
    required Widget tileChild,
  }) {
    final decoratedTile = Stack(
      fit: StackFit.expand,
      children: [
        tileChild,
        Positioned(
          top: 6,
          left: 6,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white30),
            ),
            child: Text(
              '#${index + 1}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        Positioned(
          top: 6,
          right: 6,
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFF97316).withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.drag_indicator_rounded, size: 15, color: Colors.white),
          ),
        ),
      ],
    );

    final feedbackWidget = Material(
      color: Colors.transparent,
      elevation: 10,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: isWide ? 140 : 110,
        height: isWide ? 140 : 110,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (photo.thumbnailUrl != null)
              Image.network(photo.thumbnailUrl!, fit: BoxFit.cover)
            else
              Container(color: const Color(0xFF1E293B)),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFF97316), width: 3),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ],
        ),
      ),
    );

    final childWhenDragging = Opacity(
      opacity: 0.28,
      child: decoratedTile,
    );

    return DragTarget<int>(
      key: ValueKey('reorder_${photo.id}'),
      onWillAcceptWithDetails: (details) => details.data != photo.id,
      onAcceptWithDetails: (details) => _moveDraftPhoto(details.data, index),
      builder: (context, candidateData, rejectedData) {
        final isHovered = candidateData.isNotEmpty;
        final wrapped = AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: isHovered
                ? Border.all(color: const Color(0xFFF97316), width: 3)
                : Border.all(color: const Color(0xFFFDBA74).withValues(alpha: 0.55), width: 1.5),
            boxShadow: isHovered
                ? [
                    BoxShadow(
                      color: const Color(0xFFF97316).withValues(alpha: 0.35),
                      blurRadius: 12,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: decoratedTile,
        );

        if (isWide) {
          return Draggable<int>(
            data: photo.id,
            feedback: feedbackWidget,
            childWhenDragging: childWhenDragging,
            child: MouseRegion(
              cursor: SystemMouseCursors.grab,
              child: wrapped,
            ),
          );
        }
        return LongPressDraggable<int>(
          data: photo.id,
          delay: const Duration(milliseconds: 180),
          feedback: feedbackWidget,
          childWhenDragging: childWhenDragging,
          child: wrapped,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final allPhotos = widget.photos;
    if (allPhotos.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.image_not_supported_outlined, size: 48, color: Color(0xFFCBD5E1)),
              const SizedBox(height: 12),
              const Text("Aucun média disponible", style: TextStyle(color: Color(0xFF94A3B8))),
              if (widget.footerWidget != null) widget.footerWidget!,
            ],
          ),
        ),
      );
    }

    final hasFilterBar = true;
    final hasActiveFilter = !_isReorderMode && (_filterLikedOnly || _filterMinRating > 0 || _filterStatus != null);
    final photos = _getSortedAndFilteredPhotos();

    final displayCount = _isReorderMode
        ? photos.length
        : (_visibleCount < photos.length ? _visibleCount : photos.length);
    final supportsBulk = !_isReorderMode &&
        (widget.onAssignAlbum != null ||
            widget.onDeletePhoto != null ||
            widget.onBulkAssignAlbum != null ||
            widget.onBulkDeletePhotos != null ||
            widget.onBulkAssignWonder != null);
    final selectedPhotos = photos.where((p) => _selectedPhotoIds.contains(p.id)).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 900;
        final crossAxisCount = isWide
            ? (constraints.maxWidth / 210).clamp(3, 7).toInt()
            : (constraints.maxWidth / 130).clamp(2, 6).toInt();
        final gridSpacing = isWide ? 10.0 : 6.0;
        final gridPadding = isWide ? 16.0 : 8.0;
        return Column(
          children: [
            if (widget.header != null) widget.header!,
            if (hasFilterBar && !_isReorderMode)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: const BoxDecoration(
                  color: Color(0xFFFFFFFF),
                  border: Border(bottom: BorderSide(color: Color(0xFFF1E6D2))),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      // Filtre de tri (Date, Alphabétique, Ordre personnalisé)
                      PopupMenuButton<AlbumSortMode>(
                        tooltip: 'Ordre d\'affichage',
                        onSelected: (mode) async {
                          setState(() => _sortMode = mode);
                          if (widget.onSaveAlbumOrder != null) {
                            await widget.onSaveAlbumOrder!(
                              AlbumOrderConfig(
                                defaultMode: mode,
                                customPhotoIds: _customOrderIds,
                              ),
                            );
                          }
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: AlbumSortMode.captureDateDesc,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.schedule_rounded,
                                  size: 17,
                                  color: _sortMode == AlbumSortMode.captureDateDesc ? const Color(0xFFF97316) : const Color(0xFF64748B),
                                ),
                                const SizedBox(width: 8),
                                const Text('Date de prise de vue (récent → ancien)'),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: AlbumSortMode.captureDateAsc,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.history_rounded,
                                  size: 17,
                                  color: _sortMode == AlbumSortMode.captureDateAsc ? const Color(0xFFF97316) : const Color(0xFF64748B),
                                ),
                                const SizedBox(width: 8),
                                const Text('Date de prise de vue (ancien → récent)'),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: AlbumSortMode.alphabetical,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.sort_by_alpha_rounded,
                                  size: 17,
                                  color: _sortMode == AlbumSortMode.alphabetical ? const Color(0xFFF97316) : const Color(0xFF64748B),
                                ),
                                const SizedBox(width: 8),
                                const Text('Alphabétique (A → Z)'),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: AlbumSortMode.custom,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.auto_awesome_rounded,
                                  size: 17,
                                  color: _sortMode == AlbumSortMode.custom ? const Color(0xFFF97316) : const Color(0xFF64748B),
                                ),
                                const SizedBox(width: 8),
                                const Text('Ordre personnalisé'),
                              ],
                            ),
                          ),
                        ],
                        child: Chip(
                          avatar: const Icon(Icons.sort_rounded, size: 15, color: Color(0xFFF97316)),
                          label: Text(
                            _sortMode.shortLabel,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF9A3412),
                            ),
                          ),
                          backgroundColor: const Color(0xFFFFF7ED),
                          side: const BorderSide(color: Color(0xFFFDBA74)),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                      if (widget.onSaveAlbumOrder != null) ...[
                        const SizedBox(width: 6),
                        ActionChip(
                          avatar: const Icon(Icons.drag_indicator_rounded, size: 15, color: Color(0xFF7C3AED)),
                          label: const Text(
                            'Réorganiser',
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF5B21B6)),
                          ),
                          backgroundColor: const Color(0xFFF5F3FF),
                          side: const BorderSide(color: Color(0xFFC4B5FD)),
                          visualDensity: VisualDensity.compact,
                          onPressed: _enterReorderMode,
                        ),
                      ],
                      if (widget.likesByPhotoId != null) ...[
                        const SizedBox(width: 6),
                        FilterChip(
                          avatar: Icon(
                            _filterLikedOnly ? Icons.favorite : Icons.favorite_border,
                            size: 14,
                            color: _filterLikedOnly ? Colors.white : const Color(0xFFF43F5E),
                          ),
                          label: Text(
                            'Likées',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: _filterLikedOnly ? Colors.white : const Color(0xFF475569),
                              fontWeight: _filterLikedOnly ? FontWeight.bold : FontWeight.w500,
                            ),
                          ),
                          selected: _filterLikedOnly,
                          selectedColor: const Color(0xFFF43F5E),
                          backgroundColor: const Color(0xFFF6EFE2),
                          visualDensity: VisualDensity.compact,
                          onSelected: (v) => setState(() => _filterLikedOnly = v),
                        ),
                      ],
                      if (widget.ratingsByPhotoId != null) ...[
                        const SizedBox(width: 6),
                        FilterChip(
                          avatar: Icon(
                            _filterMinRating > 0 ? Icons.star_rounded : Icons.star_border_rounded,
                            size: 15,
                            color: _filterMinRating > 0 ? const Color(0xFFB45309) : const Color(0xFFF59E0B),
                          ),
                          label: Text(
                            'Étoilées',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: _filterMinRating > 0 ? FontWeight.bold : FontWeight.w500,
                              color: _filterMinRating > 0 ? const Color(0xFFB45309) : const Color(0xFF475569),
                            ),
                          ),
                          selected: _filterMinRating > 0,
                          selectedColor: const Color(0xFFFEF3C7),
                          backgroundColor: const Color(0xFFF6EFE2),
                          visualDensity: VisualDensity.compact,
                          onSelected: (v) => setState(() => _filterMinRating = v ? 1 : 0),
                        ),
                        const SizedBox(width: 6),
                        PopupMenuButton<PhotoFlagStatus?>(
                          tooltip: 'Filtrer par statut',
                          onSelected: (v) => setState(() => _filterStatus = v),
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: null, child: Text('Tous les statuts')),
                            PopupMenuItem(value: PhotoFlagStatus.pick, child: Text('✓ Validées')),
                            PopupMenuItem(value: PhotoFlagStatus.choose, child: Text('? À choisir')),
                            PopupMenuItem(value: PhotoFlagStatus.neutral, child: Text('○ Neutres')),
                            PopupMenuItem(value: PhotoFlagStatus.reject, child: Text('✕ Rejetées')),
                          ],
                          child: Chip(
                            avatar: Icon(
                              _filterStatus == PhotoFlagStatus.pick
                                  ? Icons.flag_rounded
                                  : _filterStatus == PhotoFlagStatus.choose
                                      ? Icons.question_mark_rounded
                                      : (_filterStatus == PhotoFlagStatus.reject
                                          ? Icons.close_rounded
                                          : Icons.outlined_flag_rounded),
                              size: 15,
                              color: _filterStatus == PhotoFlagStatus.pick
                                  ? const Color(0xFF10B981)
                                  : _filterStatus == PhotoFlagStatus.choose
                                      ? const Color(0xFF8B5CF6)
                                      : (_filterStatus == PhotoFlagStatus.reject
                                          ? const Color(0xFFEF4444)
                                          : const Color(0xFF64748B)),
                            ),
                            label: Text(
                              _filterStatus == null
                                  ? 'Statut'
                                  : (_filterStatus == PhotoFlagStatus.pick
                                      ? 'Validées'
                                      : (_filterStatus == PhotoFlagStatus.choose
                                          ? 'À choisir'
                                          : (_filterStatus == PhotoFlagStatus.reject ? 'Rejetées' : 'Neutres'))),
                              style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                            ),
                            backgroundColor: const Color(0xFFF6EFE2),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                        if (widget.onUpdateRating != null &&
                            ComparePhotosHelper.findConsecutiveGroups<PhotoItem>(
                              photos,
                              (p) =>
                                  (widget.ratingsByPhotoId?[p.id]?.status ?? PhotoFlagStatus.neutral) ==
                                  PhotoFlagStatus.choose,
                            ).isNotEmpty) ...[
                          const SizedBox(width: 6),
                          ActionChip(
                            avatar: const Icon(Icons.compare_rounded, size: 15, color: Colors.white),
                            label: const Text(
                              'Comparer ?',
                              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                            backgroundColor: const Color(0xFF7C3AED),
                            visualDensity: VisualDensity.compact,
                            onPressed: () async {
                              final changed = await _promptAndLaunchCompare(
                                context: context,
                                orderedPhotos: photos,
                                ratingsByPhotoId: widget.ratingsByPhotoId,
                                onUpdateRating: widget.onUpdateRating!,
                              );
                              if (changed && mounted) setState(() {});
                            },
                          ),
                        ],
                      ],
                      if (hasActiveFilter) ...[
                        const SizedBox(width: 6),
                        ActionChip(
                          label: Text(
                            'Réinit. (${photos.length}/${allPhotos.length})',
                            style: const TextStyle(fontSize: 11, color: Color(0xFFEA580C), fontWeight: FontWeight.w600),
                          ),
                          backgroundColor: const Color(0xFFFFEDD5),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(() {
                            _filterLikedOnly = false;
                            _filterMinRating = 0;
                            _filterStatus = null;
                          }),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            if (_isReorderMode)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: const BoxDecoration(
                  color: Color(0xFFFFF7ED),
                  border: Border(bottom: BorderSide(color: Color(0xFFFDBA74))),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.drag_indicator_rounded, color: Color(0xFFF97316), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isWide
                            ? 'Mode réorganisation : glissez-déposez les photos pour choisir leur ordre'
                            : 'Maintenez puis glissez une photo pour la déplacer',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF9A3412)),
                      ),
                    ),
                    TextButton(
                      onPressed: _isSavingOrder
                          ? null
                          : () => setState(() => _isReorderMode = false),
                      child: const Text('Annuler', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                    ),
                    const SizedBox(width: 4),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFF97316),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                      onPressed: _isSavingOrder ? null : _saveReorderChanges,
                      icon: _isSavingOrder
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.check_rounded, size: 16),
                      label: const Text('Enregistrer', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            if (supportsBulk)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _isSelectionMode ? const Color(0xFF0C4A6E).withValues(alpha: 0.45) : const Color(0xFFFFF7E8),
                  border: const Border(bottom: BorderSide(color: Color(0xFFF1E6D2))),
                ),
                child: Row(
                  children: [
                    if (_isSelectionMode) ...[
                      Text(
                        '${selectedPhotos.length} sélectionné(s)',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF7DD3FC)),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            if (selectedPhotos.length == photos.length) {
                              _selectedPhotoIds.clear();
                            } else {
                              _selectedPhotoIds.addAll(photos.map((p) => p.id));
                            }
                          });
                        },
                        child: Text(
                          selectedPhotos.length == photos.length ? 'Aucun' : 'Tout sélect. (${photos.length})',
                          style: const TextStyle(fontSize: 12, color: Color(0xFF0EA5E9)),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => setState(() {
                          _isSelectionMode = false;
                          _selectedPhotoIds.clear();
                        }),
                        icon: const Icon(Icons.close, size: 15, color: Color(0xFF475569)),
                        label: const Text('Annuler', style: TextStyle(fontSize: 12, color: Color(0xFF475569))),
                      ),
                    ] else ...[
                      Text(
                        'Appui long ou bouton pour sélectionner',
                        style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF0EA5E9),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => setState(() => _isSelectionMode = true),
                        icon: const Icon(Icons.checklist_rounded, size: 16),
                        label: const Text('Sélectionner', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ],
                ),
              ),
            Expanded(
              child: NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (notification.metrics.pixels >= notification.metrics.maxScrollExtent - 600) {
                    _loadMore();
                  }
                  return false;
                },
                child: CustomScrollView(
                  controller: _scrollController,
                  cacheExtent: 250,
                  slivers: [
                    if (widget.heroBanner != null && !_isReorderMode)
                      SliverToBoxAdapter(child: widget.heroBanner!),
                    SliverPadding(
                      padding: EdgeInsets.all(gridPadding),
                      sliver: SliverGrid(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          crossAxisSpacing: gridSpacing,
                          mainAxisSpacing: gridSpacing,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, idx) {
                            final photo = photos[idx];
                            final photoLikes = widget.likesByPhotoId?[photo.id] ?? const <PhotoLikeRecord>[];
                            final isLikedByMe = widget.currentUserEmail != null &&
                                photoLikes.any((l) => l.userEmail == widget.currentUserEmail);
                            final ratingRec = widget.ratingsByPhotoId?[photo.id] ?? const PhotoRatingRecord();
                            final isSelected = _selectedPhotoIds.contains(photo.id);
                            final tile = _PhotoGridTile(
                              key: ValueKey(photo.id),
                              photo: photo,
                              editSettings: widget.getEditForPhoto?.call(photo.id),
                              likeCount: photoLikes.length,
                              isLikedByMe: isLikedByMe,
                              rating: ratingRec.rating,
                              flagStatus: ratingRec.status,
                              isSelectionMode: _isSelectionMode,
                              isSelected: isSelected,
                              onLongPress: (!_isReorderMode && supportsBulk) ? () => _toggleSelection(photo.id) : null,
                              onToggleLike: (!_isReorderMode && widget.onToggleLike != null)
                                  ? () async {
                                      await widget.onToggleLike!(photo);
                                      if (mounted) setState(() {});
                                    }
                                  : null,
                              onTap: _isReorderMode
                                  ? () {}
                                  : () {
                                      if (_isSelectionMode) {
                                        _toggleSelection(photo.id);
                                      } else {
                                        _openLightbox(context, photo);
                                      }
                                    },
                            );
                            if (_isReorderMode) {
                              return _buildReorderTile(
                                photo: photo,
                                index: idx,
                                isWide: isWide,
                                tileChild: tile,
                              );
                            }
                            return tile;
                          },
                          childCount: displayCount,
                        ),
                      ),
                    ),
                    if (widget.footerWidget != null && !_isReorderMode)
                      SliverToBoxAdapter(child: widget.footerWidget!),
                  ],
                ),
              ),
            ),
            if (_isSelectionMode && selectedPhotos.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: const BoxDecoration(
                  color: Color(0xFFFFFFFF),
                  border: Border(top: BorderSide(color: Color(0xFFEBDDC6))),
                ),
                child: SafeArea(
                  top: false,
                  child: Builder(
                    builder: (barCtx) {
                      final canAlbum = widget.onAssignAlbum != null || widget.onBulkAssignAlbum != null;
                      final imageCount = selectedPhotos.where((p) => !p.isVideo).length;
                      final canWonder = widget.onBulkAssignWonder != null && imageCount > 0;
                      final canFrance = widget.onAssignFranceZone != null && selectedPhotos.isNotEmpty;
                      final canDelete = widget.onDeletePhoto != null || widget.onBulkDeletePhotos != null;
                      final buttons = <Widget>[
                        if (canAlbum)
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF0EA5E9),
                                side: const BorderSide(color: Color(0xFFF97316)),
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 11),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: () => _promptBulkAssignAlbum(barCtx, selectedPhotos),
                              icon: const Icon(Icons.copy_all_rounded, size: 15),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('Dupliquer (${selectedPhotos.length})', style: const TextStyle(fontSize: 12)),
                              ),
                            ),
                          ),
                        if (canWonder)
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFD97706),
                                backgroundColor: const Color(0xFFFFFBEB),
                                side: const BorderSide(color: Color(0xFFF59E0B)),
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 11),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: () async {
                                final assigned = await widget.onBulkAssignWonder!(barCtx, selectedPhotos);
                                if (assigned && mounted) {
                                  setState(() {
                                    _isSelectionMode = false;
                                    _selectedPhotoIds.clear();
                                  });
                                }
                              },
                              icon: const Icon(Icons.account_balance_rounded, size: 15),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('Merveille ($imageCount)', style: const TextStyle(fontSize: 12)),
                              ),
                            ),
                          ),
                        if (canFrance)
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF0284C7),
                                backgroundColor: const Color(0xFFF0F9FF),
                                side: const BorderSide(color: Color(0xFF38BDF8)),
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 11),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: () async {
                                final assigned = await widget.onAssignFranceZone!(barCtx, selectedPhotos);
                                if (assigned && mounted) {
                                  setState(() {
                                    _isSelectionMode = false;
                                    _selectedPhotoIds.clear();
                                  });
                                }
                              },
                              icon: const Icon(Icons.location_on_outlined, size: 15),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('France (${selectedPhotos.length})', style: const TextStyle(fontSize: 12)),
                              ),
                            ),
                          ),
                        if (canDelete)
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFEF4444),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 11),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: () => _confirmBulkDelete(barCtx, selectedPhotos),
                              icon: const Icon(Icons.delete_outline, size: 15),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('Suppr. (${selectedPhotos.length})', style: const TextStyle(fontSize: 12)),
                              ),
                            ),
                          ),
                      ];
                      final spaced = <Widget>[];
                      for (var i = 0; i < buttons.length; i++) {
                        if (i > 0) spaced.add(const SizedBox(width: 8));
                        spaced.add(buttons[i]);
                      }
                      return Row(children: spaced);
                    },
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _copyImageUrl(BuildContext context, String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      const SnackBar(
        backgroundColor: Color(0xFF1E293B),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle_outline, color: Color(0xFF4ADE80), size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                "URL de l'image copiée dans le presse-papiers",
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _launchDriveUrl(BuildContext context, String url) async {
    try {
      final uri = Uri.parse(url);
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFFFFFFF),
          content: Text("Impossible d'ouvrir le lien Drive : $e", style: const TextStyle(color: Colors.white)),
        ),
      );
    }
  }

  void _openFullScreenZoom(BuildContext context, PhotoItem photo, String fileViewUrl) {
    final orderedPhotos = _getSortedAndFilteredPhotos();
    final gallery = orderedPhotos.where((p) => !p.isVideo && (p.largePreviewUrl ?? p.thumbnailUrl) != null).toList();
    var initialIdx = gallery.indexWhere((p) => p.id == photo.id);
    if (initialIdx < 0) {
      final fallbackUrl = photo.largePreviewUrl ?? photo.thumbnailUrl;
      if (fallbackUrl == null) {
        _launchDriveUrl(context, fileViewUrl);
        return;
      }
      gallery.insert(0, photo);
      initialIdx = 0;
    }

    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black.withValues(alpha: 0.96),
        pageBuilder: (_, __, ___) => _FullScreenPhotoViewer(
          photos: gallery,
          initialIndex: initialIdx,
          defaultGdriveUrl: widget.gdriveUrl,
          onLaunchDrive: _launchDriveUrl,
          likesByPhotoId: widget.likesByPhotoId,
          ratingsByPhotoId: widget.ratingsByPhotoId,
          currentUserEmail: widget.currentUserEmail,
          onToggleLike: widget.onToggleLike,
          onUpdateRating: widget.onUpdateRating,
          onSharePhoto: widget.onSharePhoto,
          getAssignedWondersForPhoto: widget.getAssignedWondersForPhoto,
          onAssignWonder: widget.onAssignWonder,
          getEditForPhoto: widget.getEditForPhoto,
          onEditPhoto: widget.onEditPhoto,
          onAssignFranceZone: widget.onAssignFranceZone,
          getFranceZoneIdsForPhoto: widget.getFranceZoneIdsForPhoto,
          onDuplicateToAlbum: widget.onAssignAlbum == null ? null : _promptPickAlbumForPhoto,
        ),
      ),
    );
  }

  Widget _buildRatingAndStatusBar(PhotoItem photo, void Function(VoidCallback) setInnerState) {
    if (widget.ratingsByPhotoId == null || widget.onUpdateRating == null) {
      return const SizedBox.shrink();
    }
    final current = widget.ratingsByPhotoId?[photo.id] ?? const PhotoRatingRecord();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF6EFE2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFEBDDC6)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FilterChip(
                avatar: Icon(
                  current.isStarred ? Icons.star_rounded : Icons.star_border_rounded,
                  color: current.isStarred ? const Color(0xFFD97706) : const Color(0xFF64748B),
                  size: 20,
                ),
                label: Text(
                  current.isStarred ? 'Étoilée ★' : 'Ajouter une étoile',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: current.isStarred ? const Color(0xFFB45309) : const Color(0xFF475569),
                  ),
                ),
                selected: current.isStarred,
                selectedColor: const Color(0xFFFEF3C7),
                backgroundColor: Colors.white,
                side: BorderSide(
                  color: current.isStarred ? const Color(0xFFF59E0B) : const Color(0xFFCBD5E1),
                ),
                onSelected: widget.onUpdateRating == null
                    ? null
                    : (selected) async {
                        await widget.onUpdateRating!(photo, selected ? 1 : 0, current.status);
                        setInnerState(() {});
                        if (mounted) setState(() {});
                      },
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: const Center(child: Text('✓ Validée', style: TextStyle(fontSize: 11.5))),
                  selected: current.status == PhotoFlagStatus.pick,
                  selectedColor: const Color(0xFFD1FAE5),
                  onSelected: widget.onUpdateRating == null
                      ? null
                      : (_) async {
                          await widget.onUpdateRating!(photo, current.rating, PhotoFlagStatus.pick);
                          setInnerState(() {});
                          if (mounted) setState(() {});
                        },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: ChoiceChip(
                  label: const Center(child: Text('○ Neutre', style: TextStyle(fontSize: 11.5))),
                  selected: current.status == PhotoFlagStatus.neutral,
                  selectedColor: const Color(0xFFE2E8F0),
                  onSelected: widget.onUpdateRating == null
                      ? null
                      : (_) async {
                          await widget.onUpdateRating!(photo, current.rating, PhotoFlagStatus.neutral);
                          setInnerState(() {});
                          if (mounted) setState(() {});
                        },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: ChoiceChip(
                  label: const Center(child: Text('✕ Rejetée', style: TextStyle(fontSize: 11.5))),
                  selected: current.status == PhotoFlagStatus.reject,
                  selectedColor: const Color(0xFFFEE2E2),
                  onSelected: widget.onUpdateRating == null
                      ? null
                      : (_) async {
                          await widget.onUpdateRating!(photo, current.rating, PhotoFlagStatus.reject);
                          setInnerState(() {});
                          if (mounted) setState(() {});
                        },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openLightbox(BuildContext context, PhotoItem photo) {
    final isWide = MediaQuery.of(context).size.width >= 900;
    final photoAlbumNames = photo.albums
        .map((id) => widget.nodesById[id]?.name)
        .where((name) => name != null)
        .cast<String>()
        .toList();
    final sizeMo = (photo.fileSize / (1024 * 1024)).toStringAsFixed(1);
    final fileViewUrl = photo.getDriveViewUrl(widget.gdriveUrl);
    var copiedLightUrl = false;

    if (isWide) {
      showDialog(
        context: context,
        builder: (dialogCtx) => StatefulBuilder(
          builder: (_, setInnerState) => Dialog(
          backgroundColor: const Color(0xFFFFFFFF),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFEBDDC6)),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920, maxHeight: 860),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          photo.filename,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        tooltip: "Agrandir en plein écran",
                        icon: const Icon(Icons.fullscreen, color: Color(0xFF0EA5E9)),
                        onPressed: () => _openFullScreenZoom(context, photo, fileViewUrl),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Color(0xFF475569)),
                        onPressed: () => Navigator.of(dialogCtx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (photo.largePreviewUrl != null)
                    Flexible(
                      child: GestureDetector(
                        onTap: () {
                          if (photo.isVideo) {
                            _launchDriveUrl(context, fileViewUrl);
                          } else {
                            _openFullScreenZoom(context, photo, fileViewUrl);
                          }
                        },
                        child: MouseRegion(
                          cursor: SystemMouseCursors.zoomIn,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              constraints: const BoxConstraints(maxHeight: 520),
                              color: Colors.black45,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Image.network(
                                    photo.largePreviewUrl!,
                                    fit: BoxFit.contain,
                                    loadingBuilder: (ctx, child, progress) {
                                      if (progress == null) return child;
                                      return const Center(
                                        child: Padding(
                                          padding: EdgeInsets.all(32),
                                          child: CircularProgressIndicator(color: Color(0xFF0EA5E9)),
                                        ),
                                      );
                                    },
                                    errorBuilder: (ctx, err, stack) => const SizedBox.shrink(),
                                  ),
                                  if (photo.isVideo)
                                    Container(
                                      width: 56,
                                      height: 56,
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.6),
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Color(0xFF94A3B8)),
                                      ),
                                      child: const Icon(Icons.play_arrow, color: Colors.white, size: 34),
                                    )
                                  else
                                    Positioned(
                                      bottom: 8,
                                      right: 8,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(alpha: 0.65),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.zoom_out_map, size: 13, color: Color(0xFF475569)),
                                            SizedBox(width: 4),
                                            Text("Cliquer pour agrandir", style: TextStyle(fontSize: 10, color: Color(0xFF475569))),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 16,
                    runSpacing: 6,
                    children: [
                      Text("Type : ${photo.isVideo ? 'Vidéo' : 'Photo'}",
                          style: TextStyle(fontSize: 12, color: photo.isVideo ? const Color(0xFFFBBF24) : const Color(0xFF0EA5E9), fontWeight: FontWeight.w600)),
                      Text("Date : ${photo.captureDate.isNotEmpty ? photo.captureDate : 'Non renseignée'}",
                          style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
                      Text("Taille : $sizeMo Mo (${photo.width} × ${photo.height} px)",
                          style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
                      if (photo.cameraModel != null && photo.cameraModel!.isNotEmpty)
                        Text("Appareil : ${photo.cameraModel}", style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
                      if (photo.country != null && photo.country!.isNotEmpty)
                        Text("Lieu : ${photo.city != null && photo.city!.isNotEmpty ? '${photo.city}, ' : ''}${photo.country}",
                            style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
                      if (photo.addedByName != null && photo.addedByName!.isNotEmpty)
                        Text("Ajouté par : ${photo.addedByName}",
                            style: const TextStyle(fontSize: 12, color: Color(0xFF0EA5E9), fontWeight: FontWeight.w600)),
                      Text("Statut Drive : ${photo.driveId != null ? '✔ Synchronisé en HD' : '⏳ Non chargé sur Drive'}",
                          style: TextStyle(fontSize: 12, color: photo.driveId != null ? const Color(0xFF4ADE80) : const Color(0xFFFBBF24))),
                    ],
                  ),
                  if ((widget.likesByPhotoId?[photo.id] ?? const []).isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(Icons.favorite, size: 15, color: Color(0xFFF43F5E)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            "Aimé par : ${(widget.likesByPhotoId![photo.id]!).map((l) => l.userName).join(', ')}",
                            style: const TextStyle(fontSize: 12, color: Color(0xFFFDA4AF), fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (!photo.isVideo && photoAlbumNames.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: photoAlbumNames
                          .map((name) => Chip(
                                label: Text(name, style: const TextStyle(fontSize: 11)),
                                backgroundColor: const Color(0xFFF6EFE2),
                                visualDensity: VisualDensity.compact,
                              ))
                          .toList(),
                    ),
                  ],
                  const SizedBox(height: 16),
                  const SizedBox(height: 12),
                  _buildRatingAndStatusBar(photo, setInnerState),
                  Row(
                    children: [
                      if (widget.onToggleLike != null) ...[
                        Builder(
                          builder: (_) {
                            final likes = widget.likesByPhotoId?[photo.id] ?? const <PhotoLikeRecord>[];
                            final isLiked = widget.currentUserEmail != null &&
                                likes.any((l) => l.userEmail == widget.currentUserEmail);
                            return OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: isLiked ? Colors.white : const Color(0xFFF43F5E),
                                backgroundColor: isLiked ? const Color(0xFFE11D48) : Colors.transparent,
                                side: const BorderSide(color: Color(0xFFF43F5E)),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              icon: Icon(isLiked ? Icons.favorite : Icons.favorite_border, size: 17),
                              label: Text("J'aime (${likes.length})", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              onPressed: () async {
                                Navigator.of(dialogCtx).pop();
                                await widget.onToggleLike!(photo);
                              },
                            );
                          },
                        ),
                        const SizedBox(width: 10),
                      ],
                      if (widget.onAssignAlbum != null)
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF0EA5E9),
                              side: const BorderSide(color: Color(0xFFF97316)),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.copy_all_rounded, size: 17),
                            label: const Text("Dupliquer vers un album", style: TextStyle(fontSize: 12)),
                            onPressed: () {
                              Navigator.of(dialogCtx).pop();
                              _promptPickAlbumForPhoto(context, photo);
                            },
                          ),
                        ),
                      if (widget.onAssignAlbum != null && widget.onDeletePhoto != null)
                        const SizedBox(width: 10),
                      if (widget.onDeletePhoto != null)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFF87171),
                            side: const BorderSide(color: Color(0xFFEF4444)),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.delete_outline, size: 17),
                          label: const Text("Corbeille", style: TextStyle(fontSize: 12)),
                          onPressed: () async {
                            Navigator.of(dialogCtx).pop();
                            await widget.onDeletePhoto!(photo);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (widget.onSharePhoto != null) ...[
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF7C3AED),
                        side: const BorderSide(color: Color(0xFF7C3AED)),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.share_rounded, size: 17),
                      label: const Text("Partager cette photo", style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      onPressed: () {
                        Navigator.of(dialogCtx).pop();
                        widget.onSharePhoto!(photo);
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (widget.onSetAlbumCover != null && !photo.isVideo) ...[
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0EA5E9),
                        side: const BorderSide(color: Color(0xFF0EA5E9)),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.photo_album_outlined, size: 17),
                      label: const Text("Mettre en couverture d'album", style: TextStyle(fontSize: 12.5)),
                      onPressed: () async {
                        Navigator.of(dialogCtx).pop();
                        await widget.onSetAlbumCover!(photo);
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (widget.onAssignWonder != null && !photo.isVideo) ...[
                    Builder(
                      builder: (_) {
                        final wonders = widget.getAssignedWondersForPhoto?.call(photo.id) ?? const <WorldWonder>[];
                        final label = wonders.isEmpty
                            ? 'Assigner à une merveille du monde'
                            : '🏛️ ${wonders.map((w) => w.name).join(', ')}';
                        return OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: wonders.isEmpty ? const Color(0xFFD97706) : const Color(0xFF059669),
                            backgroundColor: wonders.isEmpty
                                ? Colors.transparent
                                : const Color(0xFF10B981).withValues(alpha: 0.08),
                            side: BorderSide(
                              color: wonders.isEmpty ? const Color(0xFFF59E0B) : const Color(0xFF10B981),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.account_balance_rounded, size: 17),
                          label: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                          onPressed: () async {
                            Navigator.of(dialogCtx).pop();
                            await widget.onAssignWonder!(context, photo);
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                  Row(
                    children: [
                      if (!photo.isVideo && photo.largePreviewUrl != null) ...[
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF0EA5E9),
                              side: const BorderSide(color: Color(0xFF0EA5E9)),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.photo_size_select_large_rounded, size: 17),
                            label: const Text("Télécharger Light", style: TextStyle(fontSize: 12.5)),
                            onPressed: () => _launchDriveUrl(dialogCtx, photo.largePreviewUrl!),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Tooltip(
                          message: "Copier l'URL de l'image (Light)",
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: copiedLightUrl ? const Color(0xFF10B981) : const Color(0xFF0EA5E9),
                              side: BorderSide(
                                color: copiedLightUrl ? const Color(0xFF10B981) : const Color(0xFF0EA5E9),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: Icon(
                              copiedLightUrl ? Icons.check_rounded : Icons.copy_rounded,
                              size: 16,
                            ),
                            label: Text(
                              copiedLightUrl ? "Copié !" : "Copier",
                              style: const TextStyle(fontSize: 12.5),
                            ),
                            onPressed: () async {
                              await _copyImageUrl(dialogCtx, photo.largePreviewUrl!);
                              if (!dialogCtx.mounted) return;
                              setInnerState(() => copiedLightUrl = true);
                              Future<void>.delayed(const Duration(seconds: 2), () {
                                if (dialogCtx.mounted) {
                                  setInnerState(() => copiedLightUrl = false);
                                }
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFF97316),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: Icon(photo.isVideo ? Icons.play_circle_outline : Icons.download_rounded, size: 18),
                          label: Text(
                            photo.isVideo
                                ? (photo.driveId != null ? "Lire la vidéo HD" : "Ouvrir Drive")
                                : "Télécharger la version HD originale",
                            style: const TextStyle(fontSize: 12.5),
                          ),
                          onPressed: () => _launchDriveUrl(
                            dialogCtx,
                            photo.driveId != null && !photo.isVideo
                                ? 'https://drive.google.com/uc?export=download&id=${photo.driveId}'
                                : fileViewUrl,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFFFFFFF),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (_, setSheetState) {
            return DraggableScrollableSheet(
              initialChildSize: 0.78,
              maxChildSize: 0.95,
              minChildSize: 0.4,
              expand: false,
              builder: (context, scrollController) {
            return ListView(
              controller: scrollController,
              padding: const EdgeInsets.all(20),
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (photo.largePreviewUrl != null)
                  GestureDetector(
                    onTap: () {
                      if (photo.isVideo) {
                        _launchDriveUrl(sheetCtx, fileViewUrl);
                      } else {
                        _openFullScreenZoom(sheetCtx, photo, fileViewUrl);
                      }
                    },
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        constraints: const BoxConstraints(maxHeight: 360),
                        color: Colors.black38,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Image.network(
                              photo.largePreviewUrl!,
                              fit: BoxFit.contain,
                              loadingBuilder: (ctx, child, progress) {
                                if (progress == null) return child;
                                return const Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(32),
                                    child: CircularProgressIndicator(color: Color(0xFF0EA5E9)),
                                  ),
                                );
                              },
                              errorBuilder: (ctx, err, stack) => const SizedBox.shrink(),
                            ),
                            if (photo.isVideo)
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.6),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Color(0xFF94A3B8)),
                                ),
                                child: const Icon(Icons.play_arrow, color: Colors.white, size: 32),
                              )
                            else
                              Positioned(
                                bottom: 8,
                                right: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.zoom_out_map, size: 13, color: Color(0xFF475569)),
                                      SizedBox(width: 4),
                                      Text("Toucher pour agrandir", style: TextStyle(fontSize: 10, color: Color(0xFF475569))),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                Text(photo.filename, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text("Type : ${photo.isVideo ? 'Vidéo' : 'Photo'}",
                    style: TextStyle(fontSize: 12, color: photo.isVideo ? const Color(0xFFFBBF24) : const Color(0xFF0EA5E9), fontWeight: FontWeight.w600)),
                Text("Date : ${photo.captureDate.isNotEmpty ? photo.captureDate : 'Non renseignée'}",
                    style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
                Text("Taille : $sizeMo Mo (${photo.width} × ${photo.height} px)",
                    style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
                if (photo.cameraModel != null && photo.cameraModel!.isNotEmpty)
                  Text("Appareil : ${photo.cameraModel}", style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
                if (photo.country != null && photo.country!.isNotEmpty)
                  Text("Lieu : ${photo.city != null && photo.city!.isNotEmpty ? '${photo.city}, ' : ''}${photo.country}",
                      style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
                if (photo.addedByName != null && photo.addedByName!.isNotEmpty)
                  Text("Ajouté par : ${photo.addedByName}",
                      style: const TextStyle(fontSize: 12, color: Color(0xFF0EA5E9), fontWeight: FontWeight.w600)),
                Text("Statut Drive : ${photo.driveId != null ? '✔ Synchronisé en HD' : '⏳ Non chargé sur Drive'}",
                    style: TextStyle(fontSize: 12, color: photo.driveId != null ? const Color(0xFF4ADE80) : const Color(0xFFFBBF24))),
                if ((widget.likesByPhotoId?[photo.id] ?? const []).isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.favorite, size: 15, color: Color(0xFFF43F5E)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          "Aimé par : ${(widget.likesByPhotoId![photo.id]!).map((l) => l.userName).join(', ')}",
                          style: const TextStyle(fontSize: 12, color: Color(0xFFFDA4AF), fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                if (!photo.isVideo) ...[
                  const Text("Dossiers & Albums Lightroom :", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF475569))),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: photoAlbumNames.isEmpty
                        ? [const Text("Aucune thématique spécifique", style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Color(0xFF94A3B8)))]
                        : photoAlbumNames
                            .map((name) => Chip(
                                  label: Text(name, style: const TextStyle(fontSize: 10)),
                                  backgroundColor: const Color(0xFFF6EFE2),
                                  padding: EdgeInsets.zero,
                                ))
                            .toList(),
                  ),
                  const SizedBox(height: 16),
                ],
                _buildRatingAndStatusBar(photo, setSheetState),
                Row(
                  children: [
                    if (widget.onToggleLike != null) ...[
                      Builder(
                        builder: (_) {
                          final likes = widget.likesByPhotoId?[photo.id] ?? const <PhotoLikeRecord>[];
                          final isLiked = widget.currentUserEmail != null &&
                              likes.any((l) => l.userEmail == widget.currentUserEmail);
                          return OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: isLiked ? Colors.white : const Color(0xFFF43F5E),
                              backgroundColor: isLiked ? const Color(0xFFE11D48) : Colors.transparent,
                              side: const BorderSide(color: Color(0xFFF43F5E)),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: Icon(isLiked ? Icons.favorite : Icons.favorite_border, size: 17),
                            label: Text("(${likes.length})", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            onPressed: () async {
                              await widget.onToggleLike!(photo);
                              if (sheetCtx.mounted) setSheetState(() {});
                            },
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (widget.onAssignAlbum != null)
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF0EA5E9),
                            side: const BorderSide(color: Color(0xFFF97316)),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.copy_all_rounded, size: 17),
                          label: const Text("Dupliquer vers un album", style: TextStyle(fontSize: 12)),
                          onPressed: () {
                            Navigator.of(context).pop();
                            _promptPickAlbumForPhoto(this.context, photo);
                          },
                        ),
                      ),
                    if (widget.onAssignAlbum != null && widget.onDeletePhoto != null)
                      const SizedBox(width: 8),
                    if (widget.onDeletePhoto != null)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFF87171),
                          side: const BorderSide(color: Color(0xFFEF4444)),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.delete_outline, size: 17),
                        label: const Text("Corbeille", style: TextStyle(fontSize: 12)),
                        onPressed: () async {
                          Navigator.of(context).pop();
                          await widget.onDeletePhoto!(photo);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (widget.onSharePhoto != null) ...[
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF7C3AED),
                      side: const BorderSide(color: Color(0xFF7C3AED)),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.share_rounded, size: 17),
                    label: const Text("Partager cette photo", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onSharePhoto!(photo);
                    },
                  ),
                  const SizedBox(height: 8),
                ],
                if (widget.onSetAlbumCover != null && !photo.isVideo) ...[
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF0EA5E9),
                      side: const BorderSide(color: Color(0xFF0EA5E9)),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.photo_album_outlined, size: 17),
                    label: const Text("Mettre en couverture d'album", style: TextStyle(fontSize: 12)),
                    onPressed: () async {
                      Navigator.of(context).pop();
                      await widget.onSetAlbumCover!(photo);
                    },
                  ),
                  const SizedBox(height: 8),
                ],
                if (widget.onAssignWonder != null && !photo.isVideo) ...[
                  Builder(
                    builder: (_) {
                      final wonders = widget.getAssignedWondersForPhoto?.call(photo.id) ?? const <WorldWonder>[];
                      final label = wonders.isEmpty
                          ? 'Assigner à une merveille du monde'
                          : '🏛️ ${wonders.map((w) => w.name).join(', ')}';
                      return OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: wonders.isEmpty ? const Color(0xFFD97706) : const Color(0xFF059669),
                          backgroundColor: wonders.isEmpty
                              ? Colors.transparent
                              : const Color(0xFF10B981).withValues(alpha: 0.08),
                          side: BorderSide(
                            color: wonders.isEmpty ? const Color(0xFFF59E0B) : const Color(0xFF10B981),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.account_balance_rounded, size: 17),
                        label: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                        onPressed: () async {
                          await widget.onAssignWonder!(this.context, photo);
                          if (sheetCtx.mounted) setSheetState(() {});
                        },
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    if (!photo.isVideo && photo.largePreviewUrl != null) ...[
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF0EA5E9),
                            side: const BorderSide(color: Color(0xFF0EA5E9)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.photo_size_select_large_rounded, size: 16),
                          label: const Text("Télécharger Light", style: TextStyle(fontSize: 12)),
                          onPressed: () => _launchDriveUrl(sheetCtx, photo.largePreviewUrl!),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Tooltip(
                        message: "Copier l'URL de l'image (Light)",
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: copiedLightUrl ? const Color(0xFF10B981) : const Color(0xFF0EA5E9),
                            side: BorderSide(
                              color: copiedLightUrl ? const Color(0xFF10B981) : const Color(0xFF0EA5E9),
                            ),
                            minimumSize: const Size(44, 42),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () async {
                            await _copyImageUrl(sheetCtx, photo.largePreviewUrl!);
                            if (!sheetCtx.mounted) return;
                            setSheetState(() => copiedLightUrl = true);
                            Future<void>.delayed(const Duration(seconds: 2), () {
                              if (sheetCtx.mounted) {
                                setSheetState(() => copiedLightUrl = false);
                              }
                            });
                          },
                          child: Icon(
                            copiedLightUrl ? Icons.check_rounded : Icons.copy_rounded,
                            size: 17,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF97316),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: Icon(photo.isVideo ? Icons.play_circle_outline : Icons.download_rounded, size: 18),
                        label: Text(
                          photo.isVideo
                              ? (photo.driveId != null ? "Lire la vidéo HD" : "Ouvrir Drive")
                              : "Télécharger HD originale",
                          style: const TextStyle(fontSize: 12),
                        ),
                        onPressed: () => _launchDriveUrl(
                          sheetCtx,
                          photo.driveId != null && !photo.isVideo
                              ? 'https://drive.google.com/uc?export=download&id=${photo.driveId}'
                              : fileViewUrl,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        );
          },
        );
      },
    );
  }

  Future<void> _promptPickAlbumForPhoto(BuildContext context, PhotoItem photo) async {
    if (widget.onAssignAlbum == null) return;
    final selectedAlbumId = await showDuplicateToAlbumPickerDialog(
      context: context,
      nodesById: widget.nodesById,
      title: 'Dupliquer vers un album',
    );
    if (selectedAlbumId != null) {
      await widget.onAssignAlbum!(photo, selectedAlbumId);
      if (mounted) setState(() {});
    }
  }
}

class _PhotoGridTile extends StatefulWidget {
  final PhotoItem photo;
  final PhotoEditSettings? editSettings;
  final int likeCount;
  final bool isLikedByMe;
  final int rating;
  final PhotoFlagStatus flagStatus;
  final bool isSelectionMode;
  final bool isSelected;
  final VoidCallback? onLongPress;
  final VoidCallback? onToggleLike;
  final VoidCallback onTap;

  const _PhotoGridTile({
    super.key,
    required this.photo,
    this.editSettings,
    this.likeCount = 0,
    this.isLikedByMe = false,
    this.rating = 0,
    this.flagStatus = PhotoFlagStatus.neutral,
    this.isSelectionMode = false,
    this.isSelected = false,
    this.onLongPress,
    this.onToggleLike,
    required this.onTap,
  });

  @override
  State<_PhotoGridTile> createState() => _PhotoGridTileState();
}

class _PhotoGridTileState extends State<_PhotoGridTile> {
  int _retryAttempt = 0;
  static const int _maxRetries = 3;
  bool _isHovered = false;

  String? get _effectiveThumbUrl {
    final base = widget.photo.thumbnailUrl;
    if (base == null) return null;
    if (_retryAttempt == 0) return base;
    return '$base?retry=$_retryAttempt';
  }

  void _scheduleRetry() {
    if (_retryAttempt >= _maxRetries) return;
    final nextAttempt = _retryAttempt + 1;
    final delayMs = 600 * nextAttempt + (widget.photo.id % 5) * 150;
    Future<void>.delayed(Duration(milliseconds: delayMs), () {
      if (mounted && _retryAttempt < nextAttempt) {
        setState(() {
          _retryAttempt = nextAttempt;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photo;
    final thumbUrl = _effectiveThumbUrl;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            color: const Color(0xFFF6EFE2),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: widget.isSelected
                  ? const Color(0xFF0EA5E9)
                  : widget.flagStatus == PhotoFlagStatus.pick
                      ? const Color(0xFF10B981)
                      : widget.flagStatus == PhotoFlagStatus.choose
                          ? const Color(0xFF8B5CF6)
                          : widget.flagStatus == PhotoFlagStatus.reject
                              ? const Color(0xFFEF4444)
                              : (_isHovered ? const Color(0xFF0EA5E9).withValues(alpha: 0.6) : const Color(0xFFF1E6D2)),
              width: widget.isSelected
                  ? 2.5
                  : (widget.flagStatus != PhotoFlagStatus.neutral ? 2.0 : (_isHovered ? 1.5 : 1.0)),
            ),
            boxShadow: _isHovered
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.4),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (thumbUrl != null && widget.editSettings != null && !widget.editSettings!.isIdentity)
                EditedPhotoImage(
                  imageUrl: thumbUrl,
                  settings: widget.editSettings,
                  naturalAspectRatio: (photo.width > 0 && photo.height > 0) ? photo.width / photo.height : null,
                  fit: BoxFit.cover,
                )
              else if (thumbUrl != null)
                Image.network(
                  thumbUrl,
                  key: ValueKey(thumbUrl),
                  fit: BoxFit.cover,
                  cacheWidth: 360,
                  frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                    if (wasSynchronouslyLoaded) return child;
                    return AnimatedOpacity(
                      opacity: frame == null ? 0 : 1,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                      child: child,
                    );
                  },
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return Container(
                      color: const Color(0xFFF6EFE2),
                      child: const Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0EA5E9)),
                        ),
                      ),
                    );
                  },
                  errorBuilder: (context, error, stackTrace) {
                    if (_retryAttempt < _maxRetries) {
                      _scheduleRetry();
                      return Container(
                        color: const Color(0xFFF6EFE2),
                        child: const Center(
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 1.5, color: Color(0xFFCBD5E1)),
                          ),
                        ),
                      );
                    }
                    return Center(
                      child: Icon(
                        photo.isVideo ? Icons.movie_outlined : Icons.image_outlined,
                        color: Color(0xFFCBD5E1),
                        size: 28,
                      ),
                    );
                  },
                )
              else
                Center(
                  child: Icon(
                    photo.isVideo ? Icons.movie_outlined : Icons.cloud_upload_outlined,
                    color: Color(0xFFCBD5E1),
                    size: 28,
                  ),
                ),
              if (photo.isVideo)
                Positioned(
                  bottom: 6,
                  right: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: Color(0xFFCBD5E1)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.play_arrow, size: 11, color: const Color(0xFF1E293B)),
                        SizedBox(width: 2),
                        Text("Vidéo", style: TextStyle(fontSize: 9, color: const Color(0xFF1E293B), fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
              if (widget.flagStatus == PhotoFlagStatus.reject)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.32),
                    ),
                  ),
                ),
              if (widget.flagStatus != PhotoFlagStatus.neutral)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: widget.flagStatus == PhotoFlagStatus.pick
                          ? const Color(0xFF10B981)
                          : widget.flagStatus == PhotoFlagStatus.choose
                              ? const Color(0xFF8B5CF6)
                              : const Color(0xFFEF4444),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 4),
                      ],
                    ),
                    child: Icon(
                      widget.flagStatus == PhotoFlagStatus.pick
                          ? Icons.flag_rounded
                          : widget.flagStatus == PhotoFlagStatus.choose
                              ? Icons.question_mark_rounded
                              : Icons.close_rounded,
                      size: 13,
                      color: Colors.white,
                    ),
                  ),
                ),
              if (widget.rating > 0)
                Positioned(
                  bottom: 6,
                  left: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.68),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      '★',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFFFBBF24),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              if (widget.isSelectionMode)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Container(
                      color: widget.isSelected
                          ? const Color(0xFF0EA5E9).withValues(alpha: 0.25)
                          : Colors.black.withValues(alpha: 0.15),
                    ),
                  ),
                ),
              if (widget.isSelectionMode)
                Positioned(
                  top: 6,
                  left: 6,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      widget.isSelected ? Icons.check_circle : Icons.radio_button_unchecked,
                      size: 22,
                      color: widget.isSelected ? const Color(0xFF0EA5E9) : Color(0xFF475569),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class PhotoSearchScreen extends StatefulWidget {
  final List<PhotoItem> allPhotos;
  final Map<String, AlbumNode> nodesById;
  final String gdriveUrl;
  final Map<int, List<PhotoLikeRecord>>? likesByPhotoId;
  final Map<int, PhotoRatingRecord>? ratingsByPhotoId;
  final String? currentUserEmail;
  final Future<void> Function(PhotoItem photo)? onToggleLike;
  final Future<void> Function(PhotoItem photo, int rating, PhotoFlagStatus status)? onUpdateRating;
  final Future<void> Function(PhotoItem photo, String albumId)? onAssignAlbum;
  final Future<void> Function(PhotoItem photo)? onDeletePhoto;
  final List<WorldWonder> Function(int photoId)? getAssignedWondersForPhoto;
  final Future<void> Function(BuildContext context, PhotoItem photo)? onAssignWonder;
  final Future<bool> Function(BuildContext context, List<PhotoItem> photos)? onBulkAssignWonder;
  final PhotoEditSettings? Function(int photoId)? getEditForPhoto;
  final Future<void> Function(BuildContext context, PhotoItem photo)? onEditPhoto;

  const PhotoSearchScreen({
    super.key,
    required this.allPhotos,
    required this.nodesById,
    required this.gdriveUrl,
    this.likesByPhotoId,
    this.ratingsByPhotoId,
    this.currentUserEmail,
    this.onToggleLike,
    this.onUpdateRating,
    this.onAssignAlbum,
    this.onDeletePhoto,
    this.getAssignedWondersForPhoto,
    this.onAssignWonder,
    this.onBulkAssignWonder,
    this.getEditForPhoto,
    this.onEditPhoto,
  });

  @override
  State<PhotoSearchScreen> createState() => _PhotoSearchScreenState();
}

class _PhotoSearchScreenState extends State<PhotoSearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<PhotoItem> _results = [];
  String _query = '';

  void _onSearch(String query) {
    setState(() {
      _query = query.trim().toLowerCase();
      if (_query.isEmpty) {
        _results = [];
      } else {
        _results = widget.allPhotos.where((p) {
          final fnMatch = p.filename.toLowerCase().contains(_query);
          final yearMatch = p.year.toLowerCase().contains(_query);
          final albumMatch = p.albums.any((id) {
            final node = widget.nodesById[id];
            return node != null && node.name.toLowerCase().contains(_query);
          });
          return fnMatch || yearMatch || albumMatch;
        }).toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: "Rechercher par nom, année, album...",
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        _onSearch('');
                      },
                    )
                  : null,
              filled: true,
              fillColor: const Color(0xFFF6EFE2),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
            onChanged: _onSearch,
          ),
        ),
        Expanded(
          child: _query.isNotEmpty && _results.isEmpty
              ? const Center(
                  child: Text("Aucun résultat", style: TextStyle(color: Color(0xFF94A3B8))),
                )
              : PhotoGridBody(
                  photos: _query.isEmpty ? widget.allPhotos : _results,
                  nodesById: widget.nodesById,
                  gdriveUrl: widget.gdriveUrl,
                  likesByPhotoId: widget.likesByPhotoId,
                  ratingsByPhotoId: widget.ratingsByPhotoId,
                  currentUserEmail: widget.currentUserEmail,
                  onToggleLike: widget.onToggleLike,
                  onUpdateRating: widget.onUpdateRating,
                  onAssignAlbum: widget.onAssignAlbum,
                  onDeletePhoto: widget.onDeletePhoto,
                  getAssignedWondersForPhoto: widget.getAssignedWondersForPhoto,
                  onAssignWonder: widget.onAssignWonder,
                  onBulkAssignWonder: widget.onBulkAssignWonder,
                  getEditForPhoto: widget.getEditForPhoto,
                  onEditPhoto: widget.onEditPhoto,
                ),
        ),
      ],
    );
  }
}
class _FullScreenPhotoViewer extends StatefulWidget {
  final List<PhotoItem> photos;
  final int initialIndex;
  final String defaultGdriveUrl;
  final Future<void> Function(BuildContext context, String url) onLaunchDrive;
  final Map<int, List<PhotoLikeRecord>>? likesByPhotoId;
  final Map<int, PhotoRatingRecord>? ratingsByPhotoId;
  final String? currentUserEmail;
  final Future<void> Function(PhotoItem photo)? onToggleLike;
  final Future<void> Function(PhotoItem photo, int rating, PhotoFlagStatus status)? onUpdateRating;
  final void Function(PhotoItem photo)? onSharePhoto;
  final List<WorldWonder> Function(int photoId)? getAssignedWondersForPhoto;
  final Future<void> Function(BuildContext context, PhotoItem photo)? onAssignWonder;
  final PhotoEditSettings? Function(int photoId)? getEditForPhoto;
  final Future<void> Function(BuildContext context, PhotoItem photo)? onEditPhoto;
  final Future<bool> Function(BuildContext context, List<PhotoItem> photos)? onAssignFranceZone;
  final Set<String> Function(int photoId)? getFranceZoneIdsForPhoto;
  final Future<void> Function(BuildContext context, PhotoItem photo)? onDuplicateToAlbum;

  const _FullScreenPhotoViewer({
    required this.photos,
    required this.initialIndex,
    required this.defaultGdriveUrl,
    required this.onLaunchDrive,
    this.likesByPhotoId,
    this.ratingsByPhotoId,
    this.currentUserEmail,
    this.onToggleLike,
    this.onUpdateRating,
    this.onSharePhoto,
    this.getAssignedWondersForPhoto,
    this.onAssignWonder,
    this.getEditForPhoto,
    this.onEditPhoto,
    this.onAssignFranceZone,
    this.getFranceZoneIdsForPhoto,
    this.onDuplicateToAlbum,
  });

  @override
  State<_FullScreenPhotoViewer> createState() => _FullScreenPhotoViewerState();
}

Future<bool> _launchCompareForGroup({
  required BuildContext context,
  required List<PhotoItem> group,
  required Map<int, PhotoRatingRecord>? ratingsByPhotoId,
  required Future<void> Function(PhotoItem photo, int rating, PhotoFlagStatus status) onUpdateRating,
}) async {
  if (group.length < 2) return false;
  final entries = group
      .map(
        (p) => ComparePhotoEntry(
          id: p.id,
          filename: p.filename,
          imageUrl: p.largePreviewUrl ?? p.thumbnailUrl ?? '',
          rating: ratingsByPhotoId?[p.id]?.rating ?? 0,
        ),
      )
      .toList();

  final keptIds = await Navigator.of(context).push<Set<int>>(
    MaterialPageRoute(
      builder: (_) => ComparePhotosScreen(
        entries: entries,
        title: 'Comparer (${group.length} photos consécutives)',
      ),
    ),
  );
  if (keptIds == null) return false;

  int keptCount = 0;
  int rejectedCount = 0;
  for (final p in group) {
    final currentRating = ratingsByPhotoId?[p.id]?.rating ?? 0;
    if (keptIds.contains(p.id)) {
      keptCount++;
      await onUpdateRating(p, currentRating, PhotoFlagStatus.pick);
    } else {
      rejectedCount++;
      await onUpdateRating(p, currentRating, PhotoFlagStatus.reject);
    }
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF0F172A),
        content: Text(
          '✔ Comparaison validée : $keptCount gardée(s), $rejectedCount rejetée(s)',
          style: const TextStyle(color: Colors.white),
        ),
      ),
    );
  }
  return true;
}

Future<bool> _promptAndLaunchCompare({
  required BuildContext context,
  required List<PhotoItem> orderedPhotos,
  required Map<int, PhotoRatingRecord>? ratingsByPhotoId,
  required Future<void> Function(PhotoItem photo, int rating, PhotoFlagStatus status) onUpdateRating,
}) async {
  final groups = ComparePhotosHelper.findConsecutiveGroups<PhotoItem>(
    orderedPhotos,
    (p) => (ratingsByPhotoId?[p.id]?.status ?? PhotoFlagStatus.neutral) == PhotoFlagStatus.choose,
  );
  if (groups.isEmpty) return false;
  if (groups.length == 1) {
    return _launchCompareForGroup(
      context: context,
      group: groups.first,
      ratingsByPhotoId: ratingsByPhotoId,
      onUpdateRating: onUpdateRating,
    );
  }
  final chosen = await showModalBottomSheet<List<PhotoItem>>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Row(
              children: [
                Icon(Icons.compare_rounded, color: Color(0xFF7C3AED)),
                SizedBox(width: 8),
                Text(
                  'Choisir une série consécutive à comparer',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                ),
              ],
            ),
          ),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: groups.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, idx) {
                final g = groups[idx];
                final firstThumb = g.first.thumbnailUrl;
                return ListTile(
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: firstThumb != null
                          ? Image.network(firstThumb, fit: BoxFit.cover)
                          : const Icon(Icons.photo, color: Color(0xFF94A3B8)),
                    ),
                  ),
                  title: Text(
                    'Série #${idx + 1} · ${g.length} photos',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  subtitle: Text(
                    '${g.first.filename} → ${g.last.filename}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF7C3AED)),
                  onTap: () => Navigator.of(ctx).pop(g),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (chosen == null || !context.mounted) return false;
  return _launchCompareForGroup(
    context: context,
    group: chosen,
    ratingsByPhotoId: ratingsByPhotoId,
    onUpdateRating: onUpdateRating,
  );
}

DateTime? _parsePhotoCaptureDate(PhotoItem p) {
  DateTime? parseRaw(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    final normalized = s.replaceFirstMapped(
      RegExp(r'^(\d{4}):(\d{2}):(\d{2})'),
      (m) => '${m[1]}-${m[2]}-${m[3]}',
    );
    return DateTime.tryParse(normalized);
  }

  final fromCapture = parseRaw(p.captureDate);
  final fromFilename = parseCaptureDateFromFilename(p.filename);
  if (fromCapture != null) {
    // Old uploads saved DateTime.now().toIso8601String() (with sub-second precision);
    // if the filename itself carries an explicit capture timestamp, prefer it.
    final looksLikeUploadNow = fromCapture.millisecond != 0 || fromCapture.microsecond != 0;
    if (looksLikeUploadNow && fromFilename != null) {
      return fromFilename;
    }
    return fromCapture;
  }
  if (fromFilename != null) return fromFilename;
  return parseRaw(p.dateFolder);
}

String? _formatPhotoCaptureLabel(PhotoItem p) {
  final dt = _parsePhotoCaptureDate(p);
  if (dt == null) return null;
  final dd = dt.day.toString().padLeft(2, '0');
  final mm = dt.month.toString().padLeft(2, '0');
  final hasTime = dt.hour != 0 || dt.minute != 0 || dt.second != 0;
  if (!hasTime) return '$dd/$mm/${dt.year}';
  final hh = dt.hour.toString().padLeft(2, '0');
  final min = dt.minute.toString().padLeft(2, '0');
  return '$dd/$mm/${dt.year} · $hh:$min';
}

class _FullScreenPhotoViewerState extends State<_FullScreenPhotoViewer> {
  late final PageController _pageController;
  final FocusNode _keyboardFocusNode = FocusNode();
  late int _currentIndex;
  Matrix4 _sharedZoomMatrix = Matrix4.identity();
  bool _isCurrentZoomed = false;
  int _zoomResetVersion = 0;
  bool _showOverlays = true;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _keyboardFocusNode.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _goToPage(int targetIndex) {
    if (targetIndex < 0 || targetIndex >= widget.photos.length) return;
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        targetIndex,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    } else {
      setState(() => _currentIndex = targetIndex);
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowRight) {
      _goToPage(_currentIndex + 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      _goToPage(_currentIndex - 1);
      return KeyEventResult.handled;
    }

    // Les actions de tri/cœur ne se déclenchent qu'à l'appui initial (pas en répétition)
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    if (key == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop();
      return KeyEventResult.handled;
    }

    final currentPhoto = widget.photos[_currentIndex];
    final rateRec = widget.ratingsByPhotoId?[currentPhoto.id] ?? const PhotoRatingRecord();

    if (key == LogicalKeyboardKey.keyX && widget.onUpdateRating != null) {
      HapticFeedback.selectionClick();
      final next = rateRec.status == PhotoFlagStatus.reject
          ? PhotoFlagStatus.neutral
          : PhotoFlagStatus.reject;
      widget.onUpdateRating!(currentPhoto, rateRec.rating, next);
      setState(() {});
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.keyS && widget.onUpdateRating != null) {
      HapticFeedback.selectionClick();
      final next = rateRec.status == PhotoFlagStatus.choose
          ? PhotoFlagStatus.neutral
          : PhotoFlagStatus.choose;
      widget.onUpdateRating!(currentPhoto, rateRec.rating, next);
      setState(() {});
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.keyQ && widget.onToggleLike != null) {
      HapticFeedback.selectionClick();
      widget.onToggleLike!(currentPhoto);
      setState(() {});
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  void _resetSharedZoom() {
    setState(() {
      _sharedZoomMatrix = Matrix4.identity();
      _isCurrentZoomed = false;
      _zoomResetVersion++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentPhoto = widget.photos[_currentIndex];
    final driveUrl = currentPhoto.getDriveViewUrl(widget.defaultGdriveUrl);
    final likes = widget.likesByPhotoId?[currentPhoto.id] ?? const <PhotoLikeRecord>[];
    final isLiked = widget.currentUserEmail != null &&
        likes.any((l) => l.userEmail == widget.currentUserEmail);
    final rateRec = widget.ratingsByPhotoId?[currentPhoto.id] ?? const PhotoRatingRecord();
    final zoomScale = _sharedZoomMatrix.getMaxScaleOnAxis();

    final compareGroup = widget.onUpdateRating != null
        ? ComparePhotosHelper.findConsecutiveGroupAtIndex<PhotoItem>(
            widget.photos,
            _currentIndex,
            (p) => (widget.ratingsByPhotoId?[p.id]?.status ?? PhotoFlagStatus.neutral) == PhotoFlagStatus.choose,
          )
        : null;

    return Focus(
      focusNode: _keyboardFocusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
        fit: StackFit.expand,
        children: [
          // Image plein écran bord à bord (un tap masque/affiche les contrôles)
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => setState(() => _showOverlays = !_showOverlays),
            child: PageView.builder(
              controller: _pageController,
              physics: _isCurrentZoomed
                  ? const NeverScrollableScrollPhysics()
                  : const PageScrollPhysics(),
              itemCount: widget.photos.length,
              onPageChanged: (idx) {
                setState(() {
                  _currentIndex = idx;
                  // On conserve _sharedZoomMatrix et _isCurrentZoomed pour comparer à zoom identique !
                });
              },
              itemBuilder: (_, idx) {
                final p = widget.photos[idx];
                final url = p.largePreviewUrl ?? p.thumbnailUrl ?? '';
                final editSettings = widget.getEditForPhoto?.call(p.id);
                final aspect = (p.width > 0 && p.height > 0) ? p.width / p.height : null;
                return _ZoomablePhotoPage(
                  key: ValueKey('${p.id}_$_zoomResetVersion'),
                  imageUrl: url,
                  editSettings: editSettings,
                  naturalAspectRatio: aspect,
                  initialMatrix: _sharedZoomMatrix,
                  onMatrixChanged: (matrix) {
                    if (idx != _currentIndex) return;
                    _sharedZoomMatrix = matrix;
                    final zoomed = matrix.getMaxScaleOnAxis() > 1.05;
                    if (zoomed != _isCurrentZoomed) {
                      setState(() => _isCurrentZoomed = zoomed);
                    }
                  },
                );
              },
            ),
          ),

          // Barre supérieure flottante compacte (icônes uniquement par-dessus l'image)
          if (_showOverlays)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.72),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Fermer',
                          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                currentPhoto.filename,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Builder(
                                builder: (_) {
                                  final dateLabel = _formatPhotoCaptureLabel(currentPhoto);
                                  final counter = '${_currentIndex + 1} / ${widget.photos.length}';
                                  return Text(
                                    dateLabel != null ? '$counter · 📅 $dateLabel' : counter,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11, color: Colors.white70),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        if (_isCurrentZoomed)
                          InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: _resetSharedZoom,
                            child: Container(
                              margin: const EdgeInsets.only(right: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0EA5E9).withValues(alpha: 0.28),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFF38BDF8)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${zoomScale.toStringAsFixed(1)}×',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  const Icon(Icons.close_rounded, size: 13, color: Colors.white),
                                ],
                              ),
                            ),
                          ),
                        if (widget.onDuplicateToAlbum != null)
                          IconButton(
                            tooltip: 'Dupliquer vers un album (dans l\'app)',
                            icon: const Icon(Icons.copy_all_rounded, color: Color(0xFFFDBA74), size: 21),
                            onPressed: () async {
                              await widget.onDuplicateToAlbum!(context, currentPhoto);
                              if (mounted) setState(() {});
                            },
                          ),
                        if (widget.onEditPhoto != null && !currentPhoto.isVideo)
                          Builder(
                            builder: (_) {
                              final hasEdit = !(widget.getEditForPhoto?.call(currentPhoto.id)?.isIdentity ?? true);
                              return IconButton(
                                tooltip: hasEdit ? 'Modifier les retouches / recadrage' : 'Retoucher / Recadrer',
                                icon: Icon(
                                  Icons.tune_rounded,
                                  color: hasEdit ? const Color(0xFFF97316) : Colors.white,
                                  size: 21,
                                ),
                                onPressed: () async {
                                  await widget.onEditPhoto!(context, currentPhoto);
                                  if (mounted) setState(() {});
                                },
                              );
                            },
                          ),
                        if (widget.onAssignFranceZone != null)
                          Builder(
                            builder: (_) {
                              final zones = widget.getFranceZoneIdsForPhoto?.call(currentPhoto.id) ?? const <String>{};
                              final hasZone = zones.isNotEmpty;
                              return IconButton(
                                tooltip: hasZone
                                    ? 'France : ${zones.length} zone(s) assignée(s)'
                                    : 'Associer à un département / région (France)',
                                icon: Icon(
                                  Icons.location_on_outlined,
                                  color: hasZone ? const Color(0xFF38BDF8) : Colors.white70,
                                  size: 21,
                                ),
                                onPressed: () async {
                                  await widget.onAssignFranceZone!(context, [currentPhoto]);
                                  if (mounted) setState(() {});
                                },
                              );
                            },
                          ),
                        if (widget.onAssignWonder != null && !currentPhoto.isVideo)
                          Builder(
                            builder: (_) {
                              final assignedWonders =
                                  widget.getAssignedWondersForPhoto?.call(currentPhoto.id) ?? const <WorldWonder>[];
                              final hasWonder = assignedWonders.isNotEmpty;
                              final tooltip = hasWonder
                                  ? 'Merveille : ${assignedWonders.map((w) => w.name).join(', ')}'
                                  : 'Assigner à une merveille du monde';
                              return IconButton(
                                tooltip: tooltip,
                                icon: Icon(
                                  Icons.account_balance_rounded,
                                  color: hasWonder ? const Color(0xFF10B981) : const Color(0xFFFBBF24),
                                  size: 21,
                                ),
                                onPressed: () async {
                                  await widget.onAssignWonder!(context, currentPhoto);
                                  if (mounted) setState(() {});
                                },
                              );
                            },
                          ),
                        if (widget.onSharePhoto != null)
                          IconButton(
                            tooltip: 'Partager',
                            icon: const Icon(Icons.share_rounded, color: Color(0xFFA78BFA), size: 21),
                            onPressed: () => widget.onSharePhoto!(currentPhoto),
                          ),
                        PopupMenuButton<String>(
                          tooltip: 'Télécharger',
                          icon: const Icon(Icons.download_rounded, color: Color(0xFF38BDF8), size: 21),
                          onSelected: (val) {
                            if (val == 'light' && currentPhoto.largePreviewUrl != null) {
                              widget.onLaunchDrive(context, currentPhoto.largePreviewUrl!);
                            } else {
                              final hdUrl = currentPhoto.driveId != null && !currentPhoto.isVideo
                                  ? 'https://drive.google.com/uc?export=download&id=${currentPhoto.driveId}'
                                  : driveUrl;
                              widget.onLaunchDrive(context, hdUrl);
                            }
                          },
                          itemBuilder: (_) => [
                            if (!currentPhoto.isVideo && currentPhoto.largePreviewUrl != null)
                              const PopupMenuItem(
                                value: 'light',
                                child: Row(
                                  children: [
                                    Icon(Icons.photo_size_select_large_rounded, size: 18, color: Color(0xFF0EA5E9)),
                                    SizedBox(width: 8),
                                    Text('Télécharger Light'),
                                  ],
                                ),
                              ),
                            PopupMenuItem(
                              value: 'hd',
                              child: Row(
                                children: [
                                  Icon(
                                    currentPhoto.isVideo ? Icons.play_circle_outline : Icons.hd_rounded,
                                    size: 18,
                                    color: const Color(0xFFF97316),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(currentPhoto.isVideo ? 'Lire la vidéo HD' : 'Télécharger HD originale'),
                                ],
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          tooltip: 'Ouvrir sur Google Drive',
                          icon: const Icon(Icons.open_in_new_rounded, color: Color(0xFF22D3EE), size: 20),
                          onPressed: () => widget.onLaunchDrive(context, driveUrl),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // Flèches précédent / suivant (restent actives même en mode zoom pour comparer au même endroit !)
          if (_showOverlays && widget.photos.length > 1 && _currentIndex > 0)
            Positioned(
              left: 8,
              top: 0,
              bottom: 0,
              child: Center(
                child: CircleAvatar(
                  radius: 18,
                  backgroundColor: Colors.black.withValues(alpha: 0.5),
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.chevron_left, color: Colors.white),
                    onPressed: () => _pageController.previousPage(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                    ),
                  ),
                ),
              ),
            ),
          if (_showOverlays && widget.photos.length > 1 && _currentIndex < widget.photos.length - 1)
            Positioned(
              right: 8,
              top: 0,
              bottom: 0,
              child: Center(
                child: CircleAvatar(
                  radius: 18,
                  backgroundColor: Colors.black.withValues(alpha: 0.5),
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.chevron_right, color: Colors.white),
                    onPressed: () => _pageController.nextPage(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                    ),
                  ),
                ),
              ),
            ),

          // Barre inférieure flottante (Comparer série ? + Likes + Étoiles 0..5 + 4 Statuts)
          if (_showOverlays && (widget.onToggleLike != null || widget.onUpdateRating != null))
            Positioned(
              bottom: 10,
              left: 10,
              right: 10,
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (compareGroup != null && widget.onUpdateRating != null) ...[
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF7C3AED),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () async {
                          final changed = await _launchCompareForGroup(
                            context: context,
                            group: compareGroup,
                            ratingsByPhotoId: widget.ratingsByPhotoId,
                            onUpdateRating: widget.onUpdateRating!,
                          );
                          if (changed && mounted) setState(() {});
                        },
                        icon: const Icon(Icons.compare_rounded, size: 16),
                        label: Text(
                          'Comparer cette série (${compareGroup.length})',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: rateRec.status == PhotoFlagStatus.pick
                                ? const Color(0xFF10B981).withValues(alpha: 0.75)
                                : rateRec.status == PhotoFlagStatus.reject
                                    ? const Color(0xFFEF4444).withValues(alpha: 0.75)
                                    : rateRec.status == PhotoFlagStatus.choose
                                        ? const Color(0xFF8B5CF6).withValues(alpha: 0.85)
                                        : Colors.white24,
                          ),
                        ),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (widget.onToggleLike != null) ...[
                                InkWell(
                                  borderRadius: BorderRadius.circular(18),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    widget.onToggleLike!(currentPhoto);
                                    setState(() {});
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                    child: Row(
                                      children: [
                                        Icon(
                                          isLiked ? Icons.favorite : Icons.favorite_border,
                                          color: isLiked ? const Color(0xFFF43F5E) : Colors.white70,
                                          size: 21,
                                        ),
                                        if (likes.isNotEmpty) ...[
                                          const SizedBox(width: 4),
                                          Text(
                                            '${likes.length}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  height: 18,
                                  margin: const EdgeInsets.symmetric(horizontal: 6),
                                  color: Colors.white24,
                                ),
                              ],
                              if (widget.onUpdateRating != null) ...[
                                // Étoile unique (2 états : étoilée / non étoilée)
                                Tooltip(
                                  message: rateRec.isStarred ? 'Retirer l\'étoile' : 'Mettre une étoile',
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(18),
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      final next = rateRec.isStarred ? 0 : 1;
                                      widget.onUpdateRating!(currentPhoto, next, rateRec.status);
                                      setState(() {});
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: rateRec.isStarred
                                            ? const Color(0xFFFBBF24).withValues(alpha: 0.22)
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Icon(
                                        rateRec.isStarred ? Icons.star_rounded : Icons.star_border_rounded,
                                        color: rateRec.isStarred ? const Color(0xFFFBBF24) : Colors.white70,
                                        size: 24,
                                      ),
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  height: 18,
                                  margin: const EdgeInsets.symmetric(horizontal: 6),
                                  color: Colors.white24,
                                ),
                                // 4 Statuts : Rejetée · Neutre · Validée · À choisir (?)
                                _buildFlagPillButton(
                                  tooltip: 'Rejetée (X)',
                                  icon: Icons.close_rounded,
                                  isActive: rateRec.status == PhotoFlagStatus.reject,
                                  activeColor: const Color(0xFFEF4444),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    final next = rateRec.status == PhotoFlagStatus.reject
                                        ? PhotoFlagStatus.neutral
                                        : PhotoFlagStatus.reject;
                                    widget.onUpdateRating!(currentPhoto, rateRec.rating, next);
                                    setState(() {});
                                  },
                                ),
                                const SizedBox(width: 3),
                                _buildFlagPillButton(
                                  tooltip: 'Neutre',
                                  icon: Icons.outlined_flag_rounded,
                                  isActive: rateRec.status == PhotoFlagStatus.neutral,
                                  activeColor: const Color(0xFF94A3B8),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    widget.onUpdateRating!(currentPhoto, rateRec.rating, PhotoFlagStatus.neutral);
                                    setState(() {});
                                  },
                                ),
                                const SizedBox(width: 3),
                                _buildFlagPillButton(
                                  tooltip: 'Validée',
                                  icon: Icons.flag_rounded,
                                  isActive: rateRec.status == PhotoFlagStatus.pick,
                                  activeColor: const Color(0xFF10B981),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    final next = rateRec.status == PhotoFlagStatus.pick
                                        ? PhotoFlagStatus.neutral
                                        : PhotoFlagStatus.pick;
                                    widget.onUpdateRating!(currentPhoto, rateRec.rating, next);
                                    setState(() {});
                                  },
                                ),
                                const SizedBox(width: 3),
                                _buildFlagPillButton(
                                  tooltip: 'À choisir / Comparer (S)',
                                  icon: Icons.question_mark_rounded,
                                  isActive: rateRec.status == PhotoFlagStatus.choose,
                                  activeColor: const Color(0xFFA78BFA),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    final next = rateRec.status == PhotoFlagStatus.choose
                                        ? PhotoFlagStatus.neutral
                                        : PhotoFlagStatus.choose;
                                    widget.onUpdateRating!(currentPhoto, rateRec.rating, next);
                                    setState(() {});
                                  },
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
    );
  }

  Widget _buildFlagPillButton({
    required String tooltip,
    required IconData icon,
    required bool isActive,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: isActive ? activeColor.withValues(alpha: 0.28) : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isActive ? activeColor : Colors.transparent,
              width: 1.2,
            ),
          ),
          child: Icon(
            icon,
            size: 19,
            color: isActive ? activeColor : Colors.white60,
          ),
        ),
      ),
    );
  }
}

class _ZoomablePhotoPage extends StatefulWidget {
  final String imageUrl;
  final PhotoEditSettings? editSettings;
  final double? naturalAspectRatio;
  final Matrix4 initialMatrix;
  final ValueChanged<Matrix4> onMatrixChanged;

  const _ZoomablePhotoPage({
    super.key,
    required this.imageUrl,
    this.editSettings,
    this.naturalAspectRatio,
    required this.initialMatrix,
    required this.onMatrixChanged,
  });

  @override
  State<_ZoomablePhotoPage> createState() => _ZoomablePhotoPageState();
}

class _ZoomablePhotoPageState extends State<_ZoomablePhotoPage> {
  late final TransformationController _ctrl;
  Offset? _doubleTapLocalPos;

  @override
  void initState() {
    super.initState();
    _ctrl = TransformationController(widget.initialMatrix.clone());
    _ctrl.addListener(_handleTransform);
  }

  void _handleTransform() {
    widget.onMatrixChanged(_ctrl.value.clone());
  }

  void _handleDoubleTap() {
    final currentScale = _ctrl.value.getMaxScaleOnAxis();
    if (currentScale > 1.15) {
      _ctrl.value = Matrix4.identity();
      return;
    }
    const double targetScale = 2.8;
    final pos = _doubleTapLocalPos;
    if (pos != null) {
      final dx = -pos.dx * (targetScale - 1);
      final dy = -pos.dy * (targetScale - 1);
      _ctrl.value = Matrix4.identity()
        ..translateByDouble(dx, dy, 0.0, 1.0)
        ..scaleByDouble(targetScale, targetScale, 1.0, 1.0);
    } else {
      _ctrl.value = Matrix4.identity()..scaleByDouble(targetScale, targetScale, 1.0, 1.0);
    }
  }

  @override
  void dispose() {
    _ctrl.removeListener(_handleTransform);
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTapDown: (details) => _doubleTapLocalPos = details.localPosition,
      onDoubleTap: _handleDoubleTap,
      child: InteractiveViewer(
        transformationController: _ctrl,
        minScale: 1.0,
        maxScale: 5.0,
        child: Center(
          child: EditedPhotoImage(
            imageUrl: widget.imageUrl,
            settings: widget.editSettings,
            naturalAspectRatio: widget.naturalAspectRatio,
            fit: BoxFit.contain,
            loadingBuilder: (ctx, child, progress) {
              if (progress == null) return child;
              return const Center(
                child: CircularProgressIndicator(color: Color(0xFF22D3EE)),
              );
            },
          ),
        ),
      ),
    );
  }
}

Future<void> _showDuplicatesDialog(
  BuildContext context,
  List<String> duplicates,
  String albumName,
) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Row(
        children: [
          const Icon(Icons.content_copy_rounded, color: Color(0xFFD97706)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${duplicates.length} doublon(s) détecté(s)',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ces fichiers existent déjà dans « $albumName » (ou étaient en double dans votre sélection) et n\'ont pas été renvoyés :',
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
            ),
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: duplicates.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, idx) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      const Icon(Icons.image_outlined, size: 16, color: Color(0xFFD97706)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          duplicates[idx],
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: Color(0xFF1E293B)),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF97316)),
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Compris'),
        ),
      ],
    ),
  );
}

Future<void> _showUploadEnqueueFeedback(
  BuildContext context,
  UploadEnqueueResult result,
  String albumName,
) async {
  if (!context.mounted) return;
  if (result.hasDuplicates) {
    final dupCount = result.duplicateFilenames.length;
    final preview = result.duplicateFilenames.take(3).join(', ') +
        (dupCount > 3 ? '… (+${dupCount - 3})' : '');
    final msg = result.queuedCount > 0
        ? '📤 ${result.queuedCount} envoyé(s) · ⚠️ $dupCount doublon(s) ignoré(s) : $preview'
        : '⚠️ $dupCount doublon(s) détecté(s) et ignoré(s) : $preview';

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF0F172A),
        duration: const Duration(seconds: 6),
        content: Text(msg, style: const TextStyle(color: Colors.white, fontSize: 12.5)),
        action: SnackBarAction(
          label: 'Voir liste',
          textColor: const Color(0xFFFBBF24),
          onPressed: () {
            final navCtx = GallerieApp.navigatorKey.currentContext;
            if (navCtx != null && navCtx.mounted) {
              _showDuplicatesDialog(navCtx, result.duplicateFilenames, albumName);
            }
          },
        ),
      ),
    );
    if (result.queuedCount == 0 && context.mounted) {
      await _showDuplicatesDialog(context, result.duplicateFilenames, albumName);
    }
    return;
  }

  if (result.queuedCount > 0) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF0F172A),
        content: Text(
          '📤 ${result.queuedCount} média(s) ajouté(s) à la file d\'envoi en tâche de fond !',
          style: const TextStyle(color: Colors.white),
        ),
      ),
    );
  }
}

enum _TripLayoutMode { byDay, gridCompact, gridStandard, gridLarge, list }

enum _TripSortMode { dateDesc, dateAsc, custom, ratingDesc, nameAsc, nameDesc, authorAsc }

enum _TripMediaFilter { all, photosOnly, videosOnly }

class _ActiveTripScreen extends StatefulWidget {
  final ActiveTripConfig trip;
  final List<PhotoItem> Function() getTripMedia;
  final String currentUserName;
  final String? currentUserEmail;
  final String gdriveUrl;
  final Future<UploadEnqueueResult> Function(
    List<PlatformFile> files,
    void Function(int done, int total) onProgress,
  ) onUploadSelectedFiles;
  final Future<void> Function() onAddViaLink;
  final AlbumOrderConfig? initialOrderConfig;
  final Future<void> Function(AlbumOrderConfig config)? onSaveTripOrder;
  final List<FolderTreeNode> destinationFolders;
  final String yearsRootId;
  final Future<void> Function(String albumName, String? parentFolderId)? onArchiveAndFinishTrip;
  final Future<void> Function() onTerminateTrip;
  final Future<void> Function(List<PhotoItem> photos) onBulkDeleteTripPhotos;
  final Future<bool> Function(BuildContext context, List<PhotoItem> photos)? onBulkAssignWonder;
  final Future<bool> Function(BuildContext context, List<PhotoItem> photos)? onBulkDuplicateToAlbum;
  final Future<void> Function(PhotoItem photo, List<PhotoItem> allTripMedia) onOpenPhoto;
  final Map<int, List<PhotoLikeRecord>>? likesByPhotoId;
  final Map<int, PhotoRatingRecord>? ratingsByPhotoId;
  final Future<void> Function(PhotoItem photo)? onToggleLike;
  final Future<void> Function(PhotoItem photo, int rating, PhotoFlagStatus status)? onUpdateRating;

  const _ActiveTripScreen({
    required this.trip,
    required this.getTripMedia,
    required this.currentUserName,
    this.currentUserEmail,
    required this.gdriveUrl,
    required this.onUploadSelectedFiles,
    required this.onAddViaLink,
    this.initialOrderConfig,
    this.onSaveTripOrder,
    this.destinationFolders = const [],
    this.yearsRootId = '11335cb33a134da79410f393dc77c9b2',
    this.onArchiveAndFinishTrip,
    required this.onTerminateTrip,
    required this.onBulkDeleteTripPhotos,
    this.onBulkAssignWonder,
    this.onBulkDuplicateToAlbum,
    required this.onOpenPhoto,
    this.likesByPhotoId,
    this.ratingsByPhotoId,
    this.onToggleLike,
    this.onUpdateRating,
  });

  @override
  State<_ActiveTripScreen> createState() => _ActiveTripScreenState();
}

class _ActiveTripScreenState extends State<_ActiveTripScreen> {
  bool _isUploading = false;
  int _uploadDone = 0;
  int _uploadTotal = 0;
  bool _isSelectionMode = false;
  final Set<int> _selectedIds = {};

  _TripLayoutMode _layoutMode = _TripLayoutMode.byDay;
  _TripSortMode _sortMode = _TripSortMode.dateDesc;
  List<int> _customOrderIds = [];
  _TripMediaFilter _mediaFilter = _TripMediaFilter.all;
  PhotoFlagStatus? _statusFilter;
  int _minStarsFilter = 0;
  String? _selectedAuthor;

  @override
  void initState() {
    super.initState();
    final cfg = widget.initialOrderConfig;
    if (cfg != null) {
      _customOrderIds = List<int>.from(cfg.customPhotoIds);
      if (cfg.defaultMode == AlbumSortMode.custom && _customOrderIds.isNotEmpty) {
        _sortMode = _TripSortMode.custom;
      }
    }
    UploadQueueService.instance.addOnRecordUploadedListener(_onTripPhotoUploaded);
  }

  @override
  void dispose() {
    UploadQueueService.instance.removeOnRecordUploadedListener(_onTripPhotoUploaded);
    super.dispose();
  }

  void _onTripPhotoUploaded(CustomPhotoRecord rec) {
    if (!mounted) return;
    setState(() {});
  }

  String _sortLabel(_TripSortMode mode) {
    switch (mode) {
      case _TripSortMode.dateDesc:
        return 'Date de prise (récent → ancien)';
      case _TripSortMode.dateAsc:
        return 'Date de prise (ancien → récent)';
      case _TripSortMode.custom:
        return 'Ordre personnalisé';
      case _TripSortMode.ratingDesc:
        return 'Note (★ décroissant)';
      case _TripSortMode.nameAsc:
        return 'Nom (A → Z)';
      case _TripSortMode.nameDesc:
        return 'Nom (Z → A)';
      case _TripSortMode.authorAsc:
        return 'Auteur (A → Z)';
    }
  }

  String _layoutLabel(_TripLayoutMode mode) {
    switch (mode) {
      case _TripLayoutMode.byDay:
        return 'Par jour';
      case _TripLayoutMode.gridCompact:
        return 'Grille compacte';
      case _TripLayoutMode.gridStandard:
        return 'Grille standard';
      case _TripLayoutMode.gridLarge:
        return 'Grille grande';
      case _TripLayoutMode.list:
        return 'Liste';
    }
  }

  IconData _layoutIcon(_TripLayoutMode mode) {
    switch (mode) {
      case _TripLayoutMode.byDay:
        return Icons.calendar_view_day_rounded;
      case _TripLayoutMode.gridCompact:
        return Icons.grid_on_rounded;
      case _TripLayoutMode.gridStandard:
        return Icons.grid_view_rounded;
      case _TripLayoutMode.gridLarge:
        return Icons.view_agenda_outlined;
      case _TripLayoutMode.list:
        return Icons.view_list_rounded;
    }
  }

  int _comparePhotos(PhotoItem a, PhotoItem b) {
    switch (_sortMode) {
      case _TripSortMode.dateDesc:
        final da = _parsePhotoCaptureDate(a);
        final db = _parsePhotoCaptureDate(b);
        if (da != null && db != null) {
          final c = db.compareTo(da);
          if (c != 0) return c;
        } else if (da != null || db != null) {
          return db != null ? 1 : -1;
        }
        return b.filename.toLowerCase().compareTo(a.filename.toLowerCase());
      case _TripSortMode.dateAsc:
        final da = _parsePhotoCaptureDate(a);
        final db = _parsePhotoCaptureDate(b);
        if (da != null && db != null) {
          final c = da.compareTo(db);
          if (c != 0) return c;
        } else if (da != null || db != null) {
          return da != null ? -1 : 1;
        }
        return a.filename.toLowerCase().compareTo(b.filename.toLowerCase());
      case _TripSortMode.custom:
        final ia = _customOrderIds.indexOf(a.id);
        final ib = _customOrderIds.indexOf(b.id);
        if (ia >= 0 && ib >= 0) return ia.compareTo(ib);
        if (ia >= 0) return -1;
        if (ib >= 0) return 1;
        final da = _parsePhotoCaptureDate(a);
        final db = _parsePhotoCaptureDate(b);
        if (da != null && db != null) return da.compareTo(db);
        return a.id.compareTo(b.id);
      case _TripSortMode.ratingDesc:
        final ra = widget.ratingsByPhotoId?[a.id]?.rating ?? 0;
        final rb = widget.ratingsByPhotoId?[b.id]?.rating ?? 0;
        final c = rb.compareTo(ra);
        return c != 0 ? c : b.id.compareTo(a.id);
      case _TripSortMode.nameAsc:
        return a.filename.toLowerCase().compareTo(b.filename.toLowerCase());
      case _TripSortMode.nameDesc:
        return b.filename.toLowerCase().compareTo(a.filename.toLowerCase());
      case _TripSortMode.authorAsc:
        final aa = (a.addedByName ?? 'Famille').toLowerCase();
        final ab = (b.addedByName ?? 'Famille').toLowerCase();
        final c = aa.compareTo(ab);
        return c != 0 ? c : a.filename.toLowerCase().compareTo(b.filename.toLowerCase());
    }
  }

  Future<bool> _confirmWifiBeforeUpload() async {
    try {
      final results = await Connectivity().checkConnectivity();
      final hasWifi = results.contains(ConnectivityResult.wifi) ||
          results.contains(ConnectivityResult.ethernet);
      if (hasWifi) return true;
      if (!mounted) return false;
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Row(
            children: [
              Icon(Icons.wifi_off_rounded, color: Color(0xFFF97316)),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Protection Wi-Fi',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                ),
              ),
            ],
          ),
          content: const Text(
            'Vous n\'êtes pas connecté en Wi-Fi (données mobiles ou réseau non vérifié).\n'
            'L\'envoi de photos vers Google Drive peut consommer votre forfait mobile.\n\n'
            'Voulez-vous envoyer quand même ?',
            style: TextStyle(fontSize: 13, color: Color(0xFF475569)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Attendre le Wi-Fi'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF97316)),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Envoyer quand même'),
            ),
          ],
        ),
      );
      return proceed == true;
    } catch (_) {
      return true;
    }
  }

  Future<void> _pickAndUpload() async {
    final okWifi = await _confirmWifiBeforeUpload();
    if (!okWifi || !mounted) return;

    final picked = await FilePicker.platform.pickFiles(
      type: FileType.media,
      allowMultiple: true,
      withData: kIsWeb,
    );
    if (picked == null || picked.files.isEmpty || !mounted) return;

    setState(() {
      _isUploading = true;
      _uploadDone = 0;
      _uploadTotal = picked.files.length;
    });

    try {
      final result = await widget.onUploadSelectedFiles(picked.files, (done, total) {
        if (mounted) {
          setState(() {
            _uploadDone = done;
            _uploadTotal = total;
          });
        }
      });
      if (mounted) {
        await _showUploadEnqueueFeedback(context, result, widget.trip.title);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF1E293B),
            content: Text(
              'Erreur envoi Drive : $e',
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _downloadAllPhotos(List<PhotoItem> media) async {
    final withDrive = media.where((m) => m.driveId != null).toList();
    if (withDrive.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFF1E293B),
          content: Text('Aucune photo Google Drive à télécharger.', style: TextStyle(color: Colors.white)),
        ),
      );
      return;
    }
    for (final m in withDrive) {
      final url = Uri.parse('https://drive.google.com/uc?export=download&id=${m.driveId}');
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _openReorderTripDialog(List<PhotoItem> currentMedia) async {
    if (currentMedia.length < 2) return;
    final working = List<PhotoItem>.from(currentMedia);
    final saved = await showDialog<List<int>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Row(
            children: [
              Icon(Icons.swap_vert_rounded, color: Color(0xFFF97316)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Réorganiser l\'album en cours',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 420,
            height: 440,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Glissez-déposez les photos pour définir l\'ordre personnalisé.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ReorderableListView.builder(
                    itemCount: working.length,
                    onReorder: (oldIndex, newIndex) {
                      setDialogState(() {
                        if (newIndex > oldIndex) newIndex--;
                        final item = working.removeAt(oldIndex);
                        working.insert(newIndex, item);
                      });
                    },
                    itemBuilder: (_, idx) {
                      final p = working[idx];
                      final dateLabel = _formatPhotoCaptureLabel(p);
                      return ListTile(
                        key: ValueKey('trip_reorder_${p.id}'),
                        dense: true,
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: SizedBox(
                            width: 42,
                            height: 42,
                            child: p.thumbnailUrl != null
                                ? Image.network(p.thumbnailUrl!, fit: BoxFit.cover)
                                : const Icon(Icons.photo, color: Color(0xFF94A3B8)),
                          ),
                        ),
                        title: Text(
                          p.filename,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                        subtitle: dateLabel != null
                            ? Text(dateLabel, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)))
                            : null,
                        trailing: const Icon(Icons.drag_handle_rounded, color: Color(0xFF94A3B8)),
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
              child: const Text('Annuler'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF97316)),
              onPressed: () => Navigator.of(ctx).pop(working.map((e) => e.id).toList()),
              icon: const Icon(Icons.check_rounded, size: 17),
              label: const Text('Enregistrer l\'ordre'),
            ),
          ],
        ),
      ),
    );
    if (saved == null) return;
    setState(() {
      _customOrderIds = saved;
      _sortMode = _TripSortMode.custom;
      if (_layoutMode == _TripLayoutMode.byDay) {
        _layoutMode = _TripLayoutMode.gridStandard;
      }
    });
    if (widget.onSaveTripOrder != null) {
      await widget.onSaveTripOrder!(
        AlbumOrderConfig(defaultMode: AlbumSortMode.custom, customPhotoIds: saved),
      );
    }
  }

  Future<void> _confirmTerminateTrip() async {
    final nameCtrl = TextEditingController(text: widget.trip.title);
    String? selectedParentId = widget.destinationFolders
        .where((f) => f.id == '2956c2bdbaf04c7984849dbacdb605ab')
        .map((f) => f.id)
        .firstOrNull;

    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Row(
            children: [
              Icon(Icons.check_circle_outline_rounded, color: Color(0xFF10B981)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Terminer le voyage en cours',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Validez que ce voyage est terminé : il sera archivé dans un album permanent (classé dans le dossier de votre choix) et ne sera plus « en cours » sur la page d\'accueil.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
                  ),
                  if (widget.onArchiveAndFinishTrip != null) ...[
                    const SizedBox(height: 14),
                    TextField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: 'Nom de l\'album archivé',
                        isDense: true,
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    HierarchicalFolderPicker(
                      folders: widget.destinationFolders,
                      yearsRootId: widget.yearsRootId,
                      selectedFolderId: selectedParentId,
                      onChanged: (val) => setDialogState(() => selectedParentId = val),
                      height: 260,
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop('delete'),
              style: TextButton.styleFrom(foregroundColor: const Color(0xFFEF4444)),
              child: const Text('Supprimer sans archiver'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Annuler'),
            ),
            if (widget.onArchiveAndFinishTrip != null)
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
                onPressed: () => Navigator.of(ctx).pop('archive'),
                icon: const Icon(Icons.archive_outlined, size: 17),
                label: const Text('Terminer & archiver'),
              ),
          ],
        ),
      ),
    );

    if (action == 'archive' && widget.onArchiveAndFinishTrip != null) {
      final finalName = nameCtrl.text.trim().isEmpty ? widget.trip.title : nameCtrl.text.trim();
      await widget.onArchiveAndFinishTrip!(finalName, selectedParentId);
      if (mounted) Navigator.of(context).pop();
    } else if (action == 'delete') {
      await widget.onTerminateTrip();
      if (mounted) Navigator.of(context).pop();
    }
  }

  String _dayKey(PhotoItem p) {
    final dt = _parsePhotoCaptureDate(p);
    if (dt != null) {
      return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
    }
    if (p.dateFolder.isNotEmpty && p.dateFolder.length >= 10) {
      return p.dateFolder.substring(0, 10);
    }
    return 'Autres';
  }

  String _formatDayTitle(String key, DateTime? tripStart) {
    final dt = DateTime.tryParse(key);
    if (dt == null) return key;
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    if (tripStart != null) {
      final dayNum = dt.difference(tripStart).inDays + 1;
      if (dayNum >= 1 && dayNum <= 60) {
        return 'Jour $dayNum · $dd/$mm/${dt.year}';
      }
    }
    return '$dd/$mm/${dt.year}';
  }

  Widget _buildMediaCard(PhotoItem p, List<PhotoItem> visibleMedia, {bool compact = false}) {
    final thumb = p.thumbnailUrl;
    final isSel = _selectedIds.contains(p.id);
    final rateRec = widget.ratingsByPhotoId?[p.id] ?? const PhotoRatingRecord();
    final likes = widget.likesByPhotoId?[p.id] ?? const <PhotoLikeRecord>[];
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onLongPress: () {
        setState(() {
          _isSelectionMode = true;
          if (isSel) {
            _selectedIds.remove(p.id);
          } else {
            _selectedIds.add(p.id);
          }
        });
      },
      onTap: () async {
        if (_isSelectionMode) {
          setState(() {
            if (isSel) {
              _selectedIds.remove(p.id);
              if (_selectedIds.isEmpty) _isSelectionMode = false;
            } else {
              _selectedIds.add(p.id);
            }
          });
        } else {
          await widget.onOpenPhoto(p, visibleMedia);
          if (mounted) setState(() {});
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSel
                ? const Color(0xFF0EA5E9)
                : rateRec.status == PhotoFlagStatus.pick
                    ? const Color(0xFF10B981)
                    : rateRec.status == PhotoFlagStatus.choose
                        ? const Color(0xFF8B5CF6)
                        : rateRec.status == PhotoFlagStatus.reject
                            ? const Color(0xFFEF4444)
                            : const Color(0xFFEBDDC6),
            width: isSel ? 2.5 : (rateRec.status != PhotoFlagStatus.neutral ? 2.0 : 1.0),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  thumb != null
                      ? Image.network(thumb, fit: BoxFit.cover)
                      : const Center(child: Icon(Icons.photo, color: Color(0xFF94A3B8))),
                  if (rateRec.status == PhotoFlagStatus.reject)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Container(color: Colors.black.withValues(alpha: 0.34)),
                      ),
                    ),
                  if (rateRec.status != PhotoFlagStatus.neutral)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: rateRec.status == PhotoFlagStatus.pick
                              ? const Color(0xFF10B981)
                              : rateRec.status == PhotoFlagStatus.choose
                                  ? const Color(0xFF8B5CF6)
                                  : const Color(0xFFEF4444),
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 4),
                          ],
                        ),
                        child: Icon(
                          rateRec.status == PhotoFlagStatus.pick
                              ? Icons.flag_rounded
                              : rateRec.status == PhotoFlagStatus.choose
                                  ? Icons.question_mark_rounded
                                  : Icons.close_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  if (rateRec.rating > 0)
                    Positioned(
                      bottom: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          '★',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFFFBBF24),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  if (likes.isNotEmpty)
                    Positioned(
                      bottom: 6,
                      right: p.isVideo ? 34 : 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.favorite, size: 10, color: Color(0xFFF43F5E)),
                            const SizedBox(width: 2),
                            Text(
                              '${likes.length}',
                              style: const TextStyle(fontSize: 9.5, color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (p.isVideo)
                    Positioned(
                      right: 6,
                      bottom: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(Icons.play_arrow_rounded, size: 14, color: Colors.white),
                      ),
                    ),
                  if (_isSelectionMode)
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isSel ? Icons.check_circle : Icons.radio_button_unchecked,
                          size: 20,
                          color: isSel ? const Color(0xFF0EA5E9) : Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (!compact)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  children: [
                    const Icon(Icons.person_outline, size: 12, color: Color(0xFF0EA5E9)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        p.addedByName ?? 'Famille',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF475569),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMediaListRow(PhotoItem p, List<PhotoItem> visibleMedia, DateTime? tripStart) {
    final thumb = p.thumbnailUrl;
    final isSel = _selectedIds.contains(p.id);
    final rateRec = widget.ratingsByPhotoId?[p.id] ?? const PhotoRatingRecord();
    final likes = widget.likesByPhotoId?[p.id] ?? const <PhotoLikeRecord>[];
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onLongPress: () {
        setState(() {
          _isSelectionMode = true;
          if (isSel) {
            _selectedIds.remove(p.id);
          } else {
            _selectedIds.add(p.id);
          }
        });
      },
      onTap: () async {
        if (_isSelectionMode) {
          setState(() {
            if (isSel) {
              _selectedIds.remove(p.id);
              if (_selectedIds.isEmpty) _isSelectionMode = false;
            } else {
              _selectedIds.add(p.id);
            }
          });
        } else {
          await widget.onOpenPhoto(p, visibleMedia);
          if (mounted) setState(() {});
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSel
                ? const Color(0xFF0EA5E9)
                : rateRec.status == PhotoFlagStatus.pick
                    ? const Color(0xFF10B981)
                    : rateRec.status == PhotoFlagStatus.reject
                        ? const Color(0xFFEF4444)
                        : const Color(0xFFEBDDC6),
            width: isSel ? 2 : (rateRec.status != PhotoFlagStatus.neutral ? 1.6 : 1),
          ),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 68,
                height: 68,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    thumb != null
                        ? Image.network(thumb, fit: BoxFit.cover)
                        : Container(
                            color: const Color(0xFFF1F5F9),
                            child: const Icon(Icons.photo, color: Color(0xFF94A3B8)),
                          ),
                    if (rateRec.status == PhotoFlagStatus.reject)
                      Container(color: Colors.black.withValues(alpha: 0.34)),
                    if (p.isVideo)
                      const Center(
                        child: Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 26),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          p.filename,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                      ),
                      if (rateRec.status != PhotoFlagStatus.neutral)
                        Container(
                          margin: const EdgeInsets.only(left: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: rateRec.status == PhotoFlagStatus.pick
                                ? const Color(0xFF10B981)
                                : rateRec.status == PhotoFlagStatus.choose
                                    ? const Color(0xFF8B5CF6)
                                    : const Color(0xFFEF4444),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            rateRec.status == PhotoFlagStatus.pick
                                ? 'Validée'
                                : rateRec.status == PhotoFlagStatus.choose
                                    ? '? À choisir'
                                    : 'Rejetée',
                            style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Text(
                        _formatDayTitle(_dayKey(p), tripStart),
                        style: const TextStyle(fontSize: 11.5, color: Color(0xFFEA580C), fontWeight: FontWeight.w600),
                      ),
                      if (rateRec.rating > 0) ...[
                        const SizedBox(width: 8),
                        const Text(
                          '★',
                          style: TextStyle(fontSize: 13, color: Color(0xFFF59E0B), fontWeight: FontWeight.bold),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Icon(Icons.person_outline, size: 13, color: Color(0xFF0EA5E9)),
                      const SizedBox(width: 4),
                      Text(
                        p.addedByName ?? 'Famille',
                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                      ),
                      if (likes.isNotEmpty) ...[
                        const SizedBox(width: 10),
                        const Icon(Icons.favorite, size: 12, color: Color(0xFFF43F5E)),
                        const SizedBox(width: 2),
                        Text(
                          '${likes.length}',
                          style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            if (_isSelectionMode)
              Icon(
                isSel ? Icons.check_circle : Icons.radio_button_unchecked,
                color: isSel ? const Color(0xFF0EA5E9) : const Color(0xFF94A3B8),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = widget.getTripMedia();
    final tripStart = DateTime.tryParse(widget.trip.startDate);

    // Liste des auteurs uniques pour le filtre contributeur
    final authors = media
        .map((m) => (m.addedByName ?? 'Famille').trim())
        .where((a) => a.isNotEmpty)
        .toSet()
        .toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    if (_selectedAuthor != null && !authors.contains(_selectedAuthor)) {
      _selectedAuthor = null;
    }

    // Application des filtres + tri
    final visibleMedia = media.where((m) {
      if (_mediaFilter == _TripMediaFilter.photosOnly && m.isVideo) return false;
      if (_mediaFilter == _TripMediaFilter.videosOnly && !m.isVideo) return false;
      if (_selectedAuthor != null && (m.addedByName ?? 'Famille').trim() != _selectedAuthor) {
        return false;
      }
      final rateRec = widget.ratingsByPhotoId?[m.id] ?? const PhotoRatingRecord();
      if (_statusFilter != null && rateRec.status != _statusFilter) return false;
      if (_minStarsFilter > 0 && rateRec.rating < _minStarsFilter) return false;
      return true;
    }).toList()
      ..sort(_comparePhotos);

    final hasActiveFilter = _mediaFilter != _TripMediaFilter.all ||
        _selectedAuthor != null ||
        _statusFilter != null ||
        _minStarsFilter > 0;

    final Map<String, List<PhotoItem>> byDay = {};
    for (final m in visibleMedia) {
      byDay.putIfAbsent(_dayKey(m), () => []).add(m);
    }
    final dayKeys = byDay.keys.toList()
      ..sort((a, b) => _sortMode == _TripSortMode.dateDesc ? b.compareTo(a) : a.compareTo(b));

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.trip.countryFlag} ${widget.trip.title}',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
            ),
            Text(
              '${widget.trip.countryName} · ${widget.trip.startDate} → ${widget.trip.endDate}',
              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
            ),
          ],
        ),
        actions: [
          if (media.length >= 2)
            IconButton(
              tooltip: 'Réorganiser manuellement',
              icon: Icon(
                Icons.swap_vert_rounded,
                color: _sortMode == _TripSortMode.custom ? const Color(0xFFF97316) : const Color(0xFF475569),
              ),
              onPressed: () => _openReorderTripDialog(visibleMedia),
            ),
          if (media.isNotEmpty)
            IconButton(
              tooltip: _isSelectionMode ? 'Annuler la sélection' : 'Sélection multiple',
              icon: Icon(
                _isSelectionMode ? Icons.close : Icons.checklist_rounded,
                color: const Color(0xFFF97316),
              ),
              onPressed: () => setState(() {
                _isSelectionMode = !_isSelectionMode;
                if (!_isSelectionMode) _selectedIds.clear();
              }),
            ),
          IconButton(
            tooltip: 'Télécharger toutes les photos',
            icon: const Icon(Icons.download_rounded, color: Color(0xFF0EA5E9)),
            onPressed: () => _downloadAllPhotos(visibleMedia),
          ),
          IconButton(
            tooltip: 'Terminer & archiver ce voyage',
            icon: const Icon(Icons.check_circle_outline_rounded, color: Color(0xFF10B981)),
            onPressed: _confirmTerminateTrip,
          ),
        ],
      ),
      body: Column(
        children: [
          if (_isUploading)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: const Color(0xFFE0F7FA),
              child: Row(
                children: [
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0EA5E9)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Préparation de l\'envoi : $_uploadDone / $_uploadTotal...',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0369A1)),
                    ),
                  ),
                ],
              ),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: const BoxDecoration(
              color: Color(0xFFFFF7E8),
              border: Border(bottom: BorderSide(color: Color(0xFFF1E6D2))),
            ),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                    onPressed: _isUploading ? null : _pickAndUpload,
                    icon: const Icon(Icons.wifi_tethering_rounded, size: 18),
                    label: const Text('Envoyer photos (Wi-Fi)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    await widget.onAddViaLink();
                    if (mounted) setState(() {});
                  },
                  icon: const Icon(Icons.link, size: 17),
                  label: const Text('Lien Drive', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
          if (media.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(bottom: BorderSide(color: Color(0xFFF1E6D2))),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    // Tri
                    PopupMenuButton<_TripSortMode>(
                      tooltip: 'Trier les souvenirs',
                      onSelected: (mode) => setState(() => _sortMode = mode),
                      itemBuilder: (_) => _TripSortMode.values
                          .map(
                            (mode) => PopupMenuItem(
                              value: mode,
                              child: Row(
                                children: [
                                  Icon(
                                    _sortMode == mode ? Icons.check_rounded : Icons.sort_rounded,
                                    size: 17,
                                    color: _sortMode == mode ? const Color(0xFFF97316) : const Color(0xFF64748B),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(_sortLabel(mode)),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                      child: Chip(
                        avatar: const Icon(Icons.sort_rounded, size: 15, color: Color(0xFFF97316)),
                        label: Text(
                          _sortLabel(_sortMode),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF9A3412),
                          ),
                        ),
                        backgroundColor: const Color(0xFFFFF7ED),
                        side: const BorderSide(color: Color(0xFFFDBA74)),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Mise en page
                    PopupMenuButton<_TripLayoutMode>(
                      tooltip: 'Mise en page',
                      onSelected: (mode) => setState(() => _layoutMode = mode),
                      itemBuilder: (_) => _TripLayoutMode.values
                          .map(
                            (mode) => PopupMenuItem(
                              value: mode,
                              child: Row(
                                children: [
                                  Icon(
                                    _layoutIcon(mode),
                                    size: 17,
                                    color: _layoutMode == mode ? const Color(0xFF0EA5E9) : const Color(0xFF64748B),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(_layoutLabel(mode)),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                      child: Chip(
                        avatar: Icon(_layoutIcon(_layoutMode), size: 15, color: const Color(0xFF0EA5E9)),
                        label: Text(
                          _layoutLabel(_layoutMode),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0369A1),
                          ),
                        ),
                        backgroundColor: const Color(0xFFF0F9FF),
                        side: const BorderSide(color: Color(0xFF7DD3FC)),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Filtre Photos / Vidéos
                    FilterChip(
                      label: const Text('Photos', style: TextStyle(fontSize: 11.5)),
                      selected: _mediaFilter == _TripMediaFilter.photosOnly,
                      selectedColor: const Color(0xFFF97316).withValues(alpha: 0.18),
                      checkmarkColor: const Color(0xFFEA580C),
                      visualDensity: VisualDensity.compact,
                      onSelected: (sel) => setState(
                        () => _mediaFilter = sel ? _TripMediaFilter.photosOnly : _TripMediaFilter.all,
                      ),
                    ),
                    const SizedBox(width: 6),
                    FilterChip(
                      label: const Text('Vidéos', style: TextStyle(fontSize: 11.5)),
                      selected: _mediaFilter == _TripMediaFilter.videosOnly,
                      selectedColor: const Color(0xFFF97316).withValues(alpha: 0.18),
                      checkmarkColor: const Color(0xFFEA580C),
                      visualDensity: VisualDensity.compact,
                      onSelected: (sel) => setState(
                        () => _mediaFilter = sel ? _TripMediaFilter.videosOnly : _TripMediaFilter.all,
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Filtre Statut (Validées / À choisir / Neutres / Rejetées)
                    PopupMenuButton<String>(
                      tooltip: 'Filtrer par statut',
                      onSelected: (val) => setState(() {
                        if (val == 'all') {
                          _statusFilter = null;
                        } else if (val == 'pick') {
                          _statusFilter = PhotoFlagStatus.pick;
                        } else if (val == 'choose') {
                          _statusFilter = PhotoFlagStatus.choose;
                        } else if (val == 'neutral') {
                          _statusFilter = PhotoFlagStatus.neutral;
                        } else if (val == 'reject') {
                          _statusFilter = PhotoFlagStatus.reject;
                        }
                      }),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'all', child: Text('Tous les statuts')),
                        PopupMenuItem(value: 'pick', child: Text('✓ Validées')),
                        PopupMenuItem(value: 'choose', child: Text('? À choisir')),
                        PopupMenuItem(value: 'neutral', child: Text('○ Neutres')),
                        PopupMenuItem(value: 'reject', child: Text('✕ Rejetées')),
                      ],
                      child: Chip(
                        avatar: Icon(
                          _statusFilter == PhotoFlagStatus.pick
                              ? Icons.flag_rounded
                              : _statusFilter == PhotoFlagStatus.choose
                                  ? Icons.question_mark_rounded
                                  : (_statusFilter == PhotoFlagStatus.reject
                                      ? Icons.close_rounded
                                      : Icons.outlined_flag_rounded),
                          size: 15,
                          color: _statusFilter == PhotoFlagStatus.pick
                              ? const Color(0xFF10B981)
                              : _statusFilter == PhotoFlagStatus.choose
                                  ? const Color(0xFF8B5CF6)
                                  : (_statusFilter == PhotoFlagStatus.reject
                                      ? const Color(0xFFEF4444)
                                      : const Color(0xFF64748B)),
                        ),
                        label: Text(
                          _statusFilter == null
                              ? 'Statut'
                              : (_statusFilter == PhotoFlagStatus.pick
                                  ? 'Validées'
                                  : (_statusFilter == PhotoFlagStatus.choose
                                      ? 'À choisir'
                                      : (_statusFilter == PhotoFlagStatus.reject ? 'Rejetées' : 'Neutres'))),
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                        backgroundColor: _statusFilter != null ? const Color(0xFFECFDF5) : const Color(0xFFF8FAFC),
                        side: BorderSide(
                          color: _statusFilter == PhotoFlagStatus.pick
                              ? const Color(0xFF6EE7B7)
                              : _statusFilter == PhotoFlagStatus.choose
                                  ? const Color(0xFFC4B5FD)
                                  : (_statusFilter == PhotoFlagStatus.reject
                                      ? const Color(0xFFFCA5A5)
                                      : const Color(0xFFCBD5E1)),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                    if (widget.onUpdateRating != null &&
                        ComparePhotosHelper.findConsecutiveGroups<PhotoItem>(
                          visibleMedia,
                          (p) =>
                              (widget.ratingsByPhotoId?[p.id]?.status ?? PhotoFlagStatus.neutral) ==
                              PhotoFlagStatus.choose,
                        ).isNotEmpty) ...[
                      const SizedBox(width: 6),
                      ActionChip(
                        avatar: const Icon(Icons.compare_rounded, size: 15, color: Colors.white),
                        label: const Text(
                          'Comparer ?',
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        backgroundColor: const Color(0xFF7C3AED),
                        visualDensity: VisualDensity.compact,
                        onPressed: () async {
                          final changed = await _promptAndLaunchCompare(
                            context: context,
                            orderedPhotos: visibleMedia,
                            ratingsByPhotoId: widget.ratingsByPhotoId,
                            onUpdateRating: widget.onUpdateRating!,
                          );
                          if (changed && mounted) setState(() {});
                        },
                      ),
                    ],
                    const SizedBox(width: 6),
                    // Filtre Étoilées (★)
                    FilterChip(
                      avatar: Icon(
                        _minStarsFilter > 0 ? Icons.star_rounded : Icons.star_border_rounded,
                        size: 15,
                        color: _minStarsFilter > 0 ? const Color(0xFFB45309) : const Color(0xFFF59E0B),
                      ),
                      label: Text(
                        'Étoilées',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: _minStarsFilter > 0 ? FontWeight.bold : FontWeight.w600,
                          color: _minStarsFilter > 0 ? const Color(0xFFB45309) : const Color(0xFF475569),
                        ),
                      ),
                      selected: _minStarsFilter > 0,
                      selectedColor: const Color(0xFFFFFBEB),
                      backgroundColor: const Color(0xFFF8FAFC),
                      side: BorderSide(color: _minStarsFilter > 0 ? const Color(0xFFFCD34D) : const Color(0xFFCBD5E1)),
                      visualDensity: VisualDensity.compact,
                      onSelected: (val) => setState(() => _minStarsFilter = val ? 1 : 0),
                    ),
                    if (authors.length > 1) ...[
                      const SizedBox(width: 6),
                      PopupMenuButton<String>(
                        tooltip: 'Filtrer par auteur',
                        onSelected: (val) => setState(() => _selectedAuthor = val == '__ALL__' ? null : val),
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: '__ALL__',
                            child: Row(
                              children: [
                                Icon(
                                  _selectedAuthor == null ? Icons.check_rounded : Icons.people_outline,
                                  size: 16,
                                  color: const Color(0xFF0EA5E9),
                                ),
                                const SizedBox(width: 8),
                                const Text('Tous les auteurs'),
                              ],
                            ),
                          ),
                          ...authors.map(
                            (a) => PopupMenuItem(
                              value: a,
                              child: Row(
                                children: [
                                  Icon(
                                    _selectedAuthor == a ? Icons.check_rounded : Icons.person_outline,
                                    size: 16,
                                    color: const Color(0xFF0EA5E9),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(a),
                                ],
                              ),
                            ),
                          ),
                        ],
                        child: Chip(
                          avatar: const Icon(Icons.person_outline, size: 15, color: Color(0xFF7C3AED)),
                          label: Text(
                            _selectedAuthor ?? 'Auteur',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF5B21B6),
                            ),
                          ),
                          backgroundColor: _selectedAuthor != null ? const Color(0xFFEDE9FE) : const Color(0xFFF5F3FF),
                          side: const BorderSide(color: Color(0xFFC4B5FD)),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ],
                    if (hasActiveFilter) ...[
                      const SizedBox(width: 6),
                      ActionChip(
                        avatar: const Icon(Icons.clear_rounded, size: 14, color: Color(0xFFEF4444)),
                        label: Text(
                          '${visibleMedia.length}/${media.length} · Effacer',
                          style: const TextStyle(fontSize: 11, color: Color(0xFFEF4444), fontWeight: FontWeight.w600),
                        ),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() {
                          _mediaFilter = _TripMediaFilter.all;
                          _selectedAuthor = null;
                          _statusFilter = null;
                          _minStarsFilter = 0;
                        }),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          Expanded(
            child: media.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.beach_access_rounded, size: 48, color: Color(0xFFF97316)),
                          const SizedBox(height: 12),
                          Text(
                            'Bienvenue en ${widget.trip.countryName} ${widget.trip.countryFlag}',
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Sélectionnez des photos depuis votre téléphone ou PC (avec vérification Wi-Fi) pour alimenter l\'album jour par jour.',
                            style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                : visibleMedia.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.filter_alt_off_rounded, size: 42, color: Color(0xFF94A3B8)),
                            const SizedBox(height: 10),
                            const Text(
                              'Aucun souvenir ne correspond à ces filtres.',
                              style: TextStyle(fontSize: 13.5, color: Color(0xFF64748B)),
                            ),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: () => setState(() {
                                _mediaFilter = _TripMediaFilter.all;
                                _selectedAuthor = null;
                              }),
                              child: const Text('Réinitialiser les filtres'),
                            ),
                          ],
                        ),
                      )
                    : _layoutMode == _TripLayoutMode.byDay
                        ? ListView.builder(
                            padding: const EdgeInsets.all(14),
                            itemCount: dayKeys.length,
                            itemBuilder: (_, idx) {
                              final key = dayKeys[idx];
                              final dayItems = byDay[key]!;
                              final dayTitle = _formatDayTitle(key, tripStart);
                              final rejectedForDay = dayItems
                                  .where(
                                    (m) =>
                                        (widget.ratingsByPhotoId?[m.id]?.status ?? PhotoFlagStatus.neutral) ==
                                        PhotoFlagStatus.reject,
                                  )
                                  .toList();
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                    child: Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF97316).withValues(alpha: 0.14),
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            dayTitle,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFFEA580C),
                                            ),
                                          ),
                                        ),
                                        Text(
                                          '${dayItems.length} souvenir(s)',
                                          style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                                        ),
                                        if (rejectedForDay.isNotEmpty)
                                          OutlinedButton.icon(
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: const Color(0xFFDC2626),
                                              backgroundColor: const Color(0xFFFEF2F2),
                                              side: const BorderSide(color: Color(0xFFFCA5A5)),
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                              minimumSize: const Size(0, 30),
                                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                            ),
                                            onPressed: () async {
                                              final messenger = ScaffoldMessenger.maybeOf(context);
                                              final ok = await showDialog<bool>(
                                                context: context,
                                                builder: (ctx) => AlertDialog(
                                                  backgroundColor: Colors.white,
                                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                                                  title: Text(
                                                    'Supprimer ${rejectedForDay.length} photo(s) rejetée(s) ?',
                                                    style: const TextStyle(
                                                      fontSize: 16,
                                                      fontWeight: FontWeight.bold,
                                                      color: Color(0xFF1E293B),
                                                    ),
                                                  ),
                                                  content: Text(
                                                    'Journée : $dayTitle\n\nLes photos et leurs originaux Google Drive seront envoyés à la corbeille, puis supprimés définitivement à J+30 ou dès que vous videz la corbeille.',
                                                    style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
                                                  ),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () => Navigator.of(ctx).pop(false),
                                                      child: const Text('Annuler'),
                                                    ),
                                                    FilledButton(
                                                      style: FilledButton.styleFrom(
                                                        backgroundColor: const Color(0xFFEF4444),
                                                      ),
                                                      onPressed: () => Navigator.of(ctx).pop(true),
                                                      child: Text('Supprimer (${rejectedForDay.length})'),
                                                    ),
                                                  ],
                                                ),
                                              );
                                              if (ok == true) {
                                                await widget.onBulkDeleteTripPhotos(rejectedForDay);
                                                if (mounted) {
                                                  setState(() {
                                                    for (final p in rejectedForDay) {
                                                      _selectedIds.remove(p.id);
                                                    }
                                                  });
                                                  messenger?.showSnackBar(
                                                    SnackBar(
                                                      backgroundColor: const Color(0xFF0F172A),
                                                      content: Text(
                                                        '${rejectedForDay.length} photo(s) rejetée(s) supprimée(s) ($dayTitle)',
                                                        style: const TextStyle(color: Colors.white),
                                                      ),
                                                    ),
                                                  );
                                                }
                                              }
                                            },
                                            icon: const Icon(Icons.delete_sweep_outlined, size: 15),
                                            label: Text(
                                              'Suppr. rejetées (${rejectedForDay.length})',
                                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  GridView.builder(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                                      maxCrossAxisExtent: 175,
                                      crossAxisSpacing: 8,
                                      mainAxisSpacing: 8,
                                      childAspectRatio: 0.85,
                                    ),
                                    itemCount: dayItems.length,
                                    itemBuilder: (_, pIdx) => _buildMediaCard(dayItems[pIdx], visibleMedia),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                              );
                            },
                          )
                        : _layoutMode == _TripLayoutMode.list
                            ? ListView.builder(
                                padding: const EdgeInsets.all(14),
                                itemCount: visibleMedia.length,
                                itemBuilder: (_, idx) =>
                                    _buildMediaListRow(visibleMedia[idx], visibleMedia, tripStart),
                              )
                            : GridView.builder(
                                padding: const EdgeInsets.all(12),
                                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: _layoutMode == _TripLayoutMode.gridCompact
                                      ? 115
                                      : (_layoutMode == _TripLayoutMode.gridLarge ? 260 : 175),
                                  crossAxisSpacing: _layoutMode == _TripLayoutMode.gridCompact ? 5 : 8,
                                  mainAxisSpacing: _layoutMode == _TripLayoutMode.gridCompact ? 5 : 8,
                                  childAspectRatio: _layoutMode == _TripLayoutMode.gridCompact ? 1.0 : 0.85,
                                ),
                                itemCount: visibleMedia.length,
                                itemBuilder: (_, idx) => _buildMediaCard(
                                  visibleMedia[idx],
                                  visibleMedia,
                                  compact: _layoutMode == _TripLayoutMode.gridCompact,
                                ),
                              ),
          ),
          if (_isSelectionMode && _selectedIds.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFEBDDC6))),
              ),
              child: SafeArea(
                top: false,
                child: Builder(
                  builder: (barCtx) {
                    final selectedMedia = media.where((m) => _selectedIds.contains(m.id)).toList();
                    final imageCount = selectedMedia.where((m) => !m.isVideo).length;
                    final canWonder = widget.onBulkAssignWonder != null && imageCount > 0;
                    final canDuplicate = widget.onBulkDuplicateToAlbum != null && selectedMedia.isNotEmpty;
                    return Row(
                      children: [
                        if (canDuplicate) ...[
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF0EA5E9),
                                side: const BorderSide(color: Color(0xFFF97316)),
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: () async {
                                final ok = await widget.onBulkDuplicateToAlbum!(barCtx, selectedMedia);
                                if (ok && mounted) {
                                  setState(() {
                                    _isSelectionMode = false;
                                    _selectedIds.clear();
                                  });
                                }
                              },
                              icon: const Icon(Icons.copy_all_rounded, size: 16),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('Dupliquer (${selectedMedia.length})'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        if (canWonder) ...[
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFD97706),
                                backgroundColor: const Color(0xFFFFFBEB),
                                side: const BorderSide(color: Color(0xFFF59E0B)),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: () async {
                                final assigned = await widget.onBulkAssignWonder!(barCtx, selectedMedia);
                                if (assigned && mounted) {
                                  setState(() {
                                    _isSelectionMode = false;
                                    _selectedIds.clear();
                                  });
                                }
                              },
                              icon: const Icon(Icons.account_balance_rounded, size: 17),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('Merveille ($imageCount)'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFEF4444),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () async {
                              final toDelete = selectedMedia;
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  backgroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                                  title: Text(
                                    'Supprimer ${toDelete.length} photo(s) ?',
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                                  ),
                                  content: const Text(
                                    'Les photos et leurs originaux Google Drive seront envoyés à la corbeille, puis supprimés définitivement à J+30 ou dès que vous videz la corbeille.',
                                    style: TextStyle(fontSize: 13, color: Color(0xFF475569)),
                                  ),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Annuler')),
                                    FilledButton(
                                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
                                      onPressed: () => Navigator.of(ctx).pop(true),
                                      child: const Text('Supprimer'),
                                    ),
                                  ],
                                ),
                              );
                              if (ok == true) {
                                await widget.onBulkDeleteTripPhotos(toDelete);
                                if (mounted) {
                                  setState(() {
                                    _isSelectionMode = false;
                                    _selectedIds.clear();
                                  });
                                }
                              }
                            },
                            icon: const Icon(Icons.delete_outline_rounded, size: 17),
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('Supprimer (${_selectedIds.length})'),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TrashScreen extends StatefulWidget {
  final List<PhotoItem> Function() getTrashedPhotos;
  final Map<int, DateTime> trashedAtByPhotoId;
  final Future<void> Function(PhotoItem photo) onRestore;
  final Future<void> Function(List<PhotoItem> photos) onEmptyOrDeletePermanent;
  final Future<({int synced, int total})> Function(List<PhotoItem> photos)? onSyncDriveTrash;

  const _TrashScreen({
    required this.getTrashedPhotos,
    required this.trashedAtByPhotoId,
    required this.onRestore,
    required this.onEmptyOrDeletePermanent,
    this.onSyncDriveTrash,
  });

  @override
  State<_TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends State<_TrashScreen> {
  bool _isPurging = false;
  bool _isSyncingDrive = false;
  String? _driveSyncStatus;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.getTrashedPhotos().isNotEmpty) {
        _runDriveTrashSync(silent: true);
      }
    });
  }

  Future<void> _runDriveTrashSync({bool silent = false}) async {
    if (_isSyncingDrive || widget.onSyncDriveTrash == null) return;
    final items = List<PhotoItem>.from(widget.getTrashedPhotos());
    if (items.isEmpty) return;
    setState(() {
      _isSyncingDrive = true;
      _driveSyncStatus = 'Synchronisation des originaux vers la corbeille Google Drive...';
    });
    final res = await widget.onSyncDriveTrash!(items);
    if (!mounted) return;
    final msg = res.total == 0
        ? null
        : (res.synced == res.total
            ? '✔ ${res.synced}/${res.total} original(aux) placé(s) en corbeille Google Drive.'
            : '⚠ ${res.synced}/${res.total} original(aux) synchronisé(s) avec la corbeille Drive (connectez Google Drive si besoin).');
    setState(() {
      _isSyncingDrive = false;
      _driveSyncStatus = msg;
    });
    if (!silent && msg != null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1E293B),
          content: Text(msg, style: const TextStyle(color: Colors.white, fontSize: 12)),
        ),
      );
    }
  }

  int _daysRemaining(int photoId) {
    final dt = widget.trashedAtByPhotoId[photoId];
    if (dt == null) return 30;
    final elapsed = DateTime.now().difference(dt).inDays;
    return (30 - elapsed).clamp(0, 30);
  }

  Future<void> _confirmEmptyTrash(List<PhotoItem> items) async {
    if (items.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Vider la corbeille ?',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
        ),
        content: Text(
          '${items.length} média(s) seront supprimés définitivement de l\'application ET de Google Drive.\n\nCette action est irréversible.',
          style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Annuler')),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.delete_forever_rounded, size: 18),
            label: const Text('Tout supprimer'),
          ),
        ],
      ),
    );
    if (ok == true) {
      setState(() => _isPurging = true);
      await widget.onEmptyOrDeletePermanent(List<PhotoItem>.from(items));
      if (mounted) {
        setState(() => _isPurging = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFF1E293B),
            content: Text('✔ Corbeille vidée (app + Google Drive).', style: TextStyle(color: Colors.white)),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.getTrashedPhotos();
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Corbeille (30 jours)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
            Text('${items.length} élément(s)', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
          ],
        ),
        actions: [
          if (items.isNotEmpty)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: const Color(0xFFEF4444)),
              onPressed: _isPurging ? null : () => _confirmEmptyTrash(items),
              icon: const Icon(Icons.delete_forever_rounded, size: 18),
              label: const Text('Vider', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            color: const Color(0xFFFFF7E8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.schedule_rounded, size: 16, color: Color(0xFFF97316)),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Conservés 30 jours, puis supprimés automatiquement de l\'app et de Google Drive à l\'ouverture.',
                        style: TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                      ),
                    ),
                    if (items.isNotEmpty && widget.onSyncDriveTrash != null)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF0EA5E9),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: _isSyncingDrive ? null : () => _runDriveTrashSync(silent: false),
                        icon: const Icon(Icons.cloud_sync_outlined, size: 16),
                        label: const Text('Sync Drive', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                      ),
                  ],
                ),
                if (_driveSyncStatus != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _driveSyncStatus!,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF0F766E)),
                  ),
                ],
              ],
            ),
          ),
          if (_isPurging || _isSyncingDrive)
            LinearProgressIndicator(color: _isPurging ? const Color(0xFFEF4444) : const Color(0xFF0EA5E9)),
          Expanded(
            child: items.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.delete_outline_rounded, size: 48, color: Color(0xFFCBD5E1)),
                        SizedBox(height: 10),
                        Text('La corbeille est vide', style: TextStyle(color: Color(0xFF64748B))),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final p = items[idx];
                      final days = _daysRemaining(p.id);
                      final thumb = p.thumbnailUrl;
                      return Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFEBDDC6)),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                width: 56,
                                height: 56,
                                color: const Color(0xFFF6EFE2),
                                child: thumb != null
                                    ? Image.network(thumb, fit: BoxFit.cover)
                                    : const Icon(Icons.photo, color: Color(0xFF94A3B8)),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.filename,
                                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 3),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: days <= 5 ? const Color(0xFFFEE2E2) : const Color(0xFFF6EFE2),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'J-$days avant suppression définitive',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: days <= 5 ? const Color(0xFFDC2626) : const Color(0xFF64748B),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Restaurer',
                              icon: const Icon(Icons.restore_from_trash_rounded, color: Color(0xFF10B981)),
                              onPressed: () async {
                                await widget.onRestore(p);
                                if (mounted) setState(() {});
                              },
                            ),
                            IconButton(
                              tooltip: 'Supprimer définitivement (App + Drive)',
                              icon: const Icon(Icons.delete_forever_rounded, color: Color(0xFFEF4444)),
                              onPressed: _isPurging
                                  ? null
                                  : () async {
                                      setState(() => _isPurging = true);
                                      await widget.onEmptyOrDeletePermanent([p]);
                                      if (mounted) setState(() => _isPurging = false);
                                    },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
