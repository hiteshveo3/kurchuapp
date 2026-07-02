import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurchu_app/app/app.dart';
import 'package:kurchu_app/app/router/route_guards.dart';
import 'package:kurchu_app/features/auth/data/auth_repository.dart';
import 'package:kurchu_app/features/auth/domain/auth_user.dart';
import 'package:kurchu_app/features/auth/presentation/providers/auth_controller.dart';

void main() {
  testWidgets('Kurchu app opens to splash', (WidgetTester tester) async {
    await _pumpApp(tester);

    expect(find.text('Kurchu'), findsWidgets);
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets('Kurchu app navigates to onboarding', (
    WidgetTester tester,
  ) async {
    await _pumpApp(tester);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
  });

  testWidgets('Login screen does not expose preview or social shortcuts', (
    WidgetTester tester,
  ) async {
    await _pumpApp(tester);
    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();

    expect(find.byType(ActionChip), findsNothing);
    expect(find.text('Continue with Google'), findsNothing);
    expect(find.text('Continue with Apple'), findsNothing);
  });

  test('Route guards keep restricted modules role-safe', () {
    expect(
      RouteGuards.canAccess(path: '/analytics', role: UserRole.client),
      isFalse,
    );
    expect(
      RouteGuards.canAccess(path: '/settings/company', role: UserRole.client),
      isFalse,
    );
    expect(
      RouteGuards.canAccess(path: '/settings/company', role: UserRole.admin),
      isTrue,
    );
    expect(
      RouteGuards.canAccess(path: '/services', role: UserRole.client),
      isTrue,
    );
  });
}

Future<void> _pumpApp(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWith((ref) => _FakeAuthRepository()),
      ],
      child: const KurchuApp(enableNetworkBanner: false),
    ),
  );
  await tester.pumpAndSettle();
}

class _FakeAuthRepository extends AuthRepository {
  @override
  Future<AuthUser?> restoreSession() async => null;

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
    required UserRole fallbackRole,
  }) async {
    return AuthUser(
      id: 'test-user',
      name: 'Test User',
      email: email,
      role: fallbackRole,
    );
  }
}
