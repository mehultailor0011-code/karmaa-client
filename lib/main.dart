import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'approvals_screen.dart';
import 'auth_controller.dart';
import 'home_screen.dart';
import 'login_screen.dart';

const _navy = Color(0xFF0F1F3D);
const _lime = Color(0xFFC6F36B);

final supabaseClientProvider = Provider<SupabaseClient>(
  (_) => Supabase.instance.client,
);

final authControllerProvider = Provider<AuthController>((ref) {
  final controller = AuthController(ref.watch(supabaseClientProvider));
  ref.onDispose(controller.dispose);
  return controller;
});

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authControllerProvider);
  final router = GoRouter(
    initialLocation: '/login',
    refreshListenable: auth,
    redirect: (context, state) {
      final onLoginPage = state.matchedLocation == '/login';
      if (!auth.isSignedIn) {
        return onLoginPage ? null : '/login';
      }
      return onLoginPage ? '/' : null;
    },
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
      GoRoute(
        path: '/approvals',
        builder: (context, state) => const ApprovalsScreen(),
      ),
      GoRoute(
        path: '/approvals/:approvalId',
        builder: (context, state) => ApprovalDetailScreen(
          approvalId: state.pathParameters['approvalId']!,
        ),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

ThemeData _buildTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(seedColor: _navy, brightness: brightness)
      .copyWith(
        primary: isDark ? _lime : _navy,
        onPrimary: isDark ? _navy : Colors.white,
        secondary: _lime,
        onSecondary: _navy,
        surface: isDark ? const Color(0xFF17243A) : Colors.white,
      );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: isDark
        ? const Color(0xFF0B1424)
        : const Color(0xFFF4F6FA),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
    ),
  );
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Karmaa Client',
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      routerConfig: ref.watch(routerProvider),
    );
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
    throw StateError(
      'SUPABASE_URL and SUPABASE_ANON_KEY must be supplied with '
      '--dart-define-from-file=env.json.',
    );
  }

  await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseAnonKey);
  runApp(const ProviderScope(child: MyApp()));
}
