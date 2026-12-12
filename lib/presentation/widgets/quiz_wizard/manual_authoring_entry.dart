import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:flutter/material.dart';

/// Explicit author entry; no source upload or generation is required.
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
    final body = Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              context.tr('manualAuthoringTitle'),
              style: Theme.of(context).textTheme.headlineSmall,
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
              icon: const Icon(Icons.edit_note),
              label: Text(context.tr('manualAuthoringCreate')),
            ),
            if (_busy) const Center(child: CircularProgressIndicator()),
            if (_failed)
              Text(
                context.tr('questionLoadError'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
    );
    return WorkspaceShellScope.contains(context) ? body : Scaffold(body: body);
  }
}
