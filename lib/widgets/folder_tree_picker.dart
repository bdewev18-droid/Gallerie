import 'package:flutter/material.dart';

class FolderTreeNode {
  final String id;
  final String name;
  final String? parentId;
  final bool isInYearsTree;
  final bool isFolder;

  const FolderTreeNode({
    required this.id,
    required this.name,
    this.parentId,
    required this.isInYearsTree,
    this.isFolder = true,
  });
}

/// Builds the full breadcrumb path (e.g. `Années › 2026 › 12 - Décembre`) for a folder id.
String buildFolderBreadcrumb({
  required String? folderId,
  required Map<String, FolderTreeNode> foldersById,
  required String yearsRootId,
}) {
  if (folderId == null) return 'Thématiques (Racine)';
  if (folderId == yearsRootId) return 'Années (Racine)';

  final node = foldersById[folderId];
  if (node == null) return 'Thématiques (Racine)';

  final parts = <String>[];
  FolderTreeNode? cur = node;
  final visited = <String>{};
  while (cur != null && visited.add(cur.id)) {
    if (cur.id == yearsRootId) break;
    parts.add(cur.name);
    final pid = cur.parentId;
    if (pid == null || pid == yearsRootId) break;
    cur = foldersById[pid];
  }
  final rootLabel = node.isInYearsTree ? 'Années' : 'Thématiques';
  return '$rootLabel › ${parts.reversed.join(' › ')}';
}

/// Interactive hierarchical folder selector with a top-level `Thématiques` / `Années`
/// switch, expandable levels (folder & subfolder), and breadcrumb search.
class HierarchicalFolderPicker extends StatefulWidget {
  final List<FolderTreeNode> folders;
  final String yearsRootId;
  final String? selectedFolderId;
  final ValueChanged<String?> onChanged;
  final double height;
  final bool allowRootSelection;
  final String? emptySelectionLabel;

  const HierarchicalFolderPicker({
    super.key,
    required this.folders,
    required this.yearsRootId,
    required this.selectedFolderId,
    required this.onChanged,
    this.height = 310,
    this.allowRootSelection = true,
    this.emptySelectionLabel,
  });

  @override
  State<HierarchicalFolderPicker> createState() => _HierarchicalFolderPickerState();
}

class _HierarchicalFolderPickerState extends State<HierarchicalFolderPicker> {
  late bool _showYears;
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  final Set<String> _expandedIds = {};
  late Map<String, FolderTreeNode> _byId;
  late Map<String?, List<FolderTreeNode>> _childrenByParent;

  @override
  void initState() {
    super.initState();
    _rebuildIndex();
    _showYears = _isSelectionInYears(widget.selectedFolderId);
    _expandAncestorsOf(widget.selectedFolderId);
  }

  @override
  void didUpdateWidget(covariant HierarchicalFolderPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.folders != widget.folders) {
      _rebuildIndex();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _rebuildIndex() {
    _byId = {for (final f in widget.folders) f.id: f};
    _childrenByParent = {};
    for (final f in widget.folders) {
      if (f.id == widget.yearsRootId) continue;
      final normalizedParent = (f.parentId != null &&
              f.parentId != widget.yearsRootId &&
              !_byId.containsKey(f.parentId))
          ? (f.isInYearsTree ? widget.yearsRootId : null)
          : f.parentId;
      _childrenByParent.putIfAbsent(normalizedParent, () => []).add(f);
    }

    for (final entry in _childrenByParent.entries) {
      final isYearsRootChildren = entry.key == widget.yearsRootId;
      entry.value.sort((a, b) {
        if (isYearsRootChildren) {
          // Most recent years first (2026, 2025, 2024...)
          return b.name.toLowerCase().compareTo(a.name.toLowerCase());
        }
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    }
  }

  bool _isSelectionInYears(String? id) {
    if (id == null) return false;
    if (id == widget.yearsRootId) return true;
    return _byId[id]?.isInYearsTree ?? false;
  }

  void _expandAncestorsOf(String? id) {
    if (id == null || id == widget.yearsRootId) return;
    var cur = _byId[id];
    final seen = <String>{};
    while (cur != null && seen.add(cur.id)) {
      final pid = cur.parentId;
      if (pid == null || pid == widget.yearsRootId) break;
      _expandedIds.add(pid);
      cur = _byId[pid];
    }
  }

  List<({FolderTreeNode node, int depth})> _buildVisibleTreeRows() {
    final rows = <({FolderTreeNode node, int depth})>[];
    final rootKey = _showYears ? widget.yearsRootId : null;
    final roots = (_childrenByParent[rootKey] ?? const <FolderTreeNode>[])
        .where((f) => f.isInYearsTree == _showYears)
        .toList();

    void visit(FolderTreeNode node, int depth) {
      rows.add((node: node, depth: depth));
      if (_expandedIds.contains(node.id)) {
        final children = _childrenByParent[node.id] ?? const <FolderTreeNode>[];
        for (final child in children) {
          visit(child, depth + 1);
        }
      }
    }

    for (final r in roots) {
      visit(r, 0);
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final rootId = _showYears ? widget.yearsRootId : null;
    final q = _query.trim().toLowerCase();
    final selectedBreadcrumb = (!widget.allowRootSelection && widget.selectedFolderId == null)
        ? (widget.emptySelectionLabel ?? 'Sélectionnez un album ou dossier de destination')
        : buildFolderBreadcrumb(
            folderId: widget.selectedFolderId,
            foldersById: _byId,
            yearsRootId: widget.yearsRootId,
          );

    final searchMatches = q.isEmpty
        ? const <FolderTreeNode>[]
        : (widget.folders.where((f) {
            if (f.id == widget.yearsRootId) return false;
            if (f.isInYearsTree != _showYears) return false;
            final path = buildFolderBreadcrumb(
              folderId: f.id,
              foldersById: _byId,
              yearsRootId: widget.yearsRootId,
            ).toLowerCase();
            return path.contains(q);
          }).toList()
          ..sort((a, b) {
            final pa = buildFolderBreadcrumb(folderId: a.id, foldersById: _byId, yearsRootId: widget.yearsRootId);
            final pb = buildFolderBreadcrumb(folderId: b.id, foldersById: _byId, yearsRootId: widget.yearsRootId);
            return _showYears ? pb.toLowerCase().compareTo(pa.toLowerCase()) : pa.toLowerCase().compareTo(pb.toLowerCase());
          }));

    final treeRows = q.isEmpty ? _buildVisibleTreeRows() : const <({FolderTreeNode node, int depth})>[];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Niveau supérieur : Thématiques vs Années
        SegmentedButton<bool>(
          style: ButtonStyle(
            visualDensity: VisualDensity.compact,
            textStyle: WidgetStateProperty.all(
              const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
          segments: const [
            ButtonSegment<bool>(
              value: false,
              icon: Icon(Icons.backpack_outlined, size: 16),
              label: Text('Thématiques'),
            ),
            ButtonSegment<bool>(
              value: true,
              icon: Icon(Icons.calendar_month_outlined, size: 16),
              label: Text('Années'),
            ),
          ],
          selected: {_showYears},
          onSelectionChanged: (next) {
            if (next.isNotEmpty) {
              setState(() => _showYears = next.first);
            }
          },
        ),
        const SizedBox(height: 8),
        // Filtre rapide
        TextField(
          controller: _searchCtrl,
          onChanged: (v) => setState(() => _query = v),
          style: const TextStyle(fontSize: 12.5),
          decoration: InputDecoration(
            hintText: _showYears
                ? 'Filtrer (ex. 2026, décembre)...'
                : 'Filtrer un dossier ou sous-dossier...',
            hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
            prefixIcon: const Icon(Icons.search_rounded, size: 17),
            suffixIcon: _query.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, size: 16),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() => _query = '');
                    },
                  )
                : null,
            isDense: true,
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
          ),
        ),
        const SizedBox(height: 8),
        // Arborescence par niveaux
        Container(
          height: widget.height,
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBF5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFEBDDC6)),
          ),
          child: q.isNotEmpty
              ? (searchMatches.isEmpty
                  ? const Center(
                      child: Text(
                        'Aucun dossier trouvé',
                        style: TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      itemCount: searchMatches.length,
                      separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFF1E6D2)),
                      itemBuilder: (_, idx) {
                        final folder = searchMatches[idx];
                        final isSelected = widget.selectedFolderId == folder.id;
                        final crumb = buildFolderBreadcrumb(
                          folderId: folder.id,
                          foldersById: _byId,
                          yearsRootId: widget.yearsRootId,
                        );
                        return InkWell(
                          onTap: () => widget.onChanged(folder.id),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                            color: isSelected ? const Color(0xFFF97316).withValues(alpha: 0.14) : null,
                            child: Row(
                              children: [
                                Icon(
                                  !folder.isFolder
                                      ? Icons.photo_album_outlined
                                      : (_showYears ? Icons.calendar_today_rounded : Icons.folder_rounded),
                                  size: 16,
                                  color: isSelected
                                      ? const Color(0xFFF97316)
                                      : (!folder.isFolder ? const Color(0xFF0EA5E9) : const Color(0xFF64748B)),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    crumb,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                      color: isSelected ? const Color(0xFFEA580C) : const Color(0xFF1E293B),
                                    ),
                                  ),
                                ),
                                if (isSelected)
                                  const Icon(Icons.check_circle_rounded, size: 17, color: Color(0xFFF97316)),
                              ],
                            ),
                          ),
                        );
                      },
                    ))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  itemCount: treeRows.length + (widget.allowRootSelection ? 1 : 0),
                  itemBuilder: (_, idx) {
                    // Row 0: Root option (Racine de Thématiques ou Racine de Années)
                    if (widget.allowRootSelection && idx == 0) {
                      final isSelected = widget.selectedFolderId == rootId;
                      return InkWell(
                        onTap: () => widget.onChanged(rootId),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                          color: isSelected ? const Color(0xFFF97316).withValues(alpha: 0.14) : null,
                          child: Row(
                            children: [
                              Icon(
                                _showYears ? Icons.calendar_month_rounded : Icons.home_outlined,
                                size: 17,
                                color: isSelected ? const Color(0xFFF97316) : const Color(0xFF64748B),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _showYears ? 'Racine de Années' : 'Racine de Thématiques',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                    color: isSelected ? const Color(0xFFEA580C) : const Color(0xFF334155),
                                  ),
                                ),
                              ),
                              if (isSelected)
                                const Icon(Icons.check_circle_rounded, size: 17, color: Color(0xFFF97316)),
                            ],
                          ),
                        ),
                      );
                    }

                    final row = treeRows[widget.allowRootSelection ? idx - 1 : idx];
                    final folder = row.node;
                    final hasChildren = (_childrenByParent[folder.id]?.isNotEmpty ?? false);
                    final isExpanded = _expandedIds.contains(folder.id);
                    final isSelected = widget.selectedFolderId == folder.id;

                    return InkWell(
                      onTap: () {
                        if (hasChildren && !isExpanded) {
                          setState(() => _expandedIds.add(folder.id));
                        }
                        widget.onChanged(folder.id);
                      },
                      child: Container(
                        padding: EdgeInsets.fromLTRB(10.0 + row.depth * 18.0, 7, 10, 7),
                        color: isSelected ? const Color(0xFFF97316).withValues(alpha: 0.14) : null,
                        child: Row(
                          children: [
                            if (hasChildren)
                              InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () {
                                  setState(() {
                                    if (isExpanded) {
                                      _expandedIds.remove(folder.id);
                                    } else {
                                      _expandedIds.add(folder.id);
                                    }
                                  });
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(2),
                                  child: Icon(
                                    isExpanded ? Icons.expand_more_rounded : Icons.chevron_right_rounded,
                                    size: 18,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                              )
                            else
                              const SizedBox(width: 22),
                            Icon(
                              !folder.isFolder
                                  ? Icons.photo_album_outlined
                                  : (hasChildren && isExpanded ? Icons.folder_open_rounded : Icons.folder_rounded),
                              size: 17,
                              color: isSelected
                                  ? const Color(0xFFF97316)
                                  : (!folder.isFolder
                                      ? const Color(0xFF0EA5E9)
                                      : (_showYears ? const Color(0xFF0EA5E9) : const Color(0xFFD97706))),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                folder.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                  color: isSelected ? const Color(0xFFEA580C) : const Color(0xFF1E293B),
                                ),
                              ),
                            ),
                            if (isSelected)
                              const Icon(Icons.check_circle_rounded, size: 17, color: Color(0xFFF97316)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        const SizedBox(height: 8),
        // Chemin complet de destination sélectionné
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF7ED),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: const Color(0xFFFED7AA)),
          ),
          child: Row(
            children: [
              const Icon(Icons.drive_file_move_outlined, size: 15, color: Color(0xFFEA580C)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  selectedBreadcrumb,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF9A3412),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
