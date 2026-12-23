import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'main.dart' show authControllerProvider;

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final name = auth.profile?.name ?? 'Client';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Karmaa Client'),
        actions: [
          TextButton.icon(
            onPressed: () async {
              final signedOut = await ref
                  .read(authControllerProvider)
                  .signOut();
              if (!signedOut && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      ref.read(authControllerProvider).errorMessage ??
                          'Logout nahi ho saka. Dobara koshish karein.',
                    ),
                  ),
                );
              }
            },
            icon: const Icon(Icons.logout),
            label: const Text('Logout'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: Text(
          'Namaste, $name',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
      ),
    );
  }
}
