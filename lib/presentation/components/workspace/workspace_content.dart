import 'package:asodya_ui/asodya_ui.dart';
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
  Widget build(BuildContext context) {
    final colors = AsodyaThemeExtension.of(context).colors;
    return SizedBox.expand(
      child: Material(
        color: colors.canvas,
        child: SingleChildScrollView(
          padding: EdgeInsets.all(
            MediaQuery.sizeOf(context).width < 600 ? 16 : 24,
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AsodyaSpacing.contentMaxWidth,
              ),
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
  Widget build(BuildContext context) {
    final colors = AsodyaThemeExtension.of(context).colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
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
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: Theme.of(
              context,
            ).textTheme.bodyLarge?.copyWith(color: colors.inkMuted),
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(spacing: 12, runSpacing: 10, children: actions),
          ],
        ],
      ),
    );
  }
}

/// Workspace empty or status state powered by `asodya_ui` [AsodyaEmptyState]
/// (sculptural Cyber 3D icons on compact containers and transparent floating
/// 3D cast avatars on medium-to-large screens).
class WorkspaceMessage extends StatelessWidget {
  const WorkspaceMessage({
    super.key,
    required this.title,
    this.body,
    this.icon = Icons.info_outline,
    this.visualState,
    this.stateSize,
    this.actions = const [],
  });

  final String title;
  final String? body;
  final IconData icon;
  final AsodyaVisualState? visualState;
  final AsodyaStateSize? stateSize;
  final List<Widget> actions;

  AsodyaVisualState _resolveState() {
    if (visualState != null) return visualState!;
    if (icon == Icons.folder_open || icon == Icons.folder_outlined) {
      return AsodyaVisualState.emptyProjects;
    }
    if (icon == Icons.history || icon == Icons.play_circle_outline) {
      return AsodyaVisualState.emptyTasks;
    }
    if (icon == Icons.workspace_premium_outlined) {
      return AsodyaVisualState.welcome;
    }
    if (icon == Icons.lock_outline || icon == Icons.no_accounts_outlined) {
      return AsodyaVisualState.security;
    }
    if (icon == Icons.cloud_off_outlined) {
      return AsodyaVisualState.offline;
    }
    if (icon == Icons.search_off_outlined || icon == Icons.search) {
      return AsodyaVisualState.emptySearch;
    }
    return AsodyaVisualState.emptyTasks;
  }

  @override
  Widget build(BuildContext context) {
    final compactHeight = MediaQuery.sizeOf(context).height < 680;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: AsodyaEmptyState(
        state: _resolveState(),
        size: stateSize ??
            (compactHeight ? AsodyaStateSize.compact : AsodyaStateSize.auto),
        title: title,
        body: body,
        iconSize: 72,
        avatarHeight: 156,
        primaryAction: actions.isNotEmpty ? actions.first : null,
        secondaryAction: actions.length > 1 ? actions[1] : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }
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
    final (title, body, icon, visualState) = switch (status) {
      401 => (
        'workspaceSignInRequired',
        'workspaceSignInBody',
        Icons.lock_outline,
        AsodyaVisualState.security,
      ),
      403 => (
        'workspaceAccessDenied',
        'workspaceAccessBody',
        Icons.no_accounts_outlined,
        AsodyaVisualState.security,
      ),
      _ => (
        'workspaceUnavailable',
        'workspaceUnavailableBody',
        Icons.cloud_off_outlined,
        AsodyaVisualState.offline,
      ),
    };
    return WorkspaceMessage(
      title: context.tr(title),
      body: context.tr(body),
      icon: icon,
      visualState: visualState,
      stateSize: AsodyaStateSize.compact,
      actions: [
        if (status == 401)
          FilledButton(
            onPressed: () => NavigationService.requireSignIn(currentPath),
            child: Text(context.tr('logIn')),
          ),
        OutlinedButton.icon(
          onPressed: onRetry,
          icon: const AsodyaIcon(AsodyaIcons.refresh, size: 16),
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
        OutlinedButton(
          onPressed: onPrevious,
          child: Text(context.tr('previousPage')),
        ),
        Text(
          count == 0
              ? '0 / ${workspaceCount(context, total)}'
              : '${workspaceCount(context, offset + 1)}-${workspaceCount(context, offset + count)} / ${workspaceCount(context, total)}',
          style: AsodyaTypography.monoStyle(
            fontSize: 13,
            color: AsodyaThemeExtension.of(context).colors.inkMuted,
          ),
        ),
        OutlinedButton(onPressed: onNext, child: Text(context.tr('nextPage'))),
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
