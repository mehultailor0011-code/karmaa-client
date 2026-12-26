import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'app_ui.dart';
import 'approvals_repository.dart';
import 'client_profile_repository.dart';
import 'client_services_repository.dart';
import 'main.dart' show authControllerProvider;
import 'payments_repository.dart';
import 'service_screens.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Future<void> _refresh() async {
    ref.invalidate(clientServicesDataProvider);
    ref.invalidate(clientPaymentsProvider);
    ref.invalidate(clientApprovalsProvider);
    ref.invalidate(clientBusinessNameProvider);
    ref.invalidate(pendingApprovalCountProvider);
    await Future.wait([
      ref
          .read(clientServicesDataProvider.future)
          .then<void>((_) {}, onError: (Object _) {}),
      ref
          .read(clientPaymentsProvider.future)
          .then<void>((_) {}, onError: (Object _) {}),
      ref
          .read(clientBusinessNameProvider.future)
          .then<void>((_) {}, onError: (Object _) {}),
      ref
          .read(pendingApprovalCountProvider.future)
          .then<void>((_) {}, onError: (Object _) {}),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final name = auth.profile?.name ?? 'Client';
    final businessName = ref
        .watch(clientBusinessNameProvider)
        .when(
          data: (value) => value ?? 'Client portal',
          loading: () => 'Client portal',
          error: (error, stackTrace) => 'Client portal',
        );
    return ref
        .watch(clientServicesDataProvider)
        .when(
          skipLoadingOnRefresh: false,
          loading: () => _refreshable(
            ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: const [
                _GreetingSkeleton(),
                SizedBox(height: 14),
                _SummarySkeleton(),
                SizedBox(height: 22),
                _ServiceSkeleton(),
                SizedBox(height: 12),
                _ServiceSkeleton(),
              ],
            ),
          ),
          error: (error, stackTrace) => _refreshable(
            ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                _GreetingCard(name: name, businessName: businessName),
                const SizedBox(height: 40),
                const AppEmptyState(
                  icon: Icons.cloud_off_outlined,
                  message:
                      'Home data load nahi ho saka. Dobara koshish karein.',
                ),
                Center(
                  child: FilledButton.icon(
                    onPressed: () => ref.invalidate(clientServicesDataProvider),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ),
              ],
            ),
          ),
          data: (data) => _refreshable(
            ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                _GreetingCard(name: name, businessName: businessName),
                const SizedBox(height: 14),
                const _ActionNeededStrip(),
                const SizedBox(height: 14),
                _PaymentSummaryCard(data: data),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Aapki services',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.go('/services'),
                      child: const Text('Sab dekhein'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (data.services.isEmpty)
                  const Card(
                    child: AppEmptyState(
                      icon: Icons.grid_view_rounded,
                      message: 'Abhi koi service nahi hai',
                    ),
                  )
                else
                  ...data.services.map(
                    (service) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: ServiceCard(
                        service: service,
                        onTap: service.id == null
                            ? null
                            : () => context.push('/services/${service.id}'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
  }

  Widget _refreshable(Widget child) {
    return RefreshIndicator(onRefresh: _refresh, child: child);
  }
}

class _GreetingCard extends StatelessWidget {
  const _GreetingCard({required this.name, required this.businessName});

  final String name;
  final String businessName;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      color: brandNavy,
      child: Stack(
        children: [
          Positioned(
            right: -28,
            top: -32,
            child: Container(
              width: 138,
              height: 138,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: brandLime.withValues(alpha: 0.1),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Namaste, $name',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        businessName,
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: brandLime,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.waving_hand_rounded,
                    color: brandNavy,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionNeededStrip extends ConsumerWidget {
  const _ActionNeededStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pendingCount = ref
        .watch(pendingApprovalCountProvider)
        .when(
          data: (count) => count,
          loading: () => 0,
          error: (error, stackTrace) => 0,
        );
    final payments = ref.watch(clientPaymentsProvider);
    final nextDue = payments.when(
      data: _findNextUnpaidPayment,
      loading: () => null,
      error: (error, stackTrace) => null,
    );
    if (pendingCount == 0 && nextDue == null) return const SizedBox.shrink();

    return Card(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Column(
        children: [
          if (pendingCount > 0)
            ListTile(
              minVerticalPadding: 12,
              leading: const Icon(Icons.fact_check_outlined),
              title: Text('$pendingCount pending approvals'),
              subtitle: const Text('Approvals review karein'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go('/approvals'),
            ),
          if (nextDue != null)
            ListTile(
              minVerticalPadding: 12,
              leading: const Icon(Icons.event_outlined),
              title: Text('Next payment due · ${formatAppDate(nextDue.date)}'),
              subtitle: Text(formatRupees(nextDue.amount)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go('/payments'),
            ),
        ],
      ),
    );
  }

  PaymentReceipt? _findNextUnpaidPayment(List<ClientPayment> payments) {
    final today = DateTime.now();
    final items =
        payments
            .expand((payment) => payment.receipts)
            .where(
              (item) =>
                  item.isOutstanding && item.date != null && item.amount != 0,
            )
            .toList()
          ..sort((a, b) => a.date!.compareTo(b.date!));
    final future = items.where((item) {
      final date = item.date!;
      return !DateTime(
        date.year,
        date.month,
        date.day,
      ).isBefore(DateTime(today.year, today.month, today.day));
    });
    if (future.isNotEmpty) return future.first;
    return items.isEmpty ? null : items.last;
  }
}

class _PaymentSummaryCard extends StatelessWidget {
  const _PaymentSummaryCard({required this.data});

  final ClientServicesData data;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final paid = data.paid;
    final total = data.total;
    final progress = paid == null || total == null || total <= 0
        ? 0.0
        : (paid / total).toDouble().clamp(0, 1);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Payment summary',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Icon(
                  Icons.account_balance_wallet_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: _AmountValue(
                    label: 'Paid',
                    amount: data.paid,
                    color: scheme.tertiary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _AmountValue(
                    label: 'Pending',
                    amount: data.pending,
                    color: scheme.secondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Payment progress',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Text(
                  'Total ${formatRupees(data.total)}',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                minHeight: 9,
                value: progress.toDouble(),
                color: scheme.tertiary,
                backgroundColor: scheme.secondary.withValues(alpha: 0.2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AmountValue extends StatelessWidget {
  const _AmountValue({
    required this.label,
    required this.amount,
    required this.color,
  });

  final String label;
  final num? amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            formatRupees(amount),
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: color, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}

class _GreetingSkeleton extends StatelessWidget {
  const _GreetingSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Card(
      color: brandNavy,
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSkeleton(width: 190, height: 24),
            SizedBox(height: 12),
            AppSkeleton(width: 120),
          ],
        ),
      ),
    );
  }
}

class _SummarySkeleton extends StatelessWidget {
  const _SummarySkeleton();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSkeleton(width: 170, height: 22),
            SizedBox(height: 20),
            AppSkeleton(width: double.infinity, height: 28),
            SizedBox(height: 16),
            AppSkeleton(width: double.infinity, height: 10),
          ],
        ),
      ),
    );
  }
}

class _ServiceSkeleton extends StatelessWidget {
  const _ServiceSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSkeleton(width: 180, height: 22),
            SizedBox(height: 16),
            AppSkeleton(width: double.infinity),
            SizedBox(height: 12),
            AppSkeleton(width: double.infinity),
            SizedBox(height: 12),
            AppSkeleton(width: 120),
          ],
        ),
      ),
    );
  }
}
