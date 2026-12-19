import 'dart:async';
import 'package:flutter/foundation.dart';
import 'cloud_sync_service.dart';

/// Génère et synchronise en tâche de fond (asynchrone + debounce) des fichiers sidecar XMP (.xmp)
/// à côté des photos sur Google Drive afin que RapidRAW, Lightroom, Darktable et digiKam
/// lisent directement les étoiles (0..5), le statut (validé/neutre/rejeté) et les likes.
class XmpSidecarService {
  XmpSidecarService._();
  static final XmpSidecarService instance = XmpSidecarService._();

  final Map<int, Timer> _debounceTimers = {};

  /// Convertit un nom de photo (ex: IMG_1234.JPG) en nom de sidecar XMP (IMG_1234.xmp).
  static String xmpFilenameFor(String photoFilename) {
    final trimmed = photoFilename.trim();
    if (trimmed.isEmpty) return 'photo.xmp';
    final dotIdx = trimmed.lastIndexOf('.');
    if (dotIdx <= 0) return '$trimmed.xmp';
    return '${trimmed.substring(0, dotIdx)}.xmp';
  }

  static String _escapeXml(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  /// Génère un document XMP standard compatible RapidRAW / Lightroom / Darktable / digiKam.
  /// [flagStatus] doit être `'pick'`, `'reject'`, `'choose'` ou `'neutral'`.
  static String buildXmpContent({
    required int rating,
    required String flagStatus,
    List<String> likedByNames = const [],
  }) {
    final clampedRating = rating.clamp(0, 5);
    final normalizedFlag = (flagStatus == 'pick' || flagStatus == 'reject' || flagStatus == 'choose')
        ? flagStatus
        : 'neutral';

    final String? colorLabel = normalizedFlag == 'pick'
        ? 'Green'
        : (normalizedFlag == 'reject'
            ? 'Red'
            : (normalizedFlag == 'choose' ? 'Yellow' : null));
    final int pickLabel = normalizedFlag == 'pick'
        ? 3
        : (normalizedFlag == 'choose' ? 2 : (normalizedFlag == 'reject' ? 1 : 0));
    final String? xmpGood = normalizedFlag == 'pick'
        ? 'true'
        : (normalizedFlag == 'reject' ? 'false' : null);

    final cleanLikes = likedByNames
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    final subjects = <String>[];
    if (normalizedFlag == 'pick') {
      subjects.add('statut:valide');
    } else if (normalizedFlag == 'reject') {
      subjects.add('statut:rejete');
    } else if (normalizedFlag == 'choose') {
      subjects.add('statut:a_choisir');
    }
    if (cleanLikes.isNotEmpty) {
      subjects.add('liked');
      subjects.add('likes:${cleanLikes.length}');
      for (final name in cleanLikes) {
        subjects.add('like:$name');
      }
    }

    final attrs = StringBuffer()
      ..writeln('    xmp:Rating="$clampedRating"')
      ..writeln('    digiKam:PickLabel="$pickLabel"')
      ..writeln('    gallerie:flagStatus="$normalizedFlag"')
      ..writeln('    gallerie:likesCount="${cleanLikes.length}"');
    if (colorLabel != null) {
      attrs.writeln('    xmp:Label="$colorLabel"');
    }
    if (xmpGood != null) {
      attrs.writeln('    xmpDM:good="$xmpGood"');
    }
    if (cleanLikes.isNotEmpty) {
      attrs.writeln('    gallerie:likedBy="${_escapeXml(cleanLikes.join(', '))}"');
    }

    final subjectBlock = StringBuffer();
    if (subjects.isNotEmpty) {
      subjectBlock.writeln('   <dc:subject>');
      subjectBlock.writeln('    <rdf:Bag>');
      for (final s in subjects) {
        subjectBlock.writeln('     <rdf:li>${_escapeXml(s)}</rdf:li>');
      }
      subjectBlock.writeln('    </rdf:Bag>');
      subjectBlock.writeln('   </dc:subject>');
    }

    return '''<?xpacket begin="" id="W5M0MpCehiHzreSzNTczkc9d"?>
<x:xmpmeta xmlns:x="adobe:ns:meta/" x:xmptk="Dewevre Familly">
 <rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
  <rdf:Description rdf:about=""
    xmlns:xmp="http://ns.adobe.com/xap/1.0/"
    xmlns:xmpDM="http://ns.adobe.com/xmp/1.0/DynamicMedia/"
    xmlns:dc="http://purl.org/dc/elements/1.1/"
    xmlns:digiKam="http://www.digikam.org/ns/1.0/"
    xmlns:gallerie="http://dewevre.familly/ns/1.0/"
${attrs.toString().trimRight()}>
$subjectBlock  </rdf:Description>
 </rdf:RDF>
</x:xmpmeta>
<?xpacket end="w"?>
''';
  }

  /// Planifie une synchronisation asynchrone du sidecar `.xmp` sur Google Drive (debounce 1.2s).
  /// Ne bloque jamais l'interface utilisateur.
  void scheduleSync({
    required int photoId,
    required String? driveId,
    required String filename,
    required int rating,
    required String flagStatus,
    required List<String> likedByNames,
  }) {
    if (driveId == null || driveId.isEmpty) return;
    _debounceTimers[photoId]?.cancel();
    _debounceTimers[photoId] = Timer(const Duration(milliseconds: 1200), () {
      _debounceTimers.remove(photoId);
      final xmpName = xmpFilenameFor(filename);
      final xmpContent = buildXmpContent(
        rating: rating,
        flagStatus: flagStatus,
        likedByNames: likedByNames,
      );
      unawaited(
        CloudSyncService.upsertXmpSidecarNextToDriveFile(
          photoDriveId: driveId,
          xmpFilename: xmpName,
          xmpContent: xmpContent,
        ).then((ok) {
          if (kDebugMode && !ok) {
            debugPrint('XmpSidecarService: sync skipped/failed for $xmpName');
          }
        }),
      );
    });
  }
}
