import 'package:flutter/material.dart';
import 'package:certifications/presentation/components/auth/session_gate.dart';

/// Compatibility entry; the canonical route owns guards, shell and content.
class OnAttachmentScreen extends StatelessWidget {
  const OnAttachmentScreen({
    super.key,
    this.preparedStudyId,
    this.launchIntent = 'assessment',
  });
  final String? preparedStudyId;
  final String launchIntent;
  @override
  Widget build(BuildContext context) => CanonicalEntry(
    path: preparedStudyId == null
        ? '/v1/studies'
        : Uri(
            path: '/v1/studies/${Uri.encodeComponent(preparedStudyId!)}',
            queryParameters: launchIntent == 'authoring'
                ? {'intent': 'authoring'}
                : null,
          ).toString(),
  );
}
