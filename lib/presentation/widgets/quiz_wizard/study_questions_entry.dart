import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/question_authoring_screen.dart';
import 'package:flutter/material.dart';

/// Reloads the persisted study before opening a direct question review URL.
class StudyQuestionsEntry extends StatefulWidget {
  const StudyQuestionsEntry({required this.studyId, this.service, super.key});

  final String studyId;
  final StudyApiService? service;

  @override
  State<StudyQuestionsEntry> createState() => _StudyQuestionsEntryState();
}

class _StudyQuestionsEntryState extends State<StudyQuestionsEntry> {
  late final _service = widget.service ?? StudyApiService();
  late Future<Study?> _study = _load();

  Future<Study?> _load() async {
    try {
      return await _service.get(widget.studyId);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Study?>(
    future: _study,
    builder: (context, snapshot) {
      final study = snapshot.data;
      if (study != null) {
        return QuestionAuthoringScreen(
          studyId: study.id,
          studyTitle: study.name,
          onPublished: () {},
        );
      }
      return Scaffold(
        body: Center(
          child: snapshot.connectionState == ConnectionState.done
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(context.tr('errorGeneric')),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => setState(() {
                        _study = _load();
                      }),
                      child: Text(context.tr('retry')),
                    ),
                  ],
                )
              : CircularProgressIndicator(
                  semanticsLabel: context.tr('loading'),
                ),
        ),
      );
    },
  );
}
