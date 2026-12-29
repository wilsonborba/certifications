import 'package:certifications/dal/local/local_source_adapter.dart';
import 'package:certifications/core/routes.dart';

/// Describes a quiz an anonymous visitor was trying to take (via a shared
/// link, or by tapping start on a public quiz while browsing) when they were
/// redirected through login/signup, so the app can resume exactly that
/// action once they are authenticated instead of dropping them on the
/// generic logged-in home screen.
///
/// At least one of [shareToken] or [quizId] is always set: a shared-link
/// visit carries a token, browsing a public quiz by id carries a quiz id.
class PendingQuizIntent {
  const PendingQuizIntent({this.shareToken, this.quizId, this.quizTitle})
    : assert(shareToken != null || quizId != null);

  final String? shareToken;
  final String? quizId;
  final String? quizTitle;

  Map<String, dynamic> toJson() => {
    'share_token': shareToken,
    'quiz_id': quizId,
    'quiz_title': quizTitle,
  };

  static PendingQuizIntent? fromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    final shareToken = json['share_token'] as String?;
    final quizId = json['quiz_id'] as String?;
    if ((shareToken == null || shareToken.isEmpty) &&
        (quizId == null || quizId.isEmpty)) {
      return null;
    }
    return PendingQuizIntent(
      shareToken: (shareToken != null && shareToken.isNotEmpty)
          ? shareToken
          : null,
      quizId: (quizId != null && quizId.isNotEmpty) ? quizId : null,
      quizTitle: json['quiz_title'] as String?,
    );
  }
}

/// Persists the one pending quiz intent an anonymous visitor had before
/// being redirected through login/signup (#40), so it can be resumed right
/// after authentication. Namespaced the same way [DraftProgressStore] and
/// `WaitlistStore` persist their own local-only state.
class PendingIntentStore {
  PendingIntentStore({LocalSourceAdapter? storage})
    : _storage =
          storage ??
          LocalSourceAdapter(namespace: 'certifications.pending_intent');
  static final PendingIntentStore instance = PendingIntentStore();
  final LocalSourceAdapter _storage;
  static const _key = 'quiz_intent';
  static const _preparedKey = 'prepared_study';
  static const _lastNativeRouteKey = 'last_native_route';
  static const _preparedTtl = Duration(minutes: 30);

  Future<void> saveLastNativeRoute(String path) async {
    if (!isSafeReturnPath(path)) return;
    await _storage.upsert(_lastNativeRouteKey, {'path': path});
  }

  Future<String?> readLastNativeRoute() async {
    final raw = await _storage.read<Map<String, dynamic>>(_lastNativeRouteKey);
    final path = raw?['path'];
    if (path is! String || !isSafeReturnPath(path)) return null;
    return path;
  }

  Future<void> clearLastNativeRoute() async {
    await _storage.delete(_lastNativeRouteKey);
  }

  static bool isSafeReturnPath(String path) {
    final uri = Uri.tryParse(path);
    if (uri == null ||
        uri.hasScheme ||
        uri.hasAuthority ||
        !path.startsWith('/') ||
        path.startsWith('//') ||
        path.contains('\\')) {
      return false;
    }
    final route = CertificationsRoute.parse(uri);
    return route.requiresAuth ||
        route.screen == CertificationsScreen.quizDetail ||
        route.screen == CertificationsScreen.catalog;
  }

  Future<void> saveReturnPath(String path) async {
    if (!isSafeReturnPath(path)) return;
    await _storage.upsert('return_path', {
      'path': path,
      'expires_at': DateTime.now().add(_preparedTtl).millisecondsSinceEpoch,
    });
  }

  Future<String?> consumeReturnPath() async {
    final raw = await _storage.read<Map<String, dynamic>>('return_path');
    await _storage.delete('return_path');
    if (raw == null ||
        raw['path'] is! String ||
        raw['expires_at'] is! int ||
        (raw['expires_at'] as int) <= DateTime.now().millisecondsSinceEpoch) {
      return null;
    }
    final path = raw['path'] as String;
    return isSafeReturnPath(path) ? path : null;
  }

  /// Stores only the study identifier. The API rechecks access after login.
  Future<void> savePreparedStudyIntent(String studyId) async {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(studyId)) return;
    await _storage.upsert(_preparedKey, {
      'id': studyId,
      'expires_at': DateTime.now().add(_preparedTtl).millisecondsSinceEpoch,
    });
  }

  Future<String?> consumePreparedStudyIntent() async {
    final raw = await _storage.read<Map<String, dynamic>>(_preparedKey);
    if (raw == null) return null;
    await _storage.delete(_preparedKey);
    final id = raw['id'];
    final expiresAt = raw['expires_at'];
    if (id is! String ||
        !RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(id) ||
        expiresAt is! int ||
        expiresAt <= DateTime.now().millisecondsSinceEpoch) {
      return null;
    }
    return id;
  }

  Future<void> saveQuizIntent(PendingQuizIntent intent) async {
    await _storage.upsert(_key, intent.toJson());
  }

  /// Reads and clears the pending intent, if any. "Consume" rather than
  /// "get" since it should only ever be resumed once, right after the auth
  /// flow that was waiting on it completes.
  Future<PendingQuizIntent?> consumeQuizIntent() async {
    final raw = await _storage.read<Map<String, dynamic>>(_key);
    if (raw == null) return null;
    await _storage.delete(_key);
    return PendingQuizIntent.fromJson(raw);
  }
}
