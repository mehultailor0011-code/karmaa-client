import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'approvals_repository.dart';
import 'client_services_repository.dart';
import 'main.dart' show authControllerProvider;

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  late Future<ClientServicesData> _servicesFuture;
  late Future<List<ClientApproval>> _approvalsFuture;

  @override
  void initState() {
    super.initState();
    _servicesFuture = ref.read(clientServicesRepositoryProvider).fetch();
    _approvalsFuture = ref.read(approvalsRepositoryProvider).fetchApprovals();
  }

  Future<void> _refresh() async {
    final servicesFuture = ref.read(clientServicesRepositoryProvider).fetch();
    final approvalsFuture = ref
        .read(approvalsRepositoryProvider)
        .fetchApprovals();
    setState(() {
      _servicesFuture = servicesFuture;
      _approvalsFuture = approvalsFuture;
    });
    await Future.wait([
      servicesFuture.then<void>((_) {}, onError: (Object _) {}),
      approvalsFuture.then<void>((_) {}, onError: (Object _) {}),
    ]);
  }

  Future<void> _openApprovals() async {
    await context.push<void>('/approvals');
    if (!mounted) return;
    setState(() {
      _approvalsFuture = ref.read(approvalsRepositoryProvider).fetchApprovals();
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final name = auth.profile?.name ?? 'Client';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Karmaa Client'),
        actions: [
          FutureBuilder<List<ClientApproval>>(
            future: _approvalsFuture,
            builder: (context, snapshot) {
              final count = snapshot.hasError
                  ? '-'
                  : snapshot.data
                            ?.where((approval) => approval.status == 'pending')
                            .length
                            .toString() ??
                        '…';
              return TextButton.icon(
                onPressed: _openApprovals,
                icon: const Icon(Icons.fact_check_outlined),
                label: Text('Approvals $count'),
              );
            },
          ),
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
      body: FutureBuilder<ClientServicesData>(
        future: _servicesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return _refreshable(
              context,
              ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: const [
                  _PaymentSummarySkeleton(),
                  SizedBox(height: 24),
                  _ServiceCardSkeleton(),
                  SizedBox(height: 12),
                  _ServiceCardSkeleton(),
                ],
              ),
            );
          }

          if (snapshot.hasError) {
            return _refreshable(
              context,
              ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                children: [
                  const SizedBox(height: 96),
                  const Icon(Icons.cloud_off_outlined, size: 40),
                  const SizedBox(height: 12),
                  const Text(
                    'Services load nahi ho sakin',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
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

          final data = snapshot.data;
          if (data == null) {
            return _refreshable(
              context,
              ListView(
                physics: AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 160),
                  Center(child: Text('Services load nahi ho sakin')),
                ],
              ),
            );
          }

          return _refreshable(
            context,
            ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Namaste, $name',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
                _PaymentSummary(data: data),
                const SizedBox(height: 24),
                Text(
                  'Aapki services',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                if (data.services.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: Text('Abhi koi service nahi')),
                  )
                else
                  ...data.services.map(
                    (service) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ServiceCard(service: service),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _refreshable(BuildContext context, Widget child) {
    return RefreshIndicator(onRefresh: _refresh, child: child);
  }
}

class _PaymentSummary extends StatelessWidget {
  const _PaymentSummary({required this.data});

  final ClientServicesData data;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Payment summary',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            _SummaryRow(label: 'Total', amount: data.total),
            _SummaryRow(label: 'Paid', amount: data.paid),
            _SummaryRow(label: 'Pending', amount: data.pending),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.amount});

  final String label;
  final num? amount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(
            formatRupees(amount),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.service});

  final ClientService service;

  @override
  Widget build(BuildContext context) {
    final percentage = _normalizedPercentage(service.progressPercent);
    final status = _serviceStatus(service);
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              service.name ?? '-',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            _ServiceDetail(
              label: 'Start date',
              value: formatDate(service.startDate),
            ),
            _ServiceDetail(
              label: 'End date',
              value: formatDate(service.endDate),
            ),
            _ServiceDetail(label: 'Duration', value: status),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Progress'),
                Text('${_formatPercent(percentage)}%'),
              ],
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(value: percentage / 100),
            const SizedBox(height: 12),
            _ServiceDetail(
              label: 'Pending amount',
              value: formatRupees(service.pending),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceDetail extends StatelessWidget {
  const _ServiceDetail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          const SizedBox(width: 12),
          Flexible(child: Text(value, textAlign: TextAlign.end)),
        ],
      ),
    );
  }
}

class _PaymentSummarySkeleton extends StatelessWidget {
  const _PaymentSummarySkeleton();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SkeletonLine(width: 150, height: 22),
            SizedBox(height: 16),
            _SkeletonLine(width: double.infinity),
            SizedBox(height: 12),
            _SkeletonLine(width: double.infinity),
            SizedBox(height: 12),
            _SkeletonLine(width: double.infinity),
          ],
        ),
      ),
    );
  }
}

class _ServiceCardSkeleton extends StatelessWidget {
  const _ServiceCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SkeletonLine(width: 180, height: 22),
            SizedBox(height: 14),
            _SkeletonLine(width: double.infinity),
            SizedBox(height: 10),
            _SkeletonLine(width: double.infinity),
            SizedBox(height: 10),
            _SkeletonLine(width: double.infinity),
            SizedBox(height: 10),
            _SkeletonLine(width: double.infinity, height: 12),
          ],
        ),
      ),
    );
  }
}

class _SkeletonLine extends StatelessWidget {
  const _SkeletonLine({required this.width, this.height = 16});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }
}

String formatRupees(num? amount) {
  if (amount == null) return '-';

  final fixed = amount.toStringAsFixed(2);
  final parts = fixed.split('.');
  final integer = parts.first;
  final negative = integer.startsWith('-');
  final digits = negative ? integer.substring(1) : integer;

  if (digits.length <= 3) {
    return '₹${negative ? '-' : ''}$digits.${parts.last}';
  }

  final lastThree = digits.substring(digits.length - 3);
  final leading = digits.substring(0, digits.length - 3);
  final groups = <String>[];
  for (var end = leading.length; end > 0; end -= 2) {
    final start = (end - 2).clamp(0, leading.length);
    groups.insert(0, leading.substring(start, end));
  }

  return '₹${negative ? '-' : ''}${groups.join(',')},$lastThree.${parts.last}';
}

String formatDate(DateTime? date) {
  if (date == null) return '-';
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day/$month/${date.year.toString().padLeft(4, '0')}';
}

String _serviceStatus(ClientService service) {
  final endDate = service.endDate;
  if (endDate != null) {
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    if (endDate.isBefore(todayDate)) return 'Service khatam';
  }

  final daysLeft = service.daysLeft;
  if (daysLeft == null) return '-';
  if (daysLeft == 0) return 'Aaj aakhri din';
  if (daysLeft < 0) return 'Service khatam';
  return '$daysLeft din baaki';
}

double _normalizedPercentage(num? percentage) {
  if (percentage == null || !percentage.isFinite) return 0;
  return percentage.toDouble().clamp(0, 100);
}

String _formatPercent(double percentage) {
  if (percentage == percentage.roundToDouble()) {
    return percentage.toInt().toString();
  }
  return percentage.toString();
}
