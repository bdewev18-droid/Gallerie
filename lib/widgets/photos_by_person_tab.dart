import 'package:flutter/material.dart';
import '../services/share_service.dart';

class PersonContributor {
  final String id;
  final String name;
  final String? email;
  final Color accentColor;

  const PersonContributor({
    required this.id,
    required this.name,
    this.email,
    required this.accentColor,
  });

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'.toUpperCase();
  }
}

const List<Color> _kContributorPalette = [
  Color(0xFFF97316), // orange
  Color(0xFF0EA5E9), // sky
  Color(0xFF10B981), // emerald
  Color(0xFF8B5CF6), // violet
  Color(0xFFEC4899), // pink
  Color(0xFFF59E0B), // amber
];

String normalizePersonText(String input) {
  var s = input.trim().toLowerCase();
  const replacements = {
    'à': 'a',
    'â': 'a',
    'ä': 'a',
    'á': 'a',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'î': 'i',
    'ï': 'i',
    'í': 'i',
    'ô': 'o',
    'ö': 'o',
    'ó': 'o',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'ú': 'u',
    'ç': 'c',
    'œ': 'oe',
    'æ': 'ae',
  };
  replacements.forEach((k, v) {
    s = s.replaceAll(k, v);
  });
  return s.replaceAll(RegExp(r'\s+'), ' ');
}

List<PersonContributor> buildAdminContributors(
  List<AdminProfile> admins, {
  String? currentUserEmail,
  String? currentUserName,
}) {
  final sorted = List<AdminProfile>.from(admins)
    ..sort((a, b) => normalizePersonText(a.name).compareTo(normalizePersonText(b.name)));

  final result = <PersonContributor>[];
  for (var i = 0; i < sorted.length; i++) {
    final admin = sorted[i];
    final displayName = admin.name.trim().isNotEmpty
        ? admin.name.trim()
        : admin.normalizedEmail.split('@').first;
    result.add(
      PersonContributor(
        id: admin.normalizedEmail,
        name: displayName,
        email: admin.normalizedEmail,
        accentColor: _kContributorPalette[i % _kContributorPalette.length],
      ),
    );
  }

  if (result.isEmpty && currentUserEmail != null && currentUserEmail.trim().isNotEmpty) {
    final normEmail = currentUserEmail.trim().toLowerCase();
    final fallbackName = (currentUserName != null && currentUserName.trim().isNotEmpty)
        ? currentUserName.trim()
        : normEmail.split('@').first;
    result.add(
      PersonContributor(
        id: normEmail,
        name: fallbackName,
        email: normEmail,
        accentColor: _kContributorPalette.first,
      ),
    );
  }

  return result;
}

bool doesPhotoBelongToPerson({
  required String? addedByEmail,
  required String? addedByName,
  required PersonContributor person,
}) {
  final photoEmail = addedByEmail?.trim().toLowerCase() ?? '';
  final personEmail = person.email?.trim().toLowerCase() ?? '';
  if (photoEmail.isNotEmpty && personEmail.isNotEmpty) {
    return photoEmail == personEmail;
  }

  final photoName = normalizePersonText(addedByName ?? '');
  final personName = normalizePersonText(person.name);
  if (photoName.isEmpty || personName.isEmpty) return false;
  if (photoName == personName) return true;

  // Match first-name prefix (e.g. "Chloé" <-> "Chloé D.")
  final photoFirst = photoName.split(' ').first;
  final personFirst = personName.split(' ').first;
  if (photoFirst.length >= 3 && photoFirst == personFirst) {
    return true;
  }
  return false;
}

String extractPhotoDayKey({
  required String captureDate,
  required String dateFolder,
  required String year,
}) {
  final raw = captureDate.trim();
  if (raw.length >= 10) {
    final datePart = raw.substring(0, 10).replaceAll(':', '-');
    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(datePart)) {
      return datePart;
    }
  }
  final df = dateFolder.trim().replaceAll(':', '-');
  if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(df)) {
    return df;
  }
  final y = year.trim();
  if (y.isNotEmpty && y != 'unknown_date') {
    return y;
  }
  return 'Date inconnue';
}

String formatFrenchDayLabel(String dayKey) {
  final dt = DateTime.tryParse(dayKey);
  if (dt == null) return dayKey;
  const weekdays = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'];
  const months = [
    'janv.',
    'févr.',
    'mars',
    'avr.',
    'mai',
    'juin',
    'juil.',
    'août',
    'sept.',
    'oct.',
    'nov.',
    'déc.',
  ];
  final wd = weekdays[(dt.weekday - 1).clamp(0, 6)];
  final mo = months[(dt.month - 1).clamp(0, 11)];
  return '$wd ${dt.day} $mo ${dt.year}';
}

Map<String, List<T>> groupPhotosByDay<T>(
  List<T> items, {
  required String Function(T item) getDayKey,
  bool newestFirst = true,
}) {
  final grouped = <String, List<T>>{};
  for (final item in items) {
    final key = getDayKey(item);
    grouped.putIfAbsent(key, () => []).add(item);
  }
  final sortedKeys = grouped.keys.toList()
    ..sort((a, b) {
      if (a == 'Date inconnue' && b != 'Date inconnue') return 1;
      if (b == 'Date inconnue' && a != 'Date inconnue') return -1;
      return newestFirst ? b.compareTo(a) : a.compareTo(b);
    });
  return {for (final k in sortedKeys) k: grouped[k]!};
}

enum _PersonViewMode { gallery, byDay }

class PhotosByPersonTab<T> extends StatefulWidget {
  final List<PersonContributor> contributors;
  final Map<String, List<T>> photosByPersonId;
  final String? initialSelectedPersonId;
  final bool isVideoMode;
  final String Function(T item) getDayKey;
  final String? Function(T item) getThumbnailUrl;
  final bool Function(T item) isVideo;
  final Widget Function(BuildContext context, List<T> personPhotos, PersonContributor person)
      galleryBuilder;
  final void Function(T item, List<T> allPersonPhotos) onOpenPhoto;

  const PhotosByPersonTab({
    super.key,
    required this.contributors,
    required this.photosByPersonId,
    this.initialSelectedPersonId,
    required this.isVideoMode,
    required this.getDayKey,
    required this.getThumbnailUrl,
    required this.isVideo,
    required this.galleryBuilder,
    required this.onOpenPhoto,
  });

  @override
  State<PhotosByPersonTab<T>> createState() => _PhotosByPersonTabState<T>();
}

class _PhotosByPersonTabState<T> extends State<PhotosByPersonTab<T>> {
  String? _selectedPersonId;
  _PersonViewMode _viewMode = _PersonViewMode.gallery;
  bool _newestFirst = true;

  @override
  void initState() {
    super.initState();
    _selectedPersonId = _resolveInitialSelection();
  }

  @override
  void didUpdateWidget(covariant PhotosByPersonTab<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedPersonId == null ||
        !widget.contributors.any((c) => c.id == _selectedPersonId)) {
      _selectedPersonId = _resolveInitialSelection();
    }
  }

  String? _resolveInitialSelection() {
    if (widget.contributors.isEmpty) return null;
    if (widget.initialSelectedPersonId != null &&
        widget.contributors.any((c) => c.id == widget.initialSelectedPersonId)) {
      return widget.initialSelectedPersonId;
    }
    return widget.contributors.first.id;
  }

  @override
  Widget build(BuildContext context) {
    final mediaWord = widget.isVideoMode ? 'vidéo' : 'photo';
    final mediaWordPlural = widget.isVideoMode ? 'vidéos' : 'photos';

    if (widget.contributors.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(Icons.people_outline_rounded, size: 52, color: Color(0xFF94A3B8)),
              SizedBox(height: 12),
              Text(
                'Aucun administrateur configuré',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
              ),
              SizedBox(height: 6),
              Text(
                'Ajoutez les administrateurs dans la gestion des partages pour consulter les photos par personne.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
            ],
          ),
        ),
      );
    }

    final selectedPerson = widget.contributors.firstWhere(
      (c) => c.id == _selectedPersonId,
      orElse: () => widget.contributors.first,
    );
    final selectedPhotos = widget.photosByPersonId[selectedPerson.id] ?? const [];

    return Column(
      children: [
        // Header + selector strip
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          decoration: const BoxDecoration(
            color: Color(0xFFFFFFFF),
            border: Border(bottom: BorderSide(color: Color(0xFFF1E6D2))),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF97316).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(Icons.people_rounded, size: 19, color: Color(0xFFF97316)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.isVideoMode ? 'Vidéos par personne' : 'Photos par personne',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        const Text(
                          'Médias envoyés et conservés (hors rejetés et supprimés)',
                          style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 66,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: widget.contributors.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (ctx, index) {
                    final person = widget.contributors[index];
                    final count = widget.photosByPersonId[person.id]?.length ?? 0;
                    final isSelected = person.id == selectedPerson.id;
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => _selectedPersonId = person.id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? person.accentColor.withValues(alpha: 0.12)
                              : const Color(0xFFFFFBF2),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected ? person.accentColor : const Color(0xFFEBDDC6),
                            width: isSelected ? 1.8 : 1.0,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: person.accentColor.withValues(alpha: isSelected ? 1.0 : 0.2),
                              child: Text(
                                person.initials,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: isSelected ? Colors.white : person.accentColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  person.name,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.bold,
                                    color: isSelected ? const Color(0xFF0F172A) : const Color(0xFF334155),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$count ${count > 1 ? mediaWordPlural : mediaWord}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                                    color: isSelected ? person.accentColor : const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  SegmentedButton<_PersonViewMode>(
                    style: ButtonStyle(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: WidgetStateProperty.all(
                        const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                    segments: const [
                      ButtonSegment<_PersonViewMode>(
                        value: _PersonViewMode.gallery,
                        icon: Icon(Icons.grid_view_rounded, size: 15),
                        label: Text('Galerie'),
                      ),
                      ButtonSegment<_PersonViewMode>(
                        value: _PersonViewMode.byDay,
                        icon: Icon(Icons.calendar_today_rounded, size: 15),
                        label: Text('Par jour'),
                      ),
                    ],
                    selected: {_viewMode},
                    onSelectionChanged: (next) {
                      if (next.isNotEmpty) {
                        setState(() => _viewMode = next.first);
                      }
                    },
                  ),
                  const Spacer(),
                  if (_viewMode == _PersonViewMode.byDay && selectedPhotos.length >= 2)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF475569),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => setState(() => _newestFirst = !_newestFirst),
                      icon: Icon(
                        _newestFirst ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                        size: 15,
                      ),
                      label: Text(
                        _newestFirst ? 'Plus récents' : 'Plus anciens',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        // Body
        Expanded(
          child: selectedPhotos.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: selectedPerson.accentColor.withValues(alpha: 0.14),
                          child: Text(
                            selectedPerson.initials,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: selectedPerson.accentColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Aucune $mediaWord conservée pour ${selectedPerson.name}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Les $mediaWordPlural envoyées dans l\'album en cours ou via un dossier (et non rejetées/supprimées) apparaîtront ici.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                )
              : _viewMode == _PersonViewMode.gallery
                  ? KeyedSubtree(
                      key: ValueKey('person_gallery_${selectedPerson.id}'),
                      child: widget.galleryBuilder(context, selectedPhotos, selectedPerson),
                    )
                  : _buildByDayView(selectedPhotos, selectedPerson),
        ),
      ],
    );
  }

  Widget _buildByDayView(List<T> personPhotos, PersonContributor person) {
    final byDay = groupPhotosByDay<T>(
      personPhotos,
      getDayKey: widget.getDayKey,
      newestFirst: _newestFirst,
    );
    final dayEntries = byDay.entries.toList();
    final orderedFlat = dayEntries.expand((e) => e.value).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 900;
        final crossAxisCount = isWide
            ? (constraints.maxWidth / 200).clamp(3, 7).toInt()
            : (constraints.maxWidth / 120).clamp(3, 5).toInt();

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          itemCount: dayEntries.length,
          itemBuilder: (ctx, index) {
            final entry = dayEntries[index];
            final dayLabel = formatFrenchDayLabel(entry.key);
            final dayItems = entry.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8, left: 2, right: 2),
                    child: Row(
                      children: [
                        Container(
                          width: 4,
                          height: 16,
                          decoration: BoxDecoration(
                            color: person.accentColor,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            dayLabel,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF6EFE2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${dayItems.length}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      crossAxisSpacing: isWide ? 8 : 5,
                      mainAxisSpacing: isWide ? 8 : 5,
                      childAspectRatio: 1.0,
                    ),
                    itemCount: dayItems.length,
                    itemBuilder: (_, itemIdx) {
                      final item = dayItems[itemIdx];
                      final thumb = widget.getThumbnailUrl(item);
                      final isVid = widget.isVideo(item);
                      return InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => widget.onOpenPhoto(item, orderedFlat),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Container(color: const Color(0xFFF1E6D2)),
                              if (thumb != null)
                                Image.network(
                                  thumb,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const Center(
                                    child: Icon(Icons.broken_image_outlined, color: Color(0xFF94A3B8)),
                                  ),
                                )
                              else
                                const Center(
                                  child: Icon(Icons.photo_outlined, color: Color(0xFF94A3B8)),
                                ),
                              if (isVid)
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
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
