import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:karmaa_client/app_shell.dart';
import 'package:karmaa_client/approvals_repository.dart';
import 'package:karmaa_client/auth_controller.dart';
import 'package:karmaa_client/main.dart';

void main() {
  for (final size in [const Size(390, 844), const Size(320, 568)]) {
    testWidgets('shell fills ${size.width}x${size.height} with bottom nav', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final client = SupabaseClient(
        'http://127.0.0.1:8000',
        '',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      final auth = AuthController(client);
      final router = _router();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWithValue(auth),
            pendingApprovalCountProvider.overrideWith((ref) async => 3),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      final navRect = tester.getRect(find.byType(NavigationBar));
      expect(find.text('Home content'), findsOneWidget);
      expect(navRect.bottom, closeTo(size.height, 1));
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Services'));
      await tester.pumpAndSettle();
      expect(find.text('Services content'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      router.dispose();
      auth.dispose();
    });
  }

  testWidgets('detail AppBar back returns to the same navigation tab', (
    tester,
  ) async {
    final client = SupabaseClient(
      'http://127.0.0.1:8000',
      '',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    final auth = AuthController(client);
    final router = _router();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWithValue(auth),
          pendingApprovalCountProvider.overrideWith((ref) async => 0),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    router.go('/services');
    await tester.pumpAndSettle();
    router.push('/services/detail');
    await tester.pumpAndSettle();

    expect(find.text('Service details'), findsOneWidget);
    expect(find.byTooltip('Back'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Services content'), findsOneWidget);
    expect(find.byTooltip('Back'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    router.dispose();
    auth.dispose();
  });
}

GoRouter _router() {
  return GoRouter(
    initialLocation: '/',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(navigationShell: shell),
        branches: [
          _branch('/', 'Home content'),
          _branch('/services', 'Services content'),
          _branch('/approvals', 'Approvals content'),
          _branch('/payments', 'Payments content'),
        ],
      ),
    ],
  );
}

StatefulShellBranch _branch(String path, String label) {
  return StatefulShellBranch(
    routes: [
      GoRoute(
        path: path,
        builder: (context, state) => Center(child: Text(label)),
        routes: path == '/services'
            ? [
                GoRoute(
                  path: 'detail',
                  builder: (context, state) =>
                      const Center(child: Text('Service detail content')),
                ),
              ]
            : const [],
      ),
    ],
  );
}
