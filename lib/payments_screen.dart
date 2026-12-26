import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app_ui.dart';
import 'payments_repository.dart';

class PaymentsScreen extends ConsumerStatefulWidget {
  const PaymentsScreen({super.key});

  @override
  ConsumerState<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends ConsumerState<PaymentsScreen> {
  late Future<List<ClientPayment>> _future;

  @override
  void initState() {
    super.initState();
    _future = ref.read(paymentsRepositoryProvider).fetchPayments();
  }

  Future<void> _refresh() async {
    final future = ref.read(paymentsRepositoryProvider).fetchPayments();
    setState(() {
      _future = future;
    });
    await future.then<void>((_) {}, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ClientPayment>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _refreshable(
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
          );
        }
        if (snapshot.hasError) {
          return _refreshable(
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
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ),
              ],
            ),
          );
        }

        final payments = snapshot.data ?? const <ClientPayment>[];
        final total = _sum(payments.map((payment) => payment.total));
        final paid = _sum(payments.map((payment) => payment.paid));
        final pending = _sum(payments.map((payment) => payment.pending));
        final receipts =
            payments
                .expand((payment) => payment.receipts)
                .toList(growable: false)
              ..sort((a, b) {
                if (a.date == null && b.date == null) return 0;
                if (a.date == null) return 1;
                if (b.date == null) return -1;
                return b.date!.compareTo(a.date!);
              });

        return _refreshable(
          ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Text('Payments', style: Theme.of(context).textTheme.titleLarge),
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
                      color: Color(0xFF15803D),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SummaryTile(
                      label: 'Pending',
                      amount: pending,
                      color: Color(0xFFB45309),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text('Receipts', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              if (receipts.isEmpty)
                const Card(
                  child: AppEmptyState(
                    icon: Icons.receipt_long_outlined,
                    message: 'Abhi koi receipt nahi hai',
                  ),
                )
              else
                ...receipts.map(
                  (receipt) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ReceiptCard(receipt: receipt),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _refreshable(Widget child) {
    return RefreshIndicator(onRefresh: _refresh, child: child);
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

class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard({required this.receipt});

  final PaymentReceipt receipt;

  @override
  Widget build(BuildContext context) {
    final status = receipt.status?.trim();
    final isPaid =
        status?.toLowerCase() == 'paid' ||
        status?.toLowerCase() == 'completed' ||
        status?.toLowerCase() == 'success';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.receipt_long_outlined),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (receipt.serviceName?.trim().isNotEmpty == true) ...[
                    Text(
                      receipt.serviceName!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                  ],
                  Text(
                    formatAppDate(receipt.date),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatRupees(receipt.amount),
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            StatusPill(
              label: status?.isNotEmpty == true ? status! : '-',
              backgroundColor: isPaid
                  ? const Color(0xFFDCFCE7)
                  : Theme.of(context).colorScheme.surfaceContainerHighest,
              foregroundColor: isPaid
                  ? const Color(0xFF166534)
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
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
