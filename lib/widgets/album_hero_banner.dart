import 'package:flutter/material.dart';

class AlbumHeroBanner extends StatelessWidget {
  final String title;
  final String? coverImageUrl;
  final int photoCount;
  final int videoCount;
  final String? subtitleExtra;
  final List<String> badges;

  const AlbumHeroBanner({
    super.key,
    required this.title,
    this.coverImageUrl,
    required this.photoCount,
    this.videoCount = 0,
    this.subtitleExtra,
    this.badges = const [],
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isWide = screenWidth >= 900;
    final bannerHeight = isWide ? 290.0 : 210.0;

    final parts = <String>[];
    if (photoCount > 0) {
      parts.add('$photoCount photo${photoCount > 1 ? 's' : ''}');
    }
    if (videoCount > 0) {
      parts.add('$videoCount vidéo${videoCount > 1 ? 's' : ''}');
    }
    if (parts.isEmpty) {
      parts.add('0 élément');
    }
    if (subtitleExtra != null && subtitleExtra!.trim().isNotEmpty) {
      parts.add(subtitleExtra!.trim());
    }
    final subtitle = parts.join(' · ');

    return Padding(
      padding: EdgeInsets.fromLTRB(isWide ? 16 : 10, isWide ? 14 : 10, isWide ? 16 : 10, 4),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: bannerHeight,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (coverImageUrl != null && coverImageUrl!.isNotEmpty)
                Image.network(
                  coverImageUrl!,
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                  errorBuilder: (_, __, ___) => _buildFallbackBackground(),
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        _buildFallbackBackground(),
                        const Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white70),
                          ),
                        ),
                      ],
                    );
                  },
                )
              else
                _buildFallbackBackground(),
              // Dégradé cinématographique pour lisibilité pro
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.08),
                      Colors.black.withValues(alpha: 0.25),
                      Colors.black.withValues(alpha: 0.78),
                    ],
                    stops: const [0.0, 0.5, 1.0],
                  ),
                ),
              ),
              Positioned(
                left: isWide ? 24 : 16,
                right: isWide ? 24 : 16,
                bottom: isWide ? 22 : 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (badges.isNotEmpty) ...[
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: badges
                            .map(
                              (b) => Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.20),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                                ),
                                child: Text(
                                  b,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isWide ? 28 : 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        height: 1.15,
                        shadows: const [
                          Shadow(color: Colors.black54, blurRadius: 12, offset: Offset(0, 2)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        const Icon(Icons.photo_library_outlined, size: 15, color: Colors.white70),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.90),
                              fontSize: isWide ? 13.5 : 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFallbackBackground() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFEA580C), Color(0xFFF97316), Color(0xFFF59E0B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
    );
  }
}
