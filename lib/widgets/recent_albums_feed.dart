import 'package:flutter/material.dart';
import '../services/notification_service.dart';

/// Date de début du flux Nouveautés : 1er décembre 2026.
final DateTime kNewsFeedStartDate = DateTime.utc(2026, 12, 1);

/// Indique si une activité datée est éligible au flux Nouveautés (>= déc. 2026).
bool isEligibleForNewsFeed(DateTime? createdAt, {DateTime? startDate}) {
  if (createdAt == null) return false;
  final cutoff = (startDate ?? kNewsFeedStartDate).toUtc();
  return !createdAt.toUtc().isBefore(cutoff);
}

class RecentAlbumFeedItem {
  final String albumId;
  final String title;
  final bool isFolder;
  final int mediaCount;
  final String? coverUrl;
  final List<String> previewThumbUrls;
  final String? createdByName;
  final DateTime? createdAt;
  final List<String> badges;

  const RecentAlbumFeedItem({
    required this.albumId,
    required this.title,
    required this.isFolder,
    required this.mediaCount,
    this.coverUrl,
    this.previewThumbUrls = const [],
    this.createdByName,
    this.createdAt,
    this.badges = const [],
  });
}

class RecentAlbumsFeed extends StatefulWidget {
  final List<RecentAlbumFeedItem> items;
  final List<RecentAlbumFeedItem> hiddenItems;
  final void Function(String albumId) onOpenAlbum;
  final void Function(String albumId)? onShareAlbum;
  final void Function(String albumId)? onHideAlbum;
  final void Function(String albumId)? onUnhideAlbum;
  final VoidCallback? onOpenPhotoSearch;

  const RecentAlbumsFeed({
    super.key,
    required this.items,
    this.hiddenItems = const [],
    required this.onOpenAlbum,
    this.onShareAlbum,
    this.onHideAlbum,
    this.onUnhideAlbum,
    this.onOpenPhotoSearch,
  });

  @override
  State<RecentAlbumsFeed> createState() => _RecentAlbumsFeedState();
}

class _RecentAlbumsFeedState extends State<RecentAlbumsFeed> {
  final TextEditingController _filterCtrl = TextEditingController();
  String _filter = '';

  @override
  void dispose() {
    _filterCtrl.dispose();
    super.dispose();
  }

  void _showHiddenItemsDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            const Icon(Icons.visibility_off_rounded, size: 20, color: Color(0xFF64748B)),
            const SizedBox(width: 8),
            Text(
              'Masqués du flux (${widget.hiddenItems.length})',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
            ),
          ],
        ),
        content: SizedBox(
          width: 420,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: widget.hiddenItems.length,
            separatorBuilder: (_, __) => const Divider(height: 12),
            itemBuilder: (_, i) {
              final it = widget.hiddenItems[i];
              return Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          it.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        if (it.createdAt != null)
                          Text(
                            NotificationService.formatRelativeTime(it.createdAt!),
                            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.of(dialogCtx).pop();
                      widget.onUnhideAlbum?.call(it.albumId);
                    },
                    icon: const Icon(Icons.visibility_outlined, size: 16),
                    label: const Text('Réafficher', style: TextStyle(fontSize: 12)),
                  ),
                ],
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _filter.trim().toLowerCase();
    final filtered = q.isEmpty
        ? widget.items
        : widget.items.where((it) {
            return it.title.toLowerCase().contains(q) ||
                (it.createdByName?.toLowerCase().contains(q) ?? false);
          }).toList();

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: const BoxDecoration(
            color: Color(0xFFFFFFFF),
            border: Border(bottom: BorderSide(color: Color(0xFFF1E6D2))),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _filterCtrl,
                  onChanged: (v) => setState(() => _filter = v),
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Filtrer les derniers albums...',
                    hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                    prefixIcon: const Icon(Icons.dynamic_feed_rounded, size: 18, color: Color(0xFFF97316)),
                    suffixIcon: _filter.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close, size: 17),
                            onPressed: () {
                              _filterCtrl.clear();
                              setState(() => _filter = '');
                            },
                          )
                        : null,
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xFFF6EFE2),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              if (widget.hiddenItems.isNotEmpty && widget.onUnhideAlbum != null) ...[
                const SizedBox(width: 8),
                Tooltip(
                  message: 'Voir les nouveautés masquées',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _showHiddenItemsDialog(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF6EFE2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.visibility_off_outlined, size: 16, color: Color(0xFF64748B)),
                          const SizedBox(width: 4),
                          Text(
                            '${widget.hiddenItems.length}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              if (widget.onOpenPhotoSearch != null) ...[
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'Rechercher une photo précise',
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFFF6EFE2),
                    foregroundColor: const Color(0xFF475569),
                  ),
                  icon: const Icon(Icons.search_rounded, size: 20),
                  onPressed: widget.onOpenPhotoSearch,
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.photo_album_outlined, size: 44, color: Color(0xFFCBD5E1)),
                        SizedBox(height: 10),
                        Text(
                          'Aucune nouveauté depuis décembre 2026',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 16),
                  itemBuilder: (context, idx) {
                    final item = filtered[idx];
                    final isFresh = item.createdAt != null &&
                        DateTime.now().toUtc().difference(item.createdAt!.toUtc()).inDays <= 7;

                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 680),
                        child: Material(
                          color: Colors.white,
                          elevation: 2,
                          shadowColor: Colors.black.withValues(alpha: 0.07),
                          borderRadius: BorderRadius.circular(20),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => widget.onOpenAlbum(item.albumId),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // En-tête type flux (auteur + date)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 17,
                                        backgroundColor: const Color(0xFFFFEDD5),
                                        child: Text(
                                          (item.createdByName?.isNotEmpty == true
                                                  ? item.createdByName![0]
                                                  : 'F')
                                              .toUpperCase(),
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFFEA580C),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.createdByName?.isNotEmpty == true
                                                  ? item.createdByName!
                                                  : 'Galerie Familiale',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF1E293B),
                                              ),
                                            ),
                                            Text(
                                              item.createdAt != null
                                                  ? NotificationService.formatRelativeTime(item.createdAt!)
                                                  : '${item.mediaCount} souvenir(s)',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (isFresh)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFFF7ED),
                                            borderRadius: BorderRadius.circular(12),
                                            border: Border.all(color: const Color(0xFFFDBA74)),
                                          ),
                                          child: const Text(
                                            'NOUVEAU',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFFEA580C),
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ),
                                      if (widget.onHideAlbum != null)
                                        IconButton(
                                          visualDensity: VisualDensity.compact,
                                          tooltip: 'Masquer cette nouveauté pour tous',
                                          icon: const Icon(Icons.visibility_off_outlined, size: 19, color: Color(0xFF64748B)),
                                          onPressed: () => widget.onHideAlbum!(item.albumId),
                                        ),
                                    ],
                                  ),
                                ),

                                // Grande image de couverture
                                SizedBox(
                                  height: 220,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      if (item.coverUrl != null && item.coverUrl!.isNotEmpty)
                                        Image.network(
                                          item.coverUrl!,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => _fallbackCover(),
                                        )
                                      else
                                        _fallbackCover(),
                                      Container(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              Colors.transparent,
                                              Colors.black.withValues(alpha: 0.72),
                                            ],
                                            stops: const [0.45, 1.0],
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        left: 14,
                                        right: 14,
                                        bottom: 12,
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            if (item.badges.isNotEmpty) ...[
                                              Wrap(
                                                spacing: 6,
                                                children: item.badges
                                                    .map(
                                                      (b) => Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                                        decoration: BoxDecoration(
                                                          color: Colors.white.withValues(alpha: 0.22),
                                                          borderRadius: BorderRadius.circular(12),
                                                        ),
                                                        child: Text(
                                                          b,
                                                          style: const TextStyle(
                                                            color: Colors.white,
                                                            fontSize: 10.5,
                                                            fontWeight: FontWeight.w600,
                                                          ),
                                                        ),
                                                      ),
                                                    )
                                                    .toList(),
                                              ),
                                              const SizedBox(height: 5),
                                            ],
                                            Text(
                                              item.title,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 19,
                                                fontWeight: FontWeight.w800,
                                                shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${item.mediaCount} souvenir${item.mediaCount > 1 ? 's' : ''}',
                                              style: TextStyle(
                                                color: Colors.white.withValues(alpha: 0.9),
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                // Bandeau de miniatures secondaires (jusqu'à 4)
                                if (item.previewThumbUrls.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                                    child: Row(
                                      children: [
                                        for (int i = 0; i < item.previewThumbUrls.length && i < 4; i++) ...[
                                          if (i > 0) const SizedBox(width: 6),
                                          Expanded(
                                            child: ClipRRect(
                                              borderRadius: BorderRadius.circular(8),
                                              child: AspectRatio(
                                                aspectRatio: 1.25,
                                                child: Image.network(
                                                  item.previewThumbUrls[i],
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, __, ___) => Container(color: const Color(0xFFF6EFE2)),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),

                                // Barre d'actions bien visible (Ouvrir + Partager le lien)
                                Container(
                                  decoration: const BoxDecoration(
                                    border: Border(top: BorderSide(color: Color(0xFFF1E6D2))),
                                  ),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  child: Row(
                                    children: [
                                      if (widget.onShareAlbum != null)
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: const Color(0xFF7C3AED),
                                              backgroundColor: const Color(0xFFF5F3FF),
                                              side: const BorderSide(color: Color(0xFFDDD6FE)),
                                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                            ),
                                            onPressed: () => widget.onShareAlbum!(item.albumId),
                                            icon: const Icon(Icons.share_rounded, size: 17),
                                            label: const Text(
                                              'Partager',
                                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                                            ),
                                          ),
                                        ),
                                      if (widget.onShareAlbum != null) const SizedBox(width: 10),
                                      Expanded(
                                        child: FilledButton.tonalIcon(
                                          style: FilledButton.styleFrom(
                                            backgroundColor: const Color(0xFFFFF7ED),
                                            foregroundColor: const Color(0xFFEA580C),
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                          ),
                                          onPressed: () => widget.onOpenAlbum(item.albumId),
                                          icon: const Icon(Icons.photo_library_outlined, size: 17),
                                          label: const Text(
                                            'Ouvrir',
                                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _fallbackCover() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFEA580C), Color(0xFFF97316), Color(0xFFFBBF24)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Center(
        child: Icon(Icons.photo_library_rounded, color: Colors.white70, size: 44),
      ),
    );
  }
}
