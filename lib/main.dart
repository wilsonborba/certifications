import 'package:certifications/presentation/components/app_error_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:certifications/domain/services/native_auth_service.dart';
import 'package:certifications/domain/services/pending_intent_store.dart';
import 'package:certifications/presentation/widgets/auth/native_login_screen.dart';
import 'package:certifications/app.dart';
import 'package:certifications/domain/services/linux_app_updater.dart';
import 'package:certifications/core/settings.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/domain/services/client_telemetry_service.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await initializeDateFormatting();

  final Uri initialUri = Uri.base;
  setUrlStrategy(PathUrlStrategy());

  registerDesignLicenses();

  await Settings().init();
  if (!kIsWeb) await NativeAuthService.instance.initialize();

  await LinuxAppUpdater.instance.initialize();

  ClientTelemetryService.instance.initialize();

  ErrorWidget.builder = (details) => AppErrorView.fromFlutterError(details);

  final String? savedNativeRoute = (!kIsWeb && NativeAuthService.instance.signedIn)
      ? await PendingIntentStore.instance.readLastNativeRoute()
      : null;

  final String? initialRoute = kIsWeb
      ? (initialUri.hasQuery
            ? '${initialUri.path.isEmpty ? '/' : initialUri.path}?${initialUri.query}'
            : (initialUri.path.isEmpty ? '/' : initialUri.path))
      : (!kIsWeb && NativeAuthService.instance.pending
            ? NativeLoginScreen.route
            : savedNativeRoute);

  runApp(App(initialRoute: initialRoute));
}
