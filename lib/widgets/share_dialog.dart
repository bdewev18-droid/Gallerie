import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/share_service.dart';

class ShareDialog extends StatefulWidget {
  final ShareTargetType targetType;
  final String targetId;
  final String targetTitle;
  final String? previewImageUrl;
  final ShareState shareState;
  final String? currentUserName;
  final Future<void> Function(ShareRecord record) onSaveShare;
  final Future<void> Function(String shareId) onDeleteShare;
  final Future<void> Function(ViewerProfile viewer) onAddViewer;
  final Future<bool> Function()? onNotifyAdmins;

  const ShareDialog({
    super.key,
    required this.targetType,
    required this.targetId,
    required this.targetTitle,
    this.previewImageUrl,
    required this.shareState,
    this.currentUserName,
    required this.onSaveShare,
    required this.onDeleteShare,
    required this.onAddViewer,
    this.onNotifyAdmins,
  });

  @override
  State<ShareDialog> createState() => _ShareDialogState();
}

class _ShareDialogState extends State<ShareDialog> {
  late Set<String> _selectedEmails;
  late Set<String> _selectedGroupIds;
  late List<ViewerProfile> _viewers;
  late List<ViewerGroup> _groups;
  bool _isSaving = false;
  bool _isNotifyingAdmins = false;
  bool _adminsNotified = false;
  bool _copied = false;
  bool _showQuickAddViewer = false;
  final TextEditingController _quickEmailCtrl = TextEditingController();
  final TextEditingController _quickNameCtrl = TextEditingController();

  String get _shareId => ShareRecord.makeId(widget.targetType, widget.targetId);

  String get _shareUrl => widget.targetType == ShareTargetType.album
      ? ShareService.buildAlbumShareUrl(widget.targetId)
      : ShareService.buildPhotoShareUrl(int.tryParse(widget.targetId) ?? 0);

  @override
  void initState() {
    super.initState();
    final existing = widget.shareState.sharesById[_shareId];
    _selectedEmails = Set<String>.from(existing?.viewerEmails ?? const []);
    _selectedGroupIds = Set<String>.from(existing?.groupIds ?? const []);
    _viewers = List<ViewerProfile>.from(widget.shareState.viewersList);
    _groups = List<ViewerGroup>.from(widget.shareState.groupsList);
  }

  @override
  void dispose() {
    _quickEmailCtrl.dispose();
    _quickNameCtrl.dispose();
    super.dispose();
  }

  Future<bool> _persistSelection() async {
    if (_isSaving) return false;
    setState(() => _isSaving = true);
    try {
      final rec = ShareRecord(
        id: _shareId,
        targetType: widget.targetType,
        targetId: widget.targetId,
        viewerEmails: _selectedEmails.toList(),
        groupIds: _selectedGroupIds.toList(),
        sharedByName: widget.currentUserName,
        sharedAt: DateTime.now().toUtc().toIso8601String(),
      );
      if (!rec.hasRecipients) {
        await widget.onDeleteShare(_shareId);
      } else {
        await widget.onSaveShare(rec);
      }
      return true;
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _handleCopyLink() async {
    if (_selectedEmails.isEmpty && _selectedGroupIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFF1E293B),
          content: Text('Sélectionnez au moins un viewer ou un groupe avant de partager.', style: TextStyle(color: Colors.white)),
        ),
      );
      return;
    }
    await _persistSelection();
    await Clipboard.setData(ClipboardData(text: _shareUrl));
    if (!mounted) return;
    setState(() => _copied = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: Color(0xFF1E293B),
        content: Text('✔ Partage enregistré et lien copié !', style: TextStyle(color: Colors.white)),
      ),
    );
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Future<void> _handleWhatsApp() async {
    if (_selectedEmails.isEmpty && _selectedGroupIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFF1E293B),
          content: Text('Sélectionnez au moins un viewer ou un groupe avant de partager.', style: TextStyle(color: Colors.white)),
        ),
      );
      return;
    }
    await _persistSelection();
    final waUrl = ShareService.buildWhatsAppUrl(
      shareUrl: _shareUrl,
      label: widget.targetTitle,
      isPhoto: widget.targetType == ShareTargetType.photo,
    );
    final uri = Uri.parse(waUrl);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _handleNotifyAdmins() async {
    if (widget.onNotifyAdmins == null || _isNotifyingAdmins) return;
    setState(() => _isNotifyingAdmins = true);
    try {
      final ok = await widget.onNotifyAdmins!();
      if (!mounted) return;
      if (ok) {
        setState(() => _adminsNotified = true);
      }
    } finally {
      if (mounted) setState(() => _isNotifyingAdmins = false);
    }
  }

  Future<void> _handleQuickAddViewer() async {
    final email = _quickEmailCtrl.text.trim().toLowerCase();
    final name = _quickNameCtrl.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFF1E293B),
          content: Text('Veuillez entrer une adresse email valide.', style: TextStyle(color: Colors.white)),
        ),
      );
      return;
    }
    final viewer = ViewerProfile(
      email: email,
      name: name.isNotEmpty ? name : email.split('@').first,
      validated: true,
    );
    await widget.onAddViewer(viewer);
    if (!mounted) return;
    setState(() {
      _viewers.removeWhere((v) => v.normalizedEmail == email);
      _viewers.add(viewer);
      _viewers.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      _selectedEmails.add(email);
      _quickEmailCtrl.clear();
      _quickNameCtrl.clear();
      _showQuickAddViewer = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isPhoto = widget.targetType == ShareTargetType.photo;
    final hasSelection = _selectedEmails.isNotEmpty || _selectedGroupIds.isNotEmpty;
    final existing = widget.shareState.sharesById[_shareId];

    return AlertDialog(
      backgroundColor: const Color(0xFFFFFFFF),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFEBDDC6)),
      ),
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 16, 10),
      contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF97316).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isPhoto ? Icons.photo_rounded : Icons.folder_shared_rounded,
              color: const Color(0xFFF97316),
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isPhoto ? 'Partager cette photo' : 'Partager cet album',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                ),
                Text(
                  widget.targetTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 20, color: Color(0xFF64748B)),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.previewImageUrl != null && widget.previewImageUrl!.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    height: 110,
                    child: Image.network(
                      widget.previewImageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Section Partager aux administrateurs (Notification in-app)
              if (!isPhoto && widget.onNotifyAdmins != null) ...[
                Builder(
                  builder: (_) {
                    final adminNames = widget.shareState.adminsList
                        .map((a) => a.name.trim())
                        .where((n) => n.isNotEmpty)
                        .toList();
                    final labelNames = adminNames.isNotEmpty
                        ? adminNames.join(', ')
                        : 'Benjamin, Chloé, Émeline';
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _adminsNotified ? const Color(0xFFECFDF5) : const Color(0xFFFFF7ED),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _adminsNotified ? const Color(0xFF6EE7B7) : const Color(0xFFFDBA74),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                _adminsNotified
                                    ? Icons.check_circle_rounded
                                    : Icons.notifications_active_rounded,
                                size: 17,
                                color: _adminsNotified ? const Color(0xFF059669) : const Color(0xFFEA580C),
                              ),
                              const SizedBox(width: 6),
                              const Expanded(
                                child: Text(
                                  'PARTAGER AUX ADMINISTRATEURS',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.7,
                                    color: Color(0xFF9A3412),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Envoyer une notification dans l\'app à $labelNames pour indiquer que l\'album est disponible.',
                            style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                          ),
                          const SizedBox(height: 8),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: _adminsNotified
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFFF97316),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: (_isNotifyingAdmins || _adminsNotified) ? null : _handleNotifyAdmins,
                            icon: _isNotifyingAdmins
                                ? const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : Icon(
                                    _adminsNotified
                                        ? Icons.check_rounded
                                        : Icons.notifications_active_rounded,
                                    size: 17,
                                  ),
                            label: Text(
                              _adminsNotified
                                  ? 'Notification envoyée aux admins !'
                                  : 'Notifier les admins ($labelNames)',
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),
              ],

              // Section Groupes
              if (_groups.isNotEmpty) ...[
                const Text(
                  'PARTAGER À UN GROUPE',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _groups.map((g) {
                    final selected = _selectedGroupIds.contains(g.id);
                    final count = widget.shareState.countMembersInGroup(g.id);
                    return FilterChip(
                      avatar: Icon(
                        Icons.groups_rounded,
                        size: 16,
                        color: selected ? Colors.white : const Color(0xFF0EA5E9),
                      ),
                      label: Text(
                        '${g.name} ($count)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: selected ? Colors.white : const Color(0xFF1E293B),
                        ),
                      ),
                      selected: selected,
                      selectedColor: const Color(0xFF0EA5E9),
                      backgroundColor: const Color(0xFFF6EFE2),
                      checkmarkColor: Colors.white,
                      onSelected: (v) {
                        setState(() {
                          if (v) {
                            _selectedGroupIds.add(g.id);
                          } else {
                            _selectedGroupIds.remove(g.id);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
              ],

              // Section Personnes (Viewers)
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'PARTAGER À DES PERSONNES (VIEWERS)',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: Color(0xFF64748B)),
                    ),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: Icon(_showQuickAddViewer ? Icons.close : Icons.person_add_alt_1_rounded, size: 15),
                    label: Text(_showQuickAddViewer ? 'Annuler' : 'Ajouter', style: const TextStyle(fontSize: 12)),
                    onPressed: () => setState(() => _showQuickAddViewer = !_showQuickAddViewer),
                  ),
                ],
              ),
              if (_showQuickAddViewer) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6EFE2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFEBDDC6)),
                  ),
                  child: Column(
                    children: [
                      TextField(
                        controller: _quickNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Prénom / Nom',
                          isDense: true,
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _quickEmailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Adresse email Google',
                          hintText: 'exemple@gmail.com',
                          isDense: true,
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF97316)),
                          onPressed: _handleQuickAddViewer,
                          icon: const Icon(Icons.check, size: 16),
                          label: const Text('Valider et sélectionner'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 6),
              if (_viewers.isEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6EFE2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Aucun profil viewer enregistré. Cliquez sur "Ajouter" ci-dessus pour autoriser une adresse email.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 200),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _viewers.length,
                    itemBuilder: (_, idx) {
                      final v = _viewers[idx];
                      final selected = _selectedEmails.contains(v.normalizedEmail);
                      return CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        activeColor: const Color(0xFFF97316),
                        value: selected,
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                v.name,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                              ),
                            ),
                            if (!v.validated)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEE2E2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text('Suspendu', style: TextStyle(fontSize: 10, color: Color(0xFFDC2626))),
                              ),
                          ],
                        ),
                        subtitle: Text(v.normalizedEmail, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                        onChanged: (checked) {
                          setState(() {
                            if (checked == true) {
                              _selectedEmails.add(v.normalizedEmail);
                            } else {
                              _selectedEmails.remove(v.normalizedEmail);
                            }
                          });
                        },
                      );
                    },
                  ),
                ),

              const SizedBox(height: 14),
              const Divider(color: Color(0xFFF1E6D2)),
              const SizedBox(height: 10),

              // Boutons WhatsApp & Copier le lien
              const Text(
                'ENVOYER LE LIEN DE PARTAGE',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF25D366),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _isSaving ? null : _handleWhatsApp,
                      icon: const Icon(Icons.chat_rounded, size: 17),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('WhatsApp', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _copied ? const Color(0xFF10B981) : const Color(0xFF0EA5E9),
                        side: BorderSide(color: _copied ? const Color(0xFF10B981) : const Color(0xFF0EA5E9)),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _isSaving ? null : _handleCopyLink,
                      icon: Icon(_copied ? Icons.check_rounded : Icons.link_rounded, size: 17),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _copied ? 'Lien copié !' : 'Copier le lien',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Seules les personnes sélectionnées (connectées avec leur compte Google) pourront voir ${isPhoto ? 'cette photo' : 'cet album'}, liker et télécharger.',
                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (existing != null && existing.hasRecipients)
          TextButton(
            onPressed: _isSaving
                ? null
                : () async {
                    setState(() {
                      _selectedEmails.clear();
                      _selectedGroupIds.clear();
                    });
                    await widget.onDeleteShare(_shareId);
                    if (context.mounted) Navigator.of(context).pop();
                  },
            child: const Text('Arrêter le partage', style: TextStyle(color: Color(0xFFEF4444))),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Fermer', style: TextStyle(color: Color(0xFF64748B))),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF97316)),
          onPressed: _isSaving
              ? null
              : () async {
                  await _persistSelection();
                  if (context.mounted) Navigator.of(context).pop();
                },
          child: _isSaving
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Text(hasSelection ? 'Enregistrer' : 'Enregistrer (aucun)'),
        ),
      ],
    );
  }
}
