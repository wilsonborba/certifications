import 'package:asodya_ui/asodya_ui.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/models/certificate_verification.dart';
import 'package:certifications/domain/services/certificate_verification_api_service.dart';
import 'package:certifications/presentation/components/boarding/app_bar.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:certifications/presentation/components/premium_hover_card.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:certifications/dal/local/save_download.dart';

/// Public, factual certificate lookup. Activity details are shown online only;
/// downloads are server-rendered artifacts without the activity projection.
class CertificateVerificationScreen extends StatefulWidget {
  const CertificateVerificationScreen({
    super.key,
    required this.code,
    this.service,
  });

  final String code;
  final CertificateVerificationApiService? service;

  @override
  State<CertificateVerificationScreen> createState() =>
      _CertificateVerificationScreenState();
}

class _CertificateVerificationScreenState
    extends State<CertificateVerificationScreen> {
  late final CertificateVerificationApiService _service =
      widget.service ?? CertificateVerificationApiService();
  late Future<CertificateVerification> _verification = _service.verify(
    widget.code,
  );
  bool _downloading = false;
  String? _downloadError;

  String _activityEventLabel(BuildContext context, String eventKind) =>
      switch (eventKind) {
        'focus_lost' => context.tr('certificateFocusLoss'),
        'page_hidden' => context.tr('certificatePageHidden'),
        'page_return' => context.tr('certificatePageReturns'),
        'away_duration' => context.tr('certificateKnownAway'),
        'reconnect' => context.tr('certificateReconnects'),
        'refresh' => context.tr('certificateRefreshes'),
        'gap_unknown' => context.tr('certificateUnknownGaps'),
        _ => context.tr('certificateActivity'),
      };

  String _activityCompletenessLabel(BuildContext context, String value) =>
      switch (value) {
        'complete_observed' => context.tr('certificateCompletenessComplete'),
        'partial_with_interruptions' => context.tr(
          'certificateCompletenessPartial',
        ),
        'no_events_recorded' => context.tr('certificateCompletenessNoEvents'),
        _ => context.tr('certificateCompletenessUnknown'),
      };

  Future<void> _download(String format) async {
    setState(() {
      _downloading = true;
      _downloadError = null;
    });
    try {
      final file = format == 'pdf'
          ? await _service.downloadPdf(widget.code)
          : await _service.downloadImage(widget.code);
      final extension = format == 'image' ? 'svg' : format;
      await saveDownload(
        file.bytes,
        'certificate-${Uri.encodeComponent(widget.code)}.$extension',
        file.contentType,
      );
    } catch (_) {
      if (mounted) setState(() => _downloadError = context.tr('errorGeneric'));
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: WorkspaceShellScope.contains(context)
        ? null
        : BoardingAppBar(
            sessionAware: false,
            height: AsodyaSpacing.isDesktop(MediaQuery.sizeOf(context).width)
                ? AsodyaSpacing.publicDesktopTopBarHeight
                : AsodyaSpacing.mobileHeaderHeight,
          ),
    endDrawer: WorkspaceShellScope.contains(context)
        ? null
        : const MobileSideMenu(sessionAware: false),
    body: FutureBuilder<CertificateVerification>(
      future: _verification,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final value = snapshot.data;
        if (snapshot.hasError || value == null) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(context.tr('certificateUnavailable')),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    final next = _service.verify(widget.code);
                    setState(() {
                      _verification = next;
                    });
                  },
                  icon: const Icon(Icons.refresh),
                  label: Text(context.tr('retry')),
                ),
              ],
            ),
          );
        }
        final scheme = Theme.of(context).colorScheme;
        final dateLocale = Localizations.localeOf(context).languageCode;
        final activity = value.activitySummary;
        final issued = DateTime.fromMillisecondsSinceEpoch(
          value.issuedAt * 1000,
        ).toLocal();
        final status = switch (value.status) {
          'active' => context.tr('certificateActive'),
          'revoked' => context.tr('certificateRevoked'),
          _ => value.status,
        };
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PremiumHoverCard(
                      accentColor: value.status != 'active'
                          ? AsodyaThemeExtension.of(
                              context,
                            ).colors.semantic.danger.accent
                          : null,
                      accentEdge: value.status != 'active'
                          ? AsodyaAccentEdge.left
                          : null,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              AsodyaIcon(
                                AsodyaIcons.shield,
                                size: 20,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  context.tr('certificateVerification'),
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ),
                              AsodyaBadge(
                                label: status,
                                tone: value.status == 'active'
                                    ? AsodyaBadgeTone.success
                                    : value.status == 'revoked'
                                    ? AsodyaBadgeTone.danger
                                    : AsodyaBadgeTone.neutral,
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          _Fact(
                            label: context.tr('certificateHolder'),
                            value: value.holderName,
                          ),
                          _Fact(
                            label: context.tr('certificateQuiz'),
                            value: value.quizTitle,
                          ),
                          _Fact(
                            label: context.tr('certificateScore'),
                            value:
                                '${value.scoreCorrect} / ${value.scoreTotal}',
                          ),
                          _Fact(
                            label: context.tr('certificateIssued'),
                            value: DateFormat.yMMMMEEEEd(
                              dateLocale,
                            ).format(issued),
                          ),
                          _Fact(
                            label: context.tr('certificateCode'),
                            value: value.verificationCode,
                          ),
                          if (value.status == 'revoked' &&
                              value.revocationReason.isNotEmpty)
                            _Fact(
                              label: context.tr('certificateRevocationReason'),
                              value: value.revocationReason,
                            ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: _downloading
                                    ? null
                                    : () => _download('pdf'),
                                icon: const Icon(Icons.picture_as_pdf_outlined),
                                label: Text(context.tr('downloadPdf')),
                              ),
                              OutlinedButton.icon(
                                onPressed: _downloading
                                    ? null
                                    : () => _download('image'),
                                icon: const Icon(Icons.image_outlined),
                                label: Text(context.tr('downloadImage')),
                              ),
                            ],
                          ),
                          if (_downloading) const LinearProgressIndicator(),
                          if (_downloadError != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                _downloadError!,
                                style: TextStyle(color: scheme.error),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    ExpansionTile(
                      key: const PageStorageKey('certificate-activity'),
                      title: Text(context.tr('certificateActivity')),
                      subtitle: Text(
                        '${context.tr('certificateCompleteness')}: '
                        '${_activityCompletenessLabel(context, activity.completeness)}',
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(activity.disclaimer),
                        ),
                        const SizedBox(height: 10),
                        _Fact(
                          label: context.tr('certificateFocusLoss'),
                          value: '${activity.focusLostCount}',
                        ),
                        _Fact(
                          label: context.tr('certificatePageHidden'),
                          value: '${activity.pageHiddenCount}',
                        ),
                        _Fact(
                          label: context.tr('certificatePageReturns'),
                          value: '${activity.pageReturnCount}',
                        ),
                        _Fact(
                          label: context.tr('certificateKnownAway'),
                          value: _duration(activity.knownAwayMs),
                        ),
                        _Fact(
                          label: context.tr('certificateReconnects'),
                          value: '${activity.reconnectCount}',
                        ),
                        _Fact(
                          label: context.tr('certificateRefreshes'),
                          value: '${activity.refreshCount}',
                        ),
                        _Fact(
                          label: context.tr('certificateUnknownGaps'),
                          value: '${activity.unknownGapCount}',
                        ),
                        if (activity.events.isNotEmpty) ...[
                          const Divider(),
                          ...activity.events.map((event) {
                            final occurredAt =
                                DateTime.fromMillisecondsSinceEpoch(
                                  event.occurredAt * 1000,
                                ).toLocal();
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                _activityEventLabel(context, event.eventKind),
                              ),
                              subtitle: Text(
                                '${DateFormat.yMMMMEEEEd(dateLocale).format(occurredAt)} '
                                '${DateFormat.jm(dateLocale).format(occurredAt)}',
                              ),
                              trailing: event.durationMs > 0
                                  ? Text(_duration(event.durationMs))
                                  : null,
                            );
                          }),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );

  String _duration(int milliseconds) {
    final seconds = milliseconds ~/ 1000;
    return '${seconds ~/ 60}m ${seconds % 60}s';
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < 430
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 2),
                Text(value),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 180,
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                Expanded(child: Text(value)),
              ],
            ),
    ),
  );
}
