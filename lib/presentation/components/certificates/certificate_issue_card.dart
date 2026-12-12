import 'package:flutter/material.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/domain/models/certificate_verification.dart';
import 'package:certifications/domain/services/certificate_verification_api_service.dart';

/// An explicit request lets the server check eligibility before this client
/// asks for an immutable holder identity. Mounting and reads never issue.
class CertificateIssueCard extends StatefulWidget {
  const CertificateIssueCard({
    super.key,
    required this.attemptId,
    this.service,
  });
  final String attemptId;
  final CertificateVerificationApiService? service;
  @override
  State<CertificateIssueCard> createState() => _CertificateIssueCardState();
}

class _CertificateIssueCardState extends State<CertificateIssueCard> {
  late CertificateVerificationApiService _service;
  final _name = TextEditingController();
  Future<CertificateHolderIdentity>? _identity;
  IssuedCertificate? _certificate;
  bool _busy = false,
      _denied = false,
      _retryable = false,
      _signInRequired = false;
  String? _error;
  bool _lookupLoading = true, _lookupFailed = false;
  int _lookupEpoch = 0;
  @override
  void initState() {
    super.initState();
    _service = widget.service ?? CertificateVerificationApiService();
    _loadExisting();
  }

  @override
  void didUpdateWidget(CertificateIssueCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.attemptId != widget.attemptId ||
        oldWidget.service != widget.service) {
      _service = widget.service ?? CertificateVerificationApiService();
      _certificate = null;
      _identity = null;
      _name.clear();
      _loadExisting();
    }
  }

  Future<void> _loadExisting() async {
    final epoch = ++_lookupEpoch;
    setState(() {
      _lookupLoading = true;
      _lookupFailed = false;
      _busy = false;
      _error = null;
      _denied = _retryable = _signInRequired = false;
    });
    try {
      final certificate = await _service.findForAttempt(widget.attemptId);
      if (mounted && epoch == _lookupEpoch) {
        setState(() => _certificate = certificate);
      }
    } catch (error) {
      if (mounted && epoch == _lookupEpoch) {
        _failure(error);
        setState(() => _lookupFailed = true);
      }
    } finally {
      if (mounted && epoch == _lookupEpoch) {
        setState(() => _lookupLoading = false);
      }
    }
  }

  String get _preview =>
      _name.text.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).join(' ');
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _request() async {
    if (_busy || _lookupLoading || _lookupFailed || _certificate != null) {
      return;
    }
    final epoch = _lookupEpoch;
    setState(() {
      _busy = true;
      _error = null;
      _retryable = _denied = _signInRequired = false;
    });
    try {
      final certificate = await _service.issueForAttempt(widget.attemptId);
      if (mounted && epoch == _lookupEpoch) {
        setState(() => _certificate = certificate);
      }
    } catch (error) {
      if (!mounted || epoch != _lookupEpoch) return;
      if (error is CertificateApiException &&
          error.statusCode == 422 &&
          error.errorCode == 'identity_not_confirmed') {
        setState(() {
          _identity = _service.getMyIdentity();
          _error = null;
        });
      } else {
        _failure(error);
      }
    } finally {
      if (mounted && epoch == _lookupEpoch) setState(() => _busy = false);
    }
  }

  void _failure(Object error) {
    if (!mounted) return;
    final code = error is CertificateApiException ? error.errorCode : null;
    final status = error is CertificateApiException ? error.statusCode : null;
    final reason = switch (code) {
      'private_quiz' => 'certificatePrivateQuiz',
      'creator_practice_only' => 'certificateCreatorPractice',
      'answer_knowledge_practice_only' => 'certificateKnownAnswersPractice',
      'attempt_not_completed' => 'certificateIncomplete',
      _ =>
        status == 401
            ? 'workspaceSignInBody'
            : status == 403 || status == 404
            ? 'certificateRequestAccess'
            : status == 422
            ? 'certificateNotEligible'
            : 'certificateTryAgain',
    };
    setState(() {
      _error = context.tr(reason);
      _signInRequired = status == 401;
      _denied =
          const {
            'private_quiz',
            'creator_practice_only',
            'answer_knowledge_practice_only',
            'attempt_not_completed',
          }.contains(code) ||
          status == 403 ||
          status == 404 ||
          (status == 422 && code != 'identity_not_confirmed');
      _retryable = !_denied && !_signInRequired;
      // A denial always removes any identity form from this request flow.
      if (_denied || _signInRequired) _identity = null;
    });
  }

  Future<void> _confirmName() async {
    final value = _preview;
    if (value.isEmpty || value.runes.length > 120 || _busy) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(context.tr('certificateConfirmName')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr('certificateNamePreview')),
            const SizedBox(height: 12),
            Text(value, style: Theme.of(c).textTheme.titleLarge),
            const SizedBox(height: 12),
            Text(context.tr('certificateNameImmutable')),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(context.tr('close')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(context.tr('certificateConfirmName')),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final identity = await _service.confirmMyIdentity(value);
      if (!identity.confirmed || identity.displayName != value) {
        throw const FormatException('Holder identity mismatch');
      }
      if (mounted) {
        setState(() {
          _identity = Future.value(identity);
        });
      }
      // Confirmation only confirms identity. Issuance needs another explicit request.
    } catch (error) {
      _failure(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _requestButton(BuildContext context) => FilledButton.icon(
    onPressed: _busy ? null : _request,
    icon: const Icon(Icons.workspace_premium_outlined),
    label: Text(
      context.tr(_retryable ? 'certificateRetry' : 'certificateIssueTitle'),
    ),
  );
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr(
              _lookupLoading || _lookupFailed
                  ? 'certificates'
                  : _certificate == null
                  ? 'certificateIssueTitle'
                  : 'certificateIssuedTitle',
            ),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          if (_lookupLoading)
            const LinearProgressIndicator()
          else if (_lookupFailed) ...[
            Text(_error ?? context.tr('certificateTryAgain')),
            const SizedBox(height: 12),
            if (_signInRequired)
              OutlinedButton(
                onPressed: () => NavigationService.requireSignIn(
                  '/v1/attempts/${Uri.encodeComponent(widget.attemptId)}/results',
                ),
                child: Text(context.tr('logIn')),
              )
            else
              OutlinedButton.icon(
                onPressed: _loadExisting,
                icon: const Icon(Icons.refresh),
                label: Text(context.tr('retry')),
              ),
          ] else if (_certificate != null) ...[
            if (_certificate!.status == 'revoked') ...[
              Text(context.tr('certificateRevoked')),
              if (_certificate!.revocationReason.isNotEmpty)
                Text(_certificate!.revocationReason),
            ],
            Text(
              _certificate!.holderName,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              '${context.tr('certificateCode')}: ${_certificate!.verificationCode}',
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => NavigationService.go(
                '/v1/certificates/${Uri.encodeComponent(_certificate!.verificationCode)}',
              ),
              icon: const Icon(Icons.open_in_new),
              label: Text(context.tr('certificateOpenVerification')),
            ),
          ] else ...[
            Text(context.tr('certificateEligibilityNotice')),
            const SizedBox(height: 16),
            if (_identity != null && !_denied && !_signInRequired)
              FutureBuilder<CertificateHolderIdentity>(
                future: _identity,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const LinearProgressIndicator();
                  }
                  if (snapshot.error case CertificateApiException(
                    statusCode: 401,
                  )) {
                    return Column(
                      children: [
                        Text(context.tr('workspaceSignInBody')),
                        OutlinedButton(
                          onPressed: () => NavigationService.requireSignIn(
                            '/v1/attempts/${Uri.encodeComponent(widget.attemptId)}/results',
                          ),
                          child: Text(context.tr('logIn')),
                        ),
                      ],
                    );
                  }
                  if (snapshot.error case CertificateApiException(
                    statusCode: 403,
                  )) {
                    return Text(context.tr('certificateRequestAccess'));
                  }
                  if (snapshot.hasError || snapshot.data == null) {
                    return OutlinedButton.icon(
                      onPressed: () => setState(() {
                        _identity = _service.getMyIdentity();
                      }),
                      icon: const Icon(Icons.refresh),
                      label: Text(context.tr('certificateIdentityUnavailable')),
                    );
                  }
                  final identity = snapshot.data!;
                  if (identity.confirmed) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(context.tr('certificateConfirmedName')),
                        const SizedBox(height: 4),
                        Text(
                          identity.displayName ?? '',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        _requestButton(context),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(context.tr('certificateNameExplanation')),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _name,
                        maxLength: 120,
                        decoration: InputDecoration(
                          labelText: context.tr('certificateHolderName'),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      if (_preview.isNotEmpty) ...[
                        Text(context.tr('certificateNamePreview')),
                        Text(
                          _preview,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed:
                            !_busy &&
                                _preview.isNotEmpty &&
                                _preview.runes.length <= 120
                            ? _confirmName
                            : null,
                        icon: const Icon(Icons.verified_outlined),
                        label: Text(context.tr('certificateConfirmName')),
                      ),
                    ],
                  );
                },
              )
            else if (!_denied && !_signInRequired)
              _requestButton(context),
            if (_signInRequired)
              OutlinedButton(
                onPressed: () => NavigationService.requireSignIn(
                  '/v1/attempts/${Uri.encodeComponent(widget.attemptId)}/results',
                ),
                child: Text(context.tr('logIn')),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: LinearProgressIndicator(),
            ),
        ],
      ),
    ),
  );
}
