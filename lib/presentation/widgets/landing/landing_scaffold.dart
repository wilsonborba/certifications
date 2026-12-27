import 'package:asodya_ui/asodya_ui.dart';
import 'package:certifications/core/settings.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_logs.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/presentation/components/auth/login_redirect.dart';
import 'package:certifications/presentation/components/auth/verify_session.dart';
import 'package:certifications/presentation/components/boarding/app_bar.dart';
import 'package:certifications/presentation/components/boarding/boarding_footer.dart';
import 'package:certifications/presentation/components/plans/plans_view.dart'
    show handleWaitlistFlow;
import 'package:certifications/presentation/widgets/landing/landing_body.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

void _about() => launchUrl(
  Uri.parse(app_settings.asodyaAboutUrl),
  mode: LaunchMode.externalApplication,
);

void _contact() => launchUrl(
  Uri.parse(app_settings.asodyaSupportsUrl),
  mode: LaunchMode.externalApplication,
);

Future<void> _login() async =>
    redirectToUrl(await urlRedirectionToAuth(), replace: true);

Future<void> _signUp() async => redirectToUrl(
  await urlRedirectionToAuth(isToLogin: false, returnTo: '/v1/studies/new'),
  replace: true,
);

/// Starts a new study: opens study creation when signed in, or redirects to
/// central auth otherwise.
Future<void> startStudy() async {
  try {
    if (await isThereSession()) {
      NavigationService.go('/v1/studies/new');
      return;
    }
  } catch (e) {
    debug('Session check error: $e');
  }
  redirectToUrl(
    await urlRedirectionToAuth(isToLogin: false, returnTo: '/v1/studies/new'),
    replace: true,
  );
}

LandingActions _actions(BuildContext context) => LandingActions(
  onStart: startStudy,
  onBrowse: () => NavigationService.go('/v1/catalog'),
  onWaitlist: () => handleWaitlistFlow(context, 'guided'),
  onDownload: () => redirectToUrl(
    Uri.parse(app_settings.currentAppUrl).resolve('/downloads/').toString(),
    replace: true,
  ),
);

/// Public page chrome for Certifications: canonical top bar with locked logo,
/// narrow slide drawer, scrollable content, and canonical footer.
class LandingScaffold extends StatefulWidget {
  const LandingScaffold({super.key, required this.child, this.currentTab});

  final Widget child;
  final String? currentTab;

  static Widget footer() =>
      const BoardingFooter(onAbout: _about, onLogin: _login, onSignUp: _signUp);

  @override
  State<LandingScaffold> createState() => _LandingScaffoldState();
}

class _LandingScaffoldState extends State<LandingScaffold> {
  @override
  Widget build(BuildContext context) {
    final double barHeight = AsodyaSpacing.isDesktop(MediaQuery.sizeOf(context).width)
        ? AsodyaSpacing.publicDesktopTopBarHeight
        : AsodyaSpacing.mobileHeaderHeight;
    return Scaffold(
      appBar: BoardingAppBar(
        height: barHeight,
        currentTab: widget.currentTab,
        onAbout: _about,
        onContact: _contact,
        onLogin: _login,
        onSignUp: _signUp,
      ),
      endDrawer: MobileSideMenu(
        currentTab: widget.currentTab,
        onAbout: _about,
        onContact: _contact,
        onLogin: _login,
        onSignUp: _signUp,
      ),
      body: SingleChildScrollView(child: widget.child),
    );
  }
}

/// The landing page (`/`).
class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key});

  @override
  Widget build(BuildContext context) => LandingScaffold(
    child: LandingBody(
      actions: _actions(context),
      footer: LandingScaffold.footer(),
    ),
  );
}

/// Dedicated canonical `/overview` destination (`AS3.NAV.VOCAB`, `AS3.RULE.03`)
/// with left-anchored sub-tabs (`Features | Workflow`).
class OverviewScreen extends StatefulWidget {
  const OverviewScreen({super.key});

  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends State<OverviewScreen> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final ext = AsodyaThemeExtension.of(context);
    final colors = ext.colors;

    return LandingScaffold(
      currentTab: 'overview',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Section(
            color: colors.surfaceL1,
            top: 48,
            bottom: 24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeading(
                  context.tr('navOverview'),
                  lead: context.tr('overviewSubtitle'),
                ),
                const SizedBox(height: 24),
                Container(
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: colors.border)),
                  ),
                  child: Row(
                    children: [
                      _OverviewTab(
                        key: const ValueKey('overview-tab-features'),
                        label: context.tr('overviewFeaturesTab'),
                        selected: _tabIndex == 0,
                        onTap: () => setState(() => _tabIndex = 0),
                      ),
                      const SizedBox(width: 8),
                      _OverviewTab(
                        key: const ValueKey('overview-tab-workflow'),
                        label: context.tr('overviewWorkflowTab'),
                        selected: _tabIndex == 1,
                        onTap: () => setState(() => _tabIndex = 1),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_tabIndex == 0)
            Section(
              color: colors.canvas,
              top: 40,
              bottom: 64,
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FeatureCardGrid(),
                  SizedBox(height: 56),
                  TopicRow(),
                ],
              ),
            )
          else
            Section(
              color: colors.canvas,
              top: 40,
              bottom: 64,
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StepsSection(),
                  SizedBox(height: 56),
                  TrustSection(),
                ],
              ),
            ),
          LandingScaffold.footer(),
        ],
      ),
    );
  }
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AsodyaThemeExtension.of(context).colors;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? colors.brandPurple : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: selected ? colors.inkPrimary : colors.inkMuted,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

/// Topic detail screen (`/learn/<topic>`).
class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key, required this.topicId});

  final String topicId;

  @override
  Widget build(BuildContext context) => LandingScaffold(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LearnBody(topicId: topicId, onStart: startStudy),
        LandingScaffold.footer(),
      ],
    ),
  );
}
