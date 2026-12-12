import 'package:flutter/material.dart';
import 'package:certifications/presentation/components/auth/session_gate.dart';
import 'package:certifications/presentation/components/plans/plans_view.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';

/// The route chooses public or authenticated chrome from the actual session.
class OnPlansScreen extends StatelessWidget {
  const OnPlansScreen({super.key});
  static const route = '/plans';
  @override
  Widget build(BuildContext context) {
    if (!WorkspaceShellScope.contains(context)) {
      return const CanonicalEntry(path: route);
    }
    return LayoutBuilder(
      builder: (context, bounds) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: PlansView(
              isDesktop: bounds.maxWidth >= 900,
              showHeader: true,
            ),
          ),
        ),
      ),
    );
  }
}
