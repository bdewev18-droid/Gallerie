import 'package:flutter/material.dart';
import '../services/upload_queue_service.dart';

/// Bandeau global discret et non-bloquant qui affiche la progression de la file d'upload
/// en tâche de fond, visible sur tous les écrans de l'application.
class UploadQueueBanner extends StatelessWidget {
  final GlobalKey<NavigatorState> navigatorKey;

  const UploadQueueBanner({super.key, required this.navigatorKey});

  @override
  Widget build(BuildContext context) {
    final queue = UploadQueueService.instance;
    return ListenableBuilder(
      listenable: queue,
      builder: (context, _) {
        if (!queue.shouldShowBanner) return const SizedBox.shrink();

        final total = queue.totalCount;
        final done = queue.doneCount;
        final failed = queue.failedCount;
        final isRunning = queue.isRunning;
        final isPaused = queue.isPaused;
        final finished = !queue.hasPendingOrRunning;
        final progress = total > 0 ? (done / total).clamp(0.0, 1.0) : 0.0;
        final percent = (progress * 100).round();

        Color accentColor;
        IconData icon;
        String title;
        String subtitle;

        if (finished && failed == 0) {
          accentColor = const Color(0xFF10B981);
          icon = Icons.check_circle_rounded;
          title = '$done média(s) envoyé(s) sur Google Drive';
          subtitle = 'Tous les fichiers sont synchronisés.';
        } else if (finished && failed > 0) {
          accentColor = const Color(0xFFEF4444);
          icon = Icons.warning_amber_rounded;
          title = '$done / $total envoyé(s) · $failed échec(s)';
          subtitle = 'Appuyez sur Réessayer pour relancer uniquement les échecs.';
        } else if (isPaused) {
          accentColor = const Color(0xFFF59E0B);
          icon = Icons.pause_circle_filled_rounded;
          title = 'Envoi en pause : $done / $total ($percent%)';
          subtitle = queue.pauseReason ?? 'Appuyez sur Reprendre pour continuer.';
        } else {
          accentColor = const Color(0xFFF97316);
          icon = Icons.cloud_upload_rounded;
          title = 'Envoi en tâche de fond : $done / $total ($percent%)';
          subtitle = queue.currentFilename.isNotEmpty
              ? '${queue.currentFilename}${failed > 0 ? ' · $failed échec(s)' : ''}'
              : 'Vous pouvez continuer à naviguer ou verrouiller l\'écran.';
        }

        return Material(
          color: const Color(0xFF0F172A),
          elevation: 8,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LinearProgressIndicator(
                  value: (isRunning && total == 0) ? null : progress,
                  minHeight: 3,
                  backgroundColor: Colors.white.withValues(alpha: 0.12),
                  valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                ),
                InkWell(
                  onTap: () => _openDetailsSheet(),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    child: Row(
                      children: [
                        if (isRunning && !isPaused)
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.3,
                              color: accentColor,
                            ),
                          )
                        else
                          Icon(icon, color: accentColor, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.72),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (!finished)
                          IconButton(
                            tooltip: isPaused ? 'Reprendre' : 'Mettre en pause',
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              if (isPaused) {
                                queue.resume();
                              } else {
                                queue.pause();
                              }
                            },
                            icon: Icon(
                              isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        if (finished && failed > 0)
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFFF97316),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: () => queue.retryFailed(),
                            child: const Text('Réessayer', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          ),
                        IconButton(
                          tooltip: 'Détails de la file',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _openDetailsSheet(),
                          icon: Icon(
                            Icons.list_alt_rounded,
                            color: Colors.white.withValues(alpha: 0.8),
                            size: 19,
                          ),
                        ),
                        if (finished)
                          IconButton(
                            tooltip: 'Fermer',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => queue.dismissBanner(),
                            icon: Icon(
                              Icons.close_rounded,
                              color: Colors.white.withValues(alpha: 0.7),
                              size: 19,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openDetailsSheet() {
    final navContext = navigatorKey.currentContext;
    if (navContext == null) return;
    showModalBottomSheet<void>(
      context: navContext,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _UploadQueueDetailsSheet(),
    );
  }
}

class _UploadQueueDetailsSheet extends StatelessWidget {
  const _UploadQueueDetailsSheet();

  @override
  Widget build(BuildContext context) {
    final queue = UploadQueueService.instance;
    return ListenableBuilder(
      listenable: queue,
      builder: (context, _) {
        final tasks = queue.tasks;
        final duplicates = queue.lastDuplicateFilenames;
        final done = queue.doneCount;
        final failed = queue.failedCount;
        final pending = queue.remainingCount;
        final total = queue.totalCount;

        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.68,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
                  child: Row(
                    children: [
                      const Icon(Icons.cloud_upload_rounded, color: Color(0xFFF97316)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'File d\'envoi en arrière-plan',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                            ),
                            Text(
                              '$done envoyé(s) · $pending en attente · $failed échec(s) (sur $total)${duplicates.isNotEmpty ? ' · ${duplicates.length} doublon(s) ignoré(s)' : ''}',
                              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (pending > 0)
                        FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF97316)),
                          onPressed: () {
                            if (queue.isPaused) {
                              queue.resume();
                            } else {
                              queue.pause();
                            }
                          },
                          icon: Icon(queue.isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded, size: 18),
                          label: Text(queue.isPaused ? 'Reprendre' : 'Mettre en pause'),
                        ),
                      if (failed > 0)
                        OutlinedButton.icon(
                          onPressed: () => queue.retryFailed(),
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: Text('Réessayer ($failed)'),
                        ),
                      if (tasks.isNotEmpty)
                        TextButton.icon(
                          style: TextButton.styleFrom(foregroundColor: const Color(0xFFEF4444)),
                          onPressed: () async {
                            await queue.cancelAll();
                            if (context.mounted) Navigator.of(context).pop();
                          },
                          icon: const Icon(Icons.delete_outline_rounded, size: 18),
                          label: const Text('Tout annuler'),
                        ),
                    ],
                  ),
                ),
                if (duplicates.isNotEmpty)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFCD34D)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.content_copy_rounded, size: 16, color: Color(0xFFD97706)),
                            const SizedBox(width: 6),
                            Text(
                              '${duplicates.length} doublon(s) détecté(s) et ignoré(s)',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF92400E),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          duplicates.take(10).join(', ') +
                              (duplicates.length > 10 ? '… (+${duplicates.length - 10})' : ''),
                          style: const TextStyle(fontSize: 11.5, color: Color(0xFF78350F)),
                        ),
                      ],
                    ),
                  ),
                const Divider(height: 1),
                Expanded(
                  child: tasks.isEmpty
                      ? const Center(
                          child: Text(
                            'Aucun fichier dans la file.',
                            style: TextStyle(color: Color(0xFF64748B)),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: tasks.length,
                          separatorBuilder: (_, _) => const Divider(height: 1, indent: 56),
                          itemBuilder: (context, index) {
                            final t = tasks[index];
                            Widget leading;
                            Color statusColor;
                            String statusText;
                            switch (t.status) {
                              case UploadTaskStatus.done:
                                leading = const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 22);
                                statusColor = const Color(0xFF10B981);
                                statusText = 'Envoyé · ${t.albumName}';
                              case UploadTaskStatus.uploading:
                                leading = const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2.2, color: Color(0xFFF97316)),
                                );
                                statusColor = const Color(0xFFF97316);
                                statusText = 'Envoi en cours… (${t.albumName})';
                              case UploadTaskStatus.failed:
                                leading = const Icon(Icons.error_outline_rounded, color: Color(0xFFEF4444), size: 22);
                                statusColor = const Color(0xFFEF4444);
                                statusText = t.lastError ?? 'Échec de l\'envoi';
                              case UploadTaskStatus.pending:
                                leading = Icon(Icons.schedule_rounded, color: Colors.grey.shade500, size: 22);
                                statusColor = const Color(0xFF64748B);
                                statusText = 'En attente · ${t.albumName}';
                            }
                            return ListTile(
                              dense: true,
                              leading: SizedBox(width: 28, child: Center(child: leading)),
                              title: Text(
                                t.filename,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                statusText,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11.5, color: statusColor),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
