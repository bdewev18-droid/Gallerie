import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../services/photo_edit_service.dart';

enum CropGridOverlayMode { ruleOfThirds, fineGrid, diagonals, none }

final Map<String, double> _kResolvedAspectCache = {};

/// Renders an image with non-destructive [PhotoEditSettings] (crop, rotation,
/// flip, horizon straighten, and Lightroom-style color matrix) at 60fps on Web & Mobile.
class EditedPhotoImage extends StatefulWidget {
  final String imageUrl;
  final PhotoEditSettings? settings;
  final double? naturalAspectRatio; // width / height of original photo
  final BoxFit fit;
  final Widget Function(BuildContext, Object, StackTrace?)? errorBuilder;
  final Widget Function(BuildContext, Widget, ImageChunkEvent?)? loadingBuilder;

  const EditedPhotoImage({
    super.key,
    required this.imageUrl,
    this.settings,
    this.naturalAspectRatio,
    this.fit = BoxFit.contain,
    this.errorBuilder,
    this.loadingBuilder,
  });

  @override
  State<EditedPhotoImage> createState() => _EditedPhotoImageState();
}

class _EditedPhotoImageState extends State<EditedPhotoImage> {
  double? _resolvedAspect;
  ImageStream? _stream;
  ImageStreamListener? _listener;

  @override
  void initState() {
    super.initState();
    _syncAspectResolution();
  }

  @override
  void didUpdateWidget(covariant EditedPhotoImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl ||
        oldWidget.naturalAspectRatio != widget.naturalAspectRatio ||
        oldWidget.settings?.hasCrop != widget.settings?.hasCrop) {
      _syncAspectResolution();
    }
  }

  @override
  void dispose() {
    _detachStream();
    super.dispose();
  }

  void _detachStream() {
    if (_stream != null && _listener != null) {
      _stream!.removeListener(_listener!);
    }
    _stream = null;
    _listener = null;
  }

  void _syncAspectResolution() {
    _detachStream();
    final cached = _kResolvedAspectCache[widget.imageUrl];
    if (cached != null) {
      _resolvedAspect = cached;
      return;
    }
    if (widget.settings == null || !widget.settings!.hasCrop) {
      return;
    }
    try {
      final stream = NetworkImage(widget.imageUrl).resolve(ImageConfiguration.empty);
      final listener = ImageStreamListener(
        (info, _) {
          final w = info.image.width;
          final h = info.image.height;
          if (w > 0 && h > 0) {
            final ratio = w / h;
            _kResolvedAspectCache[widget.imageUrl] = ratio;
            if (mounted && _resolvedAspect != ratio) {
              setState(() => _resolvedAspect = ratio);
            }
          }
          _detachStream();
        },
        onError: (_, __) => _detachStream(),
      );
      _stream = stream;
      _listener = listener;
      stream.addListener(listener);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    final effectiveAspect = (_resolvedAspect != null && _resolvedAspect! > 0.05)
        ? _resolvedAspect!
        : (widget.naturalAspectRatio != null && widget.naturalAspectRatio! > 0.05
            ? widget.naturalAspectRatio!
            : null);
    final hasKnownAspect = effectiveAspect != null;

    Widget img = Image.network(
      widget.imageUrl,
      fit: (s != null && s.hasCrop && hasKnownAspect) ? BoxFit.fill : widget.fit,
      errorBuilder: widget.errorBuilder ??
          (_, __, ___) => Container(
                color: const Color(0xFF1E293B),
                child: const Center(
                  child: Icon(Icons.broken_image_outlined, size: 32, color: Color(0xFF64748B)),
                ),
              ),
      loadingBuilder: widget.loadingBuilder,
    );

    if (s == null || s.isIdentity) {
      return img;
    }

    // 1. Color adjustments (Exposure, Contrast, Highlights, Shadows, WB, Vibrance, Saturation)
    if (s.hasColorAdjustments) {
      img = ColorFiltered(
        colorFilter: ColorFilter.matrix(s.buildColorMatrix()),
        child: img,
      );
    }

    // 2. Flip horizontal & 90° turns
    if (s.flipHorizontal) {
      img = Transform.flip(flipX: true, child: img);
    }
    if ((s.quarterTurns % 4) != 0) {
      img = RotatedBox(quarterTurns: s.quarterTurns % 4, child: img);
    }

    // 3. Horizon straightening with automatic corner fill scale
    if (s.straightenDegrees.abs() > 0.05) {
      final rad = s.straightenDegrees * math.pi / 180.0;
      img = ClipRect(
        child: Transform.scale(
          scale: s.straightenAutoScale,
          child: Transform.rotate(angle: rad, child: img),
        ),
      );
    }

    // 4. Normalized crop rectangle (only once true image aspect ratio is known to avoid distortion)
    if (s.hasCrop && effectiveAspect != null) {
      final cw = (s.cropRight - s.cropLeft).clamp(0.05, 1.0);
      final ch = (s.cropBottom - s.cropTop).clamp(0.05, 1.0);
      final ax = (1.0 - cw).abs() < 0.0001
          ? 0.0
          : ((2.0 * s.cropLeft) / (1.0 - cw) - 1.0).clamp(-1.0, 1.0);
      final ay = (1.0 - ch).abs() < 0.0001
          ? 0.0
          : ((2.0 * s.cropTop) / (1.0 - ch) - 1.0).clamp(-1.0, 1.0);

      final rotatedAspect = (s.quarterTurns % 2 == 1) ? (1.0 / effectiveAspect) : effectiveAspect;
      final croppedAspect = (rotatedAspect * cw / ch).clamp(0.15, 8.0);

      final croppedChild = ClipRect(
        child: FractionallySizedBox(
          widthFactor: 1.0 / cw,
          heightFactor: 1.0 / ch,
          alignment: Alignment(ax, ay),
          child: img,
        ),
      );

      if (widget.fit == BoxFit.cover) {
        return ClipRect(
          child: FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(
              width: 1000 * croppedAspect,
              height: 1000,
              child: croppedChild,
            ),
          ),
        );
      }

      return Center(
        child: AspectRatio(
          aspectRatio: croppedAspect,
          child: croppedChild,
        ),
      );
    }

    return img;
  }
}

class _AspectPresetOption {
  final String id;
  final String label;
  final double? ratio; // width / height, null = free, -1 = original

  const _AspectPresetOption(this.id, this.label, this.ratio);
}

const List<_AspectPresetOption> _kAspectPresets = [
  _AspectPresetOption('free', 'Libre', null),
  _AspectPresetOption('original', 'Original', -1),
  _AspectPresetOption('1:1', '1:1', 1.0),
  _AspectPresetOption('4:3', '4:3', 4.0 / 3.0),
  _AspectPresetOption('3:2', '3:2', 3.0 / 2.0),
  _AspectPresetOption('16:9', '16:9', 16.0 / 9.0),
  _AspectPresetOption('4:5', '4:5', 4.0 / 5.0),
  _AspectPresetOption('9:16', '9:16', 9.0 / 16.0),
];

class _QuickColorPreset {
  final String name;
  final PhotoEditSettings Function(PhotoEditSettings current) apply;

  const _QuickColorPreset(this.name, this.apply);
}

final List<_QuickColorPreset> _kColorPresets = [
  _QuickColorPreset(
    'Original',
    (s) => s.copyWith(
      exposure: 0,
      contrast: 0,
      highlights: 0,
      shadows: 0,
      temperature: 0,
      tint: 0,
      vibrance: 0,
      saturation: 0,
    ),
  ),
  _QuickColorPreset(
    'Auto Lumière',
    (s) => s.copyWith(
      exposure: 0.25,
      contrast: 0.16,
      highlights: -0.18,
      shadows: 0.28,
      vibrance: 0.22,
      saturation: 0.05,
    ),
  ),
  _QuickColorPreset(
    'Vif',
    (s) => s.copyWith(
      exposure: 0.1,
      contrast: 0.24,
      highlights: -0.05,
      shadows: 0.15,
      vibrance: 0.45,
      saturation: 0.22,
    ),
  ),
  _QuickColorPreset(
    'Chaud',
    (s) => s.copyWith(
      exposure: 0.12,
      contrast: 0.10,
      temperature: 0.42,
      tint: 0.08,
      vibrance: 0.18,
    ),
  ),
  _QuickColorPreset(
    'Froid',
    (s) => s.copyWith(
      exposure: 0.05,
      contrast: 0.14,
      temperature: -0.38,
      tint: -0.06,
      vibrance: 0.12,
    ),
  ),
  _QuickColorPreset(
    'Noir & Blanc',
    (s) => s.copyWith(
      contrast: 0.30,
      highlights: -0.10,
      shadows: 0.12,
      saturation: -1.0,
      vibrance: 0.0,
    ),
  ),
  _QuickColorPreset(
    'Cinéma',
    (s) => s.copyWith(
      exposure: -0.08,
      contrast: 0.28,
      highlights: -0.22,
      shadows: 0.18,
      temperature: 0.18,
      tint: -0.10,
      saturation: -0.15,
      vibrance: 0.20,
    ),
  ),
];

enum _CropHandle { none, topLeft, topRight, bottomLeft, bottomRight, left, right, top, bottom, move }

class PhotoEditorScreen extends StatefulWidget {
  final String imageUrl;
  final String filename;
  final int imageWidth;
  final int imageHeight;
  final PhotoEditSettings initialSettings;

  const PhotoEditorScreen({
    super.key,
    required this.imageUrl,
    required this.filename,
    this.imageWidth = 0,
    this.imageHeight = 0,
    this.initialSettings = PhotoEditSettings.identity,
  });

  @override
  State<PhotoEditorScreen> createState() => _PhotoEditorScreenState();
}

class _PhotoEditorScreenState extends State<PhotoEditorScreen> {
  late PhotoEditSettings _settings;
  int _activeTab = 0; // 0 = Recadrage & Rotation, 1 = Lumière & Couleur
  CropGridOverlayMode _gridMode = CropGridOverlayMode.ruleOfThirds;
  bool _showBefore = false;

  _CropHandle _activeHandle = _CropHandle.none;
  Offset? _dragStartLocal;
  Rect? _dragStartCrop;

  double? _decodedAspect;
  ImageStream? _aspectStream;
  ImageStreamListener? _aspectListener;

  @override
  void initState() {
    super.initState();
    _settings = widget.initialSettings;
    _decodedAspect = _kResolvedAspectCache[widget.imageUrl];
    _resolveDecodedImageAspect();
  }

  @override
  void dispose() {
    _detachAspectStream();
    super.dispose();
  }

  void _detachAspectStream() {
    if (_aspectStream != null && _aspectListener != null) {
      _aspectStream!.removeListener(_aspectListener!);
    }
    _aspectStream = null;
    _aspectListener = null;
  }

  void _resolveDecodedImageAspect() {
    _detachAspectStream();
    try {
      final stream = NetworkImage(widget.imageUrl).resolve(ImageConfiguration.empty);
      final listener = ImageStreamListener(
        (info, _) {
          final w = info.image.width;
          final h = info.image.height;
          if (w > 0 && h > 0) {
            final ratio = w / h;
            _kResolvedAspectCache[widget.imageUrl] = ratio;
            if (mounted && _decodedAspect != ratio) {
              setState(() => _decodedAspect = ratio);
            }
          }
          _detachAspectStream();
        },
        onError: (_, __) => _detachAspectStream(),
      );
      _aspectStream = stream;
      _aspectListener = listener;
      stream.addListener(listener);
    } catch (_) {}
  }

  double get _baseNaturalAspect {
    if (_decodedAspect != null && _decodedAspect! > 0.05) {
      return _decodedAspect!;
    }
    if (widget.imageWidth > 0 && widget.imageHeight > 0) {
      return widget.imageWidth / widget.imageHeight;
    }
    return 4.0 / 3.0;
  }

  double get _rotatedAspect {
    return (_settings.quarterTurns % 2 == 1) ? (1.0 / _baseNaturalAspect) : _baseNaturalAspect;
  }

  double? _resolvePresetRatio(String presetId) {
    final opt = _kAspectPresets.firstWhere(
      (p) => p.id == presetId,
      orElse: () => _kAspectPresets.first,
    );
    if (opt.ratio == null) return null;
    if (opt.ratio! < 0) return _rotatedAspect;
    return opt.ratio;
  }

  void _applyAspectPreset(String presetId) {
    final targetAspect = _resolvePresetRatio(presetId);
    if (targetAspect == null) {
      setState(() => _settings = _settings.copyWith(aspectPreset: presetId));
      return;
    }

    // Fit the largest centered rect matching targetAspect inside the rotated image
    final imgAspect = _rotatedAspect;
    double nw;
    double nh;
    if (targetAspect > imgAspect) {
      nw = 1.0;
      nh = (imgAspect / targetAspect).clamp(0.1, 1.0);
    } else {
      nh = 1.0;
      nw = (targetAspect / imgAspect).clamp(0.1, 1.0);
    }
    final cx = (_settings.cropLeft + _settings.cropRight) / 2.0;
    final cy = (_settings.cropTop + _settings.cropBottom) / 2.0;
    final left = (cx - nw / 2.0).clamp(0.0, 1.0 - nw);
    final top = (cy - nh / 2.0).clamp(0.0, 1.0 - nh);

    setState(() {
      _settings = _settings.copyWith(
        aspectPreset: presetId,
        cropLeft: left,
        cropTop: top,
        cropRight: left + nw,
        cropBottom: top + nh,
      );
    });
  }

  _CropHandle _hitTestHandle(Offset localPos, Size canvasSize) {
    final cropRect = Rect.fromLTRB(
      _settings.cropLeft * canvasSize.width,
      _settings.cropTop * canvasSize.height,
      _settings.cropRight * canvasSize.width,
      _settings.cropBottom * canvasSize.height,
    );
    const hitRadius = 26.0;

    if ((localPos - cropRect.topLeft).distance <= hitRadius) return _CropHandle.topLeft;
    if ((localPos - cropRect.topRight).distance <= hitRadius) return _CropHandle.topRight;
    if ((localPos - cropRect.bottomLeft).distance <= hitRadius) return _CropHandle.bottomLeft;
    if ((localPos - cropRect.bottomRight).distance <= hitRadius) return _CropHandle.bottomRight;

    if ((localPos.dx - cropRect.left).abs() <= hitRadius * 0.7 &&
        localPos.dy >= cropRect.top &&
        localPos.dy <= cropRect.bottom) {
      return _CropHandle.left;
    }
    if ((localPos.dx - cropRect.right).abs() <= hitRadius * 0.7 &&
        localPos.dy >= cropRect.top &&
        localPos.dy <= cropRect.bottom) {
      return _CropHandle.right;
    }
    if ((localPos.dy - cropRect.top).abs() <= hitRadius * 0.7 &&
        localPos.dx >= cropRect.left &&
        localPos.dx <= cropRect.right) {
      return _CropHandle.top;
    }
    if ((localPos.dy - cropRect.bottom).abs() <= hitRadius * 0.7 &&
        localPos.dx >= cropRect.left &&
        localPos.dx <= cropRect.right) {
      return _CropHandle.bottom;
    }

    if (cropRect.contains(localPos)) return _CropHandle.move;
    return _CropHandle.none;
  }

  void _onCropPanStart(DragStartDetails details, Size canvasSize) {
    _activeHandle = _hitTestHandle(details.localPosition, canvasSize);
    _dragStartLocal = details.localPosition;
    _dragStartCrop = Rect.fromLTRB(
      _settings.cropLeft,
      _settings.cropTop,
      _settings.cropRight,
      _settings.cropBottom,
    );
  }

  void _onCropPanUpdate(DragUpdateDetails details, Size canvasSize) {
    if (_activeHandle == _CropHandle.none || _dragStartLocal == null || _dragStartCrop == null) {
      return;
    }
    if (canvasSize.width <= 1 || canvasSize.height <= 1) return;

    final dx = (details.localPosition.dx - _dragStartLocal!.dx) / canvasSize.width;
    final dy = (details.localPosition.dy - _dragStartLocal!.dy) / canvasSize.height;
    final start = _dragStartCrop!;
    const minSize = 0.12;

    double l = start.left;
    double t = start.top;
    double r = start.right;
    double b = start.bottom;

    if (_activeHandle == _CropHandle.move) {
      final w = start.width;
      final h = start.height;
      l = (start.left + dx).clamp(0.0, 1.0 - w);
      t = (start.top + dy).clamp(0.0, 1.0 - h);
      r = l + w;
      b = t + h;
    } else {
      switch (_activeHandle) {
        case _CropHandle.topLeft:
          l = (start.left + dx).clamp(0.0, start.right - minSize);
          t = (start.top + dy).clamp(0.0, start.bottom - minSize);
          break;
        case _CropHandle.topRight:
          r = (start.right + dx).clamp(start.left + minSize, 1.0);
          t = (start.top + dy).clamp(0.0, start.bottom - minSize);
          break;
        case _CropHandle.bottomLeft:
          l = (start.left + dx).clamp(0.0, start.right - minSize);
          b = (start.bottom + dy).clamp(start.top + minSize, 1.0);
          break;
        case _CropHandle.bottomRight:
          r = (start.right + dx).clamp(start.left + minSize, 1.0);
          b = (start.bottom + dy).clamp(start.top + minSize, 1.0);
          break;
        case _CropHandle.left:
          l = (start.left + dx).clamp(0.0, start.right - minSize);
          break;
        case _CropHandle.right:
          r = (start.right + dx).clamp(start.left + minSize, 1.0);
          break;
        case _CropHandle.top:
          t = (start.top + dy).clamp(0.0, start.bottom - minSize);
          break;
        case _CropHandle.bottom:
          b = (start.bottom + dy).clamp(start.top + minSize, 1.0);
          break;
        default:
          break;
      }

      // Enforce aspect ratio lock if a fixed ratio preset is selected
      final lockedAspect = _resolvePresetRatio(_settings.aspectPreset);
      if (lockedAspect != null) {
        final normRatio = lockedAspect / _rotatedAspect; // (r - l) / (b - t) must equal normRatio
        final curW = r - l;
        final curH = b - t;
        final isVerticalEdge = _activeHandle == _CropHandle.top || _activeHandle == _CropHandle.bottom;

        if (isVerticalEdge) {
          final targetW = (curH * normRatio).clamp(minSize, 1.0);
          final cx = (l + r) / 2.0;
          l = (cx - targetW / 2.0).clamp(0.0, 1.0 - targetW);
          r = l + targetW;
        } else {
          var targetH = curW / normRatio;
          if (targetH > 1.0) {
            targetH = 1.0;
            final clampedW = targetH * normRatio;
            if (_activeHandle == _CropHandle.topLeft ||
                _activeHandle == _CropHandle.bottomLeft ||
                _activeHandle == _CropHandle.left) {
              l = (r - clampedW).clamp(0.0, 1.0 - minSize);
            } else {
              r = (l + clampedW).clamp(minSize, 1.0);
            }
          }
          if (_activeHandle == _CropHandle.topLeft || _activeHandle == _CropHandle.topRight) {
            t = (b - targetH).clamp(0.0, b - minSize);
            final finalW = (b - t) * normRatio;
            if (_activeHandle == _CropHandle.topLeft) {
              l = (r - finalW).clamp(0.0, r - minSize);
            } else {
              r = (l + finalW).clamp(l + minSize, 1.0);
            }
          } else {
            b = (t + targetH).clamp(t + minSize, 1.0);
            final finalW = (b - t) * normRatio;
            if (_activeHandle == _CropHandle.bottomLeft || _activeHandle == _CropHandle.left) {
              l = (r - finalW).clamp(0.0, r - minSize);
            } else {
              r = (l + finalW).clamp(l + minSize, 1.0);
            }
          }
        }
      }
    }

    setState(() {
      _settings = _settings.copyWith(
        cropLeft: l,
        cropTop: t,
        cropRight: r,
        cropBottom: b,
      );
    });
  }

  void _onCropPanEnd(DragEndDetails _) {
    _activeHandle = _CropHandle.none;
    _dragStartLocal = null;
    _dragStartCrop = null;
  }

  Widget _buildPreviewCanvas() {
    if (_showBefore) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Image.network(
                widget.imageUrl,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Center(
                  child: Icon(Icons.broken_image_outlined, size: 32, color: Color(0xFF64748B)),
                ),
              ),
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: const Text(
                    'ORIGINAL (AVANT)',
                    style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // In Light/Color tab, render the final cropped result live!
    if (_activeTab == 1) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: EditedPhotoImage(
          imageUrl: widget.imageUrl,
          settings: _settings,
          naturalAspectRatio: _baseNaturalAspect,
          fit: BoxFit.contain,
        ),
      );
    }

    // In Crop & Rotate tab, render the full rotated/color-graded photo with interactive crop overlay
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: AspectRatio(
          aspectRatio: _rotatedAspect,
          child: LayoutBuilder(
            builder: (ctx, constraints) {
              final size = Size(constraints.maxWidth, constraints.maxHeight);
              final previewWithoutCrop = _settings.copyWith(
                cropLeft: 0,
                cropTop: 0,
                cropRight: 1,
                cropBottom: 1,
              );
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (d) => _onCropPanStart(d, size),
                onPanUpdate: (d) => _onCropPanUpdate(d, size),
                onPanEnd: _onCropPanEnd,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    EditedPhotoImage(
                      imageUrl: widget.imageUrl,
                      settings: previewWithoutCrop,
                      naturalAspectRatio: _baseNaturalAspect,
                      fit: BoxFit.fill,
                    ),
                    CustomPaint(
                      painter: _CropOverlayPainter(
                        cropRect: Rect.fromLTRB(
                          _settings.cropLeft,
                          _settings.cropTop,
                          _settings.cropRight,
                          _settings.cropBottom,
                        ),
                        gridMode: _gridMode,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildCropPanel() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 20),
      children: [
        // Format / Ratio
        const Text(
          'FORMAT DE CADRAGE',
          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF94A3B8), letterSpacing: 0.7),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: _kAspectPresets.map((opt) {
            final selected = _settings.aspectPreset == opt.id;
            return ChoiceChip(
              label: Text(opt.label),
              selected: selected,
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
              labelStyle: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? Colors.white : const Color(0xFFCBD5E1),
              ),
              backgroundColor: const Color(0xFF1E293B),
              selectedColor: const Color(0xFFF97316),
              side: BorderSide(color: selected ? const Color(0xFFF97316) : const Color(0xFF334155)),
              onSelected: (_) => _applyAspectPreset(opt.id),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),

        // Rotation & Flip
        const Text(
          'ROTATION & MIROIR',
          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF94A3B8), letterSpacing: 0.7),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFF334155)),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
                onPressed: () => setState(() {
                  _settings = _settings.copyWith(quarterTurns: _settings.quarterTurns - 1);
                }),
                icon: const Icon(Icons.rotate_left_rounded, size: 18),
                label: const Text('-90°', style: TextStyle(fontSize: 12)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFF334155)),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
                onPressed: () => setState(() {
                  _settings = _settings.copyWith(quarterTurns: _settings.quarterTurns + 1);
                }),
                icon: const Icon(Icons.rotate_right_rounded, size: 18),
                label: const Text('+90°', style: TextStyle(fontSize: 12)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _settings.flipHorizontal ? const Color(0xFFF97316) : Colors.white,
                  side: BorderSide(
                    color: _settings.flipHorizontal ? const Color(0xFFF97316) : const Color(0xFF334155),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
                onPressed: () => setState(() {
                  _settings = _settings.copyWith(flipHorizontal: !_settings.flipHorizontal);
                }),
                icon: const Icon(Icons.flip_rounded, size: 18),
                label: const Text('Miroir', style: TextStyle(fontSize: 12)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Horizon straightening slider
        _buildAdjustmentSlider(
          label: 'Redresser (horizon)',
          value: _settings.straightenDegrees,
          min: -45.0,
          max: 45.0,
          valueText: '${_settings.straightenDegrees >= 0 ? '+' : ''}${_settings.straightenDegrees.toStringAsFixed(1)}°',
          onChanged: (v) => setState(() => _settings = _settings.copyWith(straightenDegrees: v)),
          onReset: () => setState(() => _settings = _settings.copyWith(straightenDegrees: 0.0)),
        ),
        const SizedBox(height: 12),

        // Grid overlay style
        const Text(
          'LIGNES DE RECADRAGE',
          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF94A3B8), letterSpacing: 0.7),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _buildGridChip(CropGridOverlayMode.ruleOfThirds, 'Tiers 3×3'),
            _buildGridChip(CropGridOverlayMode.fineGrid, 'Grille 6×6'),
            _buildGridChip(CropGridOverlayMode.diagonals, 'Diagonales'),
            _buildGridChip(CropGridOverlayMode.none, 'Aucune'),
          ],
        ),
        const SizedBox(height: 12),
        if (_settings.hasCrop)
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: const Color(0xFFFDBA74)),
            onPressed: () => setState(() {
              _settings = _settings.copyWith(
                cropLeft: 0,
                cropTop: 0,
                cropRight: 1,
                cropBottom: 1,
                aspectPreset: 'free',
              );
            }),
            icon: const Icon(Icons.crop_free_rounded, size: 16),
            label: const Text('Réinitialiser le cadrage', style: TextStyle(fontSize: 12)),
          ),
      ],
    );
  }

  Widget _buildGridChip(CropGridOverlayMode mode, String label) {
    final selected = _gridMode == mode;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      labelStyle: TextStyle(
        fontSize: 11.5,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: selected ? Colors.white : const Color(0xFFCBD5E1),
      ),
      backgroundColor: const Color(0xFF1E293B),
      selectedColor: const Color(0xFF0EA5E9),
      side: BorderSide(color: selected ? const Color(0xFF0EA5E9) : const Color(0xFF334155)),
      onSelected: (_) => setState(() => _gridMode = mode),
    );
  }

  Widget _buildLightAndColorPanel() {
    String pct(double v) => '${v >= 0 ? '+' : ''}${(v * 100).round()}';
    String ev(double v) => '${v >= 0 ? '+' : ''}${v.toStringAsFixed(2)} EV';

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
      children: [
        const Text(
          'PRÉRÉGLAGES RAPIDES',
          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF94A3B8), letterSpacing: 0.7),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 34,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _kColorPresets.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, i) {
              final preset = _kColorPresets[i];
              return ActionChip(
                label: Text(preset.name),
                visualDensity: VisualDensity.compact,
                labelStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Colors.white),
                backgroundColor: const Color(0xFF1E293B),
                side: const BorderSide(color: Color(0xFF334155)),
                onPressed: () => setState(() => _settings = preset.apply(_settings)),
              );
            },
          ),
        ),
        const SizedBox(height: 16),

        const Text(
          'LUMIÈRE',
          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF94A3B8), letterSpacing: 0.7),
        ),
        const SizedBox(height: 6),
        _buildAdjustmentSlider(
          label: 'Exposition / Luminosité',
          value: _settings.exposure,
          min: -2.0,
          max: 2.0,
          valueText: ev(_settings.exposure),
          onChanged: (v) => setState(() => _settings = _settings.copyWith(exposure: v)),
          onReset: () => setState(() => _settings = _settings.copyWith(exposure: 0)),
        ),
        _buildAdjustmentSlider(
          label: 'Contraste',
          value: _settings.contrast,
          min: -1.0,
          max: 1.0,
          valueText: pct(_settings.contrast),
          onChanged: (v) => setState(() => _settings = _settings.copyWith(contrast: v)),
          onReset: () => setState(() => _settings = _settings.copyWith(contrast: 0)),
        ),
        _buildAdjustmentSlider(
          label: 'Hautes lumières',
          value: _settings.highlights,
          min: -1.0,
          max: 1.0,
          valueText: pct(_settings.highlights),
          onChanged: (v) => setState(() => _settings = _settings.copyWith(highlights: v)),
          onReset: () => setState(() => _settings = _settings.copyWith(highlights: 0)),
        ),
        _buildAdjustmentSlider(
          label: 'Ombres',
          value: _settings.shadows,
          min: -1.0,
          max: 1.0,
          valueText: pct(_settings.shadows),
          onChanged: (v) => setState(() => _settings = _settings.copyWith(shadows: v)),
          onReset: () => setState(() => _settings = _settings.copyWith(shadows: 0)),
        ),
        const SizedBox(height: 12),

        const Text(
          'COULEUR & BALANCE DES BLANCS',
          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF94A3B8), letterSpacing: 0.7),
        ),
        const SizedBox(height: 6),
        _buildAdjustmentSlider(
          label: 'Température (Froid ↔ Chaud)',
          value: _settings.temperature,
          min: -1.0,
          max: 1.0,
          valueText: pct(_settings.temperature),
          activeColor: _settings.temperature >= 0 ? const Color(0xFFF59E0B) : const Color(0xFF38BDF8),
          onChanged: (v) => setState(() => _settings = _settings.copyWith(temperature: v)),
          onReset: () => setState(() => _settings = _settings.copyWith(temperature: 0)),
        ),
        _buildAdjustmentSlider(
          label: 'Teinte (Vert ↔ Magenta)',
          value: _settings.tint,
          min: -1.0,
          max: 1.0,
          valueText: pct(_settings.tint),
          activeColor: _settings.tint >= 0 ? const Color(0xFFE879F9) : const Color(0xFF34D399),
          onChanged: (v) => setState(() => _settings = _settings.copyWith(tint: v)),
          onReset: () => setState(() => _settings = _settings.copyWith(tint: 0)),
        ),
        _buildAdjustmentSlider(
          label: 'Vibrance',
          value: _settings.vibrance,
          min: -1.0,
          max: 1.0,
          valueText: pct(_settings.vibrance),
          onChanged: (v) => setState(() => _settings = _settings.copyWith(vibrance: v)),
          onReset: () => setState(() => _settings = _settings.copyWith(vibrance: 0)),
        ),
        _buildAdjustmentSlider(
          label: 'Saturation',
          value: _settings.saturation,
          min: -1.0,
          max: 1.0,
          valueText: pct(_settings.saturation),
          onChanged: (v) => setState(() => _settings = _settings.copyWith(saturation: v)),
          onReset: () => setState(() => _settings = _settings.copyWith(saturation: 0)),
        ),
      ],
    );
  }

  Widget _buildAdjustmentSlider({
    required String label,
    required double value,
    required double min,
    required double max,
    required String valueText,
    required ValueChanged<double> onChanged,
    required VoidCallback onReset,
    Color activeColor = const Color(0xFFF97316),
  }) {
    final isModified = value.abs() > 0.005;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isModified ? FontWeight.w700 : FontWeight.w500,
                    color: isModified ? Colors.white : const Color(0xFFCBD5E1),
                  ),
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: isModified ? onReset : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Text(
                    valueText,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: isModified ? activeColor : const Color(0xFF64748B),
                    ),
                  ),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              activeTrackColor: activeColor,
              inactiveTrackColor: const Color(0xFF334155),
              thumbColor: Colors.white,
            ),
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlsContainer() {
    return Container(
      color: const Color(0xFF0F172A),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0xFF1E293B))),
            ),
            child: Row(
              children: [
                Expanded(
                  child: SegmentedButton<int>(
                    style: ButtonStyle(
                      visualDensity: VisualDensity.compact,
                      backgroundColor: WidgetStateProperty.resolveWith((states) {
                        if (states.contains(WidgetState.selected)) {
                          return const Color(0xFFF97316);
                        }
                        return const Color(0xFF1E293B);
                      }),
                      foregroundColor: WidgetStateProperty.all(Colors.white),
                      side: WidgetStateProperty.all(const BorderSide(color: Color(0xFF334155))),
                    ),
                    segments: const [
                      ButtonSegment<int>(
                        value: 0,
                        icon: Icon(Icons.crop_rotate_rounded, size: 16),
                        label: Text('Recadrer', style: TextStyle(fontSize: 12)),
                      ),
                      ButtonSegment<int>(
                        value: 1,
                        icon: Icon(Icons.tune_rounded, size: 16),
                        label: Text('Lumière & Couleur', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                    selected: {_activeTab},
                    onSelectionChanged: (next) {
                      if (next.isNotEmpty) setState(() => _activeTab = next.first);
                    },
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _activeTab == 0 ? _buildCropPanel() : _buildLightAndColorPanel(),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 860;

    return Scaffold(
      backgroundColor: const Color(0xFF090D16),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        leading: IconButton(
          tooltip: 'Annuler',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.filename,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: _showBefore ? 'Afficher Après' : 'Comparer Avant / Après',
            icon: Icon(
              Icons.compare_rounded,
              color: _showBefore ? const Color(0xFFF97316) : Colors.white70,
            ),
            onPressed: () => setState(() => _showBefore = !_showBefore),
          ),
          if (!_settings.isIdentity)
            IconButton(
              tooltip: 'Tout réinitialiser',
              icon: const Icon(Icons.restart_alt_rounded, color: Colors.white70),
              onPressed: () => setState(() => _settings = PhotoEditSettings.identity),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 10, left: 4),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFF97316),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              onPressed: () => Navigator.of(context).pop(_settings),
              icon: const Icon(Icons.check_rounded, size: 17),
              label: const Text('Enregistrer', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: isWide
            ? Row(
                children: [
                  Expanded(child: _buildPreviewCanvas()),
                  Container(width: 1, color: const Color(0xFF1E293B)),
                  SizedBox(width: 340, child: _buildControlsContainer()),
                ],
              )
            : Column(
                children: [
                  Expanded(flex: 5, child: _buildPreviewCanvas()),
                  Container(height: 1, color: const Color(0xFF1E293B)),
                  Expanded(flex: 6, child: _buildControlsContainer()),
                ],
              ),
      ),
    );
  }
}

class _CropOverlayPainter extends CustomPainter {
  final Rect cropRect; // normalized [0..1]
  final CropGridOverlayMode gridMode;

  const _CropOverlayPainter({
    required this.cropRect,
    required this.gridMode,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTRB(
      cropRect.left * size.width,
      cropRect.top * size.height,
      cropRect.right * size.width,
      cropRect.bottom * size.height,
    );

    // Darkened mask outside crop area
    final maskPaint = Paint()..color = Colors.black.withValues(alpha: 0.58);
    final maskPath = Path()
      ..addRect(Offset.zero & size)
      ..addRect(rect)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(maskPath, maskPaint);

    // Grid lines inside crop area
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..strokeWidth = 0.9;

    if (gridMode == CropGridOverlayMode.ruleOfThirds) {
      for (int i = 1; i <= 2; i++) {
        final dx = rect.left + rect.width * (i / 3.0);
        final dy = rect.top + rect.height * (i / 3.0);
        canvas.drawLine(Offset(dx, rect.top), Offset(dx, rect.bottom), gridPaint);
        canvas.drawLine(Offset(rect.left, dy), Offset(rect.right, dy), gridPaint);
      }
    } else if (gridMode == CropGridOverlayMode.fineGrid) {
      for (int i = 1; i <= 5; i++) {
        final dx = rect.left + rect.width * (i / 6.0);
        final dy = rect.top + rect.height * (i / 6.0);
        canvas.drawLine(Offset(dx, rect.top), Offset(dx, rect.bottom), gridPaint);
        canvas.drawLine(Offset(rect.left, dy), Offset(rect.right, dy), gridPaint);
      }
    } else if (gridMode == CropGridOverlayMode.diagonals) {
      canvas.drawLine(rect.topLeft, rect.bottomRight, gridPaint);
      canvas.drawLine(rect.topRight, rect.bottomLeft, gridPaint);
    }

    // Crisp outer border
    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawRect(rect, borderPaint);

    // Corner L-brackets
    final handlePaint = Paint()
      ..color = const Color(0xFFF97316)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    const arm = 18.0;

    // Top-left
    canvas.drawLine(rect.topLeft, rect.topLeft + const Offset(arm, 0), handlePaint);
    canvas.drawLine(rect.topLeft, rect.topLeft + const Offset(0, arm), handlePaint);
    // Top-right
    canvas.drawLine(rect.topRight, rect.topRight + const Offset(-arm, 0), handlePaint);
    canvas.drawLine(rect.topRight, rect.topRight + const Offset(0, arm), handlePaint);
    // Bottom-left
    canvas.drawLine(rect.bottomLeft, rect.bottomLeft + const Offset(arm, 0), handlePaint);
    canvas.drawLine(rect.bottomLeft, rect.bottomLeft + const Offset(0, -arm), handlePaint);
    // Bottom-right
    canvas.drawLine(rect.bottomRight, rect.bottomRight + const Offset(-arm, 0), handlePaint);
    canvas.drawLine(rect.bottomRight, rect.bottomRight + const Offset(0, -arm), handlePaint);

    // Edge midpoint bars
    final edgePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;
    const midArm = 10.0;
    canvas.drawLine(
      Offset(rect.center.dx - midArm, rect.top),
      Offset(rect.center.dx + midArm, rect.top),
      edgePaint,
    );
    canvas.drawLine(
      Offset(rect.center.dx - midArm, rect.bottom),
      Offset(rect.center.dx + midArm, rect.bottom),
      edgePaint,
    );
    canvas.drawLine(
      Offset(rect.left, rect.center.dy - midArm),
      Offset(rect.left, rect.center.dy + midArm),
      edgePaint,
    );
    canvas.drawLine(
      Offset(rect.right, rect.center.dy - midArm),
      Offset(rect.right, rect.center.dy + midArm),
      edgePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CropOverlayPainter oldDelegate) {
    return oldDelegate.cropRect != cropRect || oldDelegate.gridMode != gridMode;
  }
}
