import 'package:flutter/material.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/domain/services/certificate_collection_api_service.dart';
import 'package:certifications/presentation/components/workspace/workspace_content.dart';

/// The authenticated certificate collection contains issued certificates only.
/// It never derives certificates from quizzes and never issues one on a read.
class OnCertificatesScreen extends StatefulWidget {
  const OnCertificatesScreen({this.api, super.key});
  final CertificateCollectionApiService? api;
  @override
  State<OnCertificatesScreen> createState() => _OnCertificatesScreenState();
}

class _OnCertificatesScreenState extends State<OnCertificatesScreen> {
  late final _api = widget.api ?? CertificateCollectionApiService();
  static const _limit = 20;
  int _offset = 0;
  late Future<CertificateCollectionPage> _future = _load();
  Future<CertificateCollectionPage> _load() =>
      _api.list(limit: _limit, offset: _offset);
  void _reload() => setState(() {
    _future = _load();
  });
  @override
  Widget build(BuildContext context) => WorkspacePage(
    children: [
      WorkspaceHeading(
        title: context.tr('certificates'),
        subtitle: context.tr('workspaceCertificatesIntro'),
      ),
      FutureBuilder<CertificateCollectionPage>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const WorkspaceLoading();
          }
          if (snapshot.hasError) {
            return WorkspaceFailure(
              currentPath: '/v1/certificates',
              error: snapshot.error,
              onRetry: _reload,
            );
          }
          final page = snapshot.data!;
          if (page.items.isEmpty) {
            return WorkspaceMessage(
              icon: Icons.workspace_premium_outlined,
              title: context.tr('workspaceNoCertificates'),
              body: context.tr('workspaceNoCertificatesBody'),
              actions: [
                OutlinedButton(
                  onPressed: () =>
                      NavigationService.go('/v1/history?status=completed'),
                  child: Text(context.tr('attemptHistory')),
                ),
              ],
            );
          }
          return Column(
            children: [
              for (final certificate in page.items)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: LayoutBuilder(
                      builder: (context, bounds) {
                        final info = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  certificate.status == 'active'
                                      ? Icons.workspace_premium_outlined
                                      : Icons.block_outlined,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    certificate.quizTitle,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleLarge,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(certificate.holderName),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 16,
                              runSpacing: 6,
                              children: [
                                Text(
                                  context.tr(
                                    certificate.status == 'active'
                                        ? 'workspaceActive'
                                        : certificate.status == 'revoked'
                                        ? 'workspaceRevoked'
                                        : 'unavailable',
                                  ),
                                ),
                                Text(
                                  '${context.tr('workspaceIssued')} ${workspaceDate(context, DateTime.fromMillisecondsSinceEpoch(certificate.issuedAt * 1000, isUtc: true))}',
                                ),
                                Text(
                                  certificate.scoreTotal <= 0
                                      ? context.tr('unavailable')
                                      : '${workspaceCount(context, certificate.scoreCorrect)} / ${workspaceCount(context, certificate.scoreTotal)}',
                                ),
                              ],
                            ),
                            if (certificate.status == 'revoked' &&
                                certificate.revocationReason.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(certificate.revocationReason),
                            ],
                          ],
                        );
                        final button = OutlinedButton.icon(
                          onPressed: () => NavigationService.go(
                            '/v1/certificates/${Uri.encodeComponent(certificate.verificationCode)}',
                          ),
                          icon: const Icon(Icons.open_in_new),
                          label: Text(context.tr('workspaceVerify')),
                        );
                        if (bounds.maxWidth < 720) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              info,
                              const SizedBox(height: 16),
                              button,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: info),
                            const SizedBox(width: 20),
                            button,
                          ],
                        );
                      },
                    ),
                  ),
                ),
              WorkspacePagination(
                offset: page.offset,
                count: page.items.length,
                total: page.total,
                onPrevious: _offset == 0
                    ? null
                    : () {
                        _offset = (_offset - _limit).clamp(0, 1 << 30);
                        _reload();
                      },
                onNext: page.offset + page.items.length >= page.total
                    ? null
                    : () {
                        _offset += _limit;
                        _reload();
                      },
              ),
            ],
          );
        },
      ),
    ],
  );
}
