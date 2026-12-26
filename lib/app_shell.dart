import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'app_ui.dart';
import 'approvals_repository.dart';
import 'main.dart' show authControllerProvider;

class AppShell extends ConsumerWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = GoRouter.of(context)
        .routeInformationProvider
        .value
        .uri
        .path;
    final detailTitle = switch (location) {
      final path when path.startsWith('/services/') => 'Service details',
      final path when path.startsWith('/approvals/') => 'Approval details',
      _ => null,
    };
    final branchNavigator = navigationShell
        .route
        .branches[navigationShell.currentIndex]
        .navigatorKey
        .currentState;
    final showBack = detailTitle != null;
    final count = ref.watch(pendingApprovalCountProvider);
    final pendingCount = count.when(
      data: (value) => value,
      error: (error, stackTrace) => null,
      loading: () => null,
    );
    final clientName =
        ref.watch(authControllerProvider).profile?.name ?? 'Client';
    return Scaffold(
      appBar: AppBar(
        leading: showBack
            ? IconButton(
                tooltip: 'Back',
                onPressed: () {
                  if (context.canPop()) {
                    context.pop();
                    return;
                  }
                  if (branchNavigator != null && branchNavigator.canPop()) {
                    branchNavigator.pop();
                    return;
                  }
                  context.go(
                    location.startsWith('/services/')
                        ? '/services'
                        : '/approvals',
                  );
                },
                icon: const Icon(Icons.arrow_back),
              )
            : null,
        title: detailTitle != null
            ? Text(detailTitle)
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: brandNavy,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.spa_rounded,
                      size: 20,
                      color: brandLime,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Flexible(
                    child: Text(
                      'Karmaa Client',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Profile and account',
            onSelected: (value) async {
              if (value == 'profile') {
                await context.push('/profile');
                return;
              }
              if (value != 'logout') return;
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
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                enabled: false,
                value: 'profile',
                child: Text(
                  clientName,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem<String>(
                value: 'profile',
                child: Row(
                  children: [
                    Icon(Icons.person_outline),
                    SizedBox(width: 12),
                    Text('Profile'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem<String>(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout_rounded),
                    SizedBox(width: 12),
                    Text('Logout'),
                  ],
                ),
              ),
            ],
            child: const SizedBox(
              width: 56,
              height: 56,
              child: Icon(Icons.account_circle_outlined, size: 28),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SizedBox.expand(child: AppPageFrame(child: navigationShell)),
      bottomNavigationBar: SafeArea(
        top: false,
        child: SizedBox(
          height: 80,
          child: AppPageFrame(
            child: NavigationBar(
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: (index) {
                navigationShell.goBranch(
                  index,
                  initialLocation: index == navigationShell.currentIndex,
                );
              },
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: 'Home',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.grid_view_outlined),
                  selectedIcon: Icon(Icons.grid_view_rounded),
                  label: 'Services',
                ),
                NavigationDestination(
                  icon: _ApprovalNavIcon(count: pendingCount),
                  selectedIcon: _ApprovalNavIcon(
                    count: pendingCount,
                    selected: true,
                  ),
                  label: 'Approvals',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.account_balance_wallet_outlined),
                  selectedIcon: Icon(Icons.account_balance_wallet_rounded),
                  label: 'Payments',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ApprovalNavIcon extends StatelessWidget {
  const _ApprovalNavIcon({required this.count, this.selected = false});

  final int? count;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      selected ? Icons.fact_check_rounded : Icons.fact_check_outlined,
    );
    if (count == null || count == 0) return icon;
    return Badge(label: Text(count! > 99 ? '99+' : '$count'), child: icon);
  }
}
