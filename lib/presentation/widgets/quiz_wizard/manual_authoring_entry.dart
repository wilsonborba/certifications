import 'package:asodya_ui/asodya_ui.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:flutter/material.dart';

/// Explicit author entry bounded to `560px` (`AS3.RULE.01`) with crisp
/// Asodya v3 form card geometry.
class ManualAuthoringEntry extends StatefulWidget {
  const ManualAuthoringEntry({super.key, this.service});
  final StudyApiService? service;

  @override
  State<ManualAuthoringEntry> createState() => _ManualAuthoringEntryState();
}

class _ManualAuthoringEntryState extends State<ManualAuthoringEntry> {
  final _title = TextEditingController();
  bool _busy = false;
  bool _failed = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_busy || _title.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final study = await (widget.service ?? StudyApiService()).create(
        _title.text.trim(),
      );
      if (!mounted) return;
      await Navigator.pushReplacementNamed(
        context,
        '/v1/studies/${Uri.encodeComponent(study.id)}/questions',
      );
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AsodyaThemeExtension.of(context).colors;
    final body = Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: AsodyaCard(
          accentEdge: AsodyaAccentEdge.left,
          accentColor: colors.brandPurple,
          maxWidth: AsodyaSpacing.formMaxWidth,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('manualAuthoringTitle'),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _title,
                maxLength: 200,
                decoration: InputDecoration(labelText: context.tr('quizTitle')),
                onSubmitted: (_) => _create(),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('manual-authoring-create'),
                onPressed: _busy ? null : _create,
                icon: const AsodyaIcon(AsodyaIcons.edit, size: 16),
                label: Text(context.tr('manualAuthoringCreate')),
              ),
              if (_busy) ...[
                const SizedBox(height: 16),
                const Center(child: CircularProgressIndicator()),
              ],
              if (_failed) ...[
                const SizedBox(height: 12),
                Text(
                  context.tr('questionLoadError'),
                  style: TextStyle(color: colors.semantic.danger.accent),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return WorkspaceShellScope.contains(context) ? body : Scaffold(body: body);
  }
}
