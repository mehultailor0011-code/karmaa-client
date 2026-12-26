import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_ui.dart';
import 'approvals_repository.dart';
import 'client_services_repository.dart';
import 'service_activity_repository.dart';

class ServicesScreen extends ConsumerStatefulWidget {
  const ServicesScreen({super.key});

  @override
  ConsumerState<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends ConsumerState<ServicesScreen> {
  late Future<ClientServicesData> _future;

  @override
  void initState() {
    super.initState();
    _future = ref.read(clientServicesRepositoryProvider).fetch();
  }

  Future<void> _refresh() async {
    final future = ref.read(clientServicesRepositoryProvider).fetch();
    setState(() {
      _future = future;
    });
    await future.then<void>((_) {}, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ClientServicesData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _refreshable(
            ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: const [
                _ServiceSkeleton(),
                SizedBox(height: 12),
                _ServiceSkeleton(),
                SizedBox(height: 12),
                _ServiceSkeleton(),
              ],
            ),
          );
        }
        if (snapshot.hasError) {
          return _refreshable(
            _messageList(context, 'Services load nahi ho sakin', retry: true),
          );
        }

        final services = snapshot.data?.services ?? const <ClientService>[];
        if (services.isEmpty) {
          return _refreshable(
            ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: const [
                AppEmptyState(
                  icon: Icons.grid_view_rounded,
                  message: 'Abhi koi service nahi hai',
                ),
              ],
            ),
          );
        }

        return _refreshable(
          ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: services.length + 1,
            separatorBuilder: (context, index) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              if (index == 0) {
                return Text(
                  'Aapki services',
                  style: Theme.of(context).textTheme.titleLarge,
                );
              }
              final service = services[index - 1];
              return ServiceCard(
                service: service,
                onTap: service.id == null
                    ? null
                    : () => context.push('/services/${service.id}'),
              );
            },
          ),
        );
      },
    );
  }

  Widget _messageList(
    BuildContext context,
    String message, {
    bool retry = false,
  }) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 96),
        AppEmptyState(icon: Icons.cloud_off_outlined, message: message),
        if (retry)
          Center(
            child: FilledButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ),
      ],
    );
  }

  Widget _refreshable(Widget child) {
    return RefreshIndicator(onRefresh: _refresh, child: child);
  }
}

class ServiceDetailScreen extends ConsumerStatefulWidget {
  const ServiceDetailScreen({required this.serviceId, super.key});

  final String serviceId;

  @override
  ConsumerState<ServiceDetailScreen> createState() =>
      _ServiceDetailScreenState();
}

class _ServiceDetailScreenState extends ConsumerState<ServiceDetailScreen> {
  late Future<ClientService?> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<ClientService?> _load() async {
    final data = await ref.read(clientServicesRepositoryProvider).fetch();
    for (final service in data.services) {
      if (service.id == widget.serviceId) return service;
    }
    return null;
  }

  Future<void> _refresh() async {
    final future = _load();
    setState(() {
      _future = future;
    });
    final serviceId = widget.serviceId;
    ref.invalidate(clientFilesProvider(serviceId));
    ref.invalidate(serviceCommentsProvider(serviceId));
    await future.then<void>((_) {}, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ClientService?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: const [_ServiceSkeleton(), _ServiceSkeleton()],
            ),
          );
        }
        if (snapshot.hasError) {
          return _detailMessage('Service load nahi ho saki', retry: true);
        }
        final service = snapshot.data;
        if (service == null) return _detailMessage('Service nahi mili');

        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              ServiceCard(service: service),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Service details',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 16),
                      _ServiceDateRow(
                        icon: Icons.event_available_outlined,
                        label: 'Start date',
                        date: service.startDate,
                      ),
                      const SizedBox(height: 12),
                      _ServiceDateRow(
                        icon: Icons.event_outlined,
                        label: 'End date',
                        date: service.endDate,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(Icons.payments_outlined, size: 20),
                          const SizedBox(width: 10),
                          const Expanded(child: Text('Pending amount')),
                          Text(formatRupees(service.pending)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _ServiceActivitySection(service: service),
            ],
          ),
        );
      },
    );
  }

  Widget _detailMessage(String message, {bool retry = false}) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          AppEmptyState(icon: Icons.grid_view_outlined, message: message),
          if (retry)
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
}

class _ServiceActivitySection extends ConsumerStatefulWidget {
  const _ServiceActivitySection({required this.service});

  final ClientService service;

  @override
  ConsumerState<_ServiceActivitySection> createState() =>
      _ServiceActivitySectionState();
}

class _ServiceActivitySectionState
    extends ConsumerState<_ServiceActivitySection> {
  final _commentController = TextEditingController();
  final List<ClientComment> _optimisticComments = [];
  bool _sending = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _sendComment() async {
    final body = _commentController.text.trim();
    if (body.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Comment likhkar bhejein.')));
      return;
    }

    final optimistic = ClientComment(
      id: null,
      businessId: widget.service.businessId,
      serviceId: widget.service.id,
      taskId: null,
      approvalId: null,
      authorType: 'client',
      authorId: null,
      body: body,
      createdAt: DateTime.now(),
    );
    setState(() {
      _sending = true;
      _optimisticComments.add(optimistic);
      _commentController.clear();
    });
    try {
      await ref
          .read(serviceActivityRepositoryProvider)
          .addServiceComment(
            businessId: widget.service.businessId,
            serviceId: widget.service.id!,
            body: body,
          );
      ref.invalidate(serviceCommentsProvider(widget.service.id!));
    } catch (error) {
      if (mounted) {
        setState(() {
          _optimisticComments.remove(optimistic);
          _commentController.text = body;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Comment bheja nahi ja saka: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _openFile(ClientFile file) async {
    try {
      final uri = await ref
          .read(serviceActivityRepositoryProvider)
          .createSignedUrl(file);
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw StateError('File open nahi ho saki.');
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('File open nahi ho saki: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final serviceId = widget.service.id;
    if (serviceId == null) return const SizedBox.shrink();
    final files = ref.watch(clientFilesProvider(serviceId));
    final comments = ref.watch(serviceCommentsProvider(serviceId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Files', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        files.when(
          loading: () => const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: AppSkeleton(width: double.infinity),
            ),
          ),
          error: (error, stackTrace) => _retryCard(
            context,
            'Files load nahi ho sakin',
            () => ref.invalidate(clientFilesProvider(serviceId)),
          ),
          data: (items) => items.isEmpty
              ? const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Abhi koi file nahi hai'),
                  ),
                )
              : Card(
                  child: Column(
                    children: [
                      for (final file in items)
                        ListTile(
                          leading: const Icon(Icons.attach_file),
                          title: Text(file.name ?? '-'),
                          subtitle: Text(formatAppDate(file.createdAt)),
                          trailing: const Icon(Icons.open_in_new),
                          onTap: () => _openFile(file),
                        ),
                    ],
                  ),
                ),
        ),
        const SizedBox(height: 20),
        Text('Comments', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        comments.when(
          loading: () => const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: AppSkeleton(width: double.infinity),
            ),
          ),
          error: (error, stackTrace) => _retryCard(
            context,
            'Comments load nahi ho sake',
            () => ref.invalidate(serviceCommentsProvider(serviceId)),
          ),
          data: (items) {
            final confirmed = items.where(
              (item) => !_optimisticComments.any(
                (optimistic) =>
                    optimistic.body == item.body &&
                    optimistic.authorType == item.authorType,
              ),
            );
            final visible = [...confirmed, ..._optimisticComments];
            if (visible.isEmpty) {
              return const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Abhi koi comment nahi'),
                ),
              );
            }
            return Column(
              children: [
                for (final comment in visible)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _ServiceCommentBubble(comment: comment),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _commentController,
          minLines: 2,
          maxLines: 5,
          decoration: const InputDecoration(
            labelText: 'Naya comment',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: _sending ? null : _sendComment,
            icon: const Icon(Icons.send),
            label: Text(_sending ? 'Bhej rahe hain…' : 'Comment bhejein'),
          ),
        ),
      ],
    );
  }

  Widget _retryCard(BuildContext context, String message, VoidCallback retry) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(child: Text(message)),
            IconButton(
              tooltip: 'Retry',
              onPressed: retry,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceCommentBubble extends StatelessWidget {
  const _ServiceCommentBubble({required this.comment});

  final ClientComment comment;

  @override
  Widget build(BuildContext context) {
    final isClient = comment.authorType == 'client';
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: isClient ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 300),
        child: Card(
          color: isClient ? scheme.primaryContainer : scheme.surface,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(isClient ? 'Aap' : 'Team'),
                const SizedBox(height: 6),
                Text(comment.body ?? '-'),
                const SizedBox(height: 6),
                Text(
                  formatAppDateTime(comment.createdAt),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ServiceCard extends StatelessWidget {
  const ServiceCard({required this.service, this.onTap, super.key});

  final ClientService service;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final progress = _progress(service.progressPercent);
    final remaining = service.daysLeft;
    final expired =
        remaining != null && remaining < 0 ||
        (service.endDate != null &&
            DateTime(
              service.endDate!.year,
              service.endDate!.month,
              service.endDate!.day,
            ).isBefore(_today()));
    final nearEnd = !expired && remaining != null && remaining < 7;
    final scheme = Theme.of(context).colorScheme;
    final statusColor = expired
        ? scheme.error
        : nearEnd
        ? const Color(0xFFB45309)
        : const Color(0xFF15803D);
    final status = expired
        ? 'Khatam'
        : remaining == null
        ? '-'
        : remaining == 0
        ? 'Aaj aakhri din'
        : '$remaining din baaki';
    final serviceStatus = expired
        ? 'Khatam'
        : remaining == null && service.endDate == null
        ? '-'
        : 'Active';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      service.name ?? '-',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 10),
                  StatusPill(
                    label: serviceStatus,
                    backgroundColor: statusColor.withValues(alpha: 0.12),
                    foregroundColor: statusColor,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  SizedBox(
                    width: 64,
                    height: 64,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 62,
                          height: 62,
                          child: CircularProgressIndicator(
                            value: progress,
                            strokeWidth: 6,
                            strokeCap: StrokeCap.round,
                            backgroundColor: scheme.surfaceContainerHighest,
                            color: brandNavy,
                          ),
                        ),
                        Text(
                          '${_percentLabel(progress)}%',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        StatusPill(
                          label: status,
                          backgroundColor: statusColor.withValues(alpha: 0.12),
                          foregroundColor: statusColor,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _ServiceDateRow(
                      icon: Icons.event_available_outlined,
                      label: 'Start',
                      date: service.startDate,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ServiceDateRow(
                      icon: Icons.event_outlined,
                      label: 'End',
                      date: service.endDate,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Divider(color: scheme.outlineVariant.withValues(alpha: 0.5)),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 19,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('Pending amount')),
                  Text(
                    formatRupees(service.pending),
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServiceDateRow extends StatelessWidget {
  const _ServiceDateRow({
    required this.icon,
    required this.label,
    required this.date,
  });

  final IconData icon;
  final String label;
  final DateTime? date;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          size: 17,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                formatAppDate(date),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ServiceSkeleton extends StatelessWidget {
  const _ServiceSkeleton();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AppSkeleton(width: 170, height: 22),
            const SizedBox(height: 16),
            const AppSkeleton(width: double.infinity),
            const SizedBox(height: 12),
            const AppSkeleton(width: double.infinity),
            const SizedBox(height: 12),
            const AppSkeleton(width: 120),
          ],
        ),
      ),
    );
  }
}

double _progress(num? percent) {
  if (percent == null || !percent.isFinite) return 0;
  return percent.toDouble().clamp(0, 100) / 100;
}

String _percentLabel(double progress) {
  final value = progress * 100;
  return value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(1);
}

DateTime _today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}
