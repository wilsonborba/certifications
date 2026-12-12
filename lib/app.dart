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
import 'package:certifications/presentation/components/auth/auth_artifact_params.dart';
import 'package:certifications/presentation/components/auth/session_gate.dart';
import 'package:certifications/presentation/widgets/auth/on_sync_auth.dart';
import 'package:certifications/presentation/widgets/certificates/certificate_verification_screen.dart';
import 'package:certifications/presentation/widgets/landing/landing_scaffold.dart';
import 'package:certifications/presentation/widgets/plans/on_plans.dart';
import 'package:certifications/presentation/widgets/quiz/on_shared_quiz.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/study_questions_entry.dart';
import 'package:certifications/presentation/widgets/generation_progress_screen.dart';
import 'package:certifications/presentation/widgets/quiz/attempt_screen.dart';
import 'package:certifications/presentation/widgets/quiz/attempt_start_screen.dart';
import 'package:certifications/presentation/widgets/attempt_review_screens.dart';
import 'package:certifications/presentation/components/auth/verify_session.dart';
import 'package:certifications/presentation/widgets/boarding/on_boarding.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:certifications/presentation/widgets/auth/native_login_screen.dart';

class App extends StatefulWidget {
  const App({this.initialRoute, this.certificateService, super.key});

  /// Optional initial route and certificate service keep route-level app tests
  /// on the same public routing and API path as a scanned certificate QR code.
  final String? initialRoute;
  final CertificateVerificationApiService? certificateService;

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  final preferences = AppPreferences();
  @override
  void initState() {
    super.initState();
    preferences.load();
  }

  @override
  void dispose() {
    preferences.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: preferences,
    builder: (_, __) => MaterialApp(
      debugShowCheckedModeBanner: false,
      initialRoute: widget.initialRoute,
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
      ],
      onGenerateRoute: (settings) {
        final currentUri = Uri.tryParse(
          widget.initialRoute ?? getLocationHref(),
        );
        final currentScreen = currentUri == null
            ? null
            : CertificationsRoute.parse(currentUri).screen;
        final segmentPath = Uri.tryParse(settings.name ?? '')?.path;
        if (currentScreen == CertificationsScreen.certificate &&
            (segmentPath == '/' ||
                segmentPath == '/v1' ||
                segmentPath == '/v1/certificates' ||
                segmentPath == '/certificates')) {
          // Flutter's default deep-link stack traverses intermediate paths.
          // Keep those placeholders from invoking the signed-in dashboard
          // while a public certificate link is being opened.
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => const SizedBox.shrink(),
          );
        }
        if (!kIsWeb && settings.name == NativeLoginScreen.route) {
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => const NativeLoginScreen(),
          );
        }
        final parser = MyRouteParser(settings: settings);
        final parsedUri = Uri.tryParse(settings.name ?? '') ?? Uri(path: '/');
        final route = CertificationsRoute.parse(parsedUri);
        final authExchangeToken = resolveAuthExchangeToken(
          readParam: parser.parsedParams,
        );
        if (route.screen == CertificationsScreen.syncAuth) {
          return MaterialPageRoute(
            settings: const RouteSettings(name: OnSyncAuthScreen.route),
            builder: (_) =>
                OnSyncAuthScreen(authExchangeToken: authExchangeToken),
          );
        }
        if (route.screen == CertificationsScreen.learn && route.id != null) {
          return MaterialPageRoute(
            settings: RouteSettings(name: '/learn/${route.id}'),
            builder: (_) => LearnScreen(topicId: route.id!),
          );
        }
        if (route.screen == CertificationsScreen.plans) {
          return MaterialPageRoute(
            settings: const RouteSettings(name: OnPlansScreen.route),
            builder: (_) => const OnPlansScreen(),
          );
        }
        if (route.screen == CertificationsScreen.attempt && route.id != null) {
          return MaterialPageRoute(
            settings: RouteSettings(
              name: '/v1/attempts/${Uri.encodeComponent(route.id!)}',
            ),
            builder: (_) => AttemptScreen(attemptId: route.id!),
          );
        }
        if (route.screen == CertificationsScreen.quizDetail &&
            route.id != null) {
          return MaterialPageRoute(
            settings: RouteSettings(name: route.routeTemplate),
            builder: (_) => AttemptStartScreen(quizId: route.id!),
          );
        }
        // Quiz share links (#40): anonymous-friendly preview, auth-gated
        // only at the point of actually starting the quiz.
        if (route.screen == CertificationsScreen.sharedQuiz &&
            route.id != null) {
          return MaterialPageRoute(
            settings: RouteSettings(name: route.routeTemplate),
            builder: (_) => OnSharedQuizScreen(shareToken: route.id!),
          );
        }
        if (route.screen == CertificationsScreen.studyNew) {
          final preparedStudyId = route.preparedStudyId;
          if (preparedStudyId != null) {
            return MaterialPageRoute(
              settings: const RouteSettings(name: '/v1/studies/new'),
              builder: (_) => SessionGate(preparedStudyId: preparedStudyId),
            );
          }
        }
        if (route.screen == CertificationsScreen.studyQuestions &&
            route.id != null) {
          return MaterialPageRoute(
            settings: RouteSettings(name: route.routeTemplate),
            builder: (_) => SessionGate(
              authenticatedChild: StudyQuestionsEntry(studyId: route.id!),
            ),
          );
        }
        if (route.screen == CertificationsScreen.studyDetail &&
            route.id != null) {
          return MaterialPageRoute(
            settings: RouteSettings(name: route.routeTemplate),
            builder: (_) => SessionGate(preparedStudyId: route.id!),
          );
        }
        if (route.screen == CertificationsScreen.generation &&
            route.id != null) {
          return MaterialPageRoute(
            settings: RouteSettings(
              name: '/v1/generations/${Uri.encodeComponent(route.id!)}',
            ),
            builder: (_) => SessionGate(
              authenticatedChild: GenerationProgressScreen(jobId: route.id!),
            ),
          );
        }
        if (route.screen == CertificationsScreen.dashboard) {
          return MaterialPageRoute(
            settings: RouteSettings(name: route.routeTemplate),
            builder: (_) =>
                const _AuthenticatedContent(child: AttemptDashboardScreen()),
          );
        }
        if (route.screen == CertificationsScreen.history) {
          return MaterialPageRoute(
            settings: RouteSettings(name: route.routeTemplate),
            builder: (_) => _AuthenticatedContent(
              child: AttemptHistoryScreen(
                initialStatus: AttemptHistoryStatus.fromQueryValue(
                  route.queryParameters['status'],
                ),
              ),
            ),
          );
        }
        if (route.screen == CertificationsScreen.attemptResults &&
            route.id != null) {
          return MaterialPageRoute(
            settings: RouteSettings(name: route.routeTemplate),
            builder: (_) => _AuthenticatedContent(
              child: AttemptResultsScreen(
                attemptId: route.id!,
                certificateService: widget.certificateService,
              ),
            ),
          );
        }
        if (route.screen == CertificationsScreen.publicQuizStatistics &&
            route.id != null) {
          return MaterialPageRoute(
            settings: RouteSettings(name: route.routeTemplate),
            builder: (_) => PublicQuizStatisticsScreen(quizId: route.id!),
          );
        }
        if (route.screen == CertificationsScreen.ownedQuizStatistics &&
            route.id != null) {
          return MaterialPageRoute(
            settings: RouteSettings(name: route.routeTemplate),
            builder: (_) => _AuthenticatedContent(
              child: OwnedQuizStatisticsScreen(quizId: route.id!),
            ),
          );
        }
        if (route.screen == CertificationsScreen.certificate &&
            route.id != null) {
          return MaterialPageRoute(
            settings: RouteSettings(name: route.routeTemplate),
            builder: (_) => CertificateVerificationScreen(
              code: route.id!,
              service: widget.certificateService,
            ),
          );
        }
        return MaterialPageRoute(
          settings: RouteSettings(name: route.routeTemplate),
          builder: (_) => const SessionGate(),
        );
      },
    ),
  );
}

class _AuthenticatedContent extends StatefulWidget {
  const _AuthenticatedContent({required this.child});
  final Widget child;

  @override
  State<_AuthenticatedContent> createState() => _AuthenticatedContentState();
}

class _AuthenticatedContentState extends State<_AuthenticatedContent> {
  late final Future<bool> _session = isThereSession();

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _session,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return snapshot.data == true ? widget.child : const OnBoardingScreen();
    },
  );
}
