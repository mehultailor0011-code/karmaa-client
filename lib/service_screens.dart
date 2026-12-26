import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_ui.dart';
import 'approvals_repository.dart';
import 'client_services_repository.dart';
import 'payments_repository.dart';
import 'service_activity_repository.dart';

class _ServiceNameCard extends StatelessWidget {
  const _ServiceNameCard({required this.service});

  final ClientService service;

  @override
  Widget build(BuildContext context) {
    final expired = service.daysLeft != null && service.daysLeft! < 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Expanded(
              child: Text(
                service.name ?? '-',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            const SizedBox(width: 8),
            StatusPill(
              label: expired ? 'Khatam' : 'Active',
              backgroundColor: expired
                  ? Theme.of(context).colorScheme.errorContainer
                  : Theme.of(context).colorScheme.tertiaryContainer,
              foregroundColor: expired
                  ? Theme.of(context).colorScheme.onErrorContainer
                  : Theme.of(context).colorScheme.onTertiaryContainer,
            ),
          ],
        ),
      ),
    );
  }
}

class ServicesScreen extends ConsumerStatefulWidget {
  const ServicesScreen({super.key});

  @override
  ConsumerState<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends ConsumerState<ServicesScreen> {
  Future<void> _refresh() async {
    ref.invalidate(clientServicesDataProvider);
    final future = ref.read(clientServicesDataProvider.future);
    await future.then<void>((_) {}, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    return ref
        .watch(clientServicesDataProvider)
        .when(
          skipLoadingOnRefresh: false,
          loading: () => _refreshable(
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
          ),
          error: (error, stackTrace) => _refreshable(
            _messageList(context, 'Services load nahi ho sakin', retry: true),
          ),
          data: (data) {
            final services = data.services;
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
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 12),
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
  Future<void> _refresh() async {
    ref.invalidate(clientServicesDataProvider);
    ref.invalidate(clientServiceProvider(widget.serviceId));
    ref.invalidate(clientFilesProvider(widget.serviceId));
    ref.invalidate(clientUpdatesProvider(widget.serviceId));
    ref.invalidate(serviceCommentsProvider(widget.serviceId));
    ref.invalidate(clientApprovalsProvider);
    ref.invalidate(clientPaymentsProvider);
    await ref
        .read(clientServiceProvider(widget.serviceId).future)
        .then<void>((_) {}, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    return ref
        .watch(clientServiceProvider(widget.serviceId))
        .when(
          skipLoadingOnRefresh: false,
          loading: () => RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: const [_ServiceSkeleton(), _ServiceSkeleton()],
            ),
          ),
          error: (error, stackTrace) =>
              _detailMessage('Service load nahi ho saki', retry: true),
          data: (service) {
            if (service == null) return _detailMessage('Service nahi mili');
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [_ServiceActivitySection(service: service)],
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
    final updates = ref.watch(clientUpdatesProvider(serviceId));
    final comments = ref.watch(serviceCommentsProvider(serviceId));
    final approvals = ref.watch(clientApprovalsProvider);
    final payments = ref.watch(clientPaymentsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ServiceNameCard(service: widget.service),
        const SizedBox(height: 18),
        _sectionTitle(context, 'Progress'),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Completion',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    Text(
                      '${_percentLabel(_progress(widget.service.progressPercent))}%',
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  minHeight: 8,
                  value: _progress(widget.service.progressPercent),
                  borderRadius: BorderRadius.circular(8),
                  backgroundColor: Theme.of(context)
                      .colorScheme
                      .surfaceContainerHighest,
                ),
                const SizedBox(height: 16),
                Text(
                  'Milestones',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 6),
                updates.when(
                  loading: () => const AppSkeleton(width: double.infinity),
                  error: (error, stackTrace) => _inlineRetry(
                    'Milestones load nahi ho sake',
                    () => ref.invalidate(clientUpdatesProvider(serviceId)),
                  ),
                  data: (items) {
                    final milestones = items.where((item) => item.isMilestone);
                    if (milestones.isEmpty) {
                      return Text(
                        'Abhi koi milestone nahi',
                        style: Theme.of(context).textTheme.bodySmall,
                      );
                    }
                    return Column(
                      children: [
                        for (final milestone in milestones)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            leading: const Icon(Icons.flag_outlined),
                            title: Text(milestone.title ?? '-'),
                            subtitle: Text(
                              milestone.body ??
                                  formatAppDate(milestone.createdAt),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        _sectionTitle(context, 'Timeline'),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                _ServiceDateRow(
                  icon: Icons.event_available_outlined,
                  label: 'Start',
                  date: widget.service.startDate,
                ),
                const SizedBox(height: 12),
                _ServiceDateRow(
                  icon: Icons.event_outlined,
                  label: 'End',
                  date: widget.service.endDate,
                ),
                const Divider(height: 24),
                updates.when(
                  loading: () => const AppSkeleton(width: double.infinity),
                  error: (error, stackTrace) => _inlineRetry(
                    'Timeline load nahi ho saki',
                    () => ref.invalidate(clientUpdatesProvider(serviceId)),
                  ),
                  data: (items) {
                    if (items.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.all(12),
                        child: Text('Abhi koi update nahi'),
                      );
                    }
                    return Column(
                      children: [
                        for (final update in items)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.circle_outlined),
                            title: Text(update.title ?? 'Update'),
                            subtitle: Text(
                              '${update.body ?? '-'}\n${formatAppDateTime(update.createdAt)}',
                            ),
                            isThreeLine: true,
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        _sectionTitle(context, 'Payments'),
        const SizedBox(height: 8),
        payments.when(
          loading: () => const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: AppSkeleton(width: double.infinity),
            ),
          ),
          error: (error, stackTrace) => _retryCard(
            context,
            'Payments load nahi ho sake: $error',
            () => ref.invalidate(clientPaymentsProvider),
          ),
          data: (rows) {
            final servicePayment = rows.where(
              (payment) => payment.serviceId == serviceId,
            );
            if (servicePayment.isEmpty) {
              return const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Is service ke payments nahi mile'),
                ),
              );
            }
            final payment = servicePayment.first;
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _paymentValue(context, 'Total', payment.total),
                    const SizedBox(height: 12),
                    _paymentValue(context, 'Paid', payment.paid),
                    const SizedBox(height: 12),
                    _paymentValue(context, 'Pending', payment.pending),
                    if (payment.receipts.isNotEmpty) ...[
                      const Divider(height: 24),
                      for (final item in payment.receipts)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(formatRupees(item.amount)),
                          subtitle: Text(formatAppDate(item.date)),
                          trailing: StatusPill(
                            label: item.statusFor(DateTime.now()),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 18),
        _sectionTitle(context, 'Files'),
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
            'Files load nahi ho sakin: $error',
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
        const SizedBox(height: 18),
        _sectionTitle(context, 'Approvals'),
        const SizedBox(height: 8),
        approvals.when(
          loading: () => const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: AppSkeleton(width: double.infinity),
            ),
          ),
          error: (error, stackTrace) => _retryCard(
            context,
            'Approvals load nahi ho sakin',
            () => ref.invalidate(clientApprovalsProvider),
          ),
          data: (items) {
            final serviceApprovals = items
                .where((approval) => approval.serviceId == serviceId)
                .toList(growable: false);
            if (serviceApprovals.isEmpty) {
              return const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Is service ke liye koi approval nahi'),
                ),
              );
            }
            return Card(
              child: Column(
                children: [
                  for (final approval in serviceApprovals)
                    ListTile(
                      title: Text(approval.title ?? '-'),
                      subtitle: Text(formatAppDate(approval.createdAt)),
                      trailing: StatusPill(label: approval.status ?? '-'),
                      onTap: approval.id == null
                          ? null
                          : () => context.push('/approvals/${approval.id}'),
                    ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 18),
        _sectionTitle(context, 'Comments'),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: retry,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _inlineRetry(String message, VoidCallback retry) {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: retry,
        icon: const Icon(Icons.refresh),
        label: Text(message),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Text(title, style: Theme.of(context).textTheme.titleLarge);
  }

  Widget _paymentValue(BuildContext context, String label, num? amount) {
    return Row(
      children: [
        Expanded(child: Text(label)),
        Text(
          formatRupees(amount),
          style: Theme.of(context).textTheme.titleSmall,
        ),
      ],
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
    final statusForeground = expired
        ? scheme.onErrorContainer
        : nearEnd
        ? scheme.onSecondaryContainer
        : scheme.onTertiaryContainer;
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
                    backgroundColor: expired
                        ? scheme.errorContainer
                        : nearEnd
                        ? scheme.secondaryContainer
                        : scheme.tertiaryContainer,
                    foregroundColor: statusForeground,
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
                          backgroundColor: expired
                              ? scheme.errorContainer
                              : nearEnd
                              ? scheme.secondaryContainer
                              : scheme.tertiaryContainer,
                          foregroundColor: statusForeground,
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
                  if (service.pending == 0)
                    const StatusPill(label: 'Paid in full')
                  else ...[
                    const Expanded(child: Text('Pending amount')),
                    Text(
                      formatRupees(service.pending),
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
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
