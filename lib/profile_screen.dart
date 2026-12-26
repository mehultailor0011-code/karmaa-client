import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_ui.dart';
import 'client_profile_repository.dart';
import 'main.dart' show authControllerProvider, supabaseClientProvider;
import 'theme_controller.dart';

const supportPhoneNumber = '+910000000000';

final appVersionProvider = FutureProvider<String>((ref) async {
  final info = await PackageInfo.fromPlatform();
  return '${info.version}+${info.buildNumber}';
}, retry: (retryCount, error) => null);

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final businessName = ref.watch(clientBusinessNameProvider);
    final version = ref.watch(appVersionProvider);
    final email = ref.watch(supabaseClientProvider).auth.currentUser?.email;

    return Scaffold(
      appBar: AppBar(
        leading: context.canPop() ? const BackButton() : null,
        title: const Text('Profile'),
      ),
      body: AppPageFrame(
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(clientBusinessNameProvider);
              ref.invalidate(appVersionProvider);
              await Future.wait([
                ref
                    .read(clientBusinessNameProvider.future)
                    .then<void>((_) {}, onError: (Object _) {}),
                ref
                    .read(appVersionProvider.future)
                    .then<void>((_) {}, onError: (Object _) {}),
              ]);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _ProfileValue(
                          icon: Icons.person_outline,
                          label: 'Naam',
                          value: auth.profile?.name ?? '-',
                        ),
                        const Divider(height: 28),
                        _ProfileValue(
                          icon: Icons.email_outlined,
                          label: 'Email',
                          value: email?.trim().isNotEmpty == true
                              ? email!
                              : '-',
                        ),
                        const Divider(height: 28),
                        Row(
                          children: [
                            const Icon(Icons.business_outlined),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Business',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium,
                                  ),
                                  const SizedBox(height: 4),
                                  businessName.when(
                                    data: (name) => Text(
                                      name ?? 'Client portal',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    loading: () =>
                                        const AppSkeleton(width: 160),
                                    error: (error, stackTrace) =>
                                        const Text('Client portal'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Appearance',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        SegmentedButton<ThemeMode>(
                          segments: const [
                            ButtonSegment(
                              value: ThemeMode.system,
                              label: Text('System'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.light,
                              label: Text('Light'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              label: Text('Dark'),
                            ),
                          ],
                          selected: {ref.watch(appThemeModeProvider)},
                          onSelectionChanged: (selection) async {
                            try {
                              await ref
                                  .read(appThemeModeProvider.notifier)
                                  .setThemeMode(selection.single);
                            } catch (error) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Theme save nahi ho saka: $error',
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.support_agent_outlined),
                        title: const Text('Contact support'),
                        subtitle: const Text(supportPhoneNumber),
                        trailing: const Icon(Icons.open_in_new),
                        onTap: () => _contactSupport(context),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.info_outline),
                        title: const Text('App version'),
                        subtitle: version.when(
                          data: Text.new,
                          loading: () => const Text('Loading…'),
                          error: (error, stackTrace) => const Text('-'),
                        ),
                        trailing: version.hasError
                            ? IconButton(
                                tooltip: 'Retry',
                                onPressed: () =>
                                    ref.invalidate(appVersionProvider),
                                icon: const Icon(Icons.refresh),
                              )
                            : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () => _logout(context, ref),
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Logout'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _contactSupport(BuildContext context) async {
    final number = supportPhoneNumber.replaceAll(RegExp(r'[^0-9]'), '');
    final uri = Uri.https('wa.me', '/$number');
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw StateError('WhatsApp link open nahi hua.');
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Support open nahi ho saka: $error')),
        );
      }
    }
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final signedOut = await ref.read(authControllerProvider).signOut();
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
  }
}

class _ProfileValue extends StatelessWidget {
  const _ProfileValue({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.labelMedium),
              const SizedBox(height: 4),
              Text(value, maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ],
    );
  }
}
