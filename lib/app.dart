import 'dart:async';
import 'package:certifications/presentation/widgets/quiz_wizard/prepared_study_entry.dart';
import 'package:certifications/domain/models/prepared_study_link.dart';
import 'package:certifications/domain/services/native_study_links.dart';
import 'package:certifications/domain/services/pending_intent_store.dart';
import 'package:certifications/domain/services/native_auth_service.dart';
import 'package:certifications/core/routes.dart';
import 'package:certifications/core/tracking_manifest.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/app_preferences.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/core/utils/my_router_parser.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/domain/services/certificate_verification_api_service.dart';
import 'package:certifications/domain/services/attempt_review_api_service.dart';
import 'package:certifications/domain/services/client_telemetry_service.dart';
import 'package:certifications/domain/services/legal_consent_service.dart';
import 'package:certifications/presentation/components/auth/auth_artifact_params.dart';
import 'package:certifications/presentation/components/auth/session_gate.dart';
import 'package:certifications/presentation/widgets/auth/on_sync_auth.dart';
import 'package:certifications/presentation/widgets/certificates/certificate_verification_screen.dart';
import 'package:certifications/presentation/widgets/landing/landing_scaffold.dart';
import 'package:certifications/presentation/widgets/plans/on_plans.dart';
import 'package:certifications/presentation/widgets/quiz/on_shared_quiz.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/public_question_picker_screen.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/study_questions_entry.dart';
import 'package:certifications/presentation/widgets/generation_progress_screen.dart';
import 'package:certifications/presentation/widgets/quiz/attempt_screen.dart';
import 'package:certifications/presentation/widgets/quiz/attempt_start_screen.dart';
import 'package:certifications/presentation/widgets/attempt_review_screens.dart';
import 'package:certifications/presentation/widgets/boarding/on_boarding.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:certifications/presentation/widgets/auth/native_login_screen.dart';

import 'package:flutter/services.dart';
import 'package:certifications/domain/services/session_service.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:certifications/presentation/components/boarding/app_bar.dart';
import 'package:certifications/presentation/widgets/catalog/public_catalog_screen.dart';
import 'package:certifications/presentation/widgets/study_dashboard/on_study_dashboard.dart';
import 'package:certifications/presentation/widgets/certificates/on_certificates.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/on_quiz_wizard.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/manual_authoring_entry.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/quiz_creation_entry.dart';

part 'core/utils/web_navigation_host.dart';

class App extends StatefulWidget {
  const App({
    this.initialRoute,
    this.certificateService,
    this.sessionService,
    this.preferences,
    this.nativeStudyLinks,
    this.legalConsentService,
    this.enforceNativeOnboarding,
    super.key,
  });
  final String? initialRoute;
  final NativeStudyLinks? nativeStudyLinks;
  final CertificateVerificationApiService? certificateService;
  final SessionService? sessionService;
  final AppPreferences? preferences;
  final CertificationsLegalConsentService? legalConsentService;
  final bool? enforceNativeOnboarding;
  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  late final NativeStudyLinks studyLinks =
      widget.nativeStudyLinks ?? NativeStudyLinks();
  StreamSubscription<PreparedStudyLink>? studySubscription;
  PreparedStudyLink? queuedStudy;
  bool handlingStudy = false;

  Future<void> _receiveStudy(PreparedStudyLink link) async {
    queuedStudy = link;
    if (handlingStudy) return;
    handlingStudy = true;
    try {
      while (mounted && queuedStudy != null) {
        final next = queuedStudy!;
        queuedStudy = null;
        final current = titleObserver.path;
        if (current == next.path) continue;
        final navigator = NavigationService.navigatorKey.currentState;
        if (navigator == null || !navigator.mounted) {
          // Locale/platform initialization may defer Navigator's first frame.
          // Keep the cold locator until it exists rather than dropping it.
          queuedStudy = next;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && queuedStudy != null) _receiveStudy(queuedStudy!);
          });
          WidgetsBinding.instance.scheduleFrame();
          break;
        }
        // Preserve the current route and draft. A new locator never replaces it.
        final hasWork =
            current.startsWith('/v1/studies/') ||
            current.startsWith('/v1/generations/') ||
            (current.startsWith('/v1/attempts/') &&
                !current.endsWith('/results'));
        if (hasWork) {
          final accepted = await showDialog<bool>(
            context: navigator.context,
            builder: (context) => AlertDialog(
              title: Text(context.tr('incomingStudyTitle')),
              content: Text(context.tr('incomingStudyBody')),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(context.tr('cancel')),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(context.tr('incomingStudyOpen')),
                ),
              ],
            ),
          );
          if (accepted != true || !mounted) continue;
        }
        if (NativeAuthService.instance.pending) {
          await PendingIntentStore.instance.saveReturnPath(next.path);
          // Continue the existing ordinary sign-in rather than starting another.
          if (current != NativeLoginScreen.route) {
            NavigationService.go(NativeLoginScreen.route);
          }
        } else {
          NavigationService.go(next.path);
        }
      }
    } finally {
      handlingStudy = false;
    }
  }

  late final preferences = widget.preferences ?? AppPreferences();
  late final titleObserver = _VisibleTitleObserver(
    locale: () => preferences.locale,
  );
  late final webRouteInformation = PlatformRouteInformationProvider(
    initialRouteInformation: RouteInformation(uri: Uri.parse(initial)),
  );
  late final webNavigation = WebNavigationHost(
    navigatorKey: NavigationService.navigatorKey,
    routeFactory: _route,
    observers: [
      ScreenTrailObserver(ClientTelemetryService.instance.tracker),
      titleObserver,
    ],
    initialPath: initial,
  );
  SessionService get session =>
      widget.sessionService ?? SessionService.instance;
  @override
  void initState() {
    super.initState();
    preferences.load();
    preferences.addListener(titleObserver.refresh);
    if (!kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        studySubscription = studyLinks.events.listen(_receiveStudy);
        final initialStudy = await studyLinks.start();
        if (mounted && initialStudy != null) await _receiveStudy(initialStudy);
      });
    }
  }

  @override
  void dispose() {
    if (kIsWeb) {
      webNavigation.dispose();
      webRouteInformation.dispose();
    }
    studySubscription?.cancel();
    unawaited(studyLinks.dispose());
    preferences.removeListener(titleObserver.refresh);
    preferences.dispose();
    super.dispose();
  }

  String get initial {
    final value = Uri.parse(
      widget.initialRoute ?? (kIsWeb ? getLocationHref() : '/v1/dashboard'),
    );
    return Uri(
      path: value.path.isEmpty ? '/' : value.path,
      query: value.hasQuery ? value.query : null,
    ).toString();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: preferences,
    builder: (_, __) => kIsWeb
        ? MaterialApp.router(
            title: 'Certifications',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: preferences.themeMode,
            locale: preferences.locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizationsDelegate(),
              FallbackCupertinoLocalizationsDelegate(),
              FallbackMaterialLocalizationsDelegate(),
              DefaultWidgetsLocalizations.delegate,
              DefaultMaterialLocalizations.delegate,
            ],
            builder: (context, child) => AppPreferencesScope(
              preferences: preferences,
              child: child ?? const SizedBox.shrink(),
            ),
            routeInformationProvider: webRouteInformation,
            routerDelegate: webNavigation,
            routeInformationParser: const WebPathParser(),
          )
        : MaterialApp(
            restorationScopeId: 'asodya_certifications',
            title: 'Certifications',
            debugShowCheckedModeBanner: false,
            initialRoute: initial,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: preferences.themeMode,
            locale: preferences.locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizationsDelegate(),
              FallbackCupertinoLocalizationsDelegate(),
              FallbackMaterialLocalizationsDelegate(),
              DefaultWidgetsLocalizations.delegate,
              DefaultMaterialLocalizations.delegate,
            ],
            builder: (context, child) => AppPreferencesScope(
              preferences: preferences,
              child: child ?? const SizedBox.shrink(),
            ),
            navigatorKey: NavigationService.navigatorKey,
            navigatorObservers: [
              ScreenTrailObserver(ClientTelemetryService.instance.tracker),
              titleObserver,
              _NativeRoutePersistenceObserver(),
            ],
            // One concrete initial page: no hidden intermediate study screen beneath a QR/deep link.
            onGenerateInitialRoutes: (name) => [
              _route(RouteSettings(name: name)),
            ],
            onGenerateRoute: _route,
          ),
  );

  Route<dynamic> _route(RouteSettings settings) {
    final uri = Uri.tryParse(settings.name ?? '/') ?? Uri(path: '/');
    final route = CertificationsRoute.parse(uri);
    final path = uri.toString();
    Widget content;
    String title = 'appName';
    String? back;
    switch (route.screen) {
      case CertificationsScreen.landing:
        content = kIsWeb
            ? const OnBoardingScreen()
            : const CanonicalEntry(path: '/v1/dashboard');
        break;
      case CertificationsScreen.overview:
        title = 'navOverview';
        content = kIsWeb
            ? const OverviewScreen()
            : const _BrowserDestination(path: '/overview');
        break;
      case CertificationsScreen.syncAuth:
        final parser = MyRouteParser(settings: settings);
        content = OnSyncAuthScreen(
          authExchangeToken: resolveAuthExchangeToken(
            readParam: parser.parsedParams,
          ),
        );
        break;
      case CertificationsScreen.learn:
        content = kIsWeb
            ? LearnScreen(topicId: route.id!)
            : _BrowserDestination(path: path);
        break;
      case CertificationsScreen.plans:
        content = kIsWeb
            ? _PublicWorkspace(
                titleKey: 'plans',
                path: path,
                session: session,
                child: const OnPlansScreen(),
              )
            : const _BrowserDestination(path: '/plans');
        break;
      case CertificationsScreen.catalog:
        title = 'workspaceCatalog';
        content = _PublicWorkspace(
          titleKey: title,
          path: path,
          session: session,
          child: const PublicCatalogScreen(),
        );
        break;
      case CertificationsScreen.quizDetail:
        title = 'workspaceOpenQuiz';
        back = '/v1/catalog';
        content = _PublicWorkspace(
          titleKey: title,
          path: path,
          session: session,
          child: uri.queryParameters['take'] == 'true'
              ? AttemptStartScreen(quizId: route.id!)
              : PublicQuizPresentationScreen(quizId: route.id!),
        );
        break;
      case CertificationsScreen.sharedQuiz:
        content = OnSharedQuizScreen(shareToken: route.id!);
        break;
      case CertificationsScreen.certificate:
        content = CertificateVerificationScreen(
          code: route.id!,
          service: widget.certificateService,
        );
        if (session.status == SessionStatus.authenticated) {
          content = _PublicWorkspace(
            titleKey: 'certificateVerification',
            path: path,
            session: session,
            child: content,
          );
        }
        break;
      case CertificationsScreen.publicQuizStatistics:
        content = _PublicWorkspace(
          titleKey: 'workspaceQuizStatistics',
          path: path,
          session: session,
          child: PublicQuizStatisticsScreen(quizId: route.id!),
        );
        break;
      case CertificationsScreen.dashboard:
        title = 'workspaceDashboardNav';
        content = const AttemptDashboardScreen();
        break;
      case CertificationsScreen.studies:
        title = 'workspaceStudiesNav';
        content = const OnStudyDashboardScreen();
        break;
      case CertificationsScreen.certificates:
        title = 'certificates';
        content = const OnCertificatesScreen();
        break;
      case CertificationsScreen.history:
        title = 'attemptHistory';
        content = AttemptHistoryScreen(
          initialStatus: AttemptHistoryStatus.fromQueryValue(
            route.queryParameters['status'],
          ),
        );
        break;
      case CertificationsScreen.studyNew:
        back = '/v1/studies';
        title = 'quizCreate';
        if (route.preparedStudyId != null) {
          title = 'workspaceContinueSetup';
          content = PreparedStudyEntry(studyId: route.preparedStudyId!);
        } else {
          content = switch (uri.queryParameters['intent']) {
            'authoring' || 'hybrid' => const ManualAuthoringEntry(),
            'assessment' => OnQuizWizardScreen(
              onGenerate: () {},
              launchIntent: 'assessment',
            ),
            _ => const QuizCreationEntry(),
          };
        }
        break;
      case CertificationsScreen.studyDetail:
        back = '/v1/studies';
        title = 'workspaceContinueSetup';
        content = PreparedStudyEntry(studyId: route.id!);
        break;
      case CertificationsScreen.studyQuestions:
        back = '/v1/studies/${Uri.encodeComponent(route.id!)}?intent=authoring';
        title = 'quizComposeTitle';
        content = StudyQuestionsEntry(studyId: route.id!);
        break;
      case CertificationsScreen.studyPublicQuestions:
        back = '/v1/studies/${Uri.encodeComponent(route.id!)}/questions';
        title = 'reusePublicQuestions';
        content = PublicQuestionPickerScreen(studyId: route.id!);
        break;
      case CertificationsScreen.generation:
        back = '/v1/studies';
        title = 'workspaceGenerating';
        content = GenerationProgressScreen(jobId: route.id!);
        break;
      case CertificationsScreen.attempt:
        back = '/v1/history';
        title = 'attemptTitle';
        content = AttemptScreen(attemptId: route.id!);
        break;
      case CertificationsScreen.attemptResults:
        back = '/v1/history';
        title = 'workspaceReviewResults';
        content = AttemptResultsScreen(
          attemptId: route.id!,
          certificateService: widget.certificateService,
        );
        break;
      case CertificationsScreen.ownedQuizStatistics:
        back = '/v1/studies';
        title = 'workspaceQuizStatistics';
        content = OwnedQuizStatisticsScreen(quizId: route.id!);
        break;
      case CertificationsScreen.notFound:
        content = const Scaffold(body: Center(child: Text('404')));
        break;
    }
    if (!kIsWeb && path == NativeLoginScreen.route) {
      content = const NativeLoginScreen();
    }
    if (route.requiresAuth) {
      content = SessionGate(
        requestedPath: path,
        session: session,
        legalConsentService: widget.legalConsentService,
        enforceNativeOnboarding:
            widget.enforceNativeOnboarding ??
            (widget.legalConsentService != null ||
                CertificationsLegalConsentService.isNativePlatform()),
        authenticatedChild: AuthenticatedShell(
          titleKey: title,
          currentPath: path,
          backPath: back,
          child: content,
        ),
      );
    }
    return MaterialPageRoute(
      settings: RouteSettings(name: path),
      builder: (_) => content,
    );
  }
}

class _PublicWorkspace extends StatefulWidget {
  const _PublicWorkspace({
    required this.titleKey,
    required this.path,
    required this.child,
    required this.session,
  });
  final String titleKey, path;
  final Widget child;
  final SessionService session;
  @override
  State<_PublicWorkspace> createState() => _PublicWorkspaceState();
}

class _PublicWorkspaceState extends State<_PublicWorkspace> {
  late final Future<SessionStatus> check = widget.session.refresh();
  @override
  Widget build(BuildContext context) => FutureBuilder<SessionStatus>(
    future: check,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (snapshot.data == SessionStatus.authenticated) {
        return AuthenticatedShell(
          titleKey: widget.titleKey,
          currentPath: widget.path,
          backPath: widget.path.startsWith('/v1/quizzes/')
              ? '/v1/catalog'
              : null,
          child: widget.child,
        );
      }
      return Scaffold(
        appBar: BoardingAppBar(
          height: MediaQuery.sizeOf(context).width >= 1024
              ? 64.0
              : 56.0,
        ),
        endDrawer: const MobileSideMenu(),
        body: SafeArea(child: WorkspaceShellScope(child: widget.child)),
      );
    },
  );
}

/// The visible named page owns document.title, including browser back/forward.
class _VisibleTitleObserver extends NavigatorObserver {
  _VisibleTitleObserver({required this.locale});
  final Locale? Function() locale;
  String path = '/';
  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    path = topRoute.settings.name ?? path;
    refresh();
  }

  void refresh() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = navigator?.context;
      if (context == null || !context.mounted) return;
      final copy = AppLocalizations(
        locale() ?? Localizations.localeOf(context),
      );
      final route = CertificationsRoute.parse(Uri.parse(path));
      final key = switch (route.screen) {
        CertificationsScreen.dashboard => 'workspaceDashboardNav',
        CertificationsScreen.studies => 'workspaceStudiesNav',
        CertificationsScreen.history => 'attemptHistory',
        CertificationsScreen.certificates => 'certificates',
        CertificationsScreen.certificate => 'certificateVerification',
        CertificationsScreen.generation => 'workspaceGenerating',
        CertificationsScreen.attempt => 'attemptTitle',
        CertificationsScreen.attemptResults => 'workspaceReviewResults',
        CertificationsScreen.studyNew => 'quizCreate',
        CertificationsScreen.studyDetail => 'workspaceStudyWorkspace',
        CertificationsScreen.studyQuestions => 'quizComposeTitle',
        CertificationsScreen.studyPublicQuestions => 'reusePublicQuestions',
        CertificationsScreen.catalog => 'workspaceCatalog',
        CertificationsScreen.quizDetail => 'workspaceOpenQuiz',
        CertificationsScreen.ownedQuizStatistics ||
        CertificationsScreen.publicQuizStatistics => 'workspaceQuizStatistics',
        CertificationsScreen.plans => 'plans',
        CertificationsScreen.overview => 'navOverview',
        CertificationsScreen.syncAuth => 'loading',
        _ => 'appName',
      };
      final section = copy.text(key);
      SystemChrome.setApplicationSwitcherDescription(
        ApplicationSwitcherDescription(
          label: key == 'appName'
              ? copy.text('appName')
              : '$section · ${copy.text('appName')}',
          primaryColor: Theme.of(context).colorScheme.surface.toARGB32(),
        ),
      );
    });
  }
}

class _BrowserDestination extends StatefulWidget {
  const _BrowserDestination({required this.path});
  final String path;
  @override
  State<_BrowserDestination> createState() => _BrowserDestinationState();
}

class _BrowserDestinationState extends State<_BrowserDestination> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      redirectToUrl(
        Uri.parse(
          'https://certifications.asodya.com',
        ).resolve(widget.path).toString(),
      );
      NavigationService.go('/v1/dashboard', replace: true);
    });
  }

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

/// Persists the active native workspace route so OS background kills and
/// relaunches restore the exact screen the user left.
class _NativeRoutePersistenceObserver extends NavigatorObserver {
  void _persist(Route<dynamic>? route) {
    if (!NativeAuthService.instance.signedIn) return;
    final name = route?.settings.name?.trim();
    if (name == null || name.isEmpty) return;
    if (name == '/' ||
        name == NativeLoginScreen.route ||
        name == '/sync' ||
        name.startsWith('/sync?') ||
        name.startsWith('/v1/sync-auth')) {
      return;
    }
    unawaited(PendingIntentStore.instance.saveLastNativeRoute(name));
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _persist(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    _persist(newRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _persist(previousRoute);
  }
}
