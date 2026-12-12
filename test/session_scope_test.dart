import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/dal/remote/api_adapter.dart';
import 'package:certifications/domain/services/session_service.dart';
import 'package:certifications/presentation/components/auth/session_gate.dart';

class OwnedDataProbe extends StatefulWidget {
  const OwnedDataProbe({required this.session, super.key});
  final SessionService session;
  @override
  State<OwnedDataProbe> createState() => _OwnedDataProbeState();
}

class _OwnedDataProbeState extends State<OwnedDataProbe> {
  late final owner = widget.session.email;
  @override
  Widget build(BuildContext context) => Text('Loaded for $owner');
}

Widget guard(SessionService service) => MaterialApp(
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [AppLocalizationsDelegate()],
  home: SessionGate(
    session: service,
    requestedPath: '/v1/studies',
    authenticatedChild: OwnedDataProbe(session: service),
  ),
);
void main() {
  testWidgets(
    'account switch discards cached private screen state even between frames',
    (tester) async {
      var email = 'first@example.test';
      final service = SessionService(
        adapter: ApiAdapter(
          client: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'data': {'email': email},
              }),
              200,
            ),
          ),
        ),
      );
      await tester.pumpWidget(guard(service));
      await tester.pumpAndSettle();
      expect(find.text('Loaded for first@example.test'), findsOneWidget);
      service.clear();
      email = 'second@example.test';
      await service.refresh();
      await tester.pumpAndSettle();
      expect(find.text('Loaded for first@example.test'), findsNothing);
      expect(find.text('Loaded for second@example.test'), findsOneWidget);
    },
  );
  testWidgets(
    'native signed-out entry is ordinary login rather than marketing',
    (tester) async {
      final service = SessionService(
        adapter: ApiAdapter(
          client: MockClient((_) async => http.Response('', 401)),
        ),
      );
      await tester.pumpWidget(guard(service));
      await tester.pumpAndSettle();
      expect(find.text('Log in'), findsOneWidget);
      expect(find.byKey(const Key('landing-hero')), findsNothing);
      expect(find.text('Certifications'), findsOneWidget);
    },
  );
  testWidgets(
    'session service failure offers retry without starting a login loop',
    (tester) async {
      var reads = 0;
      final service = SessionService(
        adapter: ApiAdapter(
          client: MockClient(
            (_) async => reads++ == 0
                ? http.Response('', 503)
                : http.Response(
                    '{"data":{"email":"learner@example.test"}}',
                    200,
                  ),
          ),
        ),
      );
      await tester.pumpWidget(guard(service));
      await tester.pumpAndSettle();
      expect(find.text('Log in'), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Loaded for learner@example.test'), findsOneWidget);
      expect(reads, 2);
    },
  );
}
