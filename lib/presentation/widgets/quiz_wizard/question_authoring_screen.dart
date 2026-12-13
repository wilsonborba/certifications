import 'dart:async';

import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/app_preferences.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/domain/models/authoring.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/services/public_question_api_service.dart';
import 'package:certifications/domain/services/question_authoring_service.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/presentation/components/quiz/question_visual_spec_view.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/public_question_picker_screen.dart';
import 'package:flutter/material.dart';

class QuestionAuthoringScreen extends StatefulWidget {
  const QuestionAuthoringScreen({
    super.key,
    required this.studyId,
    required this.studyTitle,
    required this.onPublished,
    this.authoringService,
    this.publicQuestionService,
    this.studyApiService,
    this.preferences,
  });

  final String studyId;
  final String studyTitle;
  final VoidCallback onPublished;
  final QuestionAuthoringService? authoringService;
  final PublicQuestionApiService? publicQuestionService;
  final StudyApiService? studyApiService;
  final AppPreferences? preferences;

  @override
  State<QuestionAuthoringScreen> createState() =>
      _QuestionAuthoringScreenState();
}

class _QuestionAuthoringScreenState extends State<QuestionAuthoringScreen> {
  late final _authoring = widget.authoringService ?? QuestionAuthoringService();
  late final _studyApi = widget.studyApiService ?? StudyApiService();
  late Future<List<AuthoringQuestionPreview>> _questions = _authoring
      .listPreview(widget.studyId);
  AppPreferences? _fallbackPreferences;

  bool _publishing = false;
  bool _editing = false;
  bool _changingLifecycle = false;
  bool _loadingStudy = true;
  Study? _currentStudy;
  String? _selectedQuestionId;

  bool get _canEdit =>
      _currentStudy?.canEditQuiz == true && !_changingLifecycle;

  AppPreferences get _preferences =>
      widget.preferences ??
      AppPreferencesScope.maybeOf(context) ??
      (_fallbackPreferences ??= AppPreferences());

  @override
  void initState() {
    super.initState();
    unawaited(_refreshStudy());
  }

  @override
  void dispose() {
    _fallbackPreferences?.dispose();
    super.dispose();
  }

  Future<void> _refreshStudy() async {
    try {
      final study = await _studyApi.get(widget.studyId);
      if (study.id != widget.studyId) {
        throw const FormatException('Study identity changed');
      }
      if (mounted) {
        setState(() {
          _currentStudy = study;
          _loadingStudy = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _currentStudy = null;
          _loadingStudy = false;
        });
      }
    }
  }

  Future<bool> _confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(context.tr(title)),
          content: Text(context.tr(body)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(context.tr('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(context.tr(action)),
            ),
          ],
        ),
      ) ==
      true;

  /// Confirms an answer-revealing draft action (Edit, Add manual question,
  /// Import CSV) unless the study is already disclosed or the user previously
  /// opted out via the persistent checkbox.
  Future<bool> _confirmAnswerDisclosure({
    required String titleKey,
    required String bodyKey,
    required String confirmKey,
  }) async {
    if (_currentStudy?.answerKnowledgeKnown == true) return true;
    final prefs = _preferences;
    if (prefs.suppressAnswerDisclosureWarning) return true;
    final decision = await showDialog<_DisclosureDecision>(
      context: context,
      builder: (_) => _AnswerDisclosureDialog(
        titleKey: titleKey,
        bodyKey: bodyKey,
        confirmKey: confirmKey,
      ),
    );
    if (decision == null || !decision.confirmed) return false;
    if (decision.dontShowAgain) {
      unawaited(
        prefs
            .setSuppressAnswerDisclosureWarning(true)
            .catchError((Object _) {}),
      );
    }
    return true;
  }

  Future<void> _adoptDraft() async {
    final study = _currentStudy;
    if (study?.canAdoptDraft != true || _changingLifecycle) return;
    setState(() => _changingLifecycle = true);
    try {
      final updated = await _studyApi.adoptDraft(
        widget.studyId,
        expectedQuizVersionId: study!.quizVersionId,
      );
      if (mounted) setState(() => _currentStudy = updated);
    } on StudyApiException {
      await _refreshStudy();
      if (mounted) _showMessage(context.tr('quizChanged'));
    } catch (_) {
      if (mounted) _showMessage(context.tr('quizStateUnavailable'));
    } finally {
      if (mounted) setState(() => _changingLifecycle = false);
    }
  }

  Future<void> _finishQuiz() async {
    final study = _currentStudy;
    final version = study?.quizVersionId;
    if (study?.canFinalizeQuiz != true ||
        version == null ||
        _changingLifecycle) {
      return;
    }
    if (!await _confirm('quizFinishTitle', 'quizFinishNotice', 'quizFinish') ||
        !mounted) {
      return;
    }
    setState(() => _changingLifecycle = true);
    try {
      await _studyApi.finalizeQuiz(
        widget.studyId,
        expectedQuizVersionId: version,
      );
      if (!mounted) return;
      await _refreshStudy();
      if (!mounted) return;
      _showMessage(context.tr('quizFinished'));
      Navigator.pushReplacementNamed(
        context,
        '/v1/studies/${Uri.encodeComponent(widget.studyId)}',
      );
    } on StudyApiException catch (error) {
      if (mounted) {
        await _refreshStudy();
        if (mounted) {
          _showMessage(
            context.tr(switch (error.code) {
              'empty_quiz' => 'quizEmpty',
              'generation_in_progress' => 'quizGenerationBusy',
              _ => 'quizChanged',
            }),
          );
        }
      }
    } catch (_) {
      if (mounted) _showMessage(context.tr('quizStateUnavailable'));
    } finally {
      if (mounted) setState(() => _changingLifecycle = false);
    }
  }

  void _reloadQuestions() {
    unawaited(_refreshStudy());
    setState(() {
      _questions = _authoring.listPreview(widget.studyId);
    });
  }

  Future<void> _openPublicQuestionPicker() async {
    if (!_canEdit) return;
    final dynamic result;
    if (widget.publicQuestionService != null) {
      result = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          settings: RouteSettings(
            name:
                '/v1/studies/${Uri.encodeComponent(widget.studyId)}/public-questions',
          ),
          builder: (_) => PublicQuestionPickerScreen(
            studyId: widget.studyId,
            studyTitle: widget.studyTitle,
            publicQuestionService: widget.publicQuestionService,
          ),
        ),
      );
    } else {
      result = await Navigator.of(context).pushNamed(
        '/v1/studies/${Uri.encodeComponent(widget.studyId)}/public-questions',
      );
    }
    if (!mounted) return;
    if (result == true) {
      _reloadQuestions();
    }
  }

  Future<void> _editQuestion([AuthoringQuestionPreview? preview]) async {
    if (!_canEdit || _editing || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    if (preview?.sourceScope == 'reused_public_question_version') {
      return;
    }
    final allowed = await _confirmAnswerDisclosure(
      titleKey: preview == null ? 'quizManualTitle' : 'quizRevealTitle',
      bodyKey: preview == null ? 'quizManualNotice' : 'quizRevealNotice',
      confirmKey: preview == null ? 'addManualQuestion' : 'quizRevealConfirm',
    );
    if (!allowed) return;
    if (!mounted || !_canEdit || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    setState(() => _editing = true);
    var saving = false;
    try {
      AuthoringQuestion? question;
      if (preview != null) {
        question = await _authoring.revealForEdit(
          studyId: widget.studyId,
          questionId: preview.id,
          expectedVersionId: preview.versionId,
        );
        await _refreshStudy();
        if (!mounted ||
            !_canEdit ||
            ModalRoute.of(context)?.isCurrent != true) {
          return;
        }
        if (question.versionId != preview.versionId) {
          _reloadQuestions();
          _showMessage(context.tr('questionChangedSincePreview'));
          return;
        }
      }
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final draft = await showDialog<_QuestionDraft>(
        context: context,
        builder: (_) => _QuestionEditorDialog(question: question),
      );
      if (draft == null || !mounted) return;
      saving = true;
      if (question == null) {
        final saved = await _authoring.create(
          studyId: widget.studyId,
          language: draft.language,
          prompt: draft.prompt,
          alternatives: draft.alternatives,
          correctId: draft.correctId,
          explanation: draft.explanation,
          citationRef: draft.citationRef,
        );
        _selectedQuestionId = saved.id;
      } else {
        await _authoring.update(
          studyId: widget.studyId,
          question: question,
          language: draft.language,
          prompt: draft.prompt,
          alternatives: draft.alternatives,
          correctId: draft.correctId,
          explanation: draft.explanation,
          citationRef: draft.citationRef,
        );
      }
      if (mounted) _reloadQuestions();
    } on QuestionAuthoringException catch (error) {
      if (mounted) {
        if (error.statusCode == 409) {
          _reloadQuestions();
          _showMessage(context.tr('questionChangedSincePreview'));
        } else if (!saving) {
          _showMessage(context.tr('questionLoadError'));
        } else {
          _showMessage(
            context.trParams('questionSaveError', {
              'status': '${error.statusCode}',
            }),
          );
        }
      }
    } on FormatException {
      if (mounted) _showMessage(context.tr('questionResponseInvalid'));
    } catch (_) {
      if (mounted) _showMessage(context.tr('errorGeneric'));
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  Future<void> _importCsv() async {
    if (!_canEdit) return;
    final allowed = await _confirmAnswerDisclosure(
      titleKey: 'quizManualTitle',
      bodyKey: 'quizManualNotice',
      confirmKey: 'importCsv',
    );
    if (!allowed || !mounted || !_canEdit) return;
    final imported = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _CsvImportDialog(studyId: widget.studyId, service: _authoring),
    );
    if (imported == true && mounted) _reloadQuestions();
  }

  Future<void> _publish() async {
    final study = _currentStudy;
    if (study?.canPublishQuiz != true ||
        _publishing ||
        study!.quizVersionId == null) {
      return;
    }
    _PublishDraft? draft;
    if (study.isQuizActive) {
      if (!await _confirm(
            'publishQuestionSet',
            'quizPublishFrozenNotice',
            'publishQuestionSet',
          ) ||
          !mounted) {
        return;
      }
    } else {
      draft = await showDialog<_PublishDraft>(
        context: context,
        builder: (_) => _PublishDialog(title: widget.studyTitle),
      );
      if (draft == null || !mounted) return;
    }
    setState(() => _publishing = true);
    try {
      final published = study.isQuizActive
          ? await _authoring.publishFrozen(
              studyId: widget.studyId,
              expectedQuizVersionId: study.quizVersionId!,
            )
          : await _authoring.publish(
              studyId: widget.studyId,
              title: draft!.title,
              tags: draft.tags,
              expectedQuizVersionId: study.quizVersionId,
            );
      if (!mounted) return;
      widget.onPublished();
      _showMessage(context.tr('questionPublished'));
      Navigator.pushReplacementNamed(
        context,
        '/v1/quizzes/${Uri.encodeComponent(published.id)}',
      );
    } on QuestionAuthoringException catch (error) {
      if (mounted) {
        _showMessage(
          context.trParams('questionPublishError', {
            'status': '${error.statusCode}',
          }),
        );
      }
    } on FormatException {
      if (mounted) _showMessage(context.tr('questionResponseInvalid'));
    } catch (_) {
      if (mounted) _showMessage(context.tr('errorGeneric'));
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  Future<void> _takeOwnedQuiz() async {
    try {
      final study = await _studyApi.get(widget.studyId);
      if (!mounted) return;
      if (study.quizId.isEmpty) {
        _showMessage(context.tr('questionListEmpty'));
        return;
      }
      await Navigator.pushNamed(
        context,
        '/v1/quizzes/${Uri.encodeComponent(study.quizId)}?take=true',
      );
    } catch (_) {
      if (mounted) _showMessage(context.tr('questionLoadError'));
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPadding = screenWidth < 600 ? 16.0 : 28.0;

    return Scaffold(
      appBar: WorkspaceShellScope.contains(context)
          ? null
          : AppBar(title: Text(context.tr('quizComposeTitle'))),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1360),
          child: FutureBuilder<List<AuthoringQuestionPreview>>(
            future: _questions,
            builder: (context, snapshot) {
              final questions =
                  snapshot.data ?? const <AuthoringQuestionPreview>[];
              final selectedIndex = questions.indexWhere(
                (q) => q.id == _selectedQuestionId,
              );
              final index = selectedIndex < 0 ? 0 : selectedIndex;
              final waiting =
                  snapshot.connectionState == ConnectionState.waiting;

              return LayoutBuilder(
                builder: (context, bounds) {
                  final wide = bounds.maxWidth >= 1024;
                  final mainColumn = _buildMainColumn(
                    context,
                    snapshot: snapshot,
                    questions: questions,
                    index: index,
                  );
                  final railColumn = _buildActionRail(
                    context,
                    hasQuestions: questions.isNotEmpty,
                    waiting: waiting,
                  );

                  return SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      screenWidth < 600 ? 16 : 24,
                      horizontalPadding,
                      32,
                    ),
                    child: wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 7, child: mainColumn),
                              const SizedBox(width: 24),
                              SizedBox(width: 340, child: railColumn),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              mainColumn,
                              const SizedBox(height: 20),
                              railColumn,
                            ],
                          ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildMainColumn(
    BuildContext context, {
    required AsyncSnapshot<List<AuthoringQuestionPreview>> snapshot,
    required List<AuthoringQuestionPreview> questions,
    required int index,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final semantic = SemanticPalette.of(context);
    final study = _currentStudy;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.studyTitle,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          context.tr(
            study?.isQuizActive == true
                ? 'quizActiveNotice'
                : 'quizComposeDescription',
          ),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 14),
        if (_loadingStudy) const LinearProgressIndicator(),
        if (!_loadingStudy &&
            (study == null ||
                (!study.isQuizDraft &&
                    !study.isQuizActive &&
                    !study.canAdoptDraft)))
          _StatusCard(
            message: context.tr('quizStateUnavailable'),
            action: TextButton(
              onPressed: _refreshStudy,
              child: Text(context.tr('retry')),
            ),
          ),
        if (study != null &&
            (study.isQuizDraft || study.isQuizActive || study.canAdoptDraft))
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _StatusPill(
                icon: study.isQuizActive
                    ? Icons.check_circle_outline
                    : Icons.edit_note,
                label: context.tr(
                  study.isQuizActive ? 'quizActive' : 'quizDraft',
                ),
                foreground: study.isQuizActive
                    ? semantic.positive
                    : semantic.info,
                background: study.isQuizActive
                    ? semantic.positiveBg
                    : semantic.infoBg,
                border: study.isQuizActive
                    ? semantic.positiveBorder
                    : semantic.infoBorder,
              ),
              if (study.answerKnowledgeKnown)
                _StatusPill(
                  icon: Icons.visibility_outlined,
                  label: context.tr('quizPracticeOnly'),
                  foreground: semantic.warning,
                  background: semantic.warningBg,
                  border: semantic.warningBorder,
                )
              else
                _StatusPill(
                  icon: Icons.visibility_off_outlined,
                  label: context.tr('quizAnswersHiddenBadge'),
                  foreground: semantic.positive,
                  background: semantic.positiveBg,
                  border: semantic.positiveBorder,
                ),
            ],
          ),
        const SizedBox(height: 20),
        if (snapshot.connectionState == ConnectionState.waiting)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (snapshot.hasError)
          _StatusCard(
            message: context.tr('questionLoadError'),
            action: TextButton(
              onPressed: _reloadQuestions,
              child: Text(context.tr('retry')),
            ),
          )
        else if (questions.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('questionListTitle'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.tr('questionListEmpty'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          )
        else ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    key: ValueKey('authoring-question-$index'),
                    initialValue: questions[index].id,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: context.tr('questionListTitle'),
                    ),
                    items: [
                      for (var i = 0; i < questions.length; i++)
                        DropdownMenuItem(
                          value: questions[i].id,
                          child: Text(
                            '${i + 1}. ${questions[i].prompt}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (id) => setState(() => _selectedQuestionId = id),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        key: const Key('authoring-previous-question'),
                        tooltip: context.tr('previous'),
                        onPressed: index > 0
                            ? () => setState(
                                () => _selectedQuestionId =
                                    questions[index - 1].id,
                              )
                            : null,
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Text(
                        '${index + 1} / ${questions.length}',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      IconButton(
                        key: const Key('authoring-next-question'),
                        tooltip: context.tr('next'),
                        onPressed: index + 1 < questions.length
                            ? () => setState(
                                () => _selectedQuestionId =
                                    questions[index + 1].id,
                              )
                            : null,
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _QuestionCard(
            question: questions[index],
            onEdit:
                !_canEdit ||
                    _editing ||
                    questions[index].sourceScope ==
                        'reused_public_question_version'
                ? null
                : () => _editQuestion(questions[index]),
          ),
        ],
      ],
    );
  }

  Widget _buildActionRail(
    BuildContext context, {
    required bool hasQuestions,
    required bool waiting,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final semantic = SemanticPalette.of(context);
    final study = _currentStudy;
    final cards = <Widget>[];

    if (study?.isQuizActive == true) {
      cards.add(
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.icon(
                  onPressed: _takeOwnedQuiz,
                  icon: const Icon(Icons.play_arrow),
                  label: Text(context.tr('authoringTakeQuiz')),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_canEdit) {
      cards.add(
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.auto_awesome, size: 20, color: semantic.info),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.tr('authoringGenerate'),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  context.tr('authoringGenerateCardBody'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () => Navigator.pushNamed(
                    context,
                    '/v1/studies/${Uri.encodeComponent(widget.studyId)}?intent=authoring',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: semantic.info,
                    side: BorderSide(color: semantic.infoBorder),
                  ),
                  icon: const Icon(Icons.auto_awesome),
                  label: Text(context.tr('authoringGenerate')),
                ),
              ],
            ),
          ),
        ),
      );

      cards.add(
        Card(
          key: const Key('authoring-public-bank-card'),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.library_books_outlined,
                      size: 20,
                      color: semantic.positive,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.tr('reusePublicQuestions'),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  context.tr('authoringPublicBankCardBody'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  key: const Key('open-public-question-picker'),
                  onPressed: _openPublicQuestionPicker,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: semantic.positive,
                    side: BorderSide(color: semantic.positiveBorder),
                  ),
                  icon: const Icon(Icons.playlist_add),
                  label: Text(context.tr('reusePublicQuestions')),
                ),
              ],
            ),
          ),
        ),
      );

      cards.add(
        Card(
          key: const Key('authoring-manual-card'),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
            side: BorderSide(color: semantic.warningBorder),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.edit_note_outlined,
                      size: 20,
                      color: semantic.warning,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.tr('authoringTools'),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  context.tr('authoringManualPracticeCaption'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: semantic.warning,
                  ),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () => _editQuestion(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: scheme.onSurface,
                    side: BorderSide(color: scheme.outlineVariant),
                  ),
                  icon: const Icon(Icons.add),
                  label: Text(context.tr('addManualQuestion')),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _importCsv,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: scheme.onSurface,
                    side: BorderSide(color: scheme.outlineVariant),
                  ),
                  icon: const Icon(Icons.upload_file_outlined),
                  label: Text(context.tr('importCsv')),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final hasLifecycleActions =
        study?.canAdoptDraft == true ||
        _canEdit ||
        study?.canFinalizeQuiz == true ||
        study?.canPublishQuiz == true;

    if (hasLifecycleActions) {
      final lifecycleButtons = <Widget>[];
      if (study?.canAdoptDraft == true) {
        lifecycleButtons.add(
          FilledButton.icon(
            onPressed: _changingLifecycle ? null : _adoptDraft,
            icon: const Icon(Icons.edit_note),
            label: Text(context.tr('quizContinueDraft')),
          ),
        );
      }
      if (study?.canFinalizeQuiz == true) {
        lifecycleButtons.add(
          FilledButton.icon(
            onPressed: _changingLifecycle ? null : _finishQuiz,
            icon: const Icon(Icons.check_circle_outline),
            label: Text(context.tr('quizFinish')),
          ),
        );
      }
      if (study?.canPublishQuiz == true) {
        lifecycleButtons.add(
          OutlinedButton.icon(
            onPressed: _publishing || waiting || !hasQuestions
                ? null
                : _publish,
            style: OutlinedButton.styleFrom(
              foregroundColor: scheme.onSurface,
              side: BorderSide(color: scheme.outlineVariant),
            ),
            icon: _publishing
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.public),
            label: Text(context.tr('publishQuestionSet')),
          ),
        );
      }

      cards.add(
        Card(
          key: const Key('authoring-lifecycle-card'),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.tr('authoringLifecycleTitle'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (_canEdit) ...[
                  const SizedBox(height: 6),
                  Text(
                    context.tr('quizDraftSaved'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                for (var i = 0; i < lifecycleButtons.length; i++) ...[
                  SizedBox(height: i == 0 ? 14 : 12),
                  lifecycleButtons[i],
                ],
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(height: 16),
          cards[i],
        ],
      ],
    );
  }
}

class _DisclosureDecision {
  const _DisclosureDecision({
    required this.confirmed,
    required this.dontShowAgain,
  });

  final bool confirmed;
  final bool dontShowAgain;
}

class _AnswerDisclosureDialog extends StatefulWidget {
  const _AnswerDisclosureDialog({
    required this.titleKey,
    required this.bodyKey,
    required this.confirmKey,
  });

  final String titleKey;
  final String bodyKey;
  final String confirmKey;

  @override
  State<_AnswerDisclosureDialog> createState() =>
      _AnswerDisclosureDialogState();
}

class _AnswerDisclosureDialogState extends State<_AnswerDisclosureDialog> {
  bool _dontShowAgain = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticPalette.of(context);
    return AlertDialog(
      title: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: semantic.warningBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: semantic.warningBorder),
            ),
            child: Icon(
              Icons.warning_amber_rounded,
              color: semantic.warning,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(context.tr(widget.titleKey))),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.tr(widget.bodyKey), style: theme.textTheme.bodyMedium),
            const SizedBox(height: 16),
            CheckboxListTile(
              key: const Key('answer-disclosure-suppress-checkbox'),
              value: _dontShowAgain,
              onChanged: (value) =>
                  setState(() => _dontShowAgain = value == true),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                context.tr('answerDisclosureSuppressCheckbox'),
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(
            const _DisclosureDecision(confirmed: false, dontShowAgain: false),
          ),
          child: Text(context.tr('cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(
            _DisclosureDecision(confirmed: true, dontShowAgain: _dontShowAgain),
          ),
          child: Text(context.tr(widget.confirmKey)),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.icon,
    required this.label,
    required this.foreground,
    required this.background,
    required this.border,
  });

  final IconData icon;
  final String label;
  final Color foreground;
  final Color background;
  final Color border;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: border),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: foreground),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: foreground,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({required this.question, required this.onEdit});

  final AuthoringQuestionPreview question;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final semantic = SemanticPalette.of(context);
    final isReused = question.sourceScope == 'reused_public_question_version';
    final isAi = question.origin == 'generated_with_cortex';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    question.prompt,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                if (isReused)
                  Container(
                    key: const Key('reused-question-badge'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.lock_outline,
                          size: 14,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          context.tr('reusedQuestionBadge'),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  IconButton(
                    tooltip: context.tr('editQuestion'),
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined),
                  ),
              ],
            ),
            if (question.visualSpec != null) ...[
              const SizedBox(height: 16),
              QuestionVisualSpecView(visualSpec: question.visualSpec!),
            ],
            const SizedBox(height: 16),
            for (final option in question.alternatives)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: scheme.outlineVariant.withValues(alpha: 0.7),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.radio_button_unchecked,
                          size: 18,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          option.id == null
                              ? '• ${option.text}'
                              : '${option.id!.toUpperCase()}. ${option.text}',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: isAi ? semantic.infoBg : scheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isAi ? semantic.infoBorder : scheme.outlineVariant,
                    ),
                  ),
                  child: Text(
                    context.trParams('questionOriginLabel', {
                      'origin': _originLabel(context, question.origin),
                    }),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isAi ? semantic.info : scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (question.visuals.isNotEmpty)
                  Text(
                    context.trParams('questionVisualSavedCount', {
                      'count': '${question.visuals.length}',
                    }),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _originLabel(BuildContext context, String origin) => switch (origin) {
  'generated_with_cortex' => context.tr('originAppGeneration'),
  'supplied_by_creator' => context.tr('originCreatorSupplied'),
  _ => context.tr('originUnknown'),
};

class _QuestionDraft {
  const _QuestionDraft({
    required this.language,
    required this.prompt,
    required this.alternatives,
    required this.correctId,
    required this.explanation,
    required this.citationRef,
  });

  final String language;
  final String prompt;
  final List<AuthoringAlternative> alternatives;
  final String correctId;
  final String explanation;
  final String citationRef;
}

class _QuestionEditorDialog extends StatefulWidget {
  const _QuestionEditorDialog({this.question});
  final AuthoringQuestion? question;

  @override
  State<_QuestionEditorDialog> createState() => _QuestionEditorDialogState();
}

class _QuestionEditorDialogState extends State<_QuestionEditorDialog> {
  late final _prompt = TextEditingController(text: widget.question?.prompt);
  late final _explanation = TextEditingController(
    text: widget.question?.explanation,
  );
  late final _citation = TextEditingController(
    text: widget.question?.citationRef,
  );
  late final List<String> _optionIds = widget.question == null
      ? List.generate(4, (index) => String.fromCharCode(97 + index))
      : widget.question!.alternatives.map((item) => item.id).toList();
  late final List<TextEditingController> _options = widget.question == null
      ? List.generate(_optionIds.length, (_) => TextEditingController())
      : widget.question!.alternatives
            .map((item) => TextEditingController(text: item.text))
            .toList();
  late String _language = widget.question?.language ?? 'en';
  late String _correctId = widget.question?.correctId ?? 'a';
  String? _validation;

  @override
  void dispose() {
    _prompt.dispose();
    _explanation.dispose();
    _citation.dispose();
    for (final option in _options) {
      option.dispose();
    }
    super.dispose();
  }

  void _save() {
    final alternatives = <AuthoringAlternative>[];
    for (var index = 0; index < _options.length; index++) {
      final text = _options[index].text.trim();
      if (text.isNotEmpty) {
        alternatives.add(
          AuthoringAlternative(id: _optionIds[index], text: text),
        );
      }
    }
    if (_prompt.text.trim().isEmpty || _explanation.text.trim().isEmpty) {
      setState(() => _validation = context.tr('questionRequiredFields'));
      return;
    }
    if (alternatives.length < 2 ||
        !alternatives.any((item) => item.id == _correctId)) {
      setState(() => _validation = context.tr('questionChoicesValidation'));
      return;
    }
    Navigator.of(context).pop(
      _QuestionDraft(
        language: _language,
        prompt: _prompt.text.trim(),
        alternatives: alternatives,
        correctId: _correctId,
        explanation: _explanation.text.trim(),
        citationRef: _citation.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeIds = _options
        .asMap()
        .entries
        .where((entry) => entry.value.text.trim().isNotEmpty)
        .map((entry) => _optionIds[entry.key])
        .toList();
    return AlertDialog(
      title: Text(
        context.tr(
          widget.question == null ? 'addManualQuestion' : 'editQuestion',
        ),
      ),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _language,
                decoration: InputDecoration(labelText: context.tr('language')),
                items: const [
                  DropdownMenuItem(value: 'en', child: Text('English')),
                  DropdownMenuItem(value: 'pt-BR', child: Text('Português')),
                  DropdownMenuItem(value: 'th', child: Text('ไทย')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _language = value);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _prompt,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: context.tr('questionPrompt'),
                ),
              ),
              const SizedBox(height: 10),
              for (var index = 0; index < _options.length; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextField(
                    controller: _options[index],
                    decoration: InputDecoration(
                      labelText: context.trParams('optionNumber', {
                        'letter': String.fromCharCode(65 + index),
                      }),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              DropdownButtonFormField<String>(
                initialValue: activeIds.contains(_correctId)
                    ? _correctId
                    : activeIds.firstOrNull,
                decoration: InputDecoration(
                  labelText: context.tr('correctChoice'),
                ),
                items: [
                  for (final id in activeIds)
                    DropdownMenuItem(value: id, child: Text(id.toUpperCase())),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _correctId = value);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _explanation,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: context.tr('explanation'),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _citation,
                decoration: InputDecoration(
                  labelText: context.tr('supportingSource'),
                ),
              ),
              if (_validation != null) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _validation!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.tr('cancel')),
        ),
        FilledButton(onPressed: _save, child: Text(context.tr('saveQuestion'))),
      ],
    );
  }
}

class _CsvImportDialog extends StatefulWidget {
  const _CsvImportDialog({required this.studyId, required this.service});
  final String studyId;
  final QuestionAuthoringService service;

  @override
  State<_CsvImportDialog> createState() => _CsvImportDialogState();
}

class _CsvImportDialogState extends State<_CsvImportDialog> {
  static const _sample =
      'language,prompt,option_a,option_b,option_c,option_d,correct_option,explanation,citation_ref\n'
      'en,Capital of France?,Paris,Lyon,Nice,Marseille,a,Paris is the capital,p.1';
  late final _csv = TextEditingController(text: _sample);
  CsvImportResult? _preview;
  String? _previewCsvText;
  bool _busy = false;
  bool _confirming = false;

  @override
  void dispose() {
    _csv.dispose();
    super.dispose();
  }

  Future<void> _previewCsv() async {
    final csvText = _csv.text;
    setState(() {
      _busy = true;
      _preview = null;
      _previewCsvText = null;
    });
    try {
      final result = await widget.service.previewCsv(
        studyId: widget.studyId,
        csvText: csvText,
      );
      if (mounted && _csv.text == csvText) {
        setState(() {
          _preview = result;
          _previewCsvText = csvText;
        });
      }
    } on QuestionAuthoringException catch (error) {
      if (mounted && _csv.text == csvText) {
        _message(
          context.trParams('csvRequestError', {
            'status': '${error.statusCode}',
          }),
        );
      }
    } catch (_) {
      if (mounted && _csv.text == csvText) {
        _message(context.tr('errorGeneric'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmImport() async {
    final current = _preview;
    final csvText = _previewCsvText;
    if (current == null ||
        csvText == null ||
        csvText != _csv.text ||
        current.invalidRows.isNotEmpty) {
      return;
    }
    setState(() {
      _busy = true;
      _confirming = true;
    });
    try {
      final result = await widget.service.confirmCsv(
        studyId: widget.studyId,
        csvText: csvText,
      );
      if (!mounted) return;
      if (result.previewOnly || result.invalidRows.isNotEmpty) {
        _message(context.tr('csvConfirmRejected'));
        return;
      }
      Navigator.of(context).pop(true);
    } on QuestionAuthoringException catch (error) {
      if (mounted) {
        _message(
          context.trParams('csvRequestError', {
            'status': '${error.statusCode}',
          }),
        );
      }
    } catch (_) {
      if (mounted) _message(context.tr('errorGeneric'));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _confirming = false;
        });
      }
    }
  }

  void _message(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.tr('importCsv')),
    content: SizedBox(
      width: 640,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr('csvColumnContract')),
            const SizedBox(height: 10),
            TextField(
              controller: _csv,
              enabled: !_confirming,
              minLines: 7,
              maxLines: 12,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              decoration: const InputDecoration(border: OutlineInputBorder()),
              onChanged: (_) => setState(() {
                _preview = null;
                _previewCsvText = null;
              }),
            ),
            if (_preview != null) ...[
              const SizedBox(height: 16),
              Text(
                context.trParams('csvValidRows', {
                  'count': '${_preview!.validRows.length}',
                }),
              ),
              for (final row in _preview!.validRows)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.check_circle_outline),
                  title: Text('${row.rowNumber}. ${row.prompt}'),
                  subtitle: Text(
                    '${row.language} · ${row.correctId.toUpperCase()}',
                  ),
                ),
              Text(
                context.trParams('csvInvalidRows', {
                  'count': '${_preview!.invalidRows.length}',
                }),
              ),
              for (final row in _preview!.invalidRows)
                ListTile(
                  dense: true,
                  leading: Icon(
                    Icons.error_outline,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: Text(
                    context.trParams('csvRowError', {
                      'row': '${row.rowNumber}',
                    }),
                  ),
                  subtitle: Text(row.error),
                ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.of(context).pop(false),
        child: Text(context.tr('cancel')),
      ),
      OutlinedButton(
        onPressed: _busy ? null : _previewCsv,
        child: Text(context.tr('previewCsv')),
      ),
      FilledButton(
        onPressed:
            _busy ||
                _preview == null ||
                _previewCsvText != _csv.text ||
                _preview!.validRows.isEmpty ||
                _preview!.invalidRows.isNotEmpty
            ? null
            : _confirmImport,
        child: Text(context.tr('confirmImport')),
      ),
    ],
  );
}

class _PublishDraft {
  const _PublishDraft({required this.title, required this.tags});
  final String title;
  final List<String> tags;
}

class _PublishDialog extends StatefulWidget {
  const _PublishDialog({required this.title});
  final String title;

  @override
  State<_PublishDialog> createState() => _PublishDialogState();
}

class _PublishDialogState extends State<_PublishDialog> {
  late final _title = TextEditingController(text: widget.title);
  final _tags = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    _tags.dispose();
    super.dispose();
  }

  void _confirm() {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    final tags = _tags.text
        .split(',')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
    Navigator.of(context).pop(_PublishDraft(title: title, tags: tags));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.tr('publishQuestionSet')),
    content: SizedBox(
      width: 480,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.tr('publishFinalWarning')),
          const SizedBox(height: 16),
          TextField(
            controller: _title,
            decoration: InputDecoration(labelText: context.tr('quizTitle')),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _tags,
            decoration: InputDecoration(
              labelText: context.tr('quizTags'),
              helperText: context.tr('quizTagsLimit'),
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.tr('cancel')),
      ),
      FilledButton(
        onPressed: _title.text.trim().isEmpty ? null : _confirm,
        child: Text(context.tr('publishFinal')),
      ),
    ],
  );
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.message, this.action});
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(child: Text(message)),
          if (action != null) action!,
        ],
      ),
    ),
  );
}
