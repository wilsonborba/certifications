/// Answer-free public question projection. Source identities, when supplied by
/// older callers, remain optional; the current API supplies only a question ID
/// and immutable question-version ID, never fabricated origin quiz IDs.
class PublicQuestionCatalogItem {
  const PublicQuestionCatalogItem({
    this.id,
    required this.questionVersionId,
    this.originQuizId,
    this.originQuizVersionId,
    required this.quizTitle,
    required this.tags,
    required this.language,
    required this.origin,
    required this.prompt,
    required this.alternatives,
    this.visualSpec,
  });

  factory PublicQuestionCatalogItem.fromJson(Map<String, dynamic> json) {
    if (json.keys.any(_privateFields.contains)) {
      throw const FormatException('Public question contains private fields');
    }
    final raw = json['alternatives'];
    if (raw is! List) {
      throw const FormatException('Invalid public alternatives');
    }
    final alternatives = raw
        .map<String>((item) {
          // Retain text-only compatibility without creating alternative IDs.
          if (item is String) return item;
          if (item is! Map<String, dynamic> ||
              item.keys.any(_privateFields.contains)) {
            throw const FormatException('Unsafe public alternative');
          }
          _requiredString(item, 'id');
          return _requiredString(item, 'text');
        })
        .toList(growable: false);
    return PublicQuestionCatalogItem(
      id: _optionalString(json, 'id'),
      questionVersionId: _requiredString(json, 'question_version_id'),
      originQuizId: _optionalString(json, 'origin_quiz_id'),
      originQuizVersionId: _optionalString(json, 'origin_quiz_version_id'),
      quizTitle: _requiredString(
        json,
        json.containsKey('source_quiz_title')
            ? 'source_quiz_title'
            : 'quiz_title',
      ),
      tags: _requiredStringList(
        json,
        json.containsKey('source_quiz_tags') ? 'source_quiz_tags' : 'tags',
      ),
      language: _requiredString(json, 'language'),
      origin: _requiredString(json, 'origin'),
      prompt: _requiredString(json, 'prompt'),
      alternatives: List.unmodifiable(alternatives),
      visualSpec:
          json['visual_spec'] is Map && (json['visual_spec'] as Map).isNotEmpty
          ? Map<String, dynamic>.unmodifiable(
              (json['visual_spec'] as Map).cast<String, dynamic>(),
            )
          : null,
    );
  }

  static const _privateFields = {
    'answer',
    'answer_key',
    'correct_choice_index',
    'correct_id',
    'correct',
    'is_correct',
    'explanation',
    'citations',
    'source_ids',
    'source_content',
  };
  final String? id;
  final String questionVersionId;
  final String? originQuizId;
  final String? originQuizVersionId;
  final String quizTitle;
  final List<String> tags;
  final String language;
  final String origin;
  final String prompt;

  /// Text-only preview; correctness and other private fields are never retained.
  final List<String> alternatives;
  final Map<String, dynamic>? visualSpec;

  static String _requiredString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String || value.isEmpty) {
      throw FormatException('Expected $key');
    }
    return value;
  }

  static String? _optionalString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) return null;
    if (value is! String || value.isEmpty) {
      throw FormatException('Invalid $key');
    }
    return value;
  }

  static List<String> _requiredStringList(
    Map<String, dynamic> json,
    String key,
  ) {
    final value = json[key];
    if (value is! List || value.any((item) => item is! String)) {
      throw FormatException('Expected string list $key');
    }
    return List.unmodifiable(value.cast<String>());
  }
}

class PublicQuestionCatalogPage {
  const PublicQuestionCatalogPage({
    required this.items,
    required this.limit,
    required this.offset,
    required this.hasMore,
    this.total,
  });
  factory PublicQuestionCatalogPage.fromJson(Map<String, dynamic> json) {
    final raw = json['items'],
        limit = json['limit'],
        offset = json['offset'],
        more = json['has_more'],
        rawTotal = json['total'];
    if (raw is! List ||
        limit is! int ||
        limit < 1 ||
        limit > 50 ||
        offset is! int ||
        offset < 0 ||
        more is! bool ||
        (rawTotal != null && (rawTotal is! int || rawTotal < 0))) {
      throw const FormatException('Invalid public question page');
    }
    return PublicQuestionCatalogPage(
      items: List.unmodifiable(
        raw.map((item) {
          if (item is! Map<String, dynamic>) {
            throw const FormatException('Invalid public question');
          }
          return PublicQuestionCatalogItem.fromJson(item);
        }),
      ),
      limit: limit,
      offset: offset,
      hasMore: more,
      total: rawTotal as int?,
    );
  }
  final List<PublicQuestionCatalogItem> items;
  final int limit;
  final int offset;
  final bool hasMore;
  final int? total;
}

class PublicQuestionReuseResult {
  const PublicQuestionReuseResult({
    required this.quizId,
    required this.quizVersionId,
    required this.addedCount,
    required this.alreadyPresentCount,
    required this.totalQuestionCount,
  });
  factory PublicQuestionReuseResult.fromJson(Map<String, dynamic> json) {
    int count(String key) {
      final value = json[key];
      if (value is! int || value < 0) throw FormatException('Invalid $key');
      return value;
    }

    final added = count('added_count'),
        id = json['quiz_id'],
        version = json['quiz_version_id'];
    if (id is! String ||
        (added > 0 && id.isEmpty) ||
        (version != null && (version is! String || version.isEmpty)) ||
        (added > 0 && version == null)) {
      throw const FormatException('Invalid reuse identity/version');
    }
    return PublicQuestionReuseResult(
      quizId: id,
      quizVersionId: version as String?,
      addedCount: added,
      alreadyPresentCount: count('already_present_count'),
      totalQuestionCount: count('total_question_count'),
    );
  }
  final String quizId;
  final String? quizVersionId;
  final int addedCount;
  final int alreadyPresentCount;
  final int totalQuestionCount;
}
