import 'dart:convert';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/cloud_sync_service.dart';
import '../services/trip_planner_service.dart';

class TripPlannerScreen extends StatefulWidget {
  final List<TripPlan> initialPlans;
  final TripSection initialSection;
  final String? currentUserName;
  final ValueChanged<List<TripPlan>>? onPlansChanged;

  const TripPlannerScreen({
    super.key,
    required this.initialPlans,
    this.initialSection = TripSection.yAller,
    this.currentUserName,
    this.onPlansChanged,
  });

  @override
  State<TripPlannerScreen> createState() => _TripPlannerScreenState();
}

class _TripPlannerScreenState extends State<TripPlannerScreen> {
  static const Color _kPaperBg = Color(0xFFFAF6EE);
  static const Color _kInkDark = Color(0xFF1E293B);
  static const Color _kInkMuted = Color(0xFF64748B);

  static const List<String> _kTripEmojis = [
    '✈️',
    '🇯🇵',
    '🇬🇷',
    '🇮🇹',
    '🇪🇸',
    '🇵🇹',
    '🇺🇸',
    '🇨🇦',
    '🇹🇭',
    '🇲🇦',
    '🇫🇷',
    '🏝️',
    '🏔️',
    '🚗',
    '🚂',
    '⛵',
  ];

  static const List<String> _kDayEmojis = [
    '🗺️',
    '🏛️',
    '🏖️',
    '🏔️',
    '🍜',
    '🛍️',
    '🚂',
    '✈️',
    '🌅',
    '🌿',
    '🎡',
    '🚤',
  ];

  static const List<int> _kAccentColors = [
    0xFF0D9488, // Teal
    0xFFEA580C, // Terracotta Orange
    0xFF0284C7, // Ocean Blue
    0xFF7C3AED, // Violet
    0xFFDB2777, // Coral Pink
    0xFF15803D, // Forest Green
  ];

  late List<TripPlan> _plans;
  String? _selectedTripId;
  late TripSection _activeSection;
  int _surPlaceSubTab = 0; // 0 = Planning par jour, 1 = Idées & Docs
  TripItemType? _typeFilter;
  String? _tagFilter;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _plans = List<TripPlan>.from(widget.initialPlans);
    if (_plans.isNotEmpty) {
      _selectedTripId = _plans.first.id;
    }
    _activeSection = widget.initialSection;
  }

  TripPlan? get _activePlan {
    if (_plans.isEmpty) return null;
    if (_selectedTripId != null) {
      for (final p in _plans) {
        if (p.id == _selectedTripId) return p;
      }
    }
    return _plans.first;
  }

  String _genId(String prefix) =>
      '${prefix}_${DateTime.now().millisecondsSinceEpoch}_${math.Random().nextInt(9999)}';

  Future<void> _persistPlans(List<TripPlan> next) async {
    final sorted = List<TripPlan>.from(next)
      ..sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
    setState(() {
      _plans = sorted;
      _saving = true;
    });
    widget.onPlansChanged?.call(sorted);
    await TripPlannerStorage.save(sorted, pushCloud: true);
    if (mounted) {
      setState(() => _saving = false);
    }
  }

  Future<void> _updateActivePlan(TripPlan Function(TripPlan current) transform) async {
    final current = _activePlan;
    if (current == null) return;
    final updated = transform(current).copyWith(
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    final next = _plans.map((p) => p.id == updated.id ? updated : p).toList();
    await _persistPlans(next);
  }

  Color _sectionColor(TripSection section) {
    switch (section) {
      case TripSection.yAller:
        return const Color(0xFF0284C7);
      case TripSection.surPlace:
        return const Color(0xFF0D9488);
      case TripSection.retour:
        return const Color(0xFFD97706);
    }
  }

  Color _sectionSoftBg(TripSection section) {
    switch (section) {
      case TripSection.yAller:
        return const Color(0xFFE0F2FE);
      case TripSection.surPlace:
        return const Color(0xFFCCFBF1);
      case TripSection.retour:
        return const Color(0xFFFEF3C7);
    }
  }

  Color _docKindColor(TripDocKind? kind) {
    switch (kind) {
      case TripDocKind.pdf:
        return const Color(0xFFDC2626);
      case TripDocKind.word:
      case TripDocKind.googleDocs:
        return const Color(0xFF2563EB);
      case TripDocKind.excel:
      case TripDocKind.googleSheets:
        return const Color(0xFF16A34A);
      case TripDocKind.googleSlides:
        return const Color(0xFFD97706);
      case TripDocKind.googleDrive:
        return const Color(0xFF0D9488);
      case TripDocKind.other:
      case null:
        return const Color(0xFF64748B);
    }
  }

  IconData _docKindIcon(TripDocKind? kind) {
    switch (kind) {
      case TripDocKind.pdf:
        return Icons.picture_as_pdf_rounded;
      case TripDocKind.word:
      case TripDocKind.googleDocs:
        return Icons.description_rounded;
      case TripDocKind.excel:
      case TripDocKind.googleSheets:
        return Icons.table_chart_rounded;
      case TripDocKind.googleSlides:
        return Icons.slideshow_rounded;
      case TripDocKind.googleDrive:
        return Icons.add_to_drive_rounded;
      case TripDocKind.other:
      case null:
        return Icons.insert_drive_file_rounded;
    }
  }

  Future<void> _openUrl(String? rawUrl) async {
    if (rawUrl == null || rawUrl.trim().isEmpty) return;
    final trimmed = rawUrl.trim();
    final normalized =
        (trimmed.startsWith('http://') || trimmed.startsWith('https://'))
            ? trimmed
            : 'https://$trimmed';
    final uri = Uri.tryParse(normalized);
    if (uri == null) return;
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Impossible d'ouvrir ce lien.")),
        );
      }
    }
  }

  // ---------------------------------------------------------------------------
  // TRIP CREATE / EDIT / DELETE
  // ---------------------------------------------------------------------------
  Future<void> _showTripEditor({TripPlan? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final destCtrl = TextEditingController(text: existing?.destination ?? '');
    String selectedEmoji = existing?.emoji ?? '✈️';
    int selectedColor = existing?.accentColorHex ?? _kAccentColors.first;
    DateTime? startDate = existing?.startDateIso != null
        ? DateTime.tryParse(existing!.startDateIso!)
        : null;
    DateTime? endDate = existing?.endDateIso != null
        ? DateTime.tryParse(existing!.endDateIso!)
        : null;

    String formatIso(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    String formatFr(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

    final saved = await showModalBottomSheet<TripPlan>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _kPaperBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  existing == null
                      ? '✈️ Nouveau carnet de voyage'
                      : '✏️ Modifier le voyage',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _kInkDark,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: titleCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Nom du voyage *',
                    hintText: 'Ex: Roadtrip Japon, Vacances en Crète...',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: destCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Destination / Étapes',
                    hintText: 'Ex: Tokyo · Kyoto · Osaka',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Tampon du carnet',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _kInkMuted,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _kTripEmojis.map((e) {
                    final active = e == selectedEmoji;
                    return InkWell(
                      onTap: () => setModalState(() => selectedEmoji = e),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: active
                              ? Color(selectedColor).withValues(alpha: 0.18)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: active
                                ? Color(selectedColor)
                                : const Color(0xFFE2E8F0),
                            width: active ? 2 : 1,
                          ),
                        ),
                        child: Text(e, style: const TextStyle(fontSize: 20)),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Couleur du carnet',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _kInkMuted,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: _kAccentColors.map((hex) {
                    final active = hex == selectedColor;
                    return Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: InkWell(
                        onTap: () => setModalState(() => selectedColor = hex),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: Color(hex),
                            shape: BoxShape.circle,
                            border: active
                                ? Border.all(color: _kInkDark, width: 2.5)
                                : null,
                          ),
                          child: active
                              ? const Icon(Icons.check,
                                  color: Colors.white, size: 16)
                              : null,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.flight_takeoff_rounded, size: 18),
                        label: Text(
                          startDate != null ? formatFr(startDate!) : 'Date départ',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: startDate ?? DateTime.now().add(const Duration(days: 30)),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setModalState(() {
                              startDate = picked;
                              if (endDate != null && endDate!.isBefore(picked)) {
                                endDate = picked;
                              }
                            });
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.flight_land_rounded, size: 18),
                        label: Text(
                          endDate != null ? formatFr(endDate!) : 'Date retour',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: endDate ??
                                (startDate?.add(const Duration(days: 7)) ??
                                    DateTime.now().add(const Duration(days: 37))),
                            firstDate: startDate ?? DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setModalState(() => endDate = picked);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Color(selectedColor),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.check_rounded),
                  label: Text(
                    existing == null ? 'Ouvrir ce carnet' : 'Enregistrer',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  onPressed: () {
                    final title = titleCtrl.text.trim();
                    if (title.isEmpty) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(
                          content: Text('Donne un nom à ton voyage !'),
                        ),
                      );
                      return;
                    }
                    final now = DateTime.now().millisecondsSinceEpoch;
                    final plan = existing != null
                        ? existing.copyWith(
                            title: title,
                            destination: destCtrl.text.trim(),
                            emoji: selectedEmoji,
                            accentColorHex: selectedColor,
                            startDateIso:
                                startDate != null ? formatIso(startDate!) : null,
                            clearStartDate: startDate == null,
                            endDateIso:
                                endDate != null ? formatIso(endDate!) : null,
                            clearEndDate: endDate == null,
                            updatedAtMs: now,
                          )
                        : TripPlan(
                            id: _genId('trip'),
                            title: title,
                            destination: destCtrl.text.trim(),
                            emoji: selectedEmoji,
                            accentColorHex: selectedColor,
                            startDateIso:
                                startDate != null ? formatIso(startDate!) : null,
                            endDateIso:
                                endDate != null ? formatIso(endDate!) : null,
                            createdAtMs: now,
                            updatedAtMs: now,
                          );
                    Navigator.pop(ctx, plan);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved == null) return;
    final exists = _plans.any((p) => p.id == saved.id);
    final next = exists
        ? _plans.map((p) => p.id == saved.id ? saved : p).toList()
        : [saved, ..._plans];
    _selectedTripId = saved.id;
    await _persistPlans(next);
  }

  Future<void> _deleteActiveTrip() async {
    final plan = _activePlan;
    if (plan == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer ce carnet ?'),
        content: Text(
          'Le carnet « ${plan.title} » et tout son planning seront supprimés.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final next = _plans.where((p) => p.id != plan.id).toList();
    _selectedTripId = next.isNotEmpty ? next.first.id : null;
    await _persistPlans(next);
  }

  // ---------------------------------------------------------------------------
  // ITEM EDITORS (NOTE / LINK / SCREENSHOT / DOCUMENT)
  // ---------------------------------------------------------------------------
  Future<void> _showNoteEditor({
    TripPrepItem? existing,
    TripSection? sectionOverride,
    String? preselectedDayId,
  }) async {
    final plan = _activePlan;
    if (plan == null) return;
    final section = existing?.section ?? sectionOverride ?? _activeSection;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final contentCtrl = TextEditingController(text: existing?.content ?? '');
    String selectedTag = existing?.categoryTag.isNotEmpty == true
        ? existing!.categoryTag
        : section.suggestedTags.first;
    String? selectedDayId = existing?.dayId ?? preselectedDayId;

    final result = await showModalBottomSheet<TripPrepItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _kPaperBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  existing == null ? '📝 Nouvelle note' : '📝 Modifier la note',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _kInkDark,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Nom de la note *',
                    hintText: 'Ex: Code parking aéroport, Idées resto...',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: contentCtrl,
                  minLines: 4,
                  maxLines: 9,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Contenu de la note',
                    hintText: 'Écris tes infos, horaires, mémos...',
                    alignLabelWithHint: true,
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _buildTagSelector(
                  section: section,
                  selectedTag: selectedTag,
                  onSelected: (t) => setModalState(() => selectedTag = t),
                ),
                if (section == TripSection.surPlace && plan.days.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _buildDayDropdown(
                    days: plan.days,
                    selectedDayId: selectedDayId,
                    onChanged: (d) => setModalState(() => selectedDayId = d),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _sectionColor(section),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.save_rounded),
                  label: const Text('Enregistrer la note',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  onPressed: () {
                    final title = titleCtrl.text.trim();
                    if (title.isEmpty) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(
                          content: Text('Donne un nom à ta note !'),
                        ),
                      );
                      return;
                    }
                    final now = DateTime.now().millisecondsSinceEpoch;
                    final item = existing != null
                        ? existing.copyWith(
                            title: title,
                            content: contentCtrl.text.trim(),
                            categoryTag: selectedTag,
                            dayId: selectedDayId,
                            clearDayId: selectedDayId == null,
                            updatedAtMs: now,
                          )
                        : TripPrepItem(
                            id: _genId('note'),
                            section: section,
                            type: TripItemType.note,
                            title: title,
                            content: contentCtrl.text.trim(),
                            categoryTag: selectedTag,
                            dayId: selectedDayId,
                            createdByName: widget.currentUserName,
                            createdAtMs: now,
                            updatedAtMs: now,
                          );
                    Navigator.pop(ctx, item);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (result == null) return;
    await _saveItem(result);
  }

  Future<void> _showLinkEditor({
    TripPrepItem? existing,
    TripSection? sectionOverride,
    String? preselectedDayId,
  }) async {
    final plan = _activePlan;
    if (plan == null) return;
    final section = existing?.section ?? sectionOverride ?? _activeSection;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final urlCtrl = TextEditingController(text: existing?.url ?? '');
    final noteCtrl = TextEditingController(text: existing?.content ?? '');
    String selectedTag = existing?.categoryTag.isNotEmpty == true
        ? existing!.categoryTag
        : section.suggestedTags.first;
    String? selectedDayId = existing?.dayId ?? preselectedDayId;

    final result = await showModalBottomSheet<TripPrepItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _kPaperBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  existing == null ? '🔗 Ajouter un lien' : '🔗 Modifier le lien',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _kInkDark,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Nom du site / lien *',
                    hintText: 'Ex: Parking Roissy, Billet SNCF, Blog Kyoto...',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: urlCtrl,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    labelText: 'Adresse URL *',
                    hintText: 'https://...',
                    prefixIcon: const Icon(Icons.link_rounded),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteCtrl,
                  minLines: 2,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Note / commentaire (optionnel)',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _buildTagSelector(
                  section: section,
                  selectedTag: selectedTag,
                  onSelected: (t) => setModalState(() => selectedTag = t),
                ),
                if (section == TripSection.surPlace && plan.days.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _buildDayDropdown(
                    days: plan.days,
                    selectedDayId: selectedDayId,
                    onChanged: (d) => setModalState(() => selectedDayId = d),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _sectionColor(section),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Enregistrer le lien',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  onPressed: () {
                    final title = titleCtrl.text.trim();
                    final url = urlCtrl.text.trim();
                    if (title.isEmpty || url.isEmpty) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(
                          content: Text('Renseigne le nom et l’adresse du lien !'),
                        ),
                      );
                      return;
                    }
                    final now = DateTime.now().millisecondsSinceEpoch;
                    final item = existing != null
                        ? existing.copyWith(
                            title: title,
                            url: url,
                            content: noteCtrl.text.trim(),
                            categoryTag: selectedTag,
                            dayId: selectedDayId,
                            clearDayId: selectedDayId == null,
                            updatedAtMs: now,
                          )
                        : TripPrepItem(
                            id: _genId('link'),
                            section: section,
                            type: TripItemType.link,
                            title: title,
                            url: url,
                            content: noteCtrl.text.trim(),
                            categoryTag: selectedTag,
                            dayId: selectedDayId,
                            createdByName: widget.currentUserName,
                            createdAtMs: now,
                            updatedAtMs: now,
                          );
                    Navigator.pop(ctx, item);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (result == null) return;
    await _saveItem(result);
  }

  Future<void> _showScreenshotAdder({
    TripSection? sectionOverride,
    String? preselectedDayId,
  }) async {
    final plan = _activePlan;
    if (plan == null) return;
    final section = sectionOverride ?? _activeSection;
    final titleCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String selectedTag = section.suggestedTags.first;
    String? selectedDayId = preselectedDayId;
    PlatformFile? pickedFile;
    bool uploading = false;
    String? errorMsg;

    final result = await showModalBottomSheet<TripPrepItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _kPaperBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  '📸 Ajouter une capture d’écran',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _kInkDark,
                  ),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: uploading
                      ? null
                      : () async {
                          final res = await FilePicker.platform.pickFiles(
                            type: FileType.image,
                            withData: true,
                          );
                          if (res != null && res.files.isNotEmpty) {
                            final f = res.files.first;
                            setModalState(() {
                              pickedFile = f;
                              errorMsg = null;
                              if (titleCtrl.text.trim().isEmpty) {
                                final cleanName = f.name
                                    .replaceAll(RegExp(r'\.[^.]+$'), '')
                                    .replaceAll('_', ' ');
                                titleCtrl.text = cleanName;
                              }
                            });
                          }
                        },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    height: 140,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: pickedFile != null
                            ? _sectionColor(section)
                            : const Color(0xFFCBD5E1),
                        width: pickedFile != null ? 2 : 1,
                      ),
                    ),
                    child: pickedFile?.bytes != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.memory(
                                  pickedFile!.bytes!,
                                  fit: BoxFit.cover,
                                ),
                                Positioned(
                                  right: 8,
                                  bottom: 8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.65),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: const Text(
                                      'Changer',
                                      style: TextStyle(
                                          color: Colors.white, fontSize: 11.5),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_photo_alternate_rounded,
                                  size: 38, color: _sectionColor(section)),
                              const SizedBox(height: 8),
                              const Text(
                                'Choisir une capture d’écran ou photo',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: _kInkDark,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'PNG, JPG, WebP (synchronisé sur Google Drive)',
                                style: TextStyle(fontSize: 11.5, color: _kInkMuted),
                              ),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Nom de la capture *',
                    hintText: 'Ex: QR code billet train, Plan du métro...',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  minLines: 2,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Légende / note (optionnel)',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _buildTagSelector(
                  section: section,
                  selectedTag: selectedTag,
                  onSelected: (t) => setModalState(() => selectedTag = t),
                ),
                if (section == TripSection.surPlace && plan.days.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _buildDayDropdown(
                    days: plan.days,
                    selectedDayId: selectedDayId,
                    onChanged: (d) => setModalState(() => selectedDayId = d),
                  ),
                ],
                if (errorMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorMsg!,
                    style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _sectionColor(section),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: uploading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.cloud_upload_rounded),
                  label: Text(
                    uploading ? 'Envoi en cours...' : 'Ajouter la capture',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  onPressed: uploading
                      ? null
                      : () async {
                          final f = pickedFile;
                          final title = titleCtrl.text.trim();
                          if (f == null) {
                            setModalState(() =>
                                errorMsg = 'Choisis d’abord une image ou capture.');
                            return;
                          }
                          if (title.isEmpty) {
                            setModalState(
                                () => errorMsg = 'Donne un nom à ta capture.');
                            return;
                          }
                          setModalState(() {
                            uploading = true;
                            errorMsg = null;
                          });

                          String? driveId;
                          String? localBase64;
                          final mime = TripDocKindX.mimeTypeForFilename(f.name);
                          try {
                            driveId = await CloudSyncService.uploadFileToGoogleDrive(
                              filename: '${DateTime.now().millisecondsSinceEpoch}_${f.name}',
                              filePath: kIsWeb ? null : f.path,
                              bytes: f.bytes,
                              mimeType: mime,
                              folderName: TripPlannerStorage.driveFolderName,
                            );
                          } catch (_) {
                            // Fallback local base64 si Drive non connecté et fichier compact
                            final bytes = f.bytes;
                            if (bytes != null && bytes.length <= 450 * 1024) {
                              localBase64 = base64Encode(bytes);
                            } else {
                              setModalState(() {
                                uploading = false;
                                errorMsg =
                                    'Connexion Google Drive requise pour envoyer cette capture (> 450 Ko).';
                              });
                              return;
                            }
                          }

                          final now = DateTime.now().millisecondsSinceEpoch;
                          final item = TripPrepItem(
                            id: _genId('shot'),
                            section: section,
                            type: TripItemType.screenshot,
                            title: title,
                            content: noteCtrl.text.trim(),
                            categoryTag: selectedTag,
                            driveId: driveId,
                            fileName: f.name,
                            localBase64: localBase64,
                            dayId: selectedDayId,
                            createdByName: widget.currentUserName,
                            createdAtMs: now,
                            updatedAtMs: now,
                          );
                          if (ctx.mounted) Navigator.pop(ctx, item);
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (result == null) return;
    await _saveItem(result);
    if (mounted && result.driveId == null && result.localBase64 != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Capture enregistrée en mode compact (connectez Google Drive pour la HD).'),
        ),
      );
    }
  }

  Future<void> _showDocumentAdder({
    TripSection? sectionOverride,
    String? preselectedDayId,
  }) async {
    final plan = _activePlan;
    if (plan == null) return;
    final section = sectionOverride ?? _activeSection;
    int mode = 0; // 0 = Importer fichier (Word/Excel/PDF), 1 = Lien Google (Docs/Sheets/Slides/Drive)
    final titleCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String selectedTag = section.suggestedTags.first;
    String? selectedDayId = preselectedDayId;
    PlatformFile? pickedFile;
    bool uploading = false;
    String? errorMsg;

    final result = await showModalBottomSheet<TripPrepItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _kPaperBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  '📎 Greffer un fichier (Word, Excel, Google, PDF)',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: _kInkDark,
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(
                      value: 0,
                      icon: Icon(Icons.upload_file_rounded, size: 17),
                      label: Text('Word / Excel / PDF', style: TextStyle(fontSize: 12)),
                    ),
                    ButtonSegment(
                      value: 1,
                      icon: Icon(Icons.add_to_drive_rounded, size: 17),
                      label: Text('Fichier Google', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                  selected: {mode},
                  onSelectionChanged: uploading
                      ? null
                      : (s) => setModalState(() {
                            mode = s.first;
                            errorMsg = null;
                          }),
                ),
                const SizedBox(height: 12),
                if (mode == 0)
                  InkWell(
                    onTap: uploading
                        ? null
                        : () async {
                            final res = await FilePicker.platform.pickFiles(
                              type: FileType.custom,
                              allowedExtensions: const [
                                'pdf',
                                'doc',
                                'docx',
                                'xls',
                                'xlsx',
                                'csv',
                                'ppt',
                                'pptx',
                                'odt',
                                'ods',
                                'txt',
                              ],
                              withData: kIsWeb,
                            );
                            if (res != null && res.files.isNotEmpty) {
                              final f = res.files.first;
                              setModalState(() {
                                pickedFile = f;
                                errorMsg = null;
                                if (titleCtrl.text.trim().isEmpty) {
                                  titleCtrl.text = f.name
                                      .replaceAll(RegExp(r'\.[^.]+$'), '')
                                      .replaceAll('_', ' ');
                                }
                              });
                            }
                          },
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: pickedFile != null
                              ? _sectionColor(section)
                              : const Color(0xFFCBD5E1),
                          width: pickedFile != null ? 2 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            pickedFile != null
                                ? _docKindIcon(TripDocKindX.detect(
                                    fileName: pickedFile!.name))
                                : Icons.file_present_rounded,
                            size: 32,
                            color: pickedFile != null
                                ? _docKindColor(TripDocKindX.detect(
                                    fileName: pickedFile!.name))
                                : _sectionColor(section),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  pickedFile?.name ??
                                      'Choisir un fichier PDF, Word ou Excel',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: _kInkDark,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  pickedFile != null
                                      ? '${((pickedFile!.size) / 1024).toStringAsFixed(0)} Ko · Prêt à envoyer sur Drive'
                                      : '.pdf, .docx, .xlsx, .csv, .pptx, .odt...',
                                  style: const TextStyle(
                                      fontSize: 11.5, color: _kInkMuted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  TextField(
                    controller: urlCtrl,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      labelText: 'Lien Google Docs / Sheets / Slides / Drive *',
                      hintText: 'https://docs.google.com/...',
                      prefixIcon: const Icon(Icons.add_to_drive_rounded),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Nom du document *',
                    hintText: 'Ex: Billets avion PDF, Budget Excel, Programme Docs...',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  minLines: 2,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Note (optionnel)',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _buildTagSelector(
                  section: section,
                  selectedTag: selectedTag,
                  onSelected: (t) => setModalState(() => selectedTag = t),
                ),
                if (section == TripSection.surPlace && plan.days.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _buildDayDropdown(
                    days: plan.days,
                    selectedDayId: selectedDayId,
                    onChanged: (d) => setModalState(() => selectedDayId = d),
                  ),
                ],
                if (errorMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorMsg!,
                    style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _sectionColor(section),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: uploading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.attach_file_rounded),
                  label: Text(
                    uploading ? 'Envoi sur Drive...' : 'Greffer le document',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  onPressed: uploading
                      ? null
                      : () async {
                          final title = titleCtrl.text.trim();
                          if (title.isEmpty) {
                            setModalState(
                                () => errorMsg = 'Donne un nom au document.');
                            return;
                          }
                          final now = DateTime.now().millisecondsSinceEpoch;

                          if (mode == 1) {
                            final url = urlCtrl.text.trim();
                            if (url.isEmpty) {
                              setModalState(() =>
                                  errorMsg = 'Colle le lien Google Docs/Sheets/Drive.');
                              return;
                            }
                            final kind = TripDocKindX.detect(url: url);
                            final item = TripPrepItem(
                              id: _genId('doc'),
                              section: section,
                              type: TripItemType.document,
                              title: title,
                              url: url,
                              content: noteCtrl.text.trim(),
                              categoryTag: selectedTag,
                              docKind: kind,
                              dayId: selectedDayId,
                              createdByName: widget.currentUserName,
                              createdAtMs: now,
                              updatedAtMs: now,
                            );
                            Navigator.pop(ctx, item);
                            return;
                          }

                          final f = pickedFile;
                          if (f == null) {
                            setModalState(
                                () => errorMsg = 'Choisis un fichier à importer.');
                            return;
                          }
                          setModalState(() {
                            uploading = true;
                            errorMsg = null;
                          });
                          try {
                            final mime = TripDocKindX.mimeTypeForFilename(f.name);
                            final driveId =
                                await CloudSyncService.uploadFileToGoogleDrive(
                              filename:
                                  '${DateTime.now().millisecondsSinceEpoch}_${f.name}',
                              filePath: kIsWeb ? null : f.path,
                              bytes: f.bytes,
                              mimeType: mime,
                              folderName: TripPlannerStorage.driveFolderName,
                            );
                            final kind = TripDocKindX.detect(fileName: f.name);
                            final item = TripPrepItem(
                              id: _genId('doc'),
                              section: section,
                              type: TripItemType.document,
                              title: title,
                              content: noteCtrl.text.trim(),
                              categoryTag: selectedTag,
                              driveId: driveId,
                              fileName: f.name,
                              docKind: kind,
                              dayId: selectedDayId,
                              createdByName: widget.currentUserName,
                              createdAtMs: now,
                              updatedAtMs: now,
                            );
                            if (ctx.mounted) Navigator.pop(ctx, item);
                          } catch (e) {
                            setModalState(() {
                              uploading = false;
                              errorMsg =
                                  'Échec de l’envoi sur Google Drive : $e';
                            });
                          }
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (result == null) return;
    await _saveItem(result);
  }

  Future<void> _saveItem(TripPrepItem item) async {
    await _updateActivePlan((plan) {
      final exists = plan.items.any((i) => i.id == item.id);
      final nextItems = exists
          ? plan.items.map((i) => i.id == item.id ? item : i).toList()
          : [item, ...plan.items];
      return plan.copyWith(items: nextItems);
    });
  }

  Future<void> _toggleItemDone(TripPrepItem item) async {
    await _saveItem(item.copyWith(
      isDone: !item.isDone,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    ));
  }

  Future<void> _deleteItem(TripPrepItem item) async {
    await _updateActivePlan((plan) {
      return plan.copyWith(
        items: plan.items.where((i) => i.id != item.id).toList(),
      );
    });
  }

  // ---------------------------------------------------------------------------
  // DAY PLANNING (SUR PLACE)
  // ---------------------------------------------------------------------------
  String _suggestDateForDayNumber(TripPlan plan, int dayNumber) {
    if (plan.startDateIso == null || plan.startDateIso!.isEmpty) return '';
    final start = DateTime.tryParse(plan.startDateIso!);
    if (start == null) return '';
    final target = start.add(Duration(days: dayNumber - 1));
    const weekdays = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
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
    return '${weekdays[target.weekday - 1]} ${target.day} ${months[target.month - 1]}';
  }

  Future<void> _showDayEditor({TripDayPlan? existing}) async {
    final plan = _activePlan;
    if (plan == null) return;
    final nextNum = existing?.dayNumber ?? (plan.days.length + 1);
    final themeCtrl = TextEditingController(text: existing?.theme ?? '');
    final dateCtrl = TextEditingController(
      text: existing?.dateLabel ?? _suggestDateForDayNumber(plan, nextNum),
    );
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    String selectedEmoji = existing?.emoji ?? _kDayEmojis[(nextNum - 1) % _kDayEmojis.length];

    final result = await showModalBottomSheet<TripDayPlan>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _kPaperBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  existing == null
                      ? '📅 Jour $nextNum · Grande thématique'
                      : '✏️ Modifier le Jour ${existing.dayNumber}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _kInkDark,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: themeCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Grande thématique de la journée *',
                    hintText: 'Ex: Visite des temples, Journée plage & bateau...',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: dateCtrl,
                  decoration: InputDecoration(
                    labelText: 'Date (optionnel)',
                    hintText: 'Ex: Sam 14 juil.',
                    prefixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Ambiance du jour',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _kInkMuted,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _kDayEmojis.map((e) {
                    final active = e == selectedEmoji;
                    return InkWell(
                      onTap: () => setModalState(() => selectedEmoji = e),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: active
                              ? const Color(0xFFCCFBF1)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: active
                                ? const Color(0xFF0D9488)
                                : const Color(0xFFE2E8F0),
                            width: active ? 2 : 1,
                          ),
                        ),
                        child: Text(e, style: const TextStyle(fontSize: 20)),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  minLines: 2,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Notes de la journée (optionnel)',
                    hintText: 'Logement du soir, trajet, trucs à ne pas oublier...',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.check_rounded),
                  label: Text(
                    existing == null ? 'Ajouter ce jour' : 'Enregistrer',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  onPressed: () {
                    final theme = themeCtrl.text.trim();
                    if (theme.isEmpty) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(
                          content: Text('Indique la grande thématique du jour !'),
                        ),
                      );
                      return;
                    }
                    final day = existing != null
                        ? existing.copyWith(
                            theme: theme,
                            dateLabel: dateCtrl.text.trim(),
                            emoji: selectedEmoji,
                            notes: notesCtrl.text.trim(),
                          )
                        : TripDayPlan(
                            id: _genId('day'),
                            dayNumber: nextNum,
                            dateLabel: dateCtrl.text.trim(),
                            theme: theme,
                            emoji: selectedEmoji,
                            notes: notesCtrl.text.trim(),
                          );
                    Navigator.pop(ctx, day);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (result == null) return;
    await _updateActivePlan((p) {
      final exists = p.days.any((d) => d.id == result.id);
      final nextDays = exists
          ? p.days.map((d) => d.id == result.id ? result : d).toList()
          : [...p.days, result];
      return p.copyWith(days: _renumberDays(nextDays));
    });
  }

  List<TripDayPlan> _renumberDays(List<TripDayPlan> days) {
    return [
      for (int i = 0; i < days.length; i++) days[i].copyWith(dayNumber: i + 1),
    ];
  }

  Future<void> _moveDay(int index, int delta) async {
    await _updateActivePlan((p) {
      final target = index + delta;
      if (target < 0 || target >= p.days.length) return p;
      final list = List<TripDayPlan>.from(p.days);
      final item = list.removeAt(index);
      list.insert(target, item);
      return p.copyWith(days: _renumberDays(list));
    });
  }

  Future<void> _deleteDay(TripDayPlan day) async {
    await _updateActivePlan((p) {
      final nextDays = _renumberDays(p.days.where((d) => d.id != day.id).toList());
      final nextItems = p.items
          .map((i) => i.dayId == day.id ? i.copyWith(clearDayId: true) : i)
          .toList();
      return p.copyWith(days: nextDays, items: nextItems);
    });
  }

  Future<void> _showAddActivityDialog(TripDayPlan day) async {
    final timeCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    final detailsCtrl = TextEditingController();

    final activity = await showDialog<TripDayActivity>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _kPaperBg,
        title: Text('Jour ${day.dayNumber} · Nouvelle étape'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: timeCtrl,
                decoration: const InputDecoration(
                  labelText: 'Moment / Heure (optionnel)',
                  hintText: 'Ex: 09:30, Matin, Soir...',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: titleCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Activité / Étape *',
                  hintText: 'Ex: Vol interne, Visite château, Resto...',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: detailsCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Détails (optionnel)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              final title = titleCtrl.text.trim();
              if (title.isEmpty) return;
              Navigator.pop(
                ctx,
                TripDayActivity(
                  id: _genId('act'),
                  timeLabel: timeCtrl.text.trim(),
                  title: title,
                  details: detailsCtrl.text.trim(),
                ),
              );
            },
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );

    if (activity == null) return;
    await _updateActivePlan((p) {
      final nextDays = p.days.map((d) {
        if (d.id != day.id) return d;
        return d.copyWith(activities: [...d.activities, activity]);
      }).toList();
      return p.copyWith(days: nextDays);
    });
  }

  Future<void> _toggleDayActivity(TripDayPlan day, TripDayActivity act) async {
    await _updateActivePlan((p) {
      final nextDays = p.days.map((d) {
        if (d.id != day.id) return d;
        return d.copyWith(
          activities: d.activities
              .map((a) => a.id == act.id ? a.copyWith(isDone: !a.isDone) : a)
              .toList(),
        );
      }).toList();
      return p.copyWith(days: nextDays);
    });
  }

  Future<void> _deleteDayActivity(TripDayPlan day, TripDayActivity act) async {
    await _updateActivePlan((p) {
      final nextDays = p.days.map((d) {
        if (d.id != day.id) return d;
        return d.copyWith(
          activities: d.activities.where((a) => a.id != act.id).toList(),
        );
      }).toList();
      return p.copyWith(days: nextDays);
    });
  }

  Future<void> _showQuickAttachToDaySheet(TripDayPlan day) async {
    final choice = await showModalBottomSheet<TripItemType>(
      context: context,
      backgroundColor: _kPaperBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Joindre au Jour ${day.dayNumber} · ${day.theme}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _kInkDark,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Text('📝', style: TextStyle(fontSize: 22)),
                title: const Text('Prendre une note'),
                onTap: () => Navigator.pop(ctx, TripItemType.note),
              ),
              ListTile(
                leading: const Text('🔗', style: TextStyle(fontSize: 22)),
                title: const Text('Ajouter un lien vers un site'),
                onTap: () => Navigator.pop(ctx, TripItemType.link),
              ),
              ListTile(
                leading: const Text('📸', style: TextStyle(fontSize: 22)),
                title: const Text('Ajouter une capture d’écran'),
                onTap: () => Navigator.pop(ctx, TripItemType.screenshot),
              ),
              ListTile(
                leading: const Text('📎', style: TextStyle(fontSize: 22)),
                title: const Text('Greffer un fichier (Word, Excel, Google, PDF)'),
                onTap: () => Navigator.pop(ctx, TripItemType.document),
              ),
            ],
          ),
        ),
      ),
    );
    if (choice == null) return;
    switch (choice) {
      case TripItemType.note:
        await _showNoteEditor(
          sectionOverride: TripSection.surPlace,
          preselectedDayId: day.id,
        );
        break;
      case TripItemType.link:
        await _showLinkEditor(
          sectionOverride: TripSection.surPlace,
          preselectedDayId: day.id,
        );
        break;
      case TripItemType.screenshot:
        await _showScreenshotAdder(
          sectionOverride: TripSection.surPlace,
          preselectedDayId: day.id,
        );
        break;
      case TripItemType.document:
        await _showDocumentAdder(
          sectionOverride: TripSection.surPlace,
          preselectedDayId: day.id,
        );
        break;
    }
  }

  // ---------------------------------------------------------------------------
  // ITEM PREVIEWERS (NOTE READER / SCREENSHOT LIGHTBOX)
  // ---------------------------------------------------------------------------
  void _openNoteReader(TripPrepItem item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _kPaperBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        minChildSize: 0.35,
        maxChildSize: 0.9,
        builder: (ctx, scrollCtrl) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: ListView(
            controller: scrollCtrl,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '📝 ${item.title}',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: _kInkDark,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Modifier',
                    icon: const Icon(Icons.edit_rounded),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _showNoteEditor(existing: item);
                    },
                  ),
                ],
              ),
              if (item.categoryTag.isNotEmpty) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _sectionSoftBg(item.section),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      item.categoryTag,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: _sectionColor(item.section),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE7DFD0)),
                ),
                child: SelectableText(
                  item.content.isEmpty
                      ? '(Note sans texte détaillé)'
                      : item.content,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.55,
                    color: _kInkDark,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openScreenshotViewer(TripPrepItem item) {
    Uint8List? memBytes;
    if (item.localBase64 != null && item.localBase64!.isNotEmpty) {
      try {
        memBytes = base64Decode(item.localBase64!);
      } catch (_) {}
    }

    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.7,
                maxScale: 5.0,
                child: item.fullImageUrl != null
                    ? Image.network(
                        item.fullImageUrl!,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.broken_image_rounded,
                          color: Colors.white54,
                          size: 64,
                        ),
                      )
                    : (memBytes != null
                        ? Image.memory(memBytes, fit: BoxFit.contain)
                        : const Icon(
                            Icons.image_not_supported_rounded,
                            color: Colors.white54,
                            size: 64,
                          )),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                      ),
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (item.openableUrl != null)
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black54,
                        ),
                        tooltip: 'Ouvrir dans Drive',
                        icon: const Icon(Icons.open_in_new_rounded,
                            color: Colors.white),
                        onPressed: () => _openUrl(item.openableUrl),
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

  // ---------------------------------------------------------------------------
  // REUSABLE FORM WIDGETS
  // ---------------------------------------------------------------------------
  Widget _buildTagSelector({
    required TripSection section,
    required String selectedTag,
    required ValueChanged<String> onSelected,
  }) {
    final accent = _sectionColor(section);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Étiquette',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: _kInkMuted,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: section.suggestedTags.map((tag) {
            final active = tag == selectedTag;
            return ChoiceChip(
              label: Text(tag, style: const TextStyle(fontSize: 12)),
              selected: active,
              selectedColor: accent.withValues(alpha: 0.18),
              labelStyle: TextStyle(
                color: active ? accent : _kInkDark,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
              side: BorderSide(
                color: active ? accent : const Color(0xFFE2E8F0),
              ),
              onSelected: (_) => onSelected(tag),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildDayDropdown({
    required List<TripDayPlan> days,
    required String? selectedDayId,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String?>(
      initialValue: days.any((d) => d.id == selectedDayId) ? selectedDayId : null,
      decoration: InputDecoration(
        labelText: 'Rattacher à un jour du planning (optionnel)',
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('Général · Sur place (non rattaché à un jour)'),
        ),
        ...days.map(
          (d) => DropdownMenuItem<String?>(
            value: d.id,
            child: Text(
              'Jour ${d.dayNumber} · ${d.emoji} ${d.theme}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
      onChanged: onChanged,
    );
  }

  // ---------------------------------------------------------------------------
  // MAIN BUILD
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final plan = _activePlan;
    final accent = plan != null
        ? Color(plan.accentColorHex)
        : const Color(0xFF0D9488);

    return Scaffold(
      backgroundColor: _kPaperBg,
      appBar: AppBar(
        backgroundColor: _kPaperBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Row(
          children: [
            const Text('🧭', style: TextStyle(fontSize: 20)),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Carnet de voyage',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: _kInkDark,
                ),
              ),
            ),
            if (_saving)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Nouveau voyage',
            icon: Icon(Icons.add_circle_outline_rounded, color: accent),
            onPressed: () => _showTripEditor(),
          ),
          if (plan != null)
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'edit') _showTripEditor(existing: plan);
                if (v == 'delete') _deleteActiveTrip();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'edit',
                  child: Row(
                    children: [
                      Icon(Icons.edit_rounded, size: 18),
                      SizedBox(width: 8),
                      Text('Modifier ce voyage'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline_rounded,
                          size: 18, color: Color(0xFFDC2626)),
                      SizedBox(width: 8),
                      Text('Supprimer ce voyage',
                          style: TextStyle(color: Color(0xFFDC2626))),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
      body: plan == null
          ? _buildEmptyState()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
              children: [
                if (_plans.length > 1) ...[
                  _buildTripSwitcher(),
                  const SizedBox(height: 10),
                ],
                _buildBoardingPassHeader(plan),
                const SizedBox(height: 16),
                _buildChapterTabs(plan),
                const SizedBox(height: 14),
                _buildQuickActionBar(plan),
                const SizedBox(height: 14),
                if (_activeSection == TripSection.surPlace)
                  _buildSurPlaceContent(plan)
                else
                  _buildSectionItemsList(plan, _activeSection),
              ],
            ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 440),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFE7DFD0), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0D9488), Color(0xFF38BDF8)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                alignment: Alignment.center,
                child: const Text('✈️', style: TextStyle(fontSize: 34)),
              ),
              const SizedBox(height: 16),
              const Text(
                'Prépare ton prochain voyage !',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: _kInkDark,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Un vrai carnet de voyage ludique pour tout rassembler en famille : notes nommées, liens utiles, captures d’écran, fichiers Word / Excel / Google / PDF et planning jour par jour.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: _kInkMuted,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: const [
                  _MiniPreviewPill(label: '✈️ Y aller'),
                  _MiniPreviewPill(label: '🗺️ Sur place + Planning'),
                  _MiniPreviewPill(label: '🏠 Retour'),
                ],
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0D9488),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(Icons.explore_rounded),
                label: const Text(
                  'Créer mon premier carnet',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                onPressed: () => _showTripEditor(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTripSwitcher() {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _plans.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, idx) {
          final p = _plans[idx];
          final active = p.id == _activePlan?.id;
          final c = Color(p.accentColorHex);
          return ChoiceChip(
            label: Text('${p.emoji} ${p.title}'),
            selected: active,
            selectedColor: c.withValues(alpha: 0.16),
            labelStyle: TextStyle(
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? c : _kInkDark,
              fontSize: 12.5,
            ),
            side: BorderSide(color: active ? c : const Color(0xFFE2E8F0)),
            onSelected: (_) => setState(() {
              _selectedTripId = p.id;
              _typeFilter = null;
              _tagFilter = null;
            }),
          );
        },
      ),
    );
  }

  Widget _buildBoardingPassHeader(TripPlan plan) {
    final accent = Color(plan.accentColorHex);
    final countdown = plan.countdownLabel();
    final dateRange = plan.formattedDateRange();

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            accent,
            Color.lerp(accent, const Color(0xFF0F172A), 0.25) ?? accent,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -14,
            top: -14,
            child: Icon(
              Icons.public_rounded,
              size: 112,
              color: Colors.white.withValues(alpha: 0.09),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.20),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(plan.emoji, style: const TextStyle(fontSize: 26)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            plan.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                            ),
                          ),
                          if (plan.destination.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              '📍 ${plan.destination}',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.90),
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                          if (dateRange != null) ...[
                            const SizedBox(height: 3),
                            Text(
                              '🗓️ $dateRange',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.86),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (countdown != null)
                      Transform.rotate(
                        angle: -0.08,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.20),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.75),
                              width: 1.5,
                            ),
                          ),
                          child: Text(
                            countdown,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 12.5,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                // Ligne perforée façon carte d'embarquement
                Row(
                  children: List.generate(
                    26,
                    (_) => Expanded(
                      child: Container(
                        height: 1.2,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        color: Colors.white.withValues(alpha: 0.28),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _HeaderStatChip(
                      text: '📝 ${plan.countByType(TripItemType.note)} notes',
                    ),
                    _HeaderStatChip(
                      text: '🔗 ${plan.countByType(TripItemType.link)} liens',
                    ),
                    _HeaderStatChip(
                      text:
                          '📸 ${plan.countByType(TripItemType.screenshot)} captures',
                    ),
                    _HeaderStatChip(
                      text: '📎 ${plan.countByType(TripItemType.document)} docs',
                    ),
                    _HeaderStatChip(
                      text: '📅 ${plan.days.length} jours',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChapterTabs(TripPlan plan) {
    return Row(
      children: TripSection.values.map((section) {
        final active = section == _activeSection;
        final color = _sectionColor(section);
        final count = section == TripSection.surPlace
            ? plan.itemsForSection(section).length + plan.days.length
            : plan.itemsForSection(section).length;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              right: section != TripSection.retour ? 8 : 0,
            ),
            child: InkWell(
              onTap: () => setState(() {
                _activeSection = section;
                _typeFilter = null;
                _tagFilter = null;
              }),
              borderRadius: BorderRadius.circular(16),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
                decoration: BoxDecoration(
                  color: active ? color : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: active ? color : const Color(0xFFE7DFD0),
                    width: active ? 1.5 : 1,
                  ),
                  boxShadow: active
                      ? [
                          BoxShadow(
                            color: color.withValues(alpha: 0.24),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: Column(
                  children: [
                    Text(section.emoji, style: const TextStyle(fontSize: 19)),
                    const SizedBox(height: 3),
                    Text(
                      section.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: active ? Colors.white : _kInkDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 1),
                      decoration: BoxDecoration(
                        color: active
                            ? Colors.white.withValues(alpha: 0.22)
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$count',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: active ? Colors.white : _kInkMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildQuickActionBar(TripPlan plan) {
    final color = _sectionColor(_activeSection);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE7DFD0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '${_activeSection.emoji} ${_activeSection.label}',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _activeSection.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: _kInkMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _QuickAddPill(
                emoji: '📝',
                label: 'Note',
                color: color,
                onTap: () => _showNoteEditor(),
              ),
              _QuickAddPill(
                emoji: '🔗',
                label: 'Lien site',
                color: color,
                onTap: () => _showLinkEditor(),
              ),
              _QuickAddPill(
                emoji: '📸',
                label: 'Capture',
                color: color,
                onTap: () => _showScreenshotAdder(),
              ),
              _QuickAddPill(
                emoji: '📎',
                label: 'Word / Excel / PDF / Google',
                color: color,
                onTap: () => _showDocumentAdder(),
              ),
              if (_activeSection == TripSection.surPlace)
                _QuickAddPill(
                  emoji: '📅',
                  label: '+ Jour planning',
                  color: const Color(0xFF0F766E),
                  filled: true,
                  onTap: () => _showDayEditor(),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // SUR PLACE : PLANNING PAR JOUR + IDÉES & DOCS
  // ---------------------------------------------------------------------------
  Widget _buildSurPlaceContent(TripPlan plan) {
    final surPlaceItems = plan.itemsForSection(TripSection.surPlace);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<int>(
          style: ButtonStyle(
            backgroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return const Color(0xFF0D9488);
              }
              return Colors.white;
            }),
            foregroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return Colors.white;
              }
              return _kInkDark;
            }),
          ),
          segments: [
            ButtonSegment(
              value: 0,
              label: Text('📅 Planning par jour (${plan.days.length})'),
            ),
            ButtonSegment(
              value: 1,
              label: Text('💡 Idées & Docs (${surPlaceItems.length})'),
            ),
          ],
          selected: {_surPlaceSubTab},
          onSelectionChanged: (s) => setState(() => _surPlaceSubTab = s.first),
        ),
        const SizedBox(height: 14),
        if (_surPlaceSubTab == 0)
          _buildDayPlanningTimeline(plan)
        else
          _buildSectionItemsList(plan, TripSection.surPlace),
      ],
    );
  }

  Widget _buildDayPlanningTimeline(TripPlan plan) {
    if (plan.days.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE7DFD0)),
        ),
        child: Column(
          children: [
            const Text('🗓️', style: TextStyle(fontSize: 36)),
            const SizedBox(height: 8),
            const Text(
              'Découpe ton séjour jour par jour !',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: _kInkDark,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Ajoute chaque journée avec sa grande thématique à faire, ses étapes et ses notes/billets rattachés.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: _kInkMuted, height: 1.4),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0D9488),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Créer le Jour 1'),
              onPressed: () => _showDayEditor(),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        for (int i = 0; i < plan.days.length; i++) ...[
          _buildDayCard(plan, plan.days[i], i),
          const SizedBox(height: 12),
        ],
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: const Color(0xFF0D9488),
            side: const BorderSide(color: Color(0xFF0D9488), width: 1.3),
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 18),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: const Icon(Icons.add_circle_outline_rounded),
          label: Text(
            'Ajouter le Jour ${plan.days.length + 1}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          onPressed: () => _showDayEditor(),
        ),
      ],
    );
  }

  Widget _buildDayCard(TripPlan plan, TripDayPlan day, int index) {
    final dayItems = plan.itemsForDay(day.id);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE7DFD0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Bandeau du jour
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
            decoration: const BoxDecoration(
              color: Color(0xFFF0FDFA),
              borderRadius: BorderRadius.vertical(top: Radius.circular(19)),
              border: Border(
                bottom: BorderSide(color: Color(0xFFCCFBF1)),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D9488),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'JOUR ${day.dayNumber}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 11.5,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(day.emoji, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        day.theme,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: _kInkDark,
                        ),
                      ),
                      if (day.dateLabel.isNotEmpty)
                        Text(
                          day.dateLabel,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0F766E),
                          ),
                        ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  iconSize: 20,
                  onSelected: (v) {
                    if (v == 'edit') _showDayEditor(existing: day);
                    if (v == 'up') _moveDay(index, -1);
                    if (v == 'down') _moveDay(index, 1);
                    if (v == 'delete') _deleteDay(day);
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Text('✏️ Modifier le jour'),
                    ),
                    if (index > 0)
                      const PopupMenuItem(
                        value: 'up',
                        child: Text('⬆️ Monter'),
                      ),
                    if (index < plan.days.length - 1)
                      const PopupMenuItem(
                        value: 'down',
                        child: Text('⬇️ Descendre'),
                      ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        '🗑️ Supprimer',
                        style: TextStyle(color: Color(0xFFDC2626)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (day.notes.isNotEmpty) ...[
                  Text(
                    day.notes,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: _kInkMuted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                if (day.activities.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Aucune étape encore — ajoute les visites, vols internes ou restos de la journée !',
                      style: TextStyle(
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                        color: _kInkMuted,
                      ),
                    ),
                  )
                else
                  ...day.activities.map(
                    (act) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            onTap: () => _toggleDayActivity(day, act),
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.only(top: 1, right: 8),
                              child: Icon(
                                act.isDone
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                size: 20,
                                color: act.isDone
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFF94A3B8),
                              ),
                            ),
                          ),
                          if (act.timeLabel.isNotEmpty) ...[
                            Container(
                              margin: const EdgeInsets.only(right: 8, top: 1),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                act.timeLabel,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: _kInkDark,
                                ),
                              ),
                            ),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  act.title,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: act.isDone ? _kInkMuted : _kInkDark,
                                    decoration: act.isDone
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                                ),
                                if (act.details.isNotEmpty)
                                  Text(
                                    act.details,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: _kInkMuted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            iconSize: 16,
                            color: const Color(0xFF94A3B8),
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => _deleteDayActivity(day, act),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Éléments rattachés au jour (notes, liens, captures, fichiers)
                if (dayItems.isNotEmpty) ...[
                  const Divider(height: 16),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: dayItems.map((item) {
                      return ActionChip(
                        avatar: Text(item.type.emoji,
                            style: const TextStyle(fontSize: 13)),
                        label: Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        backgroundColor: const Color(0xFFF8FAFC),
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                        onPressed: () => _handleItemTap(item),
                      );
                    }).toList(),
                  ),
                ],

                const SizedBox(height: 10),
                Row(
                  children: [
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF0D9488),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      icon: const Icon(Icons.add_task_rounded, size: 17),
                      label: const Text('+ Étape',
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w700)),
                      onPressed: () => _showAddActivityDialog(day),
                    ),
                    const SizedBox(width: 6),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF0284C7),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      icon: const Icon(Icons.attach_file_rounded, size: 17),
                      label: const Text('+ Joindre',
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w700)),
                      onPressed: () => _showQuickAttachToDaySheet(day),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // SECTION ITEMS LIST (Y ALLER / SUR PLACE IDÉES / RETOUR)
  // ---------------------------------------------------------------------------
  Widget _buildSectionItemsList(TripPlan plan, TripSection section) {
    final allItems = plan.itemsForSection(section);
    final filtered = allItems.where((item) {
      if (_typeFilter != null && item.type != _typeFilter) return false;
      if (_tagFilter != null && item.categoryTag != _tagFilter) return false;
      return true;
    }).toList();

    final usedTags = allItems
        .map((i) => i.categoryTag)
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (allItems.isNotEmpty) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterChip(
                  label: Text('Tout (${allItems.length})'),
                  selected: _typeFilter == null && _tagFilter == null,
                  onSelected: (_) => setState(() {
                    _typeFilter = null;
                    _tagFilter = null;
                  }),
                ),
                const SizedBox(width: 6),
                ...TripItemType.values.map((t) {
                  final count = allItems.where((i) => i.type == t).length;
                  if (count == 0) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text('${t.emoji} ${t.label} ($count)'),
                      selected: _typeFilter == t,
                      onSelected: (_) => setState(() {
                        _typeFilter = _typeFilter == t ? null : t;
                      }),
                    ),
                  );
                }),
                ...usedTags.map((tag) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FilterChip(
                        label: Text(tag),
                        selected: _tagFilter == tag,
                        onSelected: (_) => setState(() {
                          _tagFilter = _tagFilter == tag ? null : tag;
                        }),
                      ),
                    )),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE7DFD0)),
            ),
            child: Column(
              children: [
                Text(section.emoji, style: const TextStyle(fontSize: 34)),
                const SizedBox(height: 8),
                Text(
                  allItems.isEmpty
                      ? 'Rien encore dans « ${section.label} »'
                      : 'Aucun élément pour ce filtre',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: _kInkDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  section.subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12.5, color: _kInkMuted),
                ),
              ],
            ),
          )
        else
          ...filtered.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _buildItemCard(plan, item),
              )),
      ],
    );
  }

  void _handleItemTap(TripPrepItem item) {
    switch (item.type) {
      case TripItemType.note:
        _openNoteReader(item);
        break;
      case TripItemType.link:
      case TripItemType.document:
        _openUrl(item.openableUrl);
        break;
      case TripItemType.screenshot:
        _openScreenshotViewer(item);
        break;
    }
  }

  Widget _buildItemCard(TripPlan plan, TripPrepItem item) {
    final sectionColor = _sectionColor(item.section);
    String? dayBadge;
    if (item.dayId != null) {
      for (final d in plan.days) {
        if (d.id == item.dayId) {
          dayBadge = 'Jour ${d.dayNumber}';
          break;
        }
      }
    }

    Uint8List? memThumb;
    if (item.type == TripItemType.screenshot &&
        item.previewImageUrl == null &&
        item.localBase64 != null) {
      try {
        memThumb = base64Decode(item.localBase64!);
      } catch (_) {}
    }

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      elevation: 0,
      child: InkWell(
        onTap: () => _handleItemTap(item),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: item.isDone
                  ? const Color(0xFFBBF7D0)
                  : const Color(0xFFE7DFD0),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Icône ou miniature selon le type
                  if (item.type == TripItemType.document)
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color:
                            _docKindColor(item.docKind).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        _docKindIcon(item.docKind),
                        color: _docKindColor(item.docKind),
                        size: 24,
                      ),
                    )
                  else
                    Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _sectionSoftBg(item.section),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        item.type.emoji,
                        style: const TextStyle(fontSize: 21),
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: item.isDone ? _kInkMuted : _kInkDark,
                            decoration:
                                item.isDone ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (item.categoryTag.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: _sectionSoftBg(item.section),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  item.categoryTag,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: sectionColor,
                                  ),
                                ),
                              ),
                            if (item.type == TripItemType.document &&
                                item.docKind != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: _docKindColor(item.docKind)
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  item.docKind!.shortLabel,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: _docKindColor(item.docKind),
                                  ),
                                ),
                              ),
                            if (dayBadge != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFCCFBF1),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '📅 $dayBadge',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF0F766E),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: item.isDone ? 'Marquer à faire' : 'Marquer prêt / fait',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      item.isDone
                          ? Icons.check_circle_rounded
                          : Icons.check_circle_outline_rounded,
                      color: item.isDone
                          ? const Color(0xFF10B981)
                          : const Color(0xFFCBD5E1),
                    ),
                    onPressed: () => _toggleItemDone(item),
                  ),
                  PopupMenuButton<String>(
                    iconSize: 19,
                    onSelected: (v) {
                      if (v == 'edit') {
                        if (item.type == TripItemType.note) {
                          _showNoteEditor(existing: item);
                        } else if (item.type == TripItemType.link) {
                          _showLinkEditor(existing: item);
                        }
                      } else if (v == 'open') {
                        _openUrl(item.openableUrl);
                      } else if (v == 'delete') {
                        _deleteItem(item);
                      }
                    },
                    itemBuilder: (_) => [
                      if (item.type == TripItemType.note ||
                          item.type == TripItemType.link)
                        const PopupMenuItem(
                          value: 'edit',
                          child: Text('✏️ Modifier'),
                        ),
                      if (item.openableUrl != null)
                        const PopupMenuItem(
                          value: 'open',
                          child: Text('🌐 Ouvrir'),
                        ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          '🗑️ Supprimer',
                          style: TextStyle(color: Color(0xFFDC2626)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (item.type == TripItemType.screenshot &&
                  (item.previewImageUrl != null || memThumb != null)) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    height: 155,
                    width: double.infinity,
                    child: item.previewImageUrl != null
                        ? Image.network(
                            item.previewImageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              color: const Color(0xFFF1F5F9),
                              alignment: Alignment.center,
                              child: const Icon(Icons.image_outlined,
                                  color: _kInkMuted),
                            ),
                          )
                        : Image.memory(memThumb!, fit: BoxFit.cover),
                  ),
                ),
              ],
              if (item.content.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  item.content,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: Color(0xFF475569),
                  ),
                ),
              ],
              if (item.type == TripItemType.link &&
                  item.url != null &&
                  item.url!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.open_in_new_rounded,
                        size: 13, color: Color(0xFF0284C7)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        item.url!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF0284C7),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (item.type == TripItemType.document &&
                  item.fileName != null &&
                  item.fileName!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  item.fileName!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: _kInkMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderStatChip extends StatelessWidget {
  final String text;

  const _HeaderStatChip({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _QuickAddPill extends StatelessWidget {
  final String emoji;
  final String label;
  final Color color;
  final bool filled;
  final VoidCallback onTap;

  const _QuickAddPill({
    required this.emoji,
    required this.label,
    required this.color,
    this.filled = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: filled ? color : color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: filled ? color : color.withValues(alpha: 0.28),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 13)),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: filled ? Colors.white : color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniPreviewPill extends StatelessWidget {
  final String label;

  const _MiniPreviewPill({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF6EE),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE7DFD0)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Color(0xFF334155),
        ),
      ),
    );
  }
}
