import 'package:flutter_test/flutter_test.dart';
import 'package:yappp/app/app.dart';
import 'package:yappp/bootstrap/dependency_injection.dart';
import 'package:yappp/bootstrap/environment.dart';

void main() {
  setUp(() async {
    await configureDependencies(
      environment: const EnvironmentConfig(
        supabaseUrl: 'https://example.supabase.co',
        supabaseAnonKey: 'anon-key',
      ),
      reset: true,
    );
  });

  testWidgets('renders dark-first foundation preview and navigates', (
    tester,
  ) async {
    await tester.pumpWidget(const YapppApp());
    await tester.pumpAndSettle();

    expect(find.text('yappp'), findsOneWidget);
    expect(find.text('Phase 1 — Foundation ready'), findsOneWidget);

    await tester.tap(find.text('Preview auth route'));
    await tester.pumpAndSettle();

    expect(find.text('Auth arrives in Phase 3'), findsOneWidget);
  });
}
