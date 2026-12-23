import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:karmaa_client/main.dart';
import 'package:karmaa_client/login_screen.dart';

void main() {
  testWidgets('login screen shows email and password with visibility toggle', (
    tester,
  ) async {
    final client = SupabaseClient(
      'http://127.0.0.1:8000',
      '',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [supabaseClientProvider.overrideWithValue(client)],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );

    expect(find.text('Karmaa Client'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Sign up'), findsNothing);
    expect(
      tester.widget<EditableText>(find.byType(EditableText).last).obscureText,
      isTrue,
    );

    await tester.tap(find.byKey(const Key('password-visibility-toggle')));
    await tester.pump();

    expect(
      tester.widget<EditableText>(find.byType(EditableText).last).obscureText,
      isFalse,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
