import 'package:asodya_ui/asodya_ui.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/services/draft_progress_store.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:flutter/material.dart';

/// One draft/standby study styled with Asodya v3 Fluent 2 + IBM Carbon card
/// surfaces, `0px` left accent stripe corners, and semantic [AsodyaBadge].
class StandbyStudyCard extends StatefulWidget {
  const StandbyStudyCard({
    super.key,
    required this.study,
    required this.onDeleted,
    required this.onUpdated,
    required this.onOpen,
    required this.isDesktop,
    this.selectionMode = false,
    this.selected = false,
    this.onToggleSelected,
    this.onEnterSelectionMode,
  });

  final Study study;
  final VoidCallback onDeleted;
  final VoidCallback onUpdated;
  final VoidCallback onOpen;
  final bool isDesktop;
  final bool selectionMode;
  final bool selected;
  final VoidCallback? onToggleSelected;
  final VoidCallback? onEnterSelectionMode;

  @override
  State<StandbyStudyCard> createState() => _StandbyStudyCardState();
}

class _StandbyStudyCardState extends State<StandbyStudyCard> {
  bool isExpanded = false;
  bool isDeleting = false;
  final api = StudyApiService();

  Future<void> _deleteStudy() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('delete')),
        content: Text(
          context.trParams('deleteStudyConfirm', {'name': widget.study.name}),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.tr('close')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AsodyaColors.dangerSolid,
              foregroundColor: AsodyaColors.ceramicWhite,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.tr('delete')),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => isDeleting = true);
    try {
      await api.delete(widget.study.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('studyDeletedSuccess'))),
        );
        widget.onDeleted();
      }
    } catch (_) {
      if (mounted) {
        setState(() => isDeleting = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.tr('errorGeneric'))));
      }
    }
  }

  Future<void> _openEditModal() async {
    final updated = await showDialog<bool>(
      context: context,
      builder: (context) =>
          _QuickEditStudyDialog(study: widget.study, api: api),
    );
    if (updated == true) widget.onUpdated();
  }

  void _handleTap() {
    if (widget.selectionMode) {
      widget.onToggleSelected?.call();
    } else {
      widget.onOpen();
    }
  }

  void _handleLongPress() {
    if (!widget.selectionMode) {
      widget.onEnterSelectionMode?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AsodyaThemeExtension.of(context).colors;
    final study = widget.study;
    final sizeMb = study.activeSizeBytes == null
        ? '-'
        : (study.activeSizeBytes! / (1024 * 1024)).toStringAsFixed(1);
    final radius = AsodyaRadius.forAccentEdge(
      AsodyaAccentEdge.left,
      baseRadius: AsodyaRadius.card,
    );

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 250),
      opacity: isDeleting ? 0.0 : 1.0,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: colors.surfaceL1,
          borderRadius: radius,
          border: Border.all(
            color: widget.selected ? colors.brandPurple : colors.border,
            width: widget.selected ? 1.5 : 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Stack(
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _handleTap,
                  onLongPress: _handleLongPress,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 18, 18, 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                if (widget.selectionMode)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 12),
                                    child: AsodyaIcon(
                                      widget.selected
                                          ? AsodyaIcons.checkCircle
                                          : AsodyaIcons.checkBox,
                                      size: 20,
                                      color: widget.selected
                                          ? colors.brandPurple
                                          : colors.inkMuted,
                                    ),
                                  )
                                else
                                  Container(
                                    width: 38,
                                    height: 38,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: colors.brandPurple.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: AsodyaRadius.controlBorder,
                                    ),
                                    child: AsodyaIcon(
                                      AsodyaIcons.folder,
                                      size: 18,
                                      color: colors.brandPurple,
                                    ),
                                  ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        study.name,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        spacing: 10,
                                        runSpacing: 4,
                                        children: [
                                          AsodyaBadge(
                                            label: study.status,
                                            uppercase: true,
                                            tone: AsodyaBadgeTone.info,
                                          ),
                                          Text(
                                            '$sizeMb ${context.tr('mbUsedLabel')}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  color: colors.inkMuted,
                                                ),
                                          ),
                                          Text(
                                            context.trParams(
                                              'attachedSourcesLabel',
                                              {'count': '${study.sources.length}'},
                                            ),
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  color: colors.inkMuted,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                if (!widget.selectionMode)
                                  AsodyaIcon(
                                    AsodyaIcons.chevronRight,
                                    size: 16,
                                    color: colors.inkMuted,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                FutureBuilder<String?>(
                                  future: DraftProgressStore.instance
                                      .getGenerationJobId(study.id),
                                  builder: (context, snapshot) {
                                    final jobId = snapshot.data;
                                    if (jobId == null || jobId.isEmpty) {
                                      return const SizedBox.shrink();
                                    }
                                    return OutlinedButton.icon(
                                      onPressed: () => Navigator.pushNamed(
                                        context,
                                        '/v1/generations/${Uri.encodeComponent(jobId)}',
                                      ),
                                      icon: const AsodyaIcon(
                                        AsodyaIcons.spark,
                                        size: 15,
                                      ),
                                      label: Text(
                                        context.tr('continueGeneration'),
                                      ),
                                    );
                                  },
                                ),
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      setState(() => isExpanded = !isExpanded),
                                  icon: AsodyaIcon(
                                    isExpanded
                                        ? AsodyaIcons.chevronUp
                                        : AsodyaIcons.eye,
                                    size: 15,
                                  ),
                                  label: Text(context.tr('quickInfo')),
                                ),
                                OutlinedButton.icon(
                                  onPressed: _openEditModal,
                                  icon: const AsodyaIcon(
                                    AsodyaIcons.edit,
                                    size: 15,
                                  ),
                                  label: Text(context.tr('editStudy')),
                                ),
                                IconButton(
                                  icon: AsodyaIcon(
                                    AsodyaIcons.delete,
                                    size: 18,
                                    color: colors.semantic.danger.accent,
                                  ),
                                  tooltip: context.tr('delete'),
                                  onPressed: _deleteStudy,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        child: isExpanded
                            ? _QuickInfoDetail(study: study)
                            : const SizedBox(width: double.infinity),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 0,
                bottom: 0,
                left: 0,
                width: AsodyaRadius.accentStripeThickness,
                child: ColoredBox(
                  color: widget.selected
                      ? colors.brandPurple
                      : colors.semantic.info.accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickInfoDetail extends StatelessWidget {
  const _QuickInfoDetail({required this.study});

  final Study study;

  String _formatSelection(BuildContext context, StudySource source) {
    if (source.selectionKind == 'all' || source.selectionSpec.isEmpty) {
      return context.tr('wholeDocument');
    }
    return '${source.selectionKind}: ${source.selectionSpec}';
  }

  AsodyaIconData _fileIcon(String kind) => switch (kind.toLowerCase()) {
    'pdf' => AsodyaIcons.document,
    'docx' => AsodyaIcons.document,
    'csv' => AsodyaIcons.table,
    'audio' => AsodyaIcons.volumeOn,
    'video' => AsodyaIcons.video,
    _ => AsodyaIcons.file,
  };

  @override
  Widget build(BuildContext context) {
    final colors = AsodyaThemeExtension.of(context).colors;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surfaceL2,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FutureBuilder<DateTime?>(
            future: DraftProgressStore.instance.getLastOpenedAt(study.id),
            builder: (context, snapshot) {
              if (!snapshot.hasData || snapshot.data == null) {
                return const SizedBox.shrink();
              }
              final touched = snapshot.data!;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    AsodyaIcon(
                      AsodyaIcons.history,
                      size: 15,
                      color: colors.inkMuted,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      context.trParams('lastOpenedLabel', {
                        'date':
                            '${touched.day.toString().padLeft(2, '0')}/${touched.month.toString().padLeft(2, '0')}/${touched.year} ${touched.hour.toString().padLeft(2, '0')}:${touched.minute.toString().padLeft(2, '0')}',
                      }),
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: colors.inkMuted),
                    ),
                  ],
                ),
              );
            },
          ),
          Text(
            context.trParams('attachedSourcesLabel', {
              'count': '${study.sources.length}',
            }),
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          if (study.sources.isEmpty)
            Text(
              context.tr('noFilesAttachedYet'),
              style: Theme.of(context).textTheme.bodySmall,
            )
          else
            Column(
              children: study.sources.map((src) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AsodyaIcon(
                        _fileIcon(src.kind),
                        size: 16,
                        color: colors.inkMuted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              src.filename,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            Text(
                              '${(src.sizeBytes / 1024).toStringAsFixed(0)} KB \u00B7 ${_formatSelection(context, src)}',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: colors.inkMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}

class _QuickEditStudyDialog extends StatefulWidget {
  const _QuickEditStudyDialog({required this.study, required this.api});

  final Study study;
  final StudyApiService api;

  @override
  State<_QuickEditStudyDialog> createState() => _QuickEditStudyDialogState();
}

class _QuickEditStudyDialogState extends State<_QuickEditStudyDialog> {
  late final TextEditingController _nameController = TextEditingController(
    text: widget.study.name,
  );
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final newName = _nameController.text.trim();
    if (newName.isEmpty || newName == widget.study.name) {
      Navigator.pop(context, false);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.api.rename(widget.study.id, newName);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = context.tr('errorGeneric');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AsodyaThemeExtension.of(context).colors;
    return AlertDialog(
      title: Text(context.tr('editStudy')),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameController,
              autofocus: true,
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(
                labelText: context.tr('renameStudyLabel'),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: colors.semantic.danger.accent),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: Text(context.tr('cancel')),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(context.tr('saveChanges')),
        ),
      ],
    );
  }
}
