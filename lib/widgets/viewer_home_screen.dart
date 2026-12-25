import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/cloud_sync_service.dart';
import '../services/share_service.dart';

class ViewerSharedCardItem {
  final ShareTargetType type;
  final String targetId;
  final String title;
  final String subtitle;
  final String? thumbnailUrl;
  final String? sharedByName;
  final bool isVideo;

  const ViewerSharedCardItem({
    required this.type,
    required this.targetId,
    required this.title,
    required this.subtitle,
    this.thumbnailUrl,
    this.sharedByName,
    this.isVideo = false,
  });
}

class ViewerHomeScreen extends StatelessWidget {
  final AuthUserSession auth;
  final ViewerProfile? viewerProfile;
  final List<ViewerSharedCardItem> items;
  final bool isSyncing;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onSignOut;
  final void Function(ViewerSharedCardItem item) onOpenItem;

  const ViewerHomeScreen({
    super.key,
    required this.auth,
    this.viewerProfile,
    required this.items,
    required this.isSyncing,
    required this.onRefresh,
    required this.onSignOut,
    required this.onOpenItem,
  });

  @override
  Widget build(BuildContext context) {
    final displayName = viewerProfile?.name.isNotEmpty == true ? viewerProfile!.name : auth.shortLabel;

    return Scaffold(
      backgroundColor: const Color(0xFFFFFBF5),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFFFFF),
        surfaceTintColor: Colors.transparent,
        toolbarHeight: 66,
        shape: const Border(bottom: BorderSide(color: Color(0xFFF1E6D2))),
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFF97316), Color(0xFFFBBF24)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.photo_library_rounded, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Partagés avec vous',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF1E293B)),
                  ),
                  Text(
                    'Bonjour $displayName · ${items.length} élément(s)',
                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            icon: isSyncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0EA5E9)),
                  )
                : const Icon(Icons.refresh_rounded, color: Color(0xFF0EA5E9)),
            onPressed: isSyncing ? null : onRefresh,
          ),
          IconButton(
            tooltip: 'Déconnexion (${auth.email ?? ''})',
            icon: const Icon(Icons.logout_rounded, color: Color(0xFFEF4444)),
            onPressed: onSignOut,
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7ED),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFFED7AA)),
                      ),
                      child: const Icon(Icons.folder_shared_outlined, size: 44, color: Color(0xFFF97316)),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Aucun album partagé pour le moment',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Connecté avec ${auth.email ?? ''}.\nDès qu\'un album ou une photo sera partagé avec vous, il apparaîtra ici.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 18),
                    OutlinedButton.icon(
                      onPressed: isSyncing ? null : onRefresh,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Actualiser'),
                    ),
                  ],
                ),
              ),
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final crossAxisCount = width >= 1100
                    ? 4
                    : (width >= 760 ? 3 : (width >= 460 ? 2 : 1));
                return RefreshIndicator(
                  onRefresh: onRefresh,
                  child: GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                      childAspectRatio: 1.02,
                    ),
                    itemCount: items.length,
                    itemBuilder: (_, idx) {
                      final item = items[idx];
                      final isPhoto = item.type == ShareTargetType.photo;
                      return Material(
                        color: Colors.white,
                        elevation: 2,
                        shadowColor: Colors.black.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(18),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => onOpenItem(item),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    if (item.thumbnailUrl != null && item.thumbnailUrl!.isNotEmpty)
                                      Image.network(
                                        item.thumbnailUrl!,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Container(
                                          color: const Color(0xFFF6EFE2),
                                          child: Icon(
                                            isPhoto ? Icons.photo_rounded : Icons.folder_rounded,
                                            size: 40,
                                            color: const Color(0xFFD97706),
                                          ),
                                        ),
                                      )
                                    else
                                      Container(
                                        color: const Color(0xFFF6EFE2),
                                        child: Icon(
                                          isPhoto ? Icons.photo_rounded : Icons.folder_rounded,
                                          size: 44,
                                          color: const Color(0xFFD97706),
                                        ),
                                      ),
                                    Positioned(
                                      top: 10,
                                      left: 10,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: isPhoto
                                              ? const Color(0xFF0EA5E9).withValues(alpha: 0.92)
                                              : const Color(0xFFF97316).withValues(alpha: 0.92),
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              isPhoto
                                                  ? (item.isVideo ? Icons.videocam_rounded : Icons.photo_rounded)
                                                  : Icons.folder_rounded,
                                              size: 13,
                                              color: Colors.white,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              isPhoto ? (item.isVideo ? 'Vidéo' : 'Photo') : 'Album',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF1E293B),
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      item.sharedByName != null && item.sharedByName!.isNotEmpty
                                          ? '${item.subtitle} · Par ${item.sharedByName}'
                                          : item.subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
    );
  }
}

class MaskedEmailTextEditingController extends TextEditingController {
  bool maskEnabled;

  MaskedEmailTextEditingController({
    super.text,
    this.maskEnabled = true,
  });

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final displayText = maskEnabled ? CloudSyncService.maskEmail80(text) : text;
    return TextSpan(style: style, text: displayText);
  }
}

class AccessGateScreen extends StatefulWidget {
  final AuthUserSession auth;
  final bool hasPendingShare;
  final bool isSyncing;
  final Future<void> Function() onSignIn;
  final Future<String?> Function(String email)? onAlternativeSignIn;
  final Future<void> Function() onSignOut;
  final Future<void> Function() onRefresh;

  const AccessGateScreen({
    super.key,
    required this.auth,
    required this.hasPendingShare,
    required this.isSyncing,
    required this.onSignIn,
    this.onAlternativeSignIn,
    required this.onSignOut,
    required this.onRefresh,
  });

  @override
  State<AccessGateScreen> createState() => _AccessGateScreenState();
}

class _AccessGateScreenState extends State<AccessGateScreen> {
  bool _showAlternativeForm = false;
  bool _isSubmittingAlternative = false;
  String? _alternativeError;
  late final MaskedEmailTextEditingController _emailCtrl;

  @override
  void initState() {
    super.initState();
    _emailCtrl = MaskedEmailTextEditingController(maskEnabled: true);
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitAlternativeLogin() async {
    if (widget.onAlternativeSignIn == null || _isSubmittingAlternative) return;
    final raw = _emailCtrl.text.trim();
    if (raw.isEmpty || !raw.contains('@')) {
      setState(() => _alternativeError = 'Veuillez saisir votre adresse email complète.');
      return;
    }
    setState(() {
      _isSubmittingAlternative = true;
      _alternativeError = null;
    });
    try {
      final err = await widget.onAlternativeSignIn!(raw);
      if (!mounted) return;
      if (err != null) {
        setState(() => _alternativeError = err);
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmittingAlternative = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = widget.auth;
    final isSignedIn = auth.isSignedIn;

    return Scaffold(
      backgroundColor: const Color(0xFFFFFBF5),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFFEBDDC6)),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFF97316).withValues(alpha: 0.1),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFF97316), Color(0xFFFBBF24)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Icon(
                        isSignedIn ? Icons.lock_clock_rounded : Icons.lock_outline_rounded,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      isSignedIn
                          ? 'Accès en attente de validation'
                          : (widget.hasPendingShare ? 'Album / Photo partagé(e)' : 'Galerie privée Dewevre Familly'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Color(0xFF1E293B)),
                    ),
                    const SizedBox(height: 8),
                    if (!isSignedIn) ...[
                      Text(
                        widget.hasPendingShare
                            ? 'Connectez-vous pour voir ce partage, aimer et télécharger les photos.'
                            : 'Connectez-vous pour accéder à la galerie ou aux albums partagés avec vous.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.4),
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFF97316),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: auth.status == AuthStatus.signingIn ? null : widget.onSignIn,
                          icon: auth.status == AuthStatus.signingIn
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.login_rounded, size: 20),
                          label: const Text(
                            'Se connecter avec Google',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                      if (widget.onAlternativeSignIn != null) ...[
                        const SizedBox(height: 16),
                        const Row(
                          children: [
                            Expanded(child: Divider(color: Color(0xFFEBDDC6))),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 10),
                              child: Text(
                                'ou sans compte Google',
                                style: TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8), fontWeight: FontWeight.w600),
                              ),
                            ),
                            Expanded(child: Divider(color: Color(0xFFEBDDC6))),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if (!_showAlternativeForm)
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF7C3AED),
                                backgroundColor: const Color(0xFFF5F3FF),
                                side: const BorderSide(color: Color(0xFFDDD6FE)),
                                padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: () => setState(() {
                                _showAlternativeForm = true;
                                _alternativeError = null;
                              }),
                              icon: const Icon(Icons.mail_lock_outlined, size: 19),
                              label: const Text(
                                'Connexion Véronique & Berthin',
                                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                              ),
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFAF7FF),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFDDD6FE)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.mail_lock_rounded, size: 18, color: Color(0xFF7C3AED)),
                                    const SizedBox(width: 8),
                                    const Expanded(
                                      child: Text(
                                        'Accès Véronique & Berthin',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF4C1D95),
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Fermer',
                                      constraints: const BoxConstraints(),
                                      padding: const EdgeInsets.all(4),
                                      icon: const Icon(Icons.close_rounded, size: 18, color: Color(0xFF64748B)),
                                      onPressed: () => setState(() {
                                        _showAlternativeForm = false;
                                        _alternativeError = null;
                                      }),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Entrez votre adresse email pour accéder à votre espace privé (80% des lettres sont masquées).',
                                  style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B), height: 1.35),
                                ),
                                const SizedBox(height: 12),
                                TextField(
                                  controller: _emailCtrl,
                                  keyboardType: TextInputType.emailAddress,
                                  autocorrect: false,
                                  enableSuggestions: false,
                                  textInputAction: TextInputAction.done,
                                  onSubmitted: (_) => _submitAlternativeLogin(),
                                  onChanged: (_) {
                                    if (_alternativeError != null) {
                                      setState(() => _alternativeError = null);
                                    }
                                  },
                                  decoration: InputDecoration(
                                    labelText: 'Votre adresse email',
                                    hintText: 'j••••g••••o••••e•••',
                                    filled: true,
                                    fillColor: Colors.white,
                                    isDense: true,
                                    prefixIcon: const Icon(Icons.alternate_email_rounded, size: 18, color: Color(0xFF7C3AED)),
                                    suffixIcon: IconButton(
                                      tooltip: _emailCtrl.maskEnabled
                                          ? 'Afficher l\'adresse en clair'
                                          : 'Masquer à 80%',
                                      icon: Icon(
                                        _emailCtrl.maskEnabled
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        size: 18,
                                        color: const Color(0xFF64748B),
                                      ),
                                      onPressed: () => setState(() {
                                        _emailCtrl.maskEnabled = !_emailCtrl.maskEnabled;
                                      }),
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: const BorderSide(color: Color(0xFFDDD6FE)),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: const BorderSide(color: Color(0xFFDDD6FE)),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: const BorderSide(color: Color(0xFF7C3AED), width: 1.5),
                                    ),
                                  ),
                                ),
                                if (_alternativeError != null) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    _alternativeError!,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFFDC2626),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFF7C3AED),
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  onPressed: _isSubmittingAlternative ? null : _submitAlternativeLogin,
                                  icon: _isSubmittingAlternative
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                        )
                                      : const Icon(Icons.arrow_forward_rounded, size: 18),
                                  label: const Text(
                                    'Accéder à l\'espace privé',
                                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ] else ...[
                      Text(
                        'Votre compte (${auth.email ?? ''}) n\'est pas encore autorisé à accéder à cette galerie.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.4),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF6EFE2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                auth.email ?? '',
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              tooltip: 'Copier mon email',
                              constraints: const BoxConstraints(),
                              padding: const EdgeInsets.all(4),
                              icon: const Icon(Icons.copy_rounded, size: 16, color: Color(0xFF0EA5E9)),
                              onPressed: () async {
                                if (auth.email == null) return;
                                await Clipboard.setData(ClipboardData(text: auth.email!));
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    backgroundColor: Color(0xFF1E293B),
                                    content: Text('Email copié ! Envoyez-le à un administrateur pour validation.', style: TextStyle(color: Colors.white)),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: widget.isSyncing ? null : widget.onRefresh,
                              icon: widget.isSyncing
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(Icons.refresh_rounded, size: 17),
                              label: const Text('Vérifier'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF64748B)),
                              onPressed: widget.onSignOut,
                              icon: const Icon(Icons.logout_rounded, size: 17),
                              label: const Text('Changer de compte'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
