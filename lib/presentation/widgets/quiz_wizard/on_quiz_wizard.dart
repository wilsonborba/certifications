import 'dart:async';
import 'dart:convert';

import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/models/quiz_wizard_data.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/models/study_selection.dart';
import 'package:certifications/domain/services/client_telemetry_service.dart';
import 'package:certifications/domain/services/draft_progress_store.dart';
import 'package:certifications/domain/models/generation.dart';
import 'package:certifications/domain/services/generation_api_service.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/presentation/components/attachment/app_bar.dart';
import 'package:certifications/presentation/components/quiz/futuristic_loading.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/desktop_quiz_wizard.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/mobile_quiz_wizard.dart';
import 'package:flutter/material.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:intl/intl.dart';

class OnQuizWizardScreen extends StatefulWidget {
  const OnQuizWizardScreen({
    super.key,
    required this.onGenerate,
    this.studyId,
    this.launchIntent = 'assessment',
    this.initialName,
    this.initialStep = 0,
    this.apiService,
    this.generationApi,
    this.progressStore,
    this.draft,
    this.inspectionTimeout = const Duration(seconds: 90),
  });

  /// Called after a generation job is durably created or resumed so the
  /// caller (dashboard) can reload its study list.
  final VoidCallback onGenerate;

  /// The draft study being resumed, if any. When set the wizard's current
  /// step is persisted against this id via [DraftProgressStore] as the user
  /// navigates, so a later "Resume" lands back on the same step.
  /// When set, study creation is skipped — we upload directly to this id.
  final String? studyId;
  final String launchIntent;

  /// Pre-fills the topic step, e.g. when resuming a draft study.
  final String? initialName;

  /// Wizard step (0-3) to land on when opened, e.g. the step a draft study
  /// was left on.
  final int initialStep;

  /// Optional service and draft seams for isolated review and contract tests.
  final StudyApiService? apiService;
  final GenerationApiService? generationApi;
  final DraftProgressStore? progressStore;
  final QuizWizardData? draft;

  /// Total bound includes preparing selected uploads and the request-scoped check.
  final Duration inspectionTimeout;

  @override
  State<OnQuizWizardScreen> createState() => _OnQuizWizardScreenState();
}

class _InspectionMetricAggregate {
  int applicableSources = 0;
  int measuredSources = 0;
  int unknownSources = 0;
  num total = 0;

  bool get isApplicable => applicableSources > 0;

  void add(Object? value, {required bool integerOnly}) {
    applicableSources++;
    if (value is! num ||
        !value.isFinite ||
        value < 0 ||
        (integerOnly && value % 1 != 0)) {
      unknownSources++;
      return;
    }
    measuredSources++;
    total += value;
  }

  void clear() {
    applicableSources = 0;
    measuredSources = 0;
    unknownSources = 0;
    total = 0;
  }
}

class _OnQuizWizardScreenState extends State<OnQuizWizardScreen> {
  late final _api = widget.apiService ?? StudyApiService();
  late final _generationApi = widget.generationApi ?? GenerationApiService();
  late final _progressStore =
      widget.progressStore ?? DraftProgressStore.instance;

  late final wizardData =
      widget.draft ??
      (QuizWizardData()
        ..name = widget.initialName ?? ''
        ..currentStep = widget.initialStep.clamp(0, 3));

  GenerationJob? _serverGeneration;
  String? _existingQuizId;
  bool _generating = false;
  bool _analyzingSources = false;
  bool _analysisComplete = false;
  bool _analysisHadErrors = false;
  Timer? _inspectionDeadline;
  String? _inspectionSelection;
  final Map<AttachedFile, Future<StudySource>> _pendingUploads = {};
  String? _analysisStatus;
  final _InspectionMetricAggregate _pdfPageCounts =
      _InspectionMetricAggregate();
  final _InspectionMetricAggregate _textCharacterCounts =
      _InspectionMetricAggregate();
  final _InspectionMetricAggregate _wavDurations = _InspectionMetricAggregate();
  int _analysisRunId = 0;
  Completer<void>? _analysisAbort;
  ModalRoute<dynamic>? _observedRoute;
  Animation<double>? _routeAnimation;
  Animation<double>? _routeCoverAnimation;
  String? _activeStudyId;
  int _studyLoadGeneration = 0;
  int _selectionSyncGeneration = 0;
  bool _ownerStudyConfirmed = false;
  bool _createdDraftInThisSession = false;
  final Set<AttachedFile> _hydratedSelectionFiles = Set.identity();
  final Map<AttachedFile, String> _selectionDigestCache = Map.identity();
  Set<String> _knownLocalSourceDigests = {};
  Future<void> _selectionMetadataTail = Future.value();
  int _generateStep = 0; // tracks which pipeline step is currently running
  String? _generateError;

  double? _uploadProgress;
  int _uploadFileIndex = 0;
  Future<void>? _draftPreparation;

  @override
  void initState() {
    super.initState();
    _activeStudyId = widget.studyId;
    wizardData.addListener(_persistDraftState);
    if (widget.studyId != null) {
      _loadExistingStudy(widget.studyId!);
    }
  }

  @override
  void didUpdateWidget(covariant OnQuizWizardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.studyId == widget.studyId) return;

    // The same wizard State can be reused for another draft by a parent. Stop
    // any read/metadata sync for the old id from authorizing a restore into the
    // newly selected study.
    _studyLoadGeneration++;
    _selectionSyncGeneration++;
    _ownerStudyConfirmed = false;
    _serverGeneration = null;
    _existingQuizId = null;
    _createdDraftInThisSession = false;
    _activeStudyId = widget.studyId;
    _hydratedSelectionFiles.clear();
    _selectionDigestCache.clear();
    _knownLocalSourceDigests = {};
    if (widget.studyId != null) _loadExistingStudy(widget.studyId!);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (identical(route, _observedRoute)) return;
    _routeAnimation?.removeStatusListener(_handleRouteAnimation);
    _routeCoverAnimation?.removeStatusListener(_handleCoverAnimation);
    _observedRoute = route;
    _routeAnimation = route?.animation;
    _routeCoverAnimation = route?.secondaryAnimation;
    _routeAnimation?.addStatusListener(_handleRouteAnimation);
    _routeCoverAnimation?.addStatusListener(_handleCoverAnimation);
  }

  void _handleRouteAnimation(AnimationStatus status) {
    if (status == AnimationStatus.reverse) _cancelSourceInspection();
  }

  void _handleCoverAnimation(AnimationStatus status) {
    if (status == AnimationStatus.forward) _cancelSourceInspection();
  }

  void _cancelSourceInspection({String? status}) {
    final abort = _analysisAbort;
    if (abort == null || abort.isCompleted) return;
    _analysisRunId++;
    _inspectionDeadline?.cancel();
    abort.complete();
    if (mounted && _analyzingSources) {
      setState(() {
        _analyzingSources = false;
        _analysisStatus = status;
      });
    }
  }

  bool _canContinueInspection(int runId, Completer<void> abort) {
    if (!mounted || runId != _analysisRunId || abort.isCompleted) return false;
    if (_observedRoute?.isCurrent == false) {
      _cancelSourceInspection();
      return false;
    }
    return true;
  }

  int? _nonNegativeInteger(Object? value) {
    if (value is! num || !value.isFinite || value < 0 || value % 1 != 0) {
      return null;
    }
    return value.toInt();
  }

  void _recordInspectedSource(StudyAnalysisEvent event) {
    final mimeType = (event.data['mime_type'] as String? ?? '').toLowerCase();
    final sourceKind = (event.data['source_kind'] as String? ?? '')
        .toLowerCase();
    if (mimeType == 'application/pdf') {
      _pdfPageCounts.add(event.data['page_count'], integerOnly: true);
    }
    if (mimeType.startsWith('text/') || sourceKind == 'report') {
      _textCharacterCounts.add(
        event.data['text_char_count'],
        integerOnly: true,
      );
    }
    if (const {'audio/wav', 'audio/x-wav', 'audio/wave'}.contains(mimeType)) {
      _wavDurations.add(event.data['duration_seconds'], integerOnly: false);
    }
  }

  String _formatInspectionMetric(
    BuildContext context,
    String labelKey,
    _InspectionMetricAggregate metric, {
    bool isDuration = false,
  }) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final format = isDuration
        ? NumberFormat('0.######', locale)
        : NumberFormat.decimalPattern(locale);
    final formattedTotal = format.format(metric.total);
    final value = switch ((metric.measuredSources, metric.unknownSources)) {
      (0, _) => context.tr('sourceInspectionUnknown'),
      (_, 0) => formattedTotal,
      (_, final unknownCount) =>
        context.trParams('sourceInspectionPartialMetric', {
          'value': formattedTotal,
          'count': NumberFormat.decimalPattern(locale).format(unknownCount),
        }),
    };
    return context.trParams(labelKey, {'value': value});
  }

  Future<void> _loadExistingStudy(String studyId) async {
    final generation = ++_studyLoadGeneration;
    try {
      final study = await _api.get(studyId);
      if (!mounted ||
          generation != _studyLoadGeneration ||
          _activeStudyId != studyId) {
        return;
      }
      _ownerStudyConfirmed = true;
      _serverGeneration = study.latestGeneration;
      _existingQuizId = study.quizId.isEmpty ? null : study.quizId;
      if (wizardData.name.isEmpty && study.name.isNotEmpty) {
        wizardData.name = study.name;
      }
      wizardData.applyPreparedConfig(study.preparedConfig);
      wizardData.setAccountQuota(
        usedBytes: study.accountUsedBytes,
        maxBytes: study.accountMaxBytes,
        fileLimitBytes: study.maxFileBytes,
        studyLimitBytes: study.maxStudyBytes,
      );
      wizardData.setExistingSources(study.sources);
      _scheduleSourceSelectionSync(studyId);
    } catch (_) {
      // Keep quota explicitly unavailable when the backend cannot provide it.
    }
  }

  Future<String?> _ensureStudyDraft() async {
    if (_activeStudyId != null) return _activeStudyId;
    final pending = _draftPreparation;
    if (pending != null) {
      await pending;
      return _activeStudyId;
    }
    final operation = () async {
      final study = await _api.create(wizardData.name);
      if (!mounted) return;
      _activeStudyId = study.id;
      _createdDraftInThisSession = true;
      wizardData.setAccountQuota(
        usedBytes: study.accountUsedBytes,
        maxBytes: study.accountMaxBytes,
        fileLimitBytes: study.maxFileBytes,
        studyLimitBytes: study.maxStudyBytes,
      );
      wizardData.setExistingSources(study.sources);
      _progressStore.saveStep(study.id, wizardData.currentStep);
      _progressStore.saveVisibility(study.id, wizardData.visibility);
      _scheduleSourceSelectionSync(study.id);
    }();
    _draftPreparation = operation;
    try {
      await operation;
      return _activeStudyId;
    } finally {
      if (identical(_draftPreparation, operation)) _draftPreparation = null;
    }
  }

  String get _selectedMaterial => jsonEncode([
    for (final source in wizardData.existingSources)
      [source.id, source.selectionKind, source.selectionSpec],
    for (final file in wizardData.attachedFiles)
      [
        file.name,
        file.sizeBytes,
        file.isWholeDocument,
        file.selectionKind,
        file.selectionSpec,
      ],
  ]);

  void _persistDraftState() {
    if (_inspectionSelection != null &&
        _inspectionSelection != _selectedMaterial) {
      _inspectionSelection = null;
      _analysisComplete = false;
      _cancelSourceInspection(status: context.tr('sourceInspectionCancelled'));
      _analysisStatus = null;
    }
    if (_analyzingSources && wizardData.currentStep != 3) {
      _cancelSourceInspection(status: context.tr('sourceInspectionCancelled'));
    }
    final studyId = _activeStudyId;
    if (studyId != null) {
      _progressStore.saveStep(studyId, wizardData.currentStep);
      _progressStore.saveVisibility(studyId, wizardData.visibility);
      _scheduleSourceSelectionSync(studyId);
    }
  }

  void _scheduleSourceSelectionSync(String studyId) {
    final generation = ++_selectionSyncGeneration;
    _selectionMetadataTail = _selectionMetadataTail
        .then((_) => _syncSourceSelectionMetadata(studyId, generation))
        .catchError((Object _) {});
  }

  bool _canSyncSourceSelections(String studyId, int generation) =>
      mounted &&
      _activeStudyId == studyId &&
      generation == _selectionSyncGeneration &&
      (_ownerStudyConfirmed || _createdDraftInThisSession);

  Future<void> _syncSourceSelectionMetadata(
    String studyId,
    int generation,
  ) async {
    if (!_canSyncSourceSelections(studyId, generation)) return;

    var savedSelections = const <DraftSourceSelection>[];
    final selectedFiles = wizardData.attachedFiles
        .where((file) => file.remoteSourceId == null)
        .toList(growable: false);
    final digests = <AttachedFile, String>{};
    final digestCounts = <String, int>{};
    for (final file in selectedFiles) {
      final digest = _selectionDigestCache.putIfAbsent(
        file,
        () => StudySelection.contentDigest(file.bytes, kind: file.kind),
      );
      digests[file] = digest;
      digestCounts.update(digest, (count) => count + 1, ifAbsent: () => 1);
    }

    if (_ownerStudyConfirmed) {
      savedSelections = await _progressStore.getSourceSelections(studyId);
      if (!_canSyncSourceSelections(studyId, generation)) return;
      final entriesByDigest = {
        for (final entry in savedSelections) entry.contentDigest: entry,
      };
      final restore = <(AttachedFile, String, String)>[];
      for (final file in selectedFiles) {
        if (!_hydratedSelectionFiles.add(file)) continue;
        // A user may open the selector and begin editing while the saved
        // metadata read is pending. Only apply a restoration to a newly
        // reselected file that is still at its untouched whole-document
        // default; never overwrite an in-flight user edit.
        if (!file.isWholeDocument ||
            file.selectionKind != 'all' ||
            file.selectionSpec.isNotEmpty) {
          continue;
        }
        final digest = digests[file]!;
        if (digestCounts[digest] != 1) continue;
        final entry = entriesByDigest[digest];
        if (entry == null) continue;
        final expectedKind = switch (file.kind.toLowerCase()) {
          'pdf' => 'pages',
          'txt' || 'md' || 'csv' => 'passages',
          'mp3' || 'wav' || 'm4a' => 'intervals',
          _ => null,
        };
        if (entry.kind != expectedKind) continue;
        final canonical = switch (entry.kind) {
          'pages' => StudySelection.pages(
            entry.spec,
            pageCount: file.totalPages,
          ),
          'passages' => StudySelection.passage(
            entry.spec,
            StudySelection.normalizeText(utf8.decode(file.bytes)),
          ),
          'intervals' => StudySelection.audio(entry.spec),
          _ => null,
        };
        if (canonical != entry.spec) continue;
        restore.add((file, entry.kind, entry.spec));
      }
      if (!_canSyncSourceSelections(studyId, generation)) return;
      wizardData.restoreFileSelections(restore);
      // Restoring notifies the wizard listener, which schedules the next
      // serialized sync. That pass persists the restored snapshot.
      if (generation != _selectionSyncGeneration) return;
    }

    if (!_canSyncSourceSelections(studyId, generation)) return;
    final entriesByDigest = {
      for (final entry in savedSelections) entry.contentDigest: entry,
    };
    // Keep metadata for files that have not been reselected yet. A refresh
    // starts with no local bytes, and the user may reselect several sources
    // one at a time. Only a digest present in the current draft can replace or
    // clear its prior selection.
    for (final removedDigest in _knownLocalSourceDigests.difference(
      digests.values.toSet(),
    )) {
      entriesByDigest.remove(removedDigest);
    }
    for (final file in selectedFiles) {
      final digest = digests[file]!;
      if (digestCounts[digest] != 1 || file.isWholeDocument) {
        entriesByDigest.remove(digest);
        continue;
      }
      final spec = _canonicalSelection(file);
      if (spec.isEmpty) {
        entriesByDigest.remove(digest);
        continue;
      }
      entriesByDigest[digest] = DraftSourceSelection(
        contentDigest: digest,
        kind: file.selectionKind,
        spec: spec,
      );
    }
    if (!_canSyncSourceSelections(studyId, generation)) return;
    await _progressStore.saveSourceSelections(studyId, entriesByDigest.values);
    if (_canSyncSourceSelections(studyId, generation)) {
      _knownLocalSourceDigests = digests.values.toSet();
    }
  }

  @override
  void dispose() {
    _inspectionDeadline?.cancel();
    _routeAnimation?.removeStatusListener(_handleRouteAnimation);
    _routeCoverAnimation?.removeStatusListener(_handleCoverAnimation);
    final abort = _analysisAbort;
    if (abort != null && !abort.isCompleted) abort.complete();
    _analysisRunId++;
    wizardData.removeListener(_persistDraftState);
    wizardData.dispose();
    super.dispose();
  }

  /// Matches the Rust API's content-type allowlist for uploaded sources.
  String _mimeType(String kind) {
    switch (kind.toLowerCase()) {
      case 'pdf':
        return 'application/pdf';
      case 'docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case 'xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      case 'csv':
        return 'text/csv';
      case 'md':
        return 'text/markdown';
      case 'png':
        return 'image/png';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'webp':
        return 'image/webp';
      case 'mp3':
        return 'audio/mpeg';
      case 'wav':
        return 'audio/wav';
      case 'm4a':
        return 'audio/mp4';
      case 'txt':
      default:
        return 'text/plain';
    }
  }

  Future<void> _uploadAttachedFiles(
    String studyId, {
    bool Function()? shouldContinue,
  }) async {
    bool canContinue() => mounted && (shouldContinue?.call() ?? true);

    for (var index = 0; index < wizardData.attachedFiles.length; index++) {
      if (!canContinue()) return;
      final file = wizardData.attachedFiles[index];
      setState(() {
        _uploadFileIndex = index;
        _uploadProgress = null;
      });
      final selectionKind = file.isWholeDocument ? 'all' : file.selectionKind;
      final selectionSpec = file.isWholeDocument
          ? ''
          : _canonicalSelection(file);
      if (!file.isWholeDocument && selectionSpec.isEmpty) {
        throw const FormatException('Invalid source selection');
      }
      var source = file.remoteSourceId == null
          ? await _pendingUploads.putIfAbsent(
              file,
              () => _api
                  .upload(
                    studyId: studyId,
                    filename: file.name,
                    bytes: file.bytes,
                    mimeType: _mimeType(file.kind),
                    onProgress: (progress) {
                      if (!canContinue()) return;
                      setState(() => _uploadProgress = progress);
                    },
                  )
                  .whenComplete(() {
                    _pendingUploads.remove(file);
                  }),
            )
          : await _api.getSource(studyId, file.remoteSourceId!);
      file.remoteSourceId = source.id;
      if (!canContinue()) return;
      if (source.selectionKind != selectionKind ||
          source.selectionSpec != selectionSpec) {
        source = await _api.select(
          studyId: studyId,
          sourceId: source.id,
          kind: selectionKind,
          spec: selectionSpec,
        );
      }
      if (!canContinue()) return;
      file.remoteSourceId = source.id;
      wizardData.addExistingSource(source);
      final refreshed = await _api.get(studyId);
      if (!canContinue()) return;
      wizardData.setAccountQuota(
        usedBytes: refreshed.accountUsedBytes,
        maxBytes: refreshed.accountMaxBytes,
        fileLimitBytes: refreshed.maxFileBytes,
        studyLimitBytes: refreshed.maxStudyBytes,
      );
      wizardData.setExistingSources(refreshed.sources);
    }
  }

  String _canonicalSelection(AttachedFile file) {
    switch (file.selectionKind) {
      case 'pages':
        return StudySelection.pages(
              file.selectionSpec,
              pageCount: file.totalPages,
            ) ??
            '';
      case 'passages':
        return StudySelection.passage(
              file.selectionSpec,
              StudySelection.normalizeText(utf8.decode(file.bytes)),
            ) ??
            '';
      case 'intervals':
        return StudySelection.audio(file.selectionSpec) ?? '';
      default:
        return '';
    }
  }

  Future<void> _inspectSources() async {
    if (_analyzingSources || _generating) return;
    final runId = ++_analysisRunId;
    final abort = Completer<void>();
    _analysisAbort = abort;
    _inspectionDeadline?.cancel();
    _inspectionDeadline = Timer(widget.inspectionTimeout, () {
      if (_canContinueInspection(runId, abort)) {
        _cancelSourceInspection(status: context.tr('sourceInspectionTimeout'));
      }
    });
    setState(() {
      _analyzingSources = true;
      _analysisComplete = false;
      _analysisHadErrors = false;
      _inspectionSelection = null;
      _analysisStatus = context.tr('sourceInspectionStarting');
      _pdfPageCounts.clear();
      _textCharacterCounts.clear();
      _wavDurations.clear();
    });
    try {
      await _ensureStudyDraft();
      if (!_canContinueInspection(runId, abort)) return;
      final studyId = _activeStudyId;
      if (studyId == null) {
        throw const FormatException('Study draft unavailable');
      }
      if (wizardData.attachedFiles.any((file) => file.remoteSourceId == null)) {
        setState(() => _analysisStatus = context.tr('loadingUploadingFiles'));
      }
      await _uploadAttachedFiles(
        studyId,
        shouldContinue: () => _canContinueInspection(runId, abort),
      );
      if (!_canContinueInspection(runId, abort)) return;
      _inspectionSelection = _selectedMaterial;
      await _api.streamAnalysis(
        studyId,
        abortTrigger: abort.future,
        onEvent: (event) {
          if (!_canContinueInspection(runId, abort)) return;
          switch (event.name) {
            case 'stage':
              setState(
                () => _analysisStatus = context.tr('sourceInspectionRunning'),
              );
              break;
            case 'source_inspected':
              setState(() {
                _recordInspectedSource(event);
                _analysisStatus = context.tr('sourceInspectionRunning');
              });
              break;
            case 'error':
              _analysisHadErrors = true;
              setState(
                () => _analysisStatus = context.tr('sourceInspectionError'),
              );
              break;
            case 'complete':
              setState(() {
                _analysisComplete = true;
                final count = _nonNegativeInteger(
                  event.data['inspected_sources'],
                );
                final lines = <String>[
                  context.trParams('sourceInspectionComplete', {
                    'count': count == null
                        ? context.tr('sourceInspectionUnknown')
                        : NumberFormat.decimalPattern(
                            Localizations.localeOf(context).toLanguageTag(),
                          ).format(count),
                  }),
                  if (_pdfPageCounts.isApplicable)
                    _formatInspectionMetric(
                      context,
                      'sourceInspectionPdfPages',
                      _pdfPageCounts,
                    ),
                  if (_textCharacterCounts.isApplicable)
                    _formatInspectionMetric(
                      context,
                      'sourceInspectionTextCharacters',
                      _textCharacterCounts,
                    ),
                  if (_wavDurations.isApplicable)
                    _formatInspectionMetric(
                      context,
                      'sourceInspectionWavDuration',
                      _wavDurations,
                      isDuration: true,
                    ),
                ];
                _analysisStatus = [
                  if (_analysisHadErrors)
                    context.tr('sourceInspectionPartialFailure'),
                  ...lines,
                ].join('\n');
              });
              break;
          }
        },
      );
      if (!_canContinueInspection(runId, abort)) return;
      if (!_analysisComplete && mounted) {
        setState(() => _analysisStatus = context.tr('sourceInspectionError'));
      }
    } on StudyApiException catch (error) {
      if (!_canContinueInspection(runId, abort)) return;
      setState(() {
        _analysisStatus = error.statusCode == 404 || error.statusCode == 405
            ? context.tr('sourceInspectionUnavailable')
            : context.tr('sourceInspectionError');
      });
    } catch (_) {
      if (!_canContinueInspection(runId, abort)) return;
      setState(() => _analysisStatus = context.tr('sourceInspectionError'));
    } finally {
      if (identical(_analysisAbort, abort)) {
        _inspectionDeadline?.cancel();
        _analysisAbort = null;
      }
      if (mounted && runId == _analysisRunId) {
        setState(() => _analyzingSources = false);
      }
    }
  }

  Future<void> _generate() async {
    if (_generating) return;
    _cancelSourceInspection();
    final locale = Localizations.localeOf(context).languageCode;
    setState(() {
      _generating = true;
      _generateStep = 0;
      _generateError = null;
    });

    try {
      final studyId = await _ensureStudyDraft();
      if (studyId == null || !mounted) return;

      // Server discovery wins over a local pointer on another device. No POST on resume.
      if (_serverGeneration?.isActive == true) {
        await _openGeneration(studyId, _serverGeneration!.id);
        return;
      }
      // A browser refresh or navigation back must resume the existing server
      // job instead of creating a second generation request.
      String? replacesJobId;
      final savedJobId =
          _serverGeneration?.id ??
          await _progressStore.getGenerationJobId(studyId);
      if (savedJobId != null && savedJobId.isNotEmpty) {
        try {
          final existing = await _generationApi.get(savedJobId);
          if (existing.studyId != studyId) {
            throw const GenerationApiException(
              409,
              code: 'generation_study_mismatch',
            );
          }
          // Only this fresh Generate click may replace a confirmed terminal
          // provider failure. Unknown outcomes and resumable jobs retain their
          // existing identity, even without a device-local progress pointer.
          final knownTerminalFailure =
              existing.status == 'failed' &&
              const {
                'invalid_cortex_output',
                'cortex_failed',
              }.contains(existing.errorCode);
          final appendAfterCompletion =
              existing.status == 'completed' &&
              widget.launchIntent == 'authoring';
          if (!knownTerminalFailure && !appendAfterCompletion) {
            await _openGeneration(studyId, savedJobId);
            return;
          }
          // Preserve existing sources/work, but never reuse the previous
          // request's idempotency key for this explicitly requested new turn.
          replacesJobId = existing.id;
          await _progressStore.clearGenerationJobId(studyId);
        } on GenerationApiException catch (error) {
          if (error.statusCode != 404 ||
              const {
                'cortex_outcome_unknown',
                'cannot_resume_unknown_cortex_outcome',
              }.contains(_serverGeneration?.errorCode)) {
            rethrow;
          }
          await _progressStore.clearGenerationJobId(studyId);
        }
      }

      if (!mounted) return;
      setState(() => _generateStep = 1);
      await _uploadAttachedFiles(studyId);
      if (!mounted) return;
      setState(() => _generateStep = 2);

      // Persist before POST so a network timeout retries with the same key.
      var idempotencyKey = await _progressStore.getGenerationIdempotencyKey(
        studyId,
      );
      // Link this opaque key to the terminal turn it replaces. A retry after
      // a lost POST response must keep its new key even when the study snapshot
      // still points to the preceding failure/completed authoring turn.
      final replacementPrefix = replacesJobId == null
          ? ''
          : 'after-$replacesJobId:';
      if (idempotencyKey == null ||
          idempotencyKey.isEmpty ||
          (replacesJobId != null &&
              !idempotencyKey.startsWith(replacementPrefix))) {
        idempotencyKey =
            '$replacementPrefix${DateTime.now().microsecondsSinceEpoch}-generation';
        await _progressStore.saveGenerationIdempotencyKey(
          studyId,
          idempotencyKey,
        );
      }
      final language =
          wizardData.generationLanguage ??
          switch (locale) {
            'pt' => 'pt-BR',
            'th' => 'th',
            _ => 'en',
          };
      if (!mounted) return;
      final job = await _generationApi.start(
        studyId,
        StartGenerationRequest(
          language: language,
          count: wizardData.questionCount,
          launchIntent: widget.launchIntent,
          quizId: widget.launchIntent == 'authoring' ? _existingQuizId : null,
          idempotencyKey: idempotencyKey,
        ),
      );
      await _progressStore.saveGenerationJobId(studyId, job.id);
      await _progressStore.clearGenerationIdempotencyKey(studyId);
      await _progressStore.touch(studyId);
      await _openGeneration(studyId, job.id);
    } on StudyApiException catch (e, stack) {
      _showGenerateError(e.message, e.statusCode, e.requestId, stack);
    } on GenerationApiException catch (e, stack) {
      _showGenerateError(e.message, e.statusCode, null, stack);
    } catch (e, stack) {
      ClientTelemetryService.instance.reportHandledError(
        title: 'Quiz Wizard Unhandled Error',
        error: e.toString(),
        stackTrace: stack,
        errorCode: 'WIZARD_EXCEPTION',
        route: '/quiz_wizard',
        details: {'study_id': _activeStudyId},
      );
      if (mounted) {
        setState(() {
          _generating = false;
          _generateStep = 0;
          _generateError = context.tr('errorGeneric');
        });
      }
    }
  }

  Future<void> _openGeneration(String studyId, String jobId) async {
    if (!mounted) return;
    await _progressStore.saveGenerationJobId(studyId, jobId);
    await _progressStore.touch(studyId);
    if (!mounted) return;
    widget.onGenerate();
    await Navigator.pushReplacementNamed(
      context,
      '/v1/generations/${Uri.encodeComponent(jobId)}',
    );
  }

  void _showGenerateError(
    String? message,
    int statusCode,
    String? requestId,
    StackTrace stack,
  ) {
    ClientTelemetryService.instance.reportHandledError(
      title: 'Quiz Wizard Generation API Failure ($statusCode)',
      error: message ?? 'Generation request failed',
      stackTrace: stack,
      errorCode: 'GENERATION_API_$statusCode',
      requestId: requestId,
      route: '/quiz_wizard',
      details: {'status_code': statusCode, 'study_id': _activeStudyId},
    );
    if (!mounted) return;
    setState(() {
      _generating = false;
      _generateStep = 0;
      _generateError = statusCode == 402
          ? context.tr('errorPaymentRequired')
          : (message != null && message.isNotEmpty
                ? message
                : context.tr('errorGeneric'));
    });
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 768;

    // Show the futuristic loading overlay while the async generate sequence
    // (create study → upload files → ingest → navigate to session) is running.
    if (_generating) {
      return Scaffold(
        appBar: WorkspaceShellScope.contains(context)
            ? null
            : AttachmentAppBar(title: context.tr('wizardTitle')),
        endDrawer: WorkspaceShellScope.contains(context)
            ? null
            : const AttachmentSideMenu(),
        body: SafeArea(
          child: FuturisticLoading(
            currentStep: _generateStep,
            messages: [
              context.tr('loadingCreatingStudy'),
              context.tr('loadingUploadingFiles'),
              context.tr('generationStarting'),
            ],
            uploadProgress: _generateStep == 1 ? _uploadProgress : null,
            uploadFileIndex: _uploadFileIndex,
            uploadFileCount: wizardData.attachedFiles.length,
          ),
        ),
      );
    }

    final body = Padding(
      padding: const EdgeInsets.all(16.0),
      child: isDesktop
          ? DesktopQuizWizard(
              wizardData: wizardData,
              onPrepareSources: _ensureStudyDraft,
              studyApi: _api,
              onInspectSources: _inspectSources,
              isInspectingSources: _analyzingSources,
              onCancelInspection: () => _cancelSourceInspection(
                status: context.tr('sourceInspectionCancelled'),
              ),
              inspectionStatus: _analysisStatus,
              uploadProgress: _analyzingSources ? _uploadProgress : null,
              onGenerate: _generate,
              generateError: _generateError,
            )
          : MobileQuizWizard(
              wizardData: wizardData,
              onPrepareSources: _ensureStudyDraft,
              studyApi: _api,
              onInspectSources: _inspectSources,
              isInspectingSources: _analyzingSources,
              onCancelInspection: () => _cancelSourceInspection(
                status: context.tr('sourceInspectionCancelled'),
              ),
              inspectionStatus: _analysisStatus,
              uploadProgress: _analyzingSources ? _uploadProgress : null,
              onGenerate: _generate,
              generateError: _generateError,
            ),
    );
    if (WorkspaceShellScope.contains(context)) return body;
    return Scaffold(
      appBar: AttachmentAppBar(title: context.tr('wizardTitle')),
      endDrawer: const AttachmentSideMenu(),
      body: SafeArea(child: body),
    );
  }
}
