import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum AuthStatus { unknown, signedOut, signingIn, signedIn }

class AlternativeViewerAccount {
  final String displayName;
  final String primaryEmail;
  final List<String> aliasEmails;

  const AlternativeViewerAccount({
    required this.displayName,
    required this.primaryEmail,
    this.aliasEmails = const [],
  });

  List<String> get allEmails => [
        primaryEmail.trim().toLowerCase(),
        ...aliasEmails.map((e) => e.trim().toLowerCase()),
      ];

  bool matches(String email) {
    final norm = email.trim().toLowerCase();
    return norm.isNotEmpty && allEmails.contains(norm);
  }
}

class AuthUserSession {
  final AuthStatus status;
  final String? userId;
  final String? email;
  final String? displayName;
  final String? avatarUrl;
  final bool isAlternativeViewerAuth;

  const AuthUserSession({
    required this.status,
    this.userId,
    this.email,
    this.displayName,
    this.avatarUrl,
    this.isAlternativeViewerAuth = false,
  });

  bool get isSignedIn => status == AuthStatus.signedIn && (email?.isNotEmpty ?? false);

  String get shortLabel {
    if (displayName != null && displayName!.trim().isNotEmpty) {
      return displayName!.trim();
    }
    if (email != null && email!.isNotEmpty) {
      return email!.split('@').first;
    }
    return 'Invité';
  }

  static const AuthUserSession unknown = AuthUserSession(status: AuthStatus.unknown);
  static const AuthUserSession signedOut = AuthUserSession(status: AuthStatus.signedOut);
  static const AuthUserSession signingIn = AuthUserSession(status: AuthStatus.signingIn);
}

class CustomAlbumRecord {
  final String id;
  final String name;
  final String? parentId;
  final bool isFolder;
  final bool isDeleted;
  final String? createdByEmail;
  final String? createdByName;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CustomAlbumRecord({
    required this.id,
    required this.name,
    this.parentId,
    required this.isFolder,
    this.isDeleted = false,
    this.createdByEmail,
    this.createdByName,
    this.createdAt,
    this.updatedAt,
  });

  factory CustomAlbumRecord.fromJson(Map<String, dynamic> json) {
    return CustomAlbumRecord(
      id: json['id'].toString(),
      name: json['name'] as String? ?? '',
      parentId: json['parent_id']?.toString(),
      isFolder: json['is_folder'] == true,
      isDeleted: json['is_deleted'] == true,
      createdByEmail: json['created_by_email'] as String?,
      createdByName: json['created_by_name'] as String?,
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) : null,
      updatedAt: json['updated_at'] != null ? DateTime.tryParse(json['updated_at'].toString()) : null,
    );
  }
}

class CustomPhotoRecord {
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
  final List<String> albums;
  final String? addedByEmail;
  final String? addedByName;

  const CustomPhotoRecord({
    required this.id,
    required this.filename,
    required this.year,
    this.dateFolder = '',
    this.captureDate = '',
    this.width = 0,
    this.height = 0,
    this.fileSize = 0,
    this.isVideo = false,
    this.driveId,
    this.cameraModel,
    this.country,
    this.city,
    required this.albums,
    this.addedByEmail,
    this.addedByName,
  });

  factory CustomPhotoRecord.fromJson(Map<String, dynamic> json) {
    final rawAlbums = json['albums'];
    List<String> parsedAlbums = [];
    if (rawAlbums is List) {
      parsedAlbums = rawAlbums.map((e) => e.toString()).toList();
    } else if (rawAlbums is String && rawAlbums.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawAlbums);
        if (decoded is List) {
          parsedAlbums = decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {}
    }

    return CustomPhotoRecord(
      id: (json['id'] as num).toInt(),
      filename: json['filename'] as String? ?? '',
      year: json['year'] as String? ?? '2026',
      dateFolder: json['date_folder'] as String? ?? '',
      captureDate: json['capture_date'] as String? ?? '',
      width: (json['width'] as num?)?.toInt() ?? 0,
      height: (json['height'] as num?)?.toInt() ?? 0,
      fileSize: (json['file_size'] as num?)?.toInt() ?? 0,
      isVideo: json['is_video'] == true,
      driveId: json['drive_id'] as String?,
      cameraModel: json['camera_model'] as String?,
      country: json['country'] as String?,
      city: json['city'] as String?,
      albums: parsedAlbums,
      addedByEmail: json['added_by_email'] as String?,
      addedByName: json['added_by_name'] as String?,
    );
  }
}

class PhotoOverrideRecord {
  final int photoId;
  final List<String> addedAlbums;
  final List<String> removedAlbums;
  final bool isDeleted;
  final String? updatedByEmail;
  final String? updatedByName;

  const PhotoOverrideRecord({
    required this.photoId,
    required this.addedAlbums,
    required this.removedAlbums,
    this.isDeleted = false,
    this.updatedByEmail,
    this.updatedByName,
  });

  factory PhotoOverrideRecord.fromJson(Map<String, dynamic> json) {
    List<String> parseList(dynamic raw) {
      if (raw is List) return raw.map((e) => e.toString()).toList();
      if (raw is String && raw.isNotEmpty) {
        try {
          final d = jsonDecode(raw);
          if (d is List) return d.map((e) => e.toString()).toList();
        } catch (_) {}
      }
      return [];
    }

    return PhotoOverrideRecord(
      photoId: (json['photo_id'] as num).toInt(),
      addedAlbums: parseList(json['added_albums']),
      removedAlbums: parseList(json['removed_albums']),
      isDeleted: json['is_deleted'] == true,
      updatedByEmail: json['updated_by_email'] as String?,
      updatedByName: json['updated_by_name'] as String?,
    );
  }
}

class PhotoLikeRecord {
  final int photoId;
  final String userEmail;
  final String userName;

  const PhotoLikeRecord({
    required this.photoId,
    required this.userEmail,
    required this.userName,
  });

  factory PhotoLikeRecord.fromJson(Map<String, dynamic> json) {
    return PhotoLikeRecord(
      photoId: (json['photo_id'] as num).toInt(),
      userEmail: json['user_email'] as String? ?? '',
      userName: json['user_name'] as String? ?? '',
    );
  }
}

class CloudDeltaState {
  final List<CustomAlbumRecord> customAlbums;
  final List<CustomPhotoRecord> customPhotos;
  final Map<int, PhotoOverrideRecord> overridesByPhotoId;
  final Map<int, List<PhotoLikeRecord>> likesByPhotoId;
  final bool tableReady;

  const CloudDeltaState({
    required this.customAlbums,
    required this.customPhotos,
    required this.overridesByPhotoId,
    required this.likesByPhotoId,
    this.tableReady = true,
  });
}

class CloudSyncService {
  CloudSyncService._();

  static const String supabaseUrl = 'https://wnhewgsaedayonccynen.supabase.co';
  static const String supabasePublishableKey =
      'sb_publishable_WZopMcHkGcXRFexLWqFl8g_xInYIwBm';

  /// Web OAuth Client ID Google Cloud (format xxxx.apps.googleusercontent.com)
  /// Même projet Google Cloud Console que vos autres projets.
  static const String googleWebClientId =
      '46362990646-g8jlqo1t641ivopje5ebojjnrccrv2hb.apps.googleusercontent.com';

  static const String remoteCatalogUrl =
      'https://raw.githubusercontent.com/bdewev18-droid/Gallerie/main/assets/data/catalog.json';

  static const String _kPrefAltViewerEmail = 'alt_viewer_session_email';
  static const String _kPrefAltViewerName = 'alt_viewer_session_name';

  /// Comptes autorisés pour la connexion alternative sans Google (jamais administrateurs)
  static const List<AlternativeViewerAccount> alternativeViewerAccounts = [
    AlternativeViewerAccount(
      displayName: 'Véronique',
      primaryEmail: 'jmv-genot@orange.fr',
    ),
    AlternativeViewerAccount(
      displayName: 'Berthin',
      primaryEmail: 'berthingenot59@icould.com',
      aliasEmails: ['berthingenot59@icloud.com'],
    ),
    AlternativeViewerAccount(
      displayName: 'Daniel',
      primaryEmail: 'daniel.borowczyk@orange.fr',
    ),
  ];

  static AlternativeViewerAccount? matchAlternativeViewer(String email) {
    final norm = email.trim().toLowerCase();
    if (norm.isEmpty) return null;
    for (final acc in alternativeViewerAccounts) {
      if (acc.matches(norm)) return acc;
    }
    return null;
  }

  /// Masque 80 % des caractères d'une saisie email (laisse 1 caractère sur 5 visible)
  static String maskEmail80(String text) {
    if (text.isEmpty) return '';
    final buf = StringBuffer();
    for (int i = 0; i < text.length; i++) {
      buf.write(i % 5 == 0 ? text[i] : '•');
    }
    return buf.toString();
  }

  static bool _initialized = false;
  static late final GoogleSignIn _googleSignIn;
  static final StreamController<AuthUserSession> _authController =
      StreamController<AuthUserSession>.broadcast();
  static AuthUserSession _currentAuth = AuthUserSession.signedOut;

  static Stream<AuthUserSession> get authStream => _authController.stream;
  static AuthUserSession get currentAuth => _currentAuth;

  /// Initialise Supabase Auth + GoogleSignIn
  static Future<void> initialize() async {
    if (_initialized) return;
    try {
      await Supabase.initialize(
        url: supabaseUrl,
        anonKey: supabasePublishableKey,
      );
      if (!kIsWeb) {
        _googleSignIn = GoogleSignIn(
          scopes: const [
            'email',
            'openid',
            'profile',
            'https://www.googleapis.com/auth/drive.file',
          ],
          signInOption: SignInOption.standard,
          serverClientId: googleWebClientId.isEmpty ? null : googleWebClientId,
          forceCodeForRefreshToken: false,
        );
      }

      Supabase.instance.client.auth.onAuthStateChange.listen((data) {
        _updateFromSupabaseSession(data.session);
      });
      final currentSession = Supabase.instance.client.auth.currentSession;
      if (currentSession != null) {
        _updateFromSupabaseSession(currentSession);
      } else {
        await _restoreAlternativeViewerSession();
      }
      _initialized = true;
    } catch (e) {
      debugPrint('CloudSyncService.initialize error: $e');
      rethrow;
    }
  }

  static Future<void> _restoreAlternativeViewerSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedEmail = prefs.getString(_kPrefAltViewerEmail)?.trim().toLowerCase();
      if (savedEmail == null || savedEmail.isEmpty) {
        _currentAuth = AuthUserSession.signedOut;
        _authController.add(_currentAuth);
        return;
      }
      final account = matchAlternativeViewer(savedEmail);
      if (account == null) {
        await prefs.remove(_kPrefAltViewerEmail);
        await prefs.remove(_kPrefAltViewerName);
        _currentAuth = AuthUserSession.signedOut;
        _authController.add(_currentAuth);
        return;
      }
      final savedName = prefs.getString(_kPrefAltViewerName)?.trim();
      _currentAuth = AuthUserSession(
        status: AuthStatus.signedIn,
        userId: 'alt_${account.primaryEmail}',
        email: savedEmail,
        displayName: (savedName != null && savedName.isNotEmpty) ? savedName : account.displayName,
        isAlternativeViewerAuth: true,
      );
      _authController.add(_currentAuth);
    } catch (e) {
      debugPrint('restoreAlternativeViewerSession error: $e');
    }
  }

  static Future<void> _clearAlternativeViewerPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kPrefAltViewerEmail);
      await prefs.remove(_kPrefAltViewerName);
    } catch (_) {}
  }

  /// Connexion alternative sans compte Google (Véronique & Berthin uniquement — jamais admin)
  static Future<AuthUserSession?> signInAsAlternativeViewer(String rawEmail) async {
    final norm = rawEmail.trim().toLowerCase();
    final account = matchAlternativeViewer(norm);
    if (account == null) {
      return null;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kPrefAltViewerEmail, norm);
      await prefs.setString(_kPrefAltViewerName, account.displayName);
    } catch (_) {}
    _currentAuth = AuthUserSession(
      status: AuthStatus.signedIn,
      userId: 'alt_${account.primaryEmail}',
      email: norm,
      displayName: account.displayName,
      isAlternativeViewerAuth: true,
    );
    _authController.add(_currentAuth);
    return _currentAuth;
  }

  static void _updateFromSupabaseSession(Session? session) {
    if (session == null) {
      if (_currentAuth.isAlternativeViewerAuth) {
        return;
      }
      _currentAuth = AuthUserSession.signedOut;
    } else {
      _clearAlternativeViewerPrefs();
      final user = session.user;
      final meta = user.userMetadata ?? {};
      final fullName = (meta['full_name'] ?? meta['name'])?.toString();
      final avatar = (meta['avatar_url'] ?? meta['picture'])?.toString();
      _currentAuth = AuthUserSession(
        status: AuthStatus.signedIn,
        userId: user.id,
        email: user.email,
        displayName: fullName,
        avatarUrl: avatar,
      );
    }
    _authController.add(_currentAuth);
  }

  /// Connexion Google (Web : OAuth Redirect Supabase, Android : GoogleSignIn + signInWithIdToken)
  static Future<AuthUserSession> signInWithGoogle() async {
    if (!_initialized) {
      await initialize();
    }
    _currentAuth = AuthUserSession.signingIn;
    _authController.add(_currentAuth);

    try {
      final client = Supabase.instance.client;
      if (kIsWeb) {
        final redirect = _webRedirectUrl();
        await client.auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: redirect,
          scopes: 'https://www.googleapis.com/auth/drive.file',
        );
        return _currentAuth;
      }

      GoogleSignInAccount? account;
      try {
        account = await _googleSignIn.signInSilently();
      } catch (_) {}
      account ??= await _googleSignIn.signIn();

      if (account == null) {
        _currentAuth = AuthUserSession.signedOut;
        _authController.add(_currentAuth);
        throw StateError(
          'Connexion Google annulée ou SHA-1 du keystore non déclaré dans Google Cloud Console '
          '(Package: com.dewevre.gallerie, SHA-1: 2A:23:B2:2E:FB:C2:76:3B:DC:14:D5:17:7C:63:65:9D:49:1F:32:96).',
        );
      }

      final googleAuth = await account.authentication;
      final idToken = googleAuth.idToken;
      final accessToken = googleAuth.accessToken;

      if (idToken == null || idToken.isEmpty) {
        _currentAuth = AuthUserSession.signedOut;
        _authController.add(_currentAuth);
        throw StateError(
          'idToken Google vide. Vérifiez que le client OAuth Android (com.dewevre.gallerie) '
          'et le Web Client ID sont configurés dans Google Cloud Console et Supabase.',
        );
      }

      final response = await client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        accessToken: accessToken,
      );
      _updateFromSupabaseSession(response.session);
      return _currentAuth;
    } catch (e) {
      _currentAuth = AuthUserSession.signedOut;
      _authController.add(_currentAuth);
      rethrow;
    }
  }

  /// Déconnexion Google, Supabase & session alternative
  static Future<void> signOut() async {
    await _clearAlternativeViewerPrefs();
    try {
      if (_initialized) {
        await Supabase.instance.client.auth.signOut();
      }
    } catch (_) {}
    try {
      if (!kIsWeb && await _googleSignIn.isSignedIn()) {
        await _googleSignIn.signOut();
      }
    } catch (_) {}
    _currentAuth = AuthUserSession.signedOut;
    _authController.add(_currentAuth);
  }

  static String _webRedirectUrl() {
    const String path = 'Gallerie/';
    const String fallback = 'http://127.0.0.1:8084/Gallerie/';
    try {
      final uri = Uri.base;
      if (uri.host.isEmpty) return fallback;
      final origin = '${uri.scheme}://${uri.host}${uri.hasPort ? ':${uri.port}' : ''}/';
      return '$origin$path';
    } catch (_) {
      return fallback;
    }
  }

  static Map<String, String> get _anonHeaders => const {
        'apikey': supabasePublishableKey,
        'Authorization': 'Bearer $supabasePublishableKey',
        'Content-Type': 'application/json',
      };

  static Map<String, String> get _headers {
    String bearer = supabasePublishableKey;
    if (_initialized) {
      final session = Supabase.instance.client.auth.currentSession;
      if (session != null && session.accessToken.isNotEmpty && !session.isExpired) {
        bearer = session.accessToken;
      }
    }
    return {
      'apikey': supabasePublishableKey,
      'Authorization': 'Bearer $bearer',
      'Content-Type': 'application/json',
    };
  }

  /// Extrait un ID Google Drive à partir d'une URL Drive complète ou d'un ID brut
  static String? extractDriveId(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;

    final fileMatch = RegExp(r'/d/([a-zA-Z0-9_-]{15,})').firstMatch(trimmed);
    if (fileMatch != null) return fileMatch.group(1);

    final idParamMatch = RegExp(r'[?&]id=([a-zA-Z0-9_-]{15,})').firstMatch(trimmed);
    if (idParamMatch != null) return idParamMatch.group(1);

    if (RegExp(r'^[a-zA-Z0-9_-]{15,}$').hasMatch(trimmed)) {
      return trimmed;
    }
    return trimmed;
  }

  /// Récupère toutes les lignes d'une table Supabase REST en paginant par tranches de 1000
  /// (PostgREST tronque silencieusement à 1000 lignes sans header Range).
  static Future<({bool tableReady, List<dynamic> rows})> _fetchAllRestRows(String url) async {
    const int pageSize = 1000;
    final allRows = <dynamic>[];
    var headers = _headers;
    int offset = 0;

    while (true) {
      final pagedHeaders = <String, String>{
        ...headers,
        'Range-Unit': 'items',
        'Range': '$offset-${offset + pageSize - 1}',
      };
      var resp = await http
          .get(Uri.parse(url), headers: pagedHeaders)
          .timeout(const Duration(seconds: 15));

      // Si le JWT de session était expiré (401), retenter automatiquement avec la clé publishable
      if (resp.statusCode == 401 && headers != _anonHeaders) {
        headers = _anonHeaders;
        final retryHeaders = <String, String>{
          ...headers,
          'Range-Unit': 'items',
          'Range': '$offset-${offset + pageSize - 1}',
        };
        resp = await http
            .get(Uri.parse(url), headers: retryHeaders)
            .timeout(const Duration(seconds: 15));
      }

      if (resp.statusCode == 416) {
        // Fin exacte atteinte sur un multiple de 1000
        break;
      }
      if (resp.statusCode == 404 || resp.statusCode == 401) {
        return (tableReady: false, rows: const <dynamic>[]);
      }
      if (resp.statusCode != 200 && resp.statusCode != 206) {
        break;
      }

      final page = jsonDecode(resp.body) as List<dynamic>;
      allRows.addAll(page);
      if (page.length < pageSize) {
        break;
      }
      offset += pageSize;
    }

    return (tableReady: true, rows: allRows);
  }

  /// Charge toutes les modifications collaboratives et les likes depuis Supabase
  static Future<CloudDeltaState> fetchCloudDeltas() async {
    try {
      final results = await Future.wait([
        _fetchAllRestRows('$supabaseUrl/rest/v1/custom_albums?select=*&order=created_at.asc'),
        _fetchAllRestRows('$supabaseUrl/rest/v1/custom_photos?select=*&order=created_at.desc'),
        _fetchAllRestRows('$supabaseUrl/rest/v1/photo_overrides?select=*&order=photo_id.asc'),
        _fetchAllRestRows('$supabaseUrl/rest/v1/photo_likes?select=*&order=created_at.asc'),
      ]);

      if (!results[0].tableReady) {
        return const CloudDeltaState(
          customAlbums: [],
          customPhotos: [],
          overridesByPhotoId: {},
          likesByPhotoId: {},
          tableReady: false,
        );
      }

      final customAlbums = results[0]
          .rows
          .map((e) => CustomAlbumRecord.fromJson(e as Map<String, dynamic>))
          .toList();

      final customPhotos = results[1]
          .rows
          .map((e) => CustomPhotoRecord.fromJson(e as Map<String, dynamic>))
          .toList();

      final overrides = <int, PhotoOverrideRecord>{};
      for (final item in results[2].rows) {
        final rec = PhotoOverrideRecord.fromJson(item as Map<String, dynamic>);
        overrides[rec.photoId] = rec;
      }

      final likesByPhoto = <int, List<PhotoLikeRecord>>{};
      for (final item in results[3].rows) {
        final like = PhotoLikeRecord.fromJson(item as Map<String, dynamic>);
        likesByPhoto.putIfAbsent(like.photoId, () => []).add(like);
      }

      return CloudDeltaState(
        customAlbums: customAlbums,
        customPhotos: customPhotos,
        overridesByPhotoId: overrides,
        likesByPhotoId: likesByPhoto,
        tableReady: true,
      );
    } catch (e) {
      debugPrint('CloudSyncService.fetchCloudDeltas error: $e');
      return const CloudDeltaState(
        customAlbums: [],
        customPhotos: [],
        overridesByPhotoId: {},
        likesByPhotoId: {},
        tableReady: false,
      );
    }
  }

  /// Crée ou modifie (déplace, renomme, supprime) un dossier ou album dans Supabase
  static Future<bool> createCustomAlbum({
    required String id,
    required String name,
    String? parentId,
    required bool isFolder,
    bool isDeleted = false,
  }) async {
    try {
      final uri = Uri.parse('$supabaseUrl/rest/v1/custom_albums');
      final payload = <String, dynamic>{
        'id': id,
        'name': name.trim(),
        'parent_id': parentId,
        'is_folder': isFolder,
        'is_deleted': isDeleted,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
      if (_currentAuth.isSignedIn) {
        payload['created_by_email'] = _currentAuth.email;
        payload['created_by_name'] = _currentAuth.shortLabel;
      }

      var response = await http
          .post(
            uri,
            headers: {
              ..._headers,
              'Prefer': 'resolution=merge-duplicates',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 401) {
        response = await http
            .post(
              uri,
              headers: {
                ..._anonHeaders,
                'Prefer': 'resolution=merge-duplicates',
              },
              body: jsonEncode(payload),
            )
            .timeout(const Duration(seconds: 10));
      }
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('CloudSyncService.createCustomAlbum error: $e');
      return false;
    }
  }

  /// Ajoute une nouvelle photo ou vidéo Google Drive dans Supabase avec l'auteur connecté
  static Future<bool> addCustomPhoto(CustomPhotoRecord photo) async {
    try {
      final uri = Uri.parse('$supabaseUrl/rest/v1/custom_photos');
      final payload = <String, dynamic>{
        'id': photo.id,
        'filename': photo.filename,
        'year': photo.year,
        'date_folder': photo.dateFolder,
        'capture_date': photo.captureDate,
        'width': photo.width,
        'height': photo.height,
        'file_size': photo.fileSize,
        'is_video': photo.isVideo,
        'drive_id': photo.driveId,
        'camera_model': photo.cameraModel,
        'country': photo.country,
        'city': photo.city,
        'albums': photo.albums,
      };
      if (_currentAuth.isSignedIn) {
        payload['added_by_email'] = _currentAuth.email;
        payload['added_by_name'] = _currentAuth.shortLabel;
      }

      var response = await http
          .post(
            uri,
            headers: {
              ..._headers,
              'Prefer': 'resolution=merge-duplicates',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 401) {
        response = await http
            .post(
              uri,
              headers: {
                ..._anonHeaders,
                'Prefer': 'resolution=merge-duplicates',
              },
              body: jsonEncode(payload),
            )
            .timeout(const Duration(seconds: 10));
      }
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('CloudSyncService.addCustomPhoto error: $e');
      return false;
    }
  }

  /// Associe ou retire un album sur une photo, ou la met à la corbeille
  static Future<bool> savePhotoOverride(PhotoOverrideRecord overrideRec) async {
    try {
      final uri = Uri.parse('$supabaseUrl/rest/v1/photo_overrides');
      final payload = <String, dynamic>{
        'photo_id': overrideRec.photoId,
        'added_albums': overrideRec.addedAlbums,
        'removed_albums': overrideRec.removedAlbums,
        'is_deleted': overrideRec.isDeleted,
        'deleted_at': overrideRec.isDeleted ? DateTime.now().toUtc().toIso8601String() : null,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
      if (_currentAuth.isSignedIn) {
        payload['updated_by_email'] = _currentAuth.email;
        payload['updated_by_name'] = _currentAuth.shortLabel;
      }

      var response = await http
          .post(
            uri,
            headers: {
              ..._headers,
              'Prefer': 'resolution=merge-duplicates',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 401) {
        response = await http
            .post(
              uri,
              headers: {
                ..._anonHeaders,
                'Prefer': 'resolution=merge-duplicates',
              },
              body: jsonEncode(payload),
            )
            .timeout(const Duration(seconds: 10));
      }
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('CloudSyncService.savePhotoOverride error: $e');
      return false;
    }
  }

  /// Ajoute ou retire un Like ("J'aime") sur une photo pour l'utilisateur connecté
  static Future<bool> togglePhotoLike({
    required int photoId,
    required bool isCurrentlyLiked,
  }) async {
    if (!_currentAuth.isSignedIn || _currentAuth.email == null) return false;
    final email = _currentAuth.email!;
    final name = _currentAuth.shortLabel;

    try {
      if (isCurrentlyLiked) {
        final uri = Uri.parse(
          '$supabaseUrl/rest/v1/photo_likes?photo_id=eq.$photoId&user_email=eq.${Uri.encodeQueryComponent(email)}',
        );
        final response = await http.delete(uri, headers: _headers).timeout(const Duration(seconds: 6));
        return response.statusCode >= 200 && response.statusCode < 300;
      } else {
        final uri = Uri.parse('$supabaseUrl/rest/v1/photo_likes');
        final response = await http
            .post(
              uri,
              headers: {
                ..._headers,
                'Prefer': 'resolution=merge-duplicates',
              },
              body: jsonEncode({
                'photo_id': photoId,
                'user_email': email,
                'user_name': name,
              }),
            )
            .timeout(const Duration(seconds: 6));
        return response.statusCode >= 200 && response.statusCode < 300;
      }
    } catch (e) {
      debugPrint('CloudSyncService.togglePhotoLike error: $e');
      return false;
    }
  }

  static final Map<String, String> _driveFolderIdCache = {};
  static final Map<String, Future<String?>> _driveFolderInFlight = {};
  static final Map<String, String> _photoParentFolderCache = {};
  static final Map<String, String> _xmpFileIdCache = {};

  /// Vérifie ou déclenche la session Google Drive une seule fois avant un lot d'uploads
  static Future<bool> ensureGoogleDriveAuth() async {
    final token = await _getGoogleDriveAccessToken();
    return token != null && token.isNotEmpty;
  }

  /// Récupère un accessToken Google OAuth autorisé pour Google Drive (drive.file)
  static Future<String?> _getGoogleDriveAccessToken({
    bool forceRefresh = false,
    bool interactive = true,
  }) async {
    if (kIsWeb) {
      return Supabase.instance.client.auth.currentSession?.providerToken;
    }
    var account = _googleSignIn.currentUser;
    account ??= await _googleSignIn.signInSilently();
    if (account == null && interactive) {
      account = await _googleSignIn.signIn();
    }
    if (account == null) return null;
    if (forceRefresh) {
      try {
        await account.clearAuthCache();
      } catch (_) {}
    }
    if (interactive) {
      try {
        await _googleSignIn.requestScopes(const ['https://www.googleapis.com/auth/drive.file']);
      } catch (_) {}
    }
    final auth = await account.authentication;
    return auth.accessToken;
  }

  /// Trouve ou crée un dossier dédié sur Google Drive (avec cache mémoire + déduplication concurrente)
  static Future<String?> _ensureDriveFolder(String token, String folderName) async {
    final key = folderName.trim();
    if (key.isEmpty) return null;
    final cached = _driveFolderIdCache[key];
    if (cached != null && cached.isNotEmpty) return cached;

    final inFlight = _driveFolderInFlight[key];
    if (inFlight != null) return inFlight;

    final future = () async {
      try {
        final safeName = key.replaceAll("'", "\\'");
        final q = Uri.encodeQueryComponent(
          "name='$safeName' and mimeType='application/vnd.google-apps.folder' and trashed=false",
        );
        final searchResp = await http
            .get(
              Uri.parse('https://www.googleapis.com/drive/v3/files?q=$q&fields=files(id,name)'),
              headers: {'Authorization': 'Bearer $token'},
            )
            .timeout(const Duration(seconds: 15));
        if (searchResp.statusCode == 200) {
          final data = jsonDecode(searchResp.body) as Map<String, dynamic>;
          final files = (data['files'] as List<dynamic>?) ?? const [];
          if (files.isNotEmpty) {
            final id = (files.first as Map<String, dynamic>)['id']?.toString();
            if (id != null && id.isNotEmpty) {
              _driveFolderIdCache[key] = id;
              return id;
            }
          }
        }
        final createResp = await http
            .post(
              Uri.parse('https://www.googleapis.com/drive/v3/files?fields=id'),
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json',
              },
              body: jsonEncode({
                'name': key,
                'mimeType': 'application/vnd.google-apps.folder',
              }),
            )
            .timeout(const Duration(seconds: 15));
        if (createResp.statusCode >= 200 && createResp.statusCode < 300) {
          final created = jsonDecode(createResp.body) as Map<String, dynamic>;
          final id = created['id']?.toString();
          if (id != null && id.isNotEmpty) {
            _driveFolderIdCache[key] = id;
            return id;
          }
        }
      } catch (_) {}
      return null;
    }();

    _driveFolderInFlight[key] = future;
    try {
      return await future;
    } finally {
      _driveFolderInFlight.remove(key);
    }
  }

  /// Envoie un fichier (photo/vidéo) vers Google Drive en streaming (uploadType=resumable)
  /// pour éviter toute surcharge RAM (OOM) même sur de gros lots de 200+ photos ou vidéos.
  static Future<String> uploadFileToGoogleDrive({
    required String filename,
    String? filePath,
    Uint8List? bytes,
    String mimeType = 'image/jpeg',
    String? folderName,
  }) async {
    final useFileStream = !kIsWeb && filePath != null && filePath.isNotEmpty;
    File? localFile;
    int contentLength = 0;

    if (useFileStream) {
      localFile = File(filePath);
      if (!await localFile.exists()) {
        throw StateError('Fichier local introuvable : $filename');
      }
      contentLength = await localFile.length();
    } else if (bytes != null) {
      contentLength = bytes.length;
    } else {
      throw StateError('Aucune donnée à envoyer pour $filename');
    }

    var token = await _getGoogleDriveAccessToken();
    if (token == null || token.isEmpty) {
      throw StateError(
        'Session Google Drive requise : déconnectez-vous puis reconnectez-vous avec Google pour autoriser l\'envoi vers Drive.',
      );
    }

    Future<http.Response> initResumableSession(String accessToken) async {
      String? parentFolderId;
      if (folderName != null && folderName.trim().isNotEmpty) {
        parentFolderId = await _ensureDriveFolder(accessToken, folderName.trim());
      }
      final metaJson = jsonEncode({
        'name': filename,
        'mimeType': mimeType,
        if (parentFolderId != null) 'parents': [parentFolderId],
      });
      return http
          .post(
            Uri.parse('https://www.googleapis.com/upload/drive/v3/files?uploadType=resumable&fields=id'),
            headers: {
              'Authorization': 'Bearer $accessToken',
              'Content-Type': 'application/json; charset=UTF-8',
              'X-Upload-Content-Type': mimeType,
              'X-Upload-Content-Length': '$contentLength',
            },
            body: metaJson,
          )
          .timeout(const Duration(seconds: 30));
    }

    var initResp = await initResumableSession(token);
    if (initResp.statusCode == 401) {
      // Token expiré pendant un gros lot : rafraîchissement automatique
      final refreshed = await _getGoogleDriveAccessToken(forceRefresh: true);
      if (refreshed != null && refreshed.isNotEmpty) {
        token = refreshed;
        initResp = await initResumableSession(token);
      }
    }

    if (initResp.statusCode < 200 || initResp.statusCode >= 300) {
      throw StateError('Erreur init Google Drive (${initResp.statusCode}) : ${initResp.body}');
    }

    final sessionUri = initResp.headers['location'];
    if (sessionUri == null || sessionUri.isEmpty) {
      throw StateError('URI de session Google Drive manquante.');
    }

    final uploadTimeout = Duration(seconds: contentLength > 15 * 1024 * 1024 ? 300 : 120);
    int uploadStatusCode;
    String uploadBody;

    if (useFileStream && localFile != null) {
      final client = http.Client();
      try {
        final req = http.StreamedRequest('PUT', Uri.parse(sessionUri));
        req.headers['Content-Type'] = mimeType;
        req.headers['Content-Length'] = '$contentLength';
        final responseFuture = client.send(req);
        try {
          await for (final chunk in localFile.openRead()) {
            req.sink.add(chunk);
          }
          await req.sink.close();
        } catch (e) {
          req.sink.addError(e);
          await req.sink.close();
          rethrow;
        }
        final streamedResp = await responseFuture.timeout(uploadTimeout);
        uploadStatusCode = streamedResp.statusCode;
        uploadBody = await streamedResp.stream.bytesToString();
      } finally {
        client.close();
      }
    } else {
      final putResp = await http
          .put(
            Uri.parse(sessionUri),
            headers: {
              'Content-Type': mimeType,
              'Content-Length': '$contentLength',
            },
            body: bytes,
          )
          .timeout(uploadTimeout);
      uploadStatusCode = putResp.statusCode;
      uploadBody = putResp.body;
    }

    if (uploadStatusCode < 200 || uploadStatusCode >= 300) {
      throw StateError('Erreur Google Drive ($uploadStatusCode) : $uploadBody');
    }

    final parsed = jsonDecode(uploadBody) as Map<String, dynamic>;
    final fileId = parsed['id']?.toString();
    if (fileId == null || fileId.isEmpty) {
      throw StateError('ID Google Drive manquant après envoi.');
    }

    // Rendre la miniature/aperçu visible pour les autres membres de la famille
    try {
      await http
          .post(
            Uri.parse('https://www.googleapis.com/drive/v3/files/$fileId/permissions'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'role': 'reader', 'type': 'anyone'}),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {}

    return fileId;
  }

  /// Crée ou met à jour un fichier sidecar `.xmp` à côté de la photo sur Google Drive
  /// afin de conserver les étoiles, le statut (validé/rejeté) et les likes pour RapidRAW / Lightroom.
  static Future<bool> upsertXmpSidecarNextToDriveFile({
    required String photoDriveId,
    required String xmpFilename,
    required String xmpContent,
  }) async {
    try {
      var token = await _getGoogleDriveAccessToken(interactive: false);
      if (token == null || token.isEmpty) return false;

      // 1. Trouver le dossier parent de la photo (mis en cache)
      var parentId = _photoParentFolderCache[photoDriveId];
      if (parentId == null) {
        final metaResp = await http
            .get(
              Uri.parse('https://www.googleapis.com/drive/v3/files/$photoDriveId?fields=parents'),
              headers: {'Authorization': 'Bearer $token'},
            )
            .timeout(const Duration(seconds: 12));
        if (metaResp.statusCode == 401) {
          final refreshed = await _getGoogleDriveAccessToken(forceRefresh: true, interactive: false);
          if (refreshed == null || refreshed.isEmpty) return false;
          token = refreshed;
          final retryMeta = await http
              .get(
                Uri.parse('https://www.googleapis.com/drive/v3/files/$photoDriveId?fields=parents'),
                headers: {'Authorization': 'Bearer $token'},
              )
              .timeout(const Duration(seconds: 12));
          if (retryMeta.statusCode == 200) {
            final parsed = jsonDecode(retryMeta.body) as Map<String, dynamic>;
            final parents = (parsed['parents'] as List<dynamic>?) ?? const [];
            if (parents.isNotEmpty) {
              parentId = parents.first.toString();
              _photoParentFolderCache[photoDriveId] = parentId;
            }
          }
        } else if (metaResp.statusCode == 200) {
          final parsed = jsonDecode(metaResp.body) as Map<String, dynamic>;
          final parents = (parsed['parents'] as List<dynamic>?) ?? const [];
          if (parents.isNotEmpty) {
            parentId = parents.first.toString();
            _photoParentFolderCache[photoDriveId] = parentId;
          }
        }
      }

      final cacheKey = '${parentId ?? 'root'}/$xmpFilename';
      var existingXmpId = _xmpFileIdCache[cacheKey];

      // 2. Chercher si le .xmp existe déjà dans ce dossier
      if (existingXmpId == null) {
        final safeName = xmpFilename.replaceAll("'", "\\'");
        final parentClause = parentId != null ? " and '$parentId' in parents" : '';
        final q = Uri.encodeQueryComponent("name='$safeName'$parentClause and trashed=false");
        final searchResp = await http
            .get(
              Uri.parse('https://www.googleapis.com/drive/v3/files?q=$q&fields=files(id)'),
              headers: {'Authorization': 'Bearer $token'},
            )
            .timeout(const Duration(seconds: 12));
        if (searchResp.statusCode == 200) {
          final data = jsonDecode(searchResp.body) as Map<String, dynamic>;
          final files = (data['files'] as List<dynamic>?) ?? const [];
          if (files.isNotEmpty) {
            existingXmpId = (files.first as Map<String, dynamic>)['id']?.toString();
            if (existingXmpId != null && existingXmpId.isNotEmpty) {
              _xmpFileIdCache[cacheKey] = existingXmpId;
            }
          }
        }
      }

      final xmpBytes = Uint8List.fromList(utf8.encode(xmpContent));

      // 3. Mise à jour in-place si existant
      if (existingXmpId != null && existingXmpId.isNotEmpty) {
        final patchResp = await http
            .patch(
              Uri.parse('https://www.googleapis.com/upload/drive/v3/files/$existingXmpId?uploadType=media'),
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/rdf+xml; charset=UTF-8',
              },
              body: xmpBytes,
            )
            .timeout(const Duration(seconds: 20));
        if (patchResp.statusCode >= 200 && patchResp.statusCode < 300) {
          return true;
        }
        if (patchResp.statusCode == 404) {
          _xmpFileIdCache.remove(cacheKey);
        } else {
          return false;
        }
      }

      // 4. Création d'un nouveau fichier .xmp dans le même dossier Drive
      final metaJson = jsonEncode({
        'name': xmpFilename,
        'mimeType': 'application/rdf+xml',
        if (parentId != null) 'parents': [parentId],
      });
      final initResp = await http
          .post(
            Uri.parse('https://www.googleapis.com/upload/drive/v3/files?uploadType=resumable&fields=id'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json; charset=UTF-8',
              'X-Upload-Content-Type': 'application/rdf+xml',
              'X-Upload-Content-Length': '${xmpBytes.length}',
            },
            body: metaJson,
          )
          .timeout(const Duration(seconds: 15));
      if (initResp.statusCode < 200 || initResp.statusCode >= 300) return false;
      final sessionUri = initResp.headers['location'];
      if (sessionUri == null || sessionUri.isEmpty) return false;

      final putResp = await http
          .put(
            Uri.parse(sessionUri),
            headers: {
              'Content-Type': 'application/rdf+xml; charset=UTF-8',
              'Content-Length': '${xmpBytes.length}',
            },
            body: xmpBytes,
          )
          .timeout(const Duration(seconds: 20));
      if (putResp.statusCode < 200 || putResp.statusCode >= 300) return false;

      final parsed = jsonDecode(putResp.body) as Map<String, dynamic>;
      final createdId = parsed['id']?.toString();
      if (createdId != null && createdId.isNotEmpty) {
        _xmpFileIdCache[cacheKey] = createdId;
      }
      return true;
    } catch (e) {
      debugPrint('CloudSyncService.upsertXmpSidecarNextToDriveFile error: $e');
      return false;
    }
  }

  /// Déplace un fichier Google Drive vers la corbeille (trashed=true) ou le restaure (trashed=false)
  static Future<bool> setGoogleDriveFileTrashed(String fileId, {required bool trashed}) async {
    try {
      final token = await _getGoogleDriveAccessToken();
      if (token == null || token.isEmpty) return false;
      final resp = await http
          .patch(
            Uri.parse('https://www.googleapis.com/drive/v3/files/$fileId'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'trashed': trashed}),
          )
          .timeout(const Duration(seconds: 10));
      return (resp.statusCode >= 200 && resp.statusCode < 300) || (trashed && resp.statusCode == 404);
    } catch (e) {
      debugPrint('CloudSyncService.setGoogleDriveFileTrashed error: $e');
      return false;
    }
  }

  /// Supprime définitivement un fichier sur Google Drive (si autorisé)
  static Future<bool> deleteFileFromGoogleDrive(String fileId) async {
    try {
      final token = await _getGoogleDriveAccessToken();
      if (token == null || token.isEmpty) return false;
      final resp = await http
          .delete(
            Uri.parse('https://www.googleapis.com/drive/v3/files/$fileId'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 10));
      return (resp.statusCode >= 200 && resp.statusCode < 300) || resp.statusCode == 404;
    } catch (e) {
      debugPrint('CloudSyncService.deleteFileFromGoogleDrive error: $e');
      return false;
    }
  }

  /// Récupère éventuellement un catalog.json plus récent depuis GitHub
  static Future<Map<String, dynamic>?> fetchRemoteCatalogIfUpdated(int localPhotoCount) async {
    try {
      final uri = Uri.parse('$remoteCatalogUrl?t=${DateTime.now().millisecondsSinceEpoch ~/ 60000}');
      final response = await http.get(uri).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return null;
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final photos = data['photos'] as List<dynamic>?;
      if (photos != null && photos.length != localPhotoCount) {
        return data;
      }
    } catch (_) {}
    return null;
  }
}
