import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:certifications/domain/services/attempt_review_api_service.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/domain/services/study_history_api_service.dart';
import 'package:certifications/domain/services/certificate_collection_api_service.dart';

class WorkspacePage extends StatelessWidget {
  const WorkspacePage({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => SizedBox.expand(
    child: Material(
      color: Theme.of(context).colorScheme.surface,
      child: SingleChildScrollView(
        padding: EdgeInsets.all(
          MediaQuery.sizeOf(context).width < 600 ? 16 : 28,
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ),
    ),
  );
}

class WorkspaceHeading extends StatelessWidget {
  const WorkspaceHeading({
    super.key,
    required this.title,
    required this.subtitle,
    this.actions = const [],
  });
  final String title, subtitle;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!WorkspaceShellScope.contains(context))
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        if (actions.isNotEmpty) ...[
          const SizedBox(height: 20),
          Wrap(spacing: 12, runSpacing: 10, children: actions),
        ],
      ],
    ),
  );
}

class WorkspaceMessage extends StatelessWidget {
  const WorkspaceMessage({
    super.key,
    required this.title,
    this.body,
    this.icon = Icons.info_outline,
    this.actions = const [],
  });
  final String title;
  final String? body;
  final IconData icon;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.symmetric(vertical: 12),
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 36, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (body != null) ...[
            const SizedBox(height: 8),
            Text(body!, textAlign: TextAlign.center),
          ],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 20),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: actions,
            ),
          ],
        ],
      ),
    ),
  );
}

class WorkspaceFailure extends StatelessWidget {
  const WorkspaceFailure({
    super.key,
    required this.error,
    required this.onRetry,
    required this.currentPath,
  });
  final Object? error;
  final VoidCallback onRetry;
  final String currentPath;
  @override
  Widget build(BuildContext context) {
    final status = switch (error) {
      AttemptReviewApiException e => e.statusCode,
      StudyHistoryApiException e => e.statusCode,
      StudyApiException e => e.statusCode,
      CertificateCollectionException e => e.statusCode,
      _ => null,
    };
    final (title, body, icon) = switch (status) {
      401 => (
        'workspaceSignInRequired',
        'workspaceSignInBody',
        Icons.lock_outline,
      ),
      403 => (
        'workspaceAccessDenied',
        'workspaceAccessBody',
        Icons.no_accounts_outlined,
      ),
      _ => (
        'workspaceUnavailable',
        'workspaceUnavailableBody',
        Icons.cloud_off_outlined,
      ),
    };
    return WorkspaceMessage(
      title: context.tr(title),
      body: context.tr(body),
      icon: icon,
      actions: [
        if (status == 401)
          FilledButton(
            onPressed: () => NavigationService.requireSignIn(currentPath),
            child: Text(context.tr('logIn')),
          ),
        OutlinedButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: Text(context.tr('retry')),
        ),
      ],
    );
  }
}

class WorkspaceLoading extends StatelessWidget {
  const WorkspaceLoading({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 48),
    child: Column(
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: 16),
        Text(context.tr('workspaceLoading')),
      ],
    ),
  );
}

class WorkspacePagination extends StatelessWidget {
  const WorkspacePagination({
    super.key,
    required this.offset,
    required this.count,
    required this.total,
    required this.onPrevious,
    required this.onNext,
  });
  final int offset, count, total;
  final VoidCallback? onPrevious, onNext;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.center,
      children: [
        TextButton(
          onPressed: onPrevious,
          child: Text(context.tr('previousPage')),
        ),
        Text(
          count == 0
              ? '0 / ${workspaceCount(context, total)}'
              : '${workspaceCount(context, offset + 1)}–${workspaceCount(context, offset + count)} / ${workspaceCount(context, total)}',
        ),
        TextButton(onPressed: onNext, child: Text(context.tr('nextPage'))),
      ],
    ),
  );
}

String workspaceCount(BuildContext context, num value) =>
    NumberFormat.decimalPattern(
      Localizations.localeOf(context).languageCode,
    ).format(value);
String workspaceDecimal(BuildContext context, num value) => NumberFormat(
  '0.0',
  Localizations.localeOf(context).languageCode,
).format(value);
String workspaceDate(BuildContext context, DateTime? value) => value == null
    ? context.tr('unavailable')
    : DateFormat.yMMMd(
        Localizations.localeOf(context).languageCode,
      ).format(value.toLocal());
