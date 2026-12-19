import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Utilitaires de regroupement des photos consécutives marquées « À choisir (?) ».
class ComparePhotosHelper {
  /// Retourne tous les groupes contigus d'au moins 2 éléments consécutifs marqués.
  static List<List<T>> findConsecutiveGroups<T>(
    List<T> orderedItems,
    bool Function(T item) isMarked,
  ) {
    final groups = <List<T>>[];
    List<T> current = [];
    for (final item in orderedItems) {
      if (isMarked(item)) {
        current.add(item);
      } else {
        if (current.length >= 2) {
          groups.add(current);
        }
        current = [];
      }
    }
    if (current.length >= 2) {
      groups.add(current);
    }
    return groups;
  }

  /// Si l'élément à [index] est marqué, retourne le groupe contigu auquel il appartient
  /// uniquement s'il contient au moins 2 photos consécutives. Sinon retourne `null`.
  static List<T>? findConsecutiveGroupAtIndex<T>(
    List<T> orderedItems,
    int index,
    bool Function(T item) isMarked,
  ) {
    if (index < 0 || index >= orderedItems.length) return null;
    if (!isMarked(orderedItems[index])) return null;
    int start = index;
    while (start > 0 && isMarked(orderedItems[start - 1])) {
      start--;
    }
    int end = index;
    while (end < orderedItems.length - 1 && isMarked(orderedItems[end + 1])) {
      end++;
    }
    if (end - start + 1 < 2) return null;
    return orderedItems.sublist(start, end + 1);
  }
}

class ComparePhotoEntry {
  final int id;
  final String filename;
  final String imageUrl;
  final int rating;

  const ComparePhotoEntry({
    required this.id,
    required this.filename,
    required this.imageUrl,
    this.rating = 0,
  });
}

/// Mode Comparer côte-à-côte pour une série de photos consécutives marquées « ? ».
/// - Zoom & déplacement synchronisés sur toutes les photos du groupe.
/// - Permet de garder 1 ou plusieurs photos (qui passent en Validée) ; les autres passent en Rejetée.
/// Retourne le `Set<int>` des IDs à garder, ou `null` si annulé.
class ComparePhotosScreen extends StatefulWidget {
  final List<ComparePhotoEntry> entries;
  final String? title;

  const ComparePhotosScreen({
    super.key,
    required this.entries,
    this.title,
  });

  @override
  State<ComparePhotosScreen> createState() => _ComparePhotosScreenState();
}

class _ComparePhotosScreenState extends State<ComparePhotosScreen> {
  final Set<int> _keepIds = {};
  final TransformationController _syncCtrl = TransformationController();
  bool _isZoomed = false;
  Offset? _doubleTapPos;

  @override
  void initState() {
    super.initState();
    _syncCtrl.addListener(_onTransformChanged);
  }

  void _onTransformChanged() {
    final zoomed = _syncCtrl.value.getMaxScaleOnAxis() > 1.05;
    if (zoomed != _isZoomed && mounted) {
      setState(() => _isZoomed = zoomed);
    }
  }

  void _handleDoubleTap() {
    if (_syncCtrl.value.getMaxScaleOnAxis() > 1.05) {
      _syncCtrl.value = Matrix4.identity();
    } else {
      const scale = 2.6;
      final pos = _doubleTapPos ?? Offset.zero;
      final tx = -pos.dx * (scale - 1);
      final ty = -pos.dy * (scale - 1);
      _syncCtrl.value = Matrix4.identity()
        ..translateByDouble(tx, ty, 0.0, 1.0)
        ..scaleByDouble(scale, scale, 1.0, 1.0);
    }
  }

  void _toggleKeep(int id) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_keepIds.contains(id)) {
        _keepIds.remove(id);
      } else {
        _keepIds.add(id);
      }
    });
  }

  Future<void> _confirmSelection() async {
    if (_keepIds.isEmpty) {
      final confirmAllReject = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text(
            'Rejeter toutes les photos ?',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
          ),
          content: Text(
            'Aucune photo n\'est sélectionnée à garder.\nLes ${widget.entries.length} photos de cette série passeront en « Rejetée ».',
            style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Annuler')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Tout rejeter'),
            ),
          ],
        ),
      );
      if (confirmAllReject != true || !mounted) return;
    }
    Navigator.of(context).pop(Set<int>.from(_keepIds));
  }

  @override
  void dispose() {
    _syncCtrl.removeListener(_onTransformChanged);
    _syncCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.entries.length;
    final keptCount = _keepIds.length;
    final rejectCount = total - keptCount;
    final crossAxisCount = total == 2 ? 2 : 2;

    return Scaffold(
      backgroundColor: const Color(0xFF0B0F17),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title ?? 'Comparer la série ($total photos)',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const Text(
              'Double-tap pour zoomer ensemble · Sélectionnez celles à garder',
              style: TextStyle(fontSize: 11, color: Colors.white60),
            ),
          ],
        ),
        actions: [
          if (_isZoomed)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: const Color(0xFF38BDF8)),
              onPressed: () => _syncCtrl.value = Matrix4.identity(),
              icon: const Icon(Icons.zoom_out_map_rounded, size: 18),
              label: const Text('1×', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final rows = (total / crossAxisCount).ceil();
                final itemWidth = (constraints.maxWidth - (crossAxisCount + 1) * 8) / crossAxisCount;
                final idealRowHeight = (constraints.maxHeight - (rows + 1) * 8) / rows;
                final childAspectRatio = rows <= 2 && idealRowHeight > 140
                    ? (itemWidth / idealRowHeight).clamp(0.45, 1.8)
                    : 0.78;

                return GridView.builder(
                  padding: const EdgeInsets.all(8),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    childAspectRatio: childAspectRatio,
                  ),
                  itemCount: total,
                  itemBuilder: (context, idx) {
                    final entry = widget.entries[idx];
                    final isKept = _keepIds.contains(entry.id);
                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isKept ? const Color(0xFF10B981) : Colors.white24,
                          width: isKept ? 2.5 : 1.0,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          GestureDetector(
                            onDoubleTapDown: (d) => _doubleTapPos = d.localPosition,
                            onDoubleTap: _handleDoubleTap,
                            child: InteractiveViewer(
                              transformationController: _syncCtrl,
                              minScale: 1.0,
                              maxScale: 5.0,
                              child: Center(
                                child: entry.imageUrl.isNotEmpty
                                    ? Image.network(
                                        entry.imageUrl,
                                        fit: BoxFit.contain,
                                        loadingBuilder: (_, child, prog) {
                                          if (prog == null) return child;
                                          return const Center(
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Color(0xFF38BDF8),
                                            ),
                                          );
                                        },
                                      )
                                    : const Icon(Icons.photo, color: Colors.white38, size: 36),
                              ),
                            ),
                          ),
                          // Numéro + nom en haut à gauche
                          Positioned(
                            top: 6,
                            left: 6,
                            right: 6,
                            child: IgnorePointer(
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.72),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '#${idx + 1}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  if (entry.rating > 0)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.72),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '★' * entry.rating,
                                        style: const TextStyle(color: Color(0xFFFBBF24), fontSize: 10),
                                      ),
                                    ),
                                  const Spacer(),
                                ],
                              ),
                            ),
                          ),
                          // Bouton Garder / Rejeter en bas de la carte
                          Positioned(
                            bottom: 8,
                            left: 8,
                            right: 8,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => _toggleKeep(entry.id),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(
                                  color: isKept
                                      ? const Color(0xFF10B981)
                                      : Colors.black.withValues(alpha: 0.74),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isKept ? const Color(0xFF34D399) : Colors.white30,
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      isKept ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                                      size: 17,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        isKept ? 'Garder (Validée)' : 'Choisir',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
          // Barre de validation en bas
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            decoration: const BoxDecoration(
              color: Color(0xFF0F172A),
              border: Border(top: BorderSide(color: Colors.white12)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$keptCount gardée(s) · $rejectCount rejetée(s)',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Text(
                          'Les non-sélectionnées basculent en Rejetée',
                          style: TextStyle(color: Colors.white60, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: keptCount > 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                    onPressed: _confirmSelection,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Valider', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
