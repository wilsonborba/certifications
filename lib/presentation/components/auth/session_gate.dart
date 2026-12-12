// ---- 1) Put this widget somewhere in the same file ----
import 'package:certifications/presentation/components/auth/verify_session.dart';
import 'package:certifications/presentation/widgets/attachment/on_attachment.dart';
import 'package:certifications/presentation/widgets/boarding/on_boarding.dart';
import 'package:flutter/material.dart';
import 'package:certifications/core/utils/app_localizations.dart';

class SessionGate extends StatefulWidget {
  const SessionGate({super.key, this.preparedStudyId, this.authenticatedChild});

  final String? preparedStudyId;
  final Widget? authenticatedChild;

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  late final Future<bool> _session = _check();

  Future<bool> _check() async {
    try {
      return await isThereSession();
    } catch (_) {
      return false; // on error, treat as no session
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _session,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text(context.tr('loading')),
                ],
              ),
            ),
          );
        }

        final hasSession = snap.data == true;
        return hasSession
            ? widget.authenticatedChild ??
                  OnAttachmentScreen(preparedStudyId: widget.preparedStudyId)
            : const OnBoardingScreen();
      },
    );
  }
}
