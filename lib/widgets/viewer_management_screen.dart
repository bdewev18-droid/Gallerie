import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/share_service.dart';

class ViewerManagementScreen extends StatefulWidget {
  final ShareState Function() getShareState;
  final String? currentUserEmail;
  final String? currentUserName;
  final String Function(String albumId) resolveAlbumTitle;
  final String Function(int photoId) resolvePhotoTitle;
  final Future<void> Function(AdminProfile admin) onSaveAdmin;
  final Future<void> Function(String email) onDeleteAdmin;
  final Future<void> Function(ViewerProfile viewer) onSaveViewer;
  final Future<void> Function(String email) onDeleteViewer;
  final Future<void> Function(ViewerGroup group) onSaveGroup;
  final Future<void> Function(String groupId) onDeleteGroup;
  final Future<void> Function(String shareId) onDeleteShare;

  const ViewerManagementScreen({
    super.key,
    required this.getShareState,
    this.currentUserEmail,
    this.currentUserName,
    required this.resolveAlbumTitle,
    required this.resolvePhotoTitle,
    required this.onSaveAdmin,
    required this.onDeleteAdmin,
    required this.onSaveViewer,
    required this.onDeleteViewer,
    required this.onSaveGroup,
    required this.onDeleteGroup,
    required this.onDeleteShare,
  });

  @override
  State<ViewerManagementScreen> createState() => _ViewerManagementScreenState();
}

class _ViewerManagementScreenState extends State<ViewerManagementScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  ShareState get _state => widget.getShareState();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _showViewerEditor({ViewerProfile? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final emailCtrl = TextEditingController(text: existing?.normalizedEmail ?? '');
    final selectedGroups = Set<String>.from(existing?.groupIds ?? const []);
    bool validated = existing?.validated ?? true;
    final groups = _state.groupsList;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFFFFFFFF),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFEBDDC6)),
          ),
          title: Text(
            existing == null ? 'Ajouter un profil Viewer' : 'Modifier le profil Viewer',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
          ),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Prénom / Nom',
                      hintText: 'Ex: Mamie, Lucas...',
                      filled: true,
                      fillColor: Color(0xFFF6EFE2),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: emailCtrl,
                    enabled: existing == null,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Adresse email Google',
                      hintText: 'exemple@gmail.com',
                      filled: true,
                      fillColor: Color(0xFFF6EFE2),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: const Color(0xFF10B981),
                    title: const Text('Compte validé (autorisé)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    subtitle: const Text('Décochez pour suspendre l\'accès sans supprimer le profil.', style: TextStyle(fontSize: 11)),
                    value: validated,
                    onChanged: (v) => setDialogState(() => validated = v),
                  ),
                  if (groups.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'GROUPES',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: groups.map((g) {
                        final sel = selectedGroups.contains(g.id);
                        return FilterChip(
                          label: Text(g.name, style: TextStyle(fontSize: 12, color: sel ? Colors.white : const Color(0xFF1E293B))),
                          selected: sel,
                          selectedColor: const Color(0xFF0EA5E9),
                          backgroundColor: const Color(0xFFF6EFE2),
                          checkmarkColor: Colors.white,
                          onSelected: (v) {
                            setDialogState(() {
                              if (v) {
                                selectedGroups.add(g.id);
                              } else {
                                selectedGroups.remove(g.id);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Annuler', style: TextStyle(color: Color(0xFF64748B))),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF97316)),
              onPressed: () async {
                final email = emailCtrl.text.trim().toLowerCase();
                if (email.isEmpty || !email.contains('@')) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(
                      backgroundColor: Color(0xFF1E293B),
                      content: Text('Veuillez entrer une adresse email valide.', style: TextStyle(color: Colors.white)),
                    ),
                  );
                  return;
                }
                final name = nameCtrl.text.trim().isNotEmpty ? nameCtrl.text.trim() : email.split('@').first;
                await widget.onSaveViewer(
                  ViewerProfile(
                    email: email,
                    name: name,
                    groupIds: selectedGroups.toList(),
                    validated: validated,
                  ),
                );
                if (dialogCtx.mounted) Navigator.of(dialogCtx).pop(true);
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    emailCtrl.dispose();
    if (saved == true && mounted) setState(() {});
  }

  Future<void> _showGroupEditor({ViewerGroup? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final viewers = _state.viewersList;
    final selectedMemberEmails = <String>{
      if (existing != null)
        ...viewers.where((v) => v.groupIds.contains(existing.id)).map((v) => v.normalizedEmail),
    };

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFFFFFFFF),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFEBDDC6)),
          ),
          title: Text(
            existing == null ? 'Créer un groupe' : 'Modifier le groupe',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
          ),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nom du groupe',
                      hintText: 'Ex: Famille, Amis, Collègues...',
                      filled: true,
                      fillColor: Color(0xFFF6EFE2),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (viewers.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    const Text(
                      'MEMBRES DU GROUPE',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 4),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 220),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: viewers.length,
                        itemBuilder: (_, idx) {
                          final v = viewers[idx];
                          final sel = selectedMemberEmails.contains(v.normalizedEmail);
                          return CheckboxListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            activeColor: const Color(0xFF0EA5E9),
                            value: sel,
                            title: Text(v.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                            subtitle: Text(v.normalizedEmail, style: const TextStyle(fontSize: 11)),
                            onChanged: (checked) {
                              setDialogState(() {
                                if (checked == true) {
                                  selectedMemberEmails.add(v.normalizedEmail);
                                } else {
                                  selectedMemberEmails.remove(v.normalizedEmail);
                                }
                              });
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Annuler', style: TextStyle(color: Color(0xFF64748B))),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0EA5E9)),
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final groupId = existing?.id ?? 'grp_${DateTime.now().millisecondsSinceEpoch}';
                await widget.onSaveGroup(ViewerGroup(id: groupId, name: name));
                // Mettre à jour l'appartenance des viewers modifiés
                for (final v in viewers) {
                  final had = v.groupIds.contains(groupId);
                  final wants = selectedMemberEmails.contains(v.normalizedEmail);
                  if (had != wants) {
                    final nextGroups = List<String>.from(v.groupIds);
                    if (wants) {
                      nextGroups.add(groupId);
                    } else {
                      nextGroups.remove(groupId);
                    }
                    await widget.onSaveViewer(v.copyWith(groupIds: nextGroups));
                  }
                }
                if (dialogCtx.mounted) Navigator.of(dialogCtx).pop(true);
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    if (saved == true && mounted) setState(() {});
  }

  Future<void> _showAddAdminDialog() async {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: const Color(0xFFFFFFFF),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFEBDDC6)),
        ),
        title: const Text(
          'Ajouter un Administrateur',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
        ),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Les administrateurs ont accès à toute la galerie et peuvent partager des albums et gérer les viewers.',
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Prénom (ex: Chloé, Émeline...)',
                  filled: true,
                  fillColor: Color(0xFFF6EFE2),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Adresse email Google',
                  hintText: 'prenom@gmail.com',
                  filled: true,
                  fillColor: Color(0xFFF6EFE2),
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Annuler', style: TextStyle(color: Color(0xFF64748B))),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF97316)),
            onPressed: () async {
              final email = emailCtrl.text.trim().toLowerCase();
              if (email.isEmpty || !email.contains('@')) return;
              // Si c'est le premier admin ajouté, s'assurer d'ajouter aussi l'utilisateur courant pour ne pas se bloquer !
              if (!_state.hasAdmins &&
                  widget.currentUserEmail != null &&
                  widget.currentUserEmail!.trim().toLowerCase() != email) {
                final meEmail = widget.currentUserEmail!.trim().toLowerCase();
                await widget.onSaveAdmin(
                  AdminProfile(
                    email: meEmail,
                    name: widget.currentUserName?.trim().isNotEmpty == true
                        ? widget.currentUserName!.trim()
                        : meEmail.split('@').first,
                  ),
                );
              }
              final name = nameCtrl.text.trim().isNotEmpty ? nameCtrl.text.trim() : email.split('@').first;
              await widget.onSaveAdmin(AdminProfile(email: email, name: name));
              if (dialogCtx.mounted) Navigator.of(dialogCtx).pop(true);
            },
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    emailCtrl.dispose();
    if (saved == true && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final viewers = _state.viewersList;
    final groups = _state.groupsList;
    final admins = _state.adminsList;
    final shares = _state.activeShares;

    return Scaffold(
      backgroundColor: const Color(0xFFFFFBF5),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFFFFF),
        surfaceTintColor: Colors.transparent,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Partages & Profils Viewer', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
            Text('Gérer les personnes autorisées, groupes et admins', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
          ],
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFFF97316),
          unselectedLabelColor: const Color(0xFF64748B),
          indicatorColor: const Color(0xFFF97316),
          tabs: [
            Tab(text: 'Viewers (${viewers.length})'),
            Tab(text: 'Groupes (${groups.length})'),
            Tab(text: 'Admins & Liens'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // TAB 1: VIEWERS
          _buildViewersTab(viewers),
          // TAB 2: GROUPES
          _buildGroupsTab(groups),
          // TAB 3: ADMINS & PARTAGES ACTIFS
          _buildAdminsAndSharesTab(admins, shares),
        ],
      ),
    );
  }

  Widget _buildViewersTab(List<ViewerProfile> viewers) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Chaque viewer ne voit que les albums et photos qui lui sont partagés.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF97316)),
                onPressed: () => _showViewerEditor(),
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                label: const Text('Ajouter'),
              ),
            ],
          ),
        ),
        Expanded(
          child: viewers.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Aucun viewer enregistré.\nAjoutez une adresse email Google pour autoriser un proche à voir vos albums partagés.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                  itemCount: viewers.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final v = viewers[idx];
                    final shareCount = _state.countSharesForViewer(v.normalizedEmail);
                    final groupNames = v.groupIds
                        .map((gid) => _state.groupsById[gid]?.name)
                        .whereType<String>()
                        .toList();
                    return Card(
                      color: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: v.validated ? const Color(0xFFEBDDC6) : const Color(0xFFFCA5A5),
                        ),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: v.validated
                              ? const Color(0xFF0EA5E9).withValues(alpha: 0.14)
                              : const Color(0xFFFEE2E2),
                          child: Text(
                            v.name.isNotEmpty ? v.name[0].toUpperCase() : '?',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: v.validated ? const Color(0xFF0284C7) : const Color(0xFFDC2626),
                            ),
                          ),
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                v.name,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF1E293B)),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: v.validated ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                v.validated ? 'Validé' : 'Suspendu',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: v.validated ? const Color(0xFF15803D) : const Color(0xFFDC2626),
                                ),
                              ),
                            ),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(v.normalizedEmail, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                Text(
                                  '$shareCount partage(s)',
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFFF97316)),
                                ),
                                for (final gn in groupNames)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE0F2FE),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(gn, style: const TextStyle(fontSize: 10.5, color: Color(0xFF0369A1))),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (val) async {
                            if (val == 'edit') {
                              await _showViewerEditor(existing: v);
                            } else if (val == 'toggle') {
                              await widget.onSaveViewer(v.copyWith(validated: !v.validated));
                              if (mounted) setState(() {});
                            } else if (val == 'delete') {
                              await widget.onDeleteViewer(v.normalizedEmail);
                              if (mounted) setState(() {});
                            }
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(value: 'edit', child: Text('Modifier / Groupes')),
                            PopupMenuItem(
                              value: 'toggle',
                              child: Text(v.validated ? 'Suspendre l\'accès' : 'Valider le compte'),
                            ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Supprimer', style: TextStyle(color: Color(0xFFEF4444))),
                            ),
                          ],
                        ),
                        onTap: () => _showViewerEditor(existing: v),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildGroupsTab(List<ViewerGroup> groups) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Créez des groupes (ex: Famille, Amis) pour partager un album à plusieurs personnes en 1 clic.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0EA5E9)),
                onPressed: () => _showGroupEditor(),
                icon: const Icon(Icons.group_add_rounded, size: 17),
                label: const Text('Nouveau'),
              ),
            ],
          ),
        ),
        Expanded(
          child: groups.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Aucun groupe créé pour l\'instant.\nExemples : Famille, Amis, Grands-parents...',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                  itemCount: groups.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final g = groups[idx];
                    final members = _state.viewersList.where((v) => v.groupIds.contains(g.id)).toList();
                    return Card(
                      color: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: Color(0xFFEBDDC6)),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFF0EA5E9).withValues(alpha: 0.14),
                          child: const Icon(Icons.groups_rounded, color: Color(0xFF0284C7)),
                        ),
                        title: Text(g.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        subtitle: Text(
                          members.isEmpty
                              ? 'Aucun membre'
                              : '${members.length} membre(s) : ${members.map((m) => m.name).join(', ')}',
                          style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Modifier',
                              icon: const Icon(Icons.edit_outlined, size: 18, color: Color(0xFF64748B)),
                              onPressed: () => _showGroupEditor(existing: g),
                            ),
                            IconButton(
                              tooltip: 'Supprimer',
                              icon: const Icon(Icons.delete_outline, size: 18, color: Color(0xFFEF4444)),
                              onPressed: () async {
                                await widget.onDeleteGroup(g.id);
                                if (mounted) setState(() {});
                              },
                            ),
                          ],
                        ),
                        onTap: () => _showGroupEditor(existing: g),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildAdminsAndSharesTab(List<AdminProfile> admins, List<ShareRecord> shares) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Section Admins
        Row(
          children: [
            const Expanded(
              child: Text(
                'ADMINISTRATEURS (ACCÈS COMPLET)',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: Color(0xFF64748B)),
              ),
            ),
            TextButton.icon(
              onPressed: _showAddAdminDialog,
              icon: const Icon(Icons.add_moderator_rounded, size: 16),
              label: const Text('Ajouter admin'),
            ),
          ],
        ),
        if (admins.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFDBA74)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '⚠️ Liste des admins non configurée',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF9A3412)),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Ajoutez vos 3 adresses email (toi, Chloé, Émeline) pour verrouiller l\'accès complet uniquement aux admins et bloquer les comptes inconnus.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF7C2D12)),
                ),
                if (widget.currentUserEmail != null && widget.currentUserEmail!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF97316)),
                    onPressed: () async {
                      final email = widget.currentUserEmail!.trim().toLowerCase();
                      await widget.onSaveAdmin(
                        AdminProfile(
                          email: email,
                          name: widget.currentUserName?.trim().isNotEmpty == true
                              ? widget.currentUserName!.trim()
                              : email.split('@').first,
                        ),
                      );
                      if (mounted) setState(() {});
                    },
                    icon: const Icon(Icons.verified_user_rounded, size: 16),
                    label: Text('M\'ajouter comme admin (${widget.currentUserEmail})'),
                  ),
                ],
              ],
            ),
          )
        else
          ...admins.map((a) {
            final isMe = widget.currentUserEmail?.trim().toLowerCase() == a.normalizedEmail;
            return Card(
              color: Colors.white,
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: Color(0xFFEBDDC6)),
              ),
              child: ListTile(
                dense: true,
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFFFEDD5),
                  child: Icon(Icons.shield_rounded, color: Color(0xFFF97316), size: 18),
                ),
                title: Text(
                  '${a.name}${isMe ? ' (Vous)' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                ),
                subtitle: Text(a.normalizedEmail, style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                trailing: admins.length > 1
                    ? IconButton(
                        tooltip: 'Retirer des admins',
                        icon: const Icon(Icons.remove_circle_outline, size: 18, color: Color(0xFFEF4444)),
                        onPressed: () async {
                          await widget.onDeleteAdmin(a.normalizedEmail);
                          if (mounted) setState(() {});
                        },
                      )
                    : null,
              ),
            );
          }),

        const SizedBox(height: 18),
        const Divider(color: Color(0xFFF1E6D2)),
        const SizedBox(height: 10),

        // Section Partages actifs
        Text(
          'PARTAGES ACTIFS (${shares.length})',
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: Color(0xFF64748B)),
        ),
        const SizedBox(height: 8),
        if (shares.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'Aucun album ou photo partagé pour le moment.\nCliquez sur le bouton Partager d\'un album ou d\'une photo pour créer un partage.',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          )
        else
          ...shares.map((s) {
            final isPhoto = s.targetType == ShareTargetType.photo;
            final title = isPhoto
                ? widget.resolvePhotoTitle(int.tryParse(s.targetId) ?? -1)
                : widget.resolveAlbumTitle(s.targetId);
            final shareUrl = isPhoto
                ? ShareService.buildPhotoShareUrl(int.tryParse(s.targetId) ?? 0)
                : ShareService.buildAlbumShareUrl(s.targetId);
            final groupNames = s.groupIds
                .map((gid) => _state.groupsById[gid]?.name)
                .whereType<String>()
                .toList();
            final recipientLabels = [
              ...groupNames.map((g) => '👥 $g'),
              ...s.viewerEmails.map((e) => _state.viewersByEmail[e]?.name ?? e),
            ];

            return Card(
              color: Colors.white,
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: Color(0xFFEBDDC6)),
              ),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: isPhoto ? const Color(0xFFE0F2FE) : const Color(0xFFFFEDD5),
                  child: Icon(
                    isPhoto ? Icons.photo_rounded : Icons.folder_shared_rounded,
                    color: isPhoto ? const Color(0xFF0284C7) : const Color(0xFFF97316),
                    size: 19,
                  ),
                ),
                title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                subtitle: Text(
                  recipientLabels.join(' · '),
                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Partager sur WhatsApp',
                      icon: const Icon(Icons.chat_rounded, size: 18, color: Color(0xFF25D366)),
                      onPressed: () {
                        final wa = ShareService.buildWhatsAppUrl(
                          shareUrl: shareUrl,
                          label: title,
                          isPhoto: isPhoto,
                        );
                        launchUrl(Uri.parse(wa), mode: LaunchMode.externalApplication);
                      },
                    ),
                    IconButton(
                      tooltip: 'Copier le lien',
                      icon: const Icon(Icons.link_rounded, size: 18, color: Color(0xFF0EA5E9)),
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: shareUrl));
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            backgroundColor: Color(0xFF1E293B),
                            content: Text('✔ Lien copié !', style: TextStyle(color: Colors.white)),
                          ),
                        );
                      },
                    ),
                    IconButton(
                      tooltip: 'Arrêter le partage',
                      icon: const Icon(Icons.delete_outline, size: 18, color: Color(0xFFEF4444)),
                      onPressed: () async {
                        await widget.onDeleteShare(s.id);
                        if (mounted) setState(() {});
                      },
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
