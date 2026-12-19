import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cloud_sync_service.dart';

enum UploadTaskStatus { pending, uploading, done, failed }

class UploadEnqueueResult {
  final int queuedCount;
  final List<String> duplicateFilenames;

  const UploadEnqueueResult({
    required this.queuedCount,
    this.duplicateFilenames = const [],
  });

  bool get hasDuplicates => duplicateFilenames.isNotEmpty;
}

class UploadTaskItem {
  final String id;
  final String filename;
  final String? filePath;
  final int fileSize;
  final String mimeType;
  final bool isVideo;
  final String albumId;
  final String albumName;
  final String driveFolderName;
  final String? countryName;
  final String addedByName;
  final String? addedByEmail;
  UploadTaskStatus status;
  int attempts;
  String? lastError;

  /// Utilisé uniquement sur Flutter Web (pas de filePath sur disque). Libéré dès l'envoi terminé.
  Uint8List? webBytes;

  UploadTaskItem({
    required this.id,
    required this.filename,
    this.filePath,
    required this.fileSize,
    required this.mimeType,
    required this.isVideo,
    required this.albumId,
    required this.albumName,
    required this.driveFolderName,
    this.countryName,
    required this.addedByName,
    this.addedByEmail,
    this.status = UploadTaskStatus.pending,
    this.attempts = 0,
    this.lastError,
    this.webBytes,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'filename': filename,
        'filePath': filePath,
        'fileSize': fileSize,
        'mimeType': mimeType,
        'isVideo': isVideo,
        'albumId': albumId,
        'albumName': albumName,
        'driveFolderName': driveFolderName,
        'countryName': countryName,
        'addedByName': addedByName,
        'addedByEmail': addedByEmail,
        'status': status.name,
        'attempts': attempts,
        'lastError': lastError,
      };

  factory UploadTaskItem.fromJson(Map<String, dynamic> json) {
    final statusName = json['status']?.toString() ?? 'pending';
    var parsedStatus = UploadTaskStatus.values.firstWhere(
      (s) => s.name == statusName,
      orElse: () => UploadTaskStatus.pending,
    );
    // Si l'app a été tuée pendant un upload, on le remet en attente pour reprise propre
    if (parsedStatus == UploadTaskStatus.uploading) {
      parsedStatus = UploadTaskStatus.pending;
    }
    return UploadTaskItem(
      id: json['id']?.toString() ?? '',
      filename: json['filename']?.toString() ?? 'media.jpg',
      filePath: json['filePath']?.toString(),
      fileSize: (json['fileSize'] as num?)?.toInt() ?? 0,
      mimeType: json['mimeType']?.toString() ?? 'image/jpeg',
      isVideo: json['isVideo'] == true,
      albumId: json['albumId']?.toString() ?? '',
      albumName: json['albumName']?.toString() ?? '',
      driveFolderName: json['driveFolderName']?.toString() ?? 'Medias Familly',
      countryName: json['countryName']?.toString(),
      addedByName: json['addedByName']?.toString() ?? 'Invité',
      addedByEmail: json['addedByEmail']?.toString(),
      status: parsedStatus,
      attempts: (json['attempts'] as num?)?.toInt() ?? 0,
      lastError: json['lastError']?.toString(),
    );
  }
}

class UploadQueueService extends ChangeNotifier {
  UploadQueueService._();
  static final UploadQueueService instance = UploadQueueService._();

  static const _prefsKey = 'upload_queue_tasks_v1';
  static const _channel = MethodChannel('medias_familly/upload_service');
  static const int maxConcurrent = 2;
  static const int maxAttempts = 3;

  final List<UploadTaskItem> _tasks = [];
  final List<void Function(CustomPhotoRecord rec)> _recordListeners = [];
  final List<String> _lastDuplicateFilenames = [];

  bool _initialized = false;
  bool _isRunning = false;
  bool _isPaused = false;
  bool _bannerDismissed = false;
  bool _serviceStarted = false;
  int _activeWorkers = 0;
  String _currentFilename = '';
  String? _pauseReason;
  int _photoIdSeed = 0;

  List<UploadTaskItem> get tasks => List.unmodifiable(_tasks);
  List<String> get lastDuplicateFilenames => List.unmodifiable(_lastDuplicateFilenames);
  int get duplicateCount => _lastDuplicateFilenames.length;
  bool get isRunning => _isRunning;
  bool get isPaused => _isPaused;
  String get currentFilename => _currentFilename;
  String? get pauseReason => _pauseReason;

  int get totalCount => _tasks.length;
  int get doneCount => _tasks.where((t) => t.status == UploadTaskStatus.done).length;
  int get failedCount => _tasks.where((t) => t.status == UploadTaskStatus.failed).length;
  int get pendingCount => _tasks.where((t) => t.status == UploadTaskStatus.pending).length;
  int get uploadingCount => _tasks.where((t) => t.status == UploadTaskStatus.uploading).length;
  int get remainingCount => pendingCount + uploadingCount;

  bool get hasAnyTasks => _tasks.isNotEmpty;
  bool get hasPendingOrRunning => remainingCount > 0;
  bool get shouldShowBanner => _tasks.isNotEmpty && !_bannerDismissed;

  void addOnRecordUploadedListener(void Function(CustomPhotoRecord rec) listener) {
    if (!_recordListeners.contains(listener)) {
      _recordListeners.add(listener);
    }
  }

  void removeOnRecordUploadedListener(void Function(CustomPhotoRecord rec) listener) {
    _recordListeners.remove(listener);
  }

  static bool isVideoFilename(String filename) {
    final lower = filename.toLowerCase();
    return lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.avi') ||
        lower.endsWith('.mkv') ||
        lower.endsWith('.webm') ||
        lower.endsWith('.3gp');
  }

  static String mimeTypeForFilename(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.heic') || lower.endsWith('.heif')) return 'image/heic';
    if (lower.endsWith('.mov')) return 'video/quicktime';
    if (lower.endsWith('.avi')) return 'video/x-msvideo';
    if (lower.endsWith('.mkv')) return 'video/x-matroska';
    if (lower.endsWith('.webm')) return 'video/webm';
    if (lower.endsWith('.mp4') || lower.endsWith('.3gp')) return 'video/mp4';
    return 'image/jpeg';
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            final task = UploadTaskItem.fromJson(item);
            if (task.filePath != null && task.filePath!.isNotEmpty) {
              _tasks.add(task);
            }
          }
        }
        if (_tasks.any((t) => t.status == UploadTaskStatus.pending)) {
          // On laisse en pause au redémarrage à froid pour ne pas consommer la 4G par surprise
          _isPaused = true;
          _pauseReason = 'Envoi interrompu prêt à reprendre';
          _bannerDismissed = false;
        }
        notifyListeners();
      }
    } catch (e) {
      debugPrint('UploadQueueService.init error: $e');
    }
  }

  Future<void> _persistQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final toSave = _tasks
          .where((t) => t.status != UploadTaskStatus.done && t.filePath != null && t.filePath!.isNotEmpty)
          .map((t) => t.toJson())
          .toList();
      if (toSave.isEmpty) {
        await prefs.remove(_prefsKey);
      } else {
        await prefs.setString(_prefsKey, jsonEncode(toSave));
      }
    } catch (e) {
      debugPrint('UploadQueueService._persistQueue error: $e');
    }
  }

  static String normalizeFilename(String name) => name.trim().toLowerCase();

  /// Filtre une liste de noms de fichiers entrants par rapport à un ensemble de noms normalisés existants.
  /// Retourne la liste des doublons détectés (y compris les doublons au sein du lot entrant).
  static List<String> detectDuplicateFilenames({
    required List<String> incomingFilenames,
    required Set<String> existingNormalizedNames,
  }) {
    final seen = <String>{...existingNormalizedNames};
    final duplicates = <String>[];
    for (final name in incomingFilenames) {
      final norm = normalizeFilename(name);
      if (norm.isEmpty) continue;
      if (seen.contains(norm)) {
        duplicates.add(name);
      } else {
        seen.add(norm);
      }
    }
    return duplicates;
  }

  /// Ajoute des fichiers sélectionnés dans la file d'attente et démarre le traitement en tâche de fond.
  /// Détecte automatiquement les doublons par rapport à l'album cible, la file active et le lot lui-même.
  Future<UploadEnqueueResult> enqueuePlatformFiles({
    required List<PlatformFile> files,
    required String albumId,
    required String albumName,
    required String driveFolderName,
    String? countryName,
    required String addedByName,
    String? addedByEmail,
    Set<String> existingFilenames = const {},
  }) async {
    if (files.isEmpty) return const UploadEnqueueResult(queuedCount: 0);

    // Si le lot précédent était complètement terminé, on nettoie l'ancien lot pour repartir proprement
    if (!hasPendingOrRunning && failedCount == 0 && _tasks.isNotEmpty) {
      _tasks.clear();
      _lastDuplicateFilenames.clear();
    }

    // Demande permission notification Android 13+ (non bloquant)
    await _requestNotificationPermission();

    // Ensemble des noms déjà présents dans l'album cible + déjà dans la file active pour cet album
    final knownNames = <String>{
      for (final n in existingFilenames) normalizeFilename(n),
      for (final t in _tasks)
        if (t.albumId == albumId && t.status != UploadTaskStatus.failed) normalizeFilename(t.filename),
    };

    final duplicates = <String>[];
    final toEnqueue = <PlatformFile>[];
    for (final f in files) {
      final path = kIsWeb ? null : f.path;
      final webBytes = kIsWeb ? f.bytes : null;
      if ((path == null || path.isEmpty) && webBytes == null) {
        continue;
      }
      final norm = normalizeFilename(f.name);
      if (norm.isNotEmpty && knownNames.contains(norm)) {
        duplicates.add(f.name);
        continue;
      }
      if (norm.isNotEmpty) {
        knownNames.add(norm);
      }
      toEnqueue.add(f);
    }

    if (duplicates.isNotEmpty) {
      _lastDuplicateFilenames.addAll(duplicates);
      unawaited(_showDuplicateNotification(duplicates, albumName));
    }

    if (toEnqueue.isEmpty) {
      notifyListeners();
      return UploadEnqueueResult(queuedCount: 0, duplicateFilenames: duplicates);
    }

    // Vérifier / préparer la session Google Drive une seule fois avant de lancer le lot
    final hasAuth = await CloudSyncService.ensureGoogleDriveAuth();
    if (!hasAuth) {
      throw StateError(
        'Session Google Drive requise : déconnectez-vous puis reconnectez-vous avec Google pour autoriser l\'envoi vers Drive.',
      );
    }

    int added = 0;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    for (int i = 0; i < toEnqueue.length; i++) {
      final f = toEnqueue[i];
      final path = kIsWeb ? null : f.path;
      final webBytes = kIsWeb ? f.bytes : null;

      final isVid = isVideoFilename(f.name);
      final mime = mimeTypeForFilename(f.name);
      _tasks.add(
        UploadTaskItem(
          id: '${nowMs}_${i}_${f.name.hashCode}',
          filename: f.name,
          filePath: path,
          fileSize: f.size,
          mimeType: mime,
          isVideo: isVid,
          albumId: albumId,
          albumName: albumName,
          driveFolderName: driveFolderName,
          countryName: countryName,
          addedByName: addedByName,
          addedByEmail: addedByEmail,
          webBytes: webBytes,
        ),
      );
      added++;
    }

    if (added == 0) {
      return UploadEnqueueResult(queuedCount: 0, duplicateFilenames: duplicates);
    }

    _bannerDismissed = false;
    _isPaused = false;
    _pauseReason = null;
    await _persistQueue();
    notifyListeners();

    unawaited(_startProcessing());
    return UploadEnqueueResult(queuedCount: added, duplicateFilenames: duplicates);
  }

  void pause({String? reason}) {
    _isPaused = true;
    _pauseReason = reason ?? 'En pause';
    notifyListeners();
    if (_serviceStarted && _activeWorkers == 0) {
      unawaited(_stopForegroundService(summary: null));
    }
  }

  Future<void> resume() async {
    if (!hasPendingOrRunning) return;
    final hasAuth = await CloudSyncService.ensureGoogleDriveAuth();
    if (!hasAuth) {
      _pauseReason = 'Reconnexion Google requise';
      notifyListeners();
      return;
    }
    _isPaused = false;
    _pauseReason = null;
    _bannerDismissed = false;
    notifyListeners();
    unawaited(_startProcessing());
  }

  Future<void> retryFailed() async {
    int count = 0;
    for (final t in _tasks) {
      if (t.status == UploadTaskStatus.failed) {
        t.status = UploadTaskStatus.pending;
        t.attempts = 0;
        t.lastError = null;
        count++;
      }
    }
    if (count == 0) return;
    _isPaused = false;
    _pauseReason = null;
    _bannerDismissed = false;
    await _persistQueue();
    notifyListeners();
    unawaited(_startProcessing());
  }

  Future<void> cancelAll() async {
    _isPaused = true;
    _pauseReason = null;
    _tasks.removeWhere((t) => t.status != UploadTaskStatus.uploading);
    for (final t in _tasks) {
      t.webBytes = null;
    }
    if (_activeWorkers == 0) {
      _tasks.clear();
      _isRunning = false;
      await _stopForegroundService(summary: null);
    }
    await _persistQueue();
    notifyListeners();
  }

  void dismissBanner() {
    if (hasPendingOrRunning) return;
    _bannerDismissed = true;
    _tasks.clear();
    _lastDuplicateFilenames.clear();
    unawaited(_persistQueue());
    notifyListeners();
  }

  Future<void> _startProcessing() async {
    if (_isRunning || _isPaused) return;
    if (!hasPendingOrRunning) return;

    _isRunning = true;
    notifyListeners();

    await _startForegroundService();

    final workerCount = maxConcurrent.clamp(1, pendingCount.clamp(1, maxConcurrent));
    final workers = <Future<void>>[];
    for (int i = 0; i < workerCount; i++) {
      workers.add(_workerLoop());
    }
    await Future.wait(workers);

    _isRunning = false;
    _currentFilename = '';
    await _persistQueue();

    if (_isPaused) {
      await _stopForegroundService(summary: null);
    } else if (!hasPendingOrRunning) {
      final summary = failedCount == 0
          ? '$doneCount média(s) envoyé(s) avec succès !'
          : '$doneCount envoyé(s), $failedCount échec(s) (réessayables dans l\'app)';
      await _stopForegroundService(summary: summary);
    }
    notifyListeners();
  }

  UploadTaskItem? _claimNextPending() {
    if (_isPaused) return null;
    for (final t in _tasks) {
      if (t.status == UploadTaskStatus.pending) {
        t.status = UploadTaskStatus.uploading;
        return t;
      }
    }
    return null;
  }

  Future<void> _workerLoop() async {
    _activeWorkers++;
    try {
      while (!_isPaused) {
        final task = _claimNextPending();
        if (task == null) break;

        _currentFilename = task.filename;
        notifyListeners();
        unawaited(_updateForegroundService());

        await _processSingleTask(task);
        await _persistQueue();
        notifyListeners();
        unawaited(_updateForegroundService());
      }
    } finally {
      _activeWorkers--;
    }
  }

  Future<void> _processSingleTask(UploadTaskItem task) async {
    while (task.attempts < maxAttempts) {
      task.attempts++;
      try {
        int actualSize = task.fileSize;
        if (!kIsWeb && task.filePath != null && task.filePath!.isNotEmpty) {
          final f = File(task.filePath!);
          if (!await f.exists()) {
            throw StateError('Fichier local introuvable : ${task.filename}');
          }
          actualSize = await f.length();
        }

        final driveId = await CloudSyncService.uploadFileToGoogleDrive(
          filename: task.filename,
          filePath: task.filePath,
          bytes: task.webBytes,
          mimeType: task.mimeType,
          folderName: task.driveFolderName,
        );

        final now = DateTime.now();
        final dFolder =
            '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
        _photoIdSeed++;
        final photoId = now.millisecondsSinceEpoch + _photoIdSeed;

        final rec = CustomPhotoRecord(
          id: photoId,
          filename: task.filename,
          year: now.year.toString(),
          dateFolder: dFolder,
          captureDate: now.toIso8601String(),
          width: 0,
          height: 0,
          fileSize: actualSize,
          isVideo: task.isVideo,
          driveId: driveId,
          country: task.countryName,
          albums: [task.albumId],
          addedByName: task.addedByName,
          addedByEmail: task.addedByEmail,
        );

        final saved = await CloudSyncService.addCustomPhoto(rec);
        if (!saved) {
          throw StateError('Impossible d\'enregistrer la photo dans Supabase');
        }

        task.status = UploadTaskStatus.done;
        task.lastError = null;
        task.webBytes = null;

        for (final listener in List.of(_recordListeners)) {
          try {
            listener(rec);
          } catch (_) {}
        }
        return;
      } catch (e) {
        final msg = e.toString().replaceFirst('Bad state: ', '');
        task.lastError = msg;
        debugPrint('UploadQueueService error (${task.filename}, attempt ${task.attempts}): $msg');

        // Erreurs non réessayables immédiatement
        if (msg.contains('Fichier local introuvable')) {
          task.status = UploadTaskStatus.failed;
          task.webBytes = null;
          return;
        }
        if (msg.contains('Session Google Drive requise')) {
          task.status = UploadTaskStatus.pending;
          task.attempts = 0;
          _isPaused = true;
          _pauseReason = 'Session Google Drive expirée — reconnectez-vous puis reprenez';
          return;
        }

        if (task.attempts >= maxAttempts) {
          task.status = UploadTaskStatus.failed;
          return;
        }

        // Backoff exponentiel avant nouvelle tentative
        final waitSeconds = task.attempts == 1 ? 2 : 5;
        await Future.delayed(Duration(seconds: waitSeconds));
        if (_isPaused) {
          task.status = UploadTaskStatus.pending;
          return;
        }
      }
    }
  }

  bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> _requestNotificationPermission() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('requestNotificationPermission');
    } catch (_) {}
  }

  Future<void> _startForegroundService() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('startService', {
        'total': totalCount,
        'done': doneCount,
        'failed': failedCount,
        'currentFile': _currentFilename,
      });
      _serviceStarted = true;
    } catch (e) {
      debugPrint('UploadQueueService startService error: $e');
    }
  }

  Future<void> _updateForegroundService() async {
    if (!_isAndroid || !_serviceStarted) return;
    try {
      await _channel.invokeMethod('updateProgress', {
        'total': totalCount,
        'done': doneCount,
        'failed': failedCount,
        'currentFile': _currentFilename,
      });
    } catch (_) {}
  }

  Future<void> _stopForegroundService({String? summary}) async {
    if (!_isAndroid || !_serviceStarted) return;
    try {
      await _channel.invokeMethod('stopService', {
        if (summary != null) 'summary': summary,
      });
    } catch (_) {}
    _serviceStarted = false;
  }

  Future<void> _showDuplicateNotification(List<String> filenames, String albumName) async {
    if (!_isAndroid || filenames.isEmpty) return;
    try {
      await _channel.invokeMethod('showDuplicateNotification', {
        'count': filenames.length,
        'filenames': filenames,
        'albumName': albumName,
      });
    } catch (e) {
      debugPrint('UploadQueueService showDuplicateNotification error: $e');
    }
  }
}
