import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'app_ui.dart';
import 'payments_repository.dart';

class PaymentsScreen extends ConsumerWidget {
  const PaymentsScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(clientPaymentsProvider);
    await ref
        .read(clientPaymentsProvider.future)
        .then<void>((_) {}, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(clientPaymentsProvider)
        .when(
          skipLoadingOnRefresh: false,
          loading: () => _refreshable(
            ref,
            ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: const [
                _PaymentSkeleton(),
                SizedBox(height: 16),
                _PaymentSkeleton(),
                SizedBox(height: 12),
                _PaymentSkeleton(),
              ],
            ),
          ),
          error: (error, stackTrace) => _refreshable(
            ref,
            ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                const AppEmptyState(
                  icon: Icons.cloud_off_outlined,
                  message: 'Payments load nahi ho sakin',
                ),
                Center(
                  child: FilledButton.icon(
                    onPressed: () => ref.invalidate(clientPaymentsProvider),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ),
              ],
            ),
          ),
          data: (payments) {
            final total = _sum(payments.map((payment) => payment.total));
            final paid = _sum(payments.map((payment) => payment.paid));
            final pending = _sum(payments.map((payment) => payment.pending));
            final schedule =
                payments
                    .expand((payment) => payment.receipts)
                    .where((item) => item.amount != 0)
                    .toList(growable: false)
                  ..sort((a, b) {
                    if (a.date == null && b.date == null) return 0;
                    if (a.date == null) return 1;
                    if (b.date == null) return -1;
                    return b.date!.compareTo(a.date!);
                  });
            final now = DateTime.now();
            final overdue =
                schedule.where((item) => item.isOverdue(now)).toList()
                  ..sort(_compareScheduleDates);
            final upcoming =
                schedule
                    .where((item) => item.isOutstanding && !item.isOverdue(now))
                    .toList()
                  ..sort(_compareScheduleDates);
            final paidItems = schedule.where((item) => item.isPaid).toList()
              ..sort(_compareScheduleDates);
            final datedUpcoming = upcoming
                .where((item) => item.date != null)
                .toList(growable: false);
            final nextDue = datedUpcoming.isNotEmpty
                ? datedUpcoming.first
                : overdue.isEmpty
                ? null
                : overdue.last;

            return _refreshable(
              ref,
              ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'Payments',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _SummaryTile(
                          label: 'Total',
                          amount: total,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _SummaryTile(
                          label: 'Paid',
                          amount: paid,
                          color: Theme.of(context).colorScheme.tertiary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _SummaryTile(
                          label: 'Pending',
                          amount: pending,
                          color: Theme.of(context).colorScheme.secondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Payment schedule',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  if (nextDue != null) ...[
                    _NextDueCard(item: nextDue),
                    const SizedBox(height: 20),
                  ],
                  if (schedule.isEmpty)
                    const Card(
                      child: AppEmptyState(
                        icon: Icons.event_note_outlined,
                        message: 'Abhi koi payment schedule nahi hai',
                      ),
                    )
                  else ...[
                    if (overdue.isNotEmpty)
                      _ScheduleGroup(
                        title: 'Overdue',
                        items: overdue,
                        color: Theme.of(context).colorScheme.error,
                        onColor: Theme.of(context).colorScheme.onError,
                      ),
                    if (upcoming.isNotEmpty)
                      _ScheduleGroup(
                        title: 'Upcoming',
                        items: upcoming,
                        color: Theme.of(context).colorScheme.secondary,
                        onColor: Theme.of(context).colorScheme.onSecondary,
                      ),
                    if (paidItems.isNotEmpty)
                      _ScheduleGroup(
                        title: 'Paid',
                        items: paidItems,
                        color: Theme.of(context).colorScheme.tertiary,
                        onColor: Theme.of(context).colorScheme.onTertiary,
                      ),
                  ],
                ],
              ),
            );
          },
        );
  }

  Widget _refreshable(WidgetRef ref, Widget child) {
    return RefreshIndicator(onRefresh: () => _refresh(ref), child: child);
  }

  num? _sum(Iterable<num?> amounts) {
    num? sum;
    var found = false;
    for (final amount in amounts) {
      if (amount == null) continue;
      sum = (sum ?? 0) + amount;
      found = true;
    }
    return found ? sum : null;
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.label,
    required this.amount,
    required this.color,
  });

  final String label;
  final num? amount;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FittedBox(
                alignment: Alignment.centerLeft,
                fit: BoxFit.scaleDown,
                child: Text(
                  formatRupees(amount),
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(color: color, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NextDueCard extends StatelessWidget {
  const _NextDueCard({required this.item});

  final PaymentReceipt item;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Icon(
              Icons.event_available_outlined,
              color: scheme.onSecondaryContainer,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Next due',
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(color: scheme.onSecondaryContainer),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatAppDate(item.date),
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: scheme.onSecondaryContainer),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                formatRupees(item.amount),
                textAlign: TextAlign.end,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: scheme.onSecondaryContainer,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScheduleGroup extends StatelessWidget {
  const _ScheduleGroup({
    required this.title,
    required this.items,
    required this.color,
    required this.onColor,
  });

  final String title;
  final List<PaymentReceipt> items;
  final Color color;
  final Color onColor;

  @override
  Widget build(BuildContext context) {
    final grouped = <String, List<PaymentReceipt>>{};
    for (final item in items) {
      final month = item.date == null
          ? 'Date not available'
          : DateFormat('MMMM yyyy').format(item.date!);
      grouped.putIfAbsent(month, () => []).add(item);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        for (final entry in grouped.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
            child: Text(
              entry.key,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          for (final item in entry.value)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  minVerticalPadding: 12,
                  leading: Icon(Icons.payments_outlined, color: color),
                  title: Text(formatRupees(item.amount)),
                  subtitle: Text(formatAppDate(item.date)),
                  trailing: StatusPill(
                    label: item.statusFor(DateTime.now()),
                    backgroundColor: color.withValues(alpha: 0.15),
                    foregroundColor: onColor,
                  ),
                ),
              ),
            ),
        ],
        const SizedBox(height: 12),
      ],
    );
  }
}

int _compareScheduleDates(PaymentReceipt a, PaymentReceipt b) {
  if (a.date == null && b.date == null) return 0;
  if (a.date == null) return 1;
  if (b.date == null) return -1;
  return a.date!.compareTo(b.date!);
}

class _PaymentSkeleton extends StatelessWidget {
  const _PaymentSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSkeleton(width: 160, height: 20),
            SizedBox(height: 14),
            AppSkeleton(width: double.infinity),
            SizedBox(height: 10),
            AppSkeleton(width: 140),
          ],
        ),
      ),
    );
  }
}
