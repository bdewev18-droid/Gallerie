import 'dart:convert';
import 'dart:math' as math;

import 'cloud_sync_service.dart';

class PhotoEditSettings {
  // Normalized crop rectangle in [0..1]
  final double cropLeft;
  final double cropTop;
  final double cropRight;
  final double cropBottom;

  // Geometry
  final int quarterTurns; // 0, 1, 2, 3 (90° clockwise steps)
  final double straightenDegrees; // -45.0 .. +45.0
  final bool flipHorizontal;
  final String aspectPreset; // 'free', 'original', '1:1', '4:3', '3:2', '16:9', '4:5', '9:16'

  // Light (Lightroom / RapidRAW basics)
  final double exposure; // -2.0 .. +2.0 EV
  final double contrast; // -1.0 .. +1.0
  final double highlights; // -1.0 .. +1.0
  final double shadows; // -1.0 .. +1.0

  // Color
  final double temperature; // -1.0 .. +1.0 (cool -> warm)
  final double tint; // -1.0 .. +1.0 (green -> magenta)
  final double vibrance; // -1.0 .. +1.0
  final double saturation; // -1.0 .. +1.0

  const PhotoEditSettings({
    this.cropLeft = 0.0,
    this.cropTop = 0.0,
    this.cropRight = 1.0,
    this.cropBottom = 1.0,
    this.quarterTurns = 0,
    this.straightenDegrees = 0.0,
    this.flipHorizontal = false,
    this.aspectPreset = 'free',
    this.exposure = 0.0,
    this.contrast = 0.0,
    this.highlights = 0.0,
    this.shadows = 0.0,
    this.temperature = 0.0,
    this.tint = 0.0,
    this.vibrance = 0.0,
    this.saturation = 0.0,
  });

  static const PhotoEditSettings identity = PhotoEditSettings();

  bool get hasCrop =>
      cropLeft > 0.001 || cropTop > 0.001 || cropRight < 0.999 || cropBottom < 0.999;

  bool get hasGeometry =>
      hasCrop || (quarterTurns % 4) != 0 || straightenDegrees.abs() > 0.05 || flipHorizontal;

  bool get hasColorAdjustments =>
      exposure.abs() > 0.005 ||
      contrast.abs() > 0.005 ||
      highlights.abs() > 0.005 ||
      shadows.abs() > 0.005 ||
      temperature.abs() > 0.005 ||
      tint.abs() > 0.005 ||
      vibrance.abs() > 0.005 ||
      saturation.abs() > 0.005;

  bool get isIdentity => !hasGeometry && !hasColorAdjustments;

  PhotoEditSettings copyWith({
    double? cropLeft,
    double? cropTop,
    double? cropRight,
    double? cropBottom,
    int? quarterTurns,
    double? straightenDegrees,
    bool? flipHorizontal,
    String? aspectPreset,
    double? exposure,
    double? contrast,
    double? highlights,
    double? shadows,
    double? temperature,
    double? tint,
    double? vibrance,
    double? saturation,
  }) {
    return PhotoEditSettings(
      cropLeft: (cropLeft ?? this.cropLeft).clamp(0.0, 0.95),
      cropTop: (cropTop ?? this.cropTop).clamp(0.0, 0.95),
      cropRight: (cropRight ?? this.cropRight).clamp(0.05, 1.0),
      cropBottom: (cropBottom ?? this.cropBottom).clamp(0.05, 1.0),
      quarterTurns: ((quarterTurns ?? this.quarterTurns) % 4 + 4) % 4,
      straightenDegrees: (straightenDegrees ?? this.straightenDegrees).clamp(-45.0, 45.0),
      flipHorizontal: flipHorizontal ?? this.flipHorizontal,
      aspectPreset: aspectPreset ?? this.aspectPreset,
      exposure: (exposure ?? this.exposure).clamp(-2.0, 2.0),
      contrast: (contrast ?? this.contrast).clamp(-1.0, 1.0),
      highlights: (highlights ?? this.highlights).clamp(-1.0, 1.0),
      shadows: (shadows ?? this.shadows).clamp(-1.0, 1.0),
      temperature: (temperature ?? this.temperature).clamp(-1.0, 1.0),
      tint: (tint ?? this.tint).clamp(-1.0, 1.0),
      vibrance: (vibrance ?? this.vibrance).clamp(-1.0, 1.0),
      saturation: (saturation ?? this.saturation).clamp(-1.0, 1.0),
    );
  }

  /// Computes a 4x5 RGBA color matrix suitable for [ColorFilter.matrix].
  List<double> buildColorMatrix() {
    // 1. Exposure + Highlights/Shadows tone gain & lift
    final expGain = math.pow(2.0, exposure * 0.55).toDouble();
    final hlGain = 1.0 + highlights * 0.18;
    final shLift = shadows * 28.0; // lifts dark tones
    final hlLift = highlights * 12.0;

    // 2. Contrast around midpoint 128
    final c = (1.0 + contrast * 0.75).clamp(0.2, 2.2);
    final totalGain = expGain * hlGain * c;
    final baseOffset = 128.0 * (1.0 - c) + shLift + hlLift;

    // 3. White Balance: Temperature (blue <-> amber) & Tint (green <-> magenta)
    final rWb = (1.0 + temperature * 0.18 + tint * 0.08).clamp(0.5, 1.6);
    final gWb = (1.0 + temperature * 0.03 - tint * 0.14).clamp(0.5, 1.6);
    final bWb = (1.0 - temperature * 0.20 + tint * 0.09).clamp(0.5, 1.6);

    // 4. Saturation + Vibrance (Rec.709 luminance weights)
    final s = (1.0 + saturation + vibrance * 0.45).clamp(0.0, 2.5);
    const rw = 0.2126;
    const gw = 0.7152;
    const bw = 0.0722;
    final invS = 1.0 - s;

    final sr = invS * rw;
    final sg = invS * gw;
    final sb = invS * bw;

    // Combine: M = Sat * (WB * Gain) + Offset
    final gR = totalGain * rWb;
    final gG = totalGain * gWb;
    final gB = totalGain * bWb;

    return <double>[
      (sr + s) * gR, sg * gG, sb * gB, 0, baseOffset * rWb,
      sr * gR, (sg + s) * gG, sb * gB, 0, baseOffset * gWb,
      sr * gR, sg * gG, (sb + s) * gB, 0, baseOffset * bWb,
      0, 0, 0, 1, 0,
    ];
  }

  /// Scale factor needed so rotating by [straightenDegrees] doesn't expose empty corners.
  double get straightenAutoScale {
    final rad = straightenDegrees.abs() * math.pi / 180.0;
    if (rad < 0.0005) return 1.0;
    return math.cos(rad) + math.sin(rad);
  }

  Map<String, dynamic> toJson() => {
        if (cropLeft != 0.0) 'cl': double.parse(cropLeft.toStringAsFixed(4)),
        if (cropTop != 0.0) 'ct': double.parse(cropTop.toStringAsFixed(4)),
        if (cropRight != 1.0) 'cr': double.parse(cropRight.toStringAsFixed(4)),
        if (cropBottom != 1.0) 'cb': double.parse(cropBottom.toStringAsFixed(4)),
        if (quarterTurns != 0) 'qt': quarterTurns,
        if (straightenDegrees != 0.0) 'st': double.parse(straightenDegrees.toStringAsFixed(2)),
        if (flipHorizontal) 'fh': true,
        if (aspectPreset != 'free') 'ap': aspectPreset,
        if (exposure != 0.0) 'ex': double.parse(exposure.toStringAsFixed(3)),
        if (contrast != 0.0) 'co': double.parse(contrast.toStringAsFixed(3)),
        if (highlights != 0.0) 'hi': double.parse(highlights.toStringAsFixed(3)),
        if (shadows != 0.0) 'sh': double.parse(shadows.toStringAsFixed(3)),
        if (temperature != 0.0) 'tp': double.parse(temperature.toStringAsFixed(3)),
        if (tint != 0.0) 'ti': double.parse(tint.toStringAsFixed(3)),
        if (vibrance != 0.0) 'vb': double.parse(vibrance.toStringAsFixed(3)),
        if (saturation != 0.0) 'sa': double.parse(saturation.toStringAsFixed(3)),
      };

  factory PhotoEditSettings.fromJson(Map<String, dynamic> json) {
    double numOr(String k, double fallback) {
      final v = json[k];
      if (v is num) return v.toDouble();
      return fallback;
    }

    return PhotoEditSettings(
      cropLeft: numOr('cl', 0.0).clamp(0.0, 0.95),
      cropTop: numOr('ct', 0.0).clamp(0.0, 0.95),
      cropRight: numOr('cr', 1.0).clamp(0.05, 1.0),
      cropBottom: numOr('cb', 1.0).clamp(0.05, 1.0),
      quarterTurns: ((json['qt'] as num?)?.toInt() ?? 0) % 4,
      straightenDegrees: numOr('st', 0.0).clamp(-45.0, 45.0),
      flipHorizontal: json['fh'] as bool? ?? false,
      aspectPreset: json['ap'] as String? ?? 'free',
      exposure: numOr('ex', 0.0).clamp(-2.0, 2.0),
      contrast: numOr('co', 0.0).clamp(-1.0, 1.0),
      highlights: numOr('hi', 0.0).clamp(-1.0, 1.0),
      shadows: numOr('sh', 0.0).clamp(-1.0, 1.0),
      temperature: numOr('tp', 0.0).clamp(-1.0, 1.0),
      tint: numOr('ti', 0.0).clamp(-1.0, 1.0),
      vibrance: numOr('vb', 0.0).clamp(-1.0, 1.0),
      saturation: numOr('sa', 0.0).clamp(-1.0, 1.0),
    );
  }

  String encode() => jsonEncode(toJson());

  static PhotoEditSettings? tryParse(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return PhotoEditSettings.fromJson(decoded);
      }
    } catch (_) {}
    return null;
  }
}

class PhotoEditService {
  static const String metaParentId = '__edit_meta__';
  static const String metaIdPrefix = '__edit__';

  static bool isEditMetaRecord(CustomAlbumRecord rec) {
    return rec.parentId == metaParentId || rec.id.startsWith(metaIdPrefix);
  }

  static Map<int, PhotoEditSettings> parseFromCustomAlbums(List<CustomAlbumRecord> records) {
    final map = <int, PhotoEditSettings>{};
    for (final rec in records) {
      if (!isEditMetaRecord(rec)) continue;
      final idStr = rec.id.startsWith(metaIdPrefix) ? rec.id.substring(metaIdPrefix.length) : rec.id;
      final photoId = int.tryParse(idStr);
      if (photoId == null) continue;
      if (rec.isDeleted) {
        map.remove(photoId);
        continue;
      }
      final parsed = PhotoEditSettings.tryParse(rec.name);
      if (parsed != null && !parsed.isIdentity) {
        map[photoId] = parsed;
      } else {
        map.remove(photoId);
      }
    }
    return map;
  }

  static Future<bool> save(int photoId, PhotoEditSettings settings) {
    return CloudSyncService.createCustomAlbum(
      id: '$metaIdPrefix$photoId',
      name: settings.isIdentity ? '{}' : settings.encode(),
      parentId: metaParentId,
      isFolder: false,
      isDeleted: settings.isIdentity,
    );
  }
}
