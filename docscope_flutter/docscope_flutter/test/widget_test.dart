import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:docscope/main.dart';
import 'package:docscope/models/models.dart';
import 'package:docscope/screens/admin_shell.dart';
import 'package:docscope/screens/employee_shell.dart';
import 'package:docscope/screens/history_screen.dart';
import 'package:docscope/screens/login_screen.dart';
import 'package:docscope/screens/owner_shell.dart';
import 'package:docscope/screens/query_screen.dart';
import 'package:docscope/screens/registration_screen.dart';
import 'package:docscope/widgets/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('App renders login screen smoke test at 360dp', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 806);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const DocScopeApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Workspace Login'), findsOneWidget);
    expect(find.text('Authenticate to your departmental enclave'), findsOneWidget);
    expect(find.text('http://192.168.100.91:8080'), findsOneWidget);
  });

  test('QueryHistory handles double risk_score and int query_id cleanly', () {
    final entry = QueryHistory.fromJson({
      'query_id': 42,
      'query_text': 'What is the leave policy?',
      'risk_score': 96.8,
      'was_blocked': true,
      'faithfulness_score': 0.0,
      'is_flagged': false,
      'answer': 'Blocked',
    });
    expect(entry.id, 42);
    expect(entry.riskScore, 97);
    expect(entry.faithfulnessScore, 0.0);
  });

  test('friendlyErrorMessage hides raw ClientException and SocketException details', () {
    final msg = friendlyErrorMessage(
      'ClientException with SocketConnection failed (OS Error: Network is unreachable, errno = 101)',
    );
    expect(msg, 'No connection to server. Check Wi-Fi and try again.');
  });

  for (final size in const [Size(390, 844), Size(412, 915)]) {
    final widthLabel = '${size.width.toInt()}dp';
    testWidgets('All primary screens render with zero overflow at $widthLabel', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'custom_base_url': 'http://192.168.100.91:8080'});
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final recordedErrors = <FlutterErrorDetails>[];
      final prevOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        recordedErrors.add(details);
        prevOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = prevOnError);

      final screens = <String, Widget>{
        'LoginScreen': LoginScreen(onLogin: () {}),
        'RegistrationScreen': const RegistrationScreen(),
        'AdminShell': AdminShell(onLogout: () {}),
        'EmployeeShell': EmployeeShell(onLogout: () {}),
        'OwnerShell': OwnerShell(onLogout: () {}),
        'QueryScreen': const Scaffold(body: QueryScreen()),
        'HistoryScreen': const Scaffold(body: HistoryScreen()),
      };

      for (final entry in screens.entries) {
        await tester.pumpWidget(MaterialApp(theme: DS.theme, home: entry.value));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          tester.takeException(),
          isNull,
          reason: '${entry.key} threw exception at $widthLabel',
        );
      }

      final overflowErrors = recordedErrors
          .where((e) => e.exceptionAsString().contains('overflowed'))
          .map((e) => e.exceptionAsString())
          .toList();
      expect(overflowErrors, isEmpty, reason: 'Overflow errors at $widthLabel: $overflowErrors');
    });
  }
}
