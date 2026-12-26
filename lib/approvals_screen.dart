import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'app_ui.dart';
import 'approvals_repository.dart';

class ApprovalsScreen extends ConsumerStatefulWidget {
  const ApprovalsScreen({super.key});

  @override
  ConsumerState<ApprovalsScreen> createState() => _ApprovalsScreenState();
}

class _ApprovalsScreenState extends ConsumerState<ApprovalsScreen> {
  late Future<List<ClientApproval>> _approvalsFuture;

  @override
  void initState() {
    super.initState();
    _approvalsFuture = ref.read(approvalsRepositoryProvider).fetchApprovals();
  }

  Future<void> _refresh() async {
    final future = ref.read(approvalsRepositoryProvider).fetchApprovals();
    setState(() {
      _approvalsFuture = future;
    });
    ref.invalidate(pendingApprovalCountProvider);
    await future.then<void>((_) {}, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(text: 'Pending'),
              Tab(text: 'History'),
            ],
          ),
          Expanded(
            child: FutureBuilder<List<ClientApproval>>(
              future: _approvalsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return _refreshable(
                    ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: const [
                        _ApprovalCardSkeleton(),
                        SizedBox(height: 12),
                        _ApprovalCardSkeleton(),
                        SizedBox(height: 12),
                        _ApprovalCardSkeleton(),
                      ],
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return _refreshable(
                    ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(24),
                      children: [
                        const SizedBox(height: 96),
                        const Text(
                          'Approvals load nahi ho sakin',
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

                final approvals = snapshot.data ?? const <ClientApproval>[];
                final pending = approvals
                    .where((approval) => approval.status == 'pending')
                    .toList(growable: false);
                final history = approvals
                    .where((approval) => approval.status != 'pending')
                    .toList(growable: false);

                return TabBarView(
                  children: [
                    _approvalList(
                      context,
                      pending,
                      emptyMessage: 'Abhi koi pending approval nahi',
                    ),
                    _approvalList(
                      context,
                      history,
                      emptyMessage: 'Abhi approval history nahi',
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _approvalList(
    BuildContext context,
    List<ClientApproval> approvals, {
    required String emptyMessage,
  }) {
    return _refreshable(
      ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: approvals.isEmpty
            ? [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: Text(emptyMessage)),
                ),
              ]
            : approvals
                  .map(
                    (approval) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ApprovalListCard(
                        approval: approval,
                        onTap: approval.id == null
                            ? null
                            : () => _openDetail(context, approval.id!),
                      ),
                    ),
                  )
                  .toList(growable: false),
      ),
    );
  }

  Future<void> _openDetail(BuildContext context, String id) async {
    final changed = await context.push<bool>('/approvals/$id');
    if (changed == true && mounted) await _refresh();
  }

  Widget _refreshable(Widget child) {
    return RefreshIndicator(onRefresh: _refresh, child: child);
  }
}

class _ApprovalListCard extends StatelessWidget {
  const _ApprovalListCard({required this.approval, required this.onTap});

  final ClientApproval approval;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        onTap: onTap,
        title: Text(approval.title ?? '-'),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(approval.description ?? '-'),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: Text(formatAppDate(approval.createdAt))),
                  StatusPill(
                    label: approval.status ?? '-',
                    backgroundColor: approval.status == 'pending'
                        ? const Color(0xFFFFEDD5)
                        : null,
                    foregroundColor: approval.status == 'pending'
                        ? const Color(0xFF9A3412)
                        : null,
                  ),
                ],
              ),
            ],
          ),
        ),
        trailing: onTap == null ? null : const Icon(Icons.chevron_right),
        isThreeLine: true,
      ),
    );
  }
}

class ApprovalDetailScreen extends ConsumerStatefulWidget {
  const ApprovalDetailScreen({required this.approvalId, super.key});

  final String approvalId;

  @override
  ConsumerState<ApprovalDetailScreen> createState() =>
      _ApprovalDetailScreenState();
}

class _ApprovalDetailScreenState extends ConsumerState<ApprovalDetailScreen> {
  final _commentController = TextEditingController();
  final List<ClientComment> _optimisticComments = [];
  late Future<_ApprovalDetailData> _detailFuture;
  String? _actionError;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _detailFuture = _loadDetail();
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<_ApprovalDetailData> _loadDetail() async {
    final repository = ref.read(approvalsRepositoryProvider);
    final approval = await repository.fetchApproval(widget.approvalId);
    final comments = await repository.fetchComments(widget.approvalId);
    return _ApprovalDetailData(approval: approval, comments: comments);
  }

  Future<void> _refresh() async {
    final future = _loadDetail();
    setState(() {
      _detailFuture = future;
    });
    await future.then<void>((_) {}, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<_ApprovalDetailData>(
        future: _detailFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return _refreshable(
              ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: const [
                  _ApprovalCardSkeleton(),
                  SizedBox(height: 12),
                  _ApprovalCardSkeleton(),
                ],
              ),
            );
          }
          if (snapshot.hasError) {
            return _refreshable(
              _messageList('Approval load nahi ho saka', retry: true),
            );
          }

          final data = snapshot.data;
          final approval = data?.approval;
          if (data == null || approval == null) {
            return _refreshable(_messageList('Approval nahi mila'));
          }

          return _refreshable(
            ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => context.pop(),
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Approvals'),
                  ),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          approval.title ?? '-',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 12),
                        Text(approval.description ?? '-'),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                formatAppDate(approval.createdAt),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            StatusPill(label: approval.status ?? '-'),
                          ],
                        ),
                        if (approval.status == 'pending') ...[
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilledButton.icon(
                                onPressed: _isBusy
                                    ? null
                                    : () => _approve(approval),
                                icon: const Icon(Icons.check),
                                label: const Text('Approve'),
                              ),
                              OutlinedButton.icon(
                                onPressed: _isBusy
                                    ? null
                                    : () => _requestChanges(approval),
                                icon: const Icon(Icons.edit_outlined),
                                label: const Text('Changes chahiye'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (_actionError case final error?) ...[
                  const SizedBox(height: 8),
                  Card(
                    color: Theme.of(context).colorScheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        error,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text('Comments', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (data.comments.isEmpty && _optimisticComments.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Abhi koi comment nahi'),
                    ),
                  )
                else
                  ..._visibleComments(data.comments).map(
                    (comment) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _CommentCard(comment: comment),
                    ),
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
                    onPressed: _isBusy ? null : () => _sendComment(approval),
                    icon: const Icon(Icons.send),
                    label: Text(
                      _isBusy ? 'Bhej rahe hain…' : 'Comment bhejein',
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _approve(ClientApproval approval) async {
    setState(() {
      _isBusy = true;
      _actionError = null;
    });
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Approval confirm karein'),
        content: const Text('Kya aap is item ko approve karna chahte hain?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (confirmed != true) {
      setState(() => _isBusy = false);
      return;
    }

    await _submitDecision(approval, 'approved', null);
  }

  Future<void> _requestChanges(ClientApproval approval) async {
    final comment = _commentController.text.trim();
    if (comment.isEmpty) {
      setState(() => _actionError = 'Changes ke liye comment zaruri hai.');
      return;
    }
    setState(() {
      _isBusy = true;
      _actionError = null;
    });
    await _submitDecision(approval, 'changes_requested', comment);
  }

  Future<void> _submitDecision(
    ClientApproval approval,
    String decision,
    String? comment,
  ) async {
    try {
      final id = approval.id;
      if (id == null) {
        throw StateError('Approval ID missing');
      }
      await ref
          .read(approvalsRepositoryProvider)
          .decideApproval(approvalId: id, decision: decision, comment: comment);
      if (mounted) {
        ref.invalidate(pendingApprovalCountProvider);
        context.pop(true);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _actionError = 'Approval update nahi ho saka. Dobara koshish karein.';
        });
      }
    }
  }

  Future<void> _sendComment(ClientApproval approval) async {
    final body = _commentController.text.trim();
    if (body.isEmpty) {
      setState(() => _actionError = 'Comment likhkar bhejein.');
      return;
    }

    setState(() {
      _isBusy = true;
      _actionError = null;
      _optimisticComments.add(
        ClientComment(
          id: null,
          businessId: approval.businessId,
          serviceId: approval.serviceId,
          taskId: approval.taskId,
          approvalId: approval.id,
          authorType: 'client',
          authorId: null,
          body: body,
          createdAt: DateTime.now(),
        ),
      );
    });
    final optimistic = _optimisticComments.last;
    try {
      await ref
          .read(approvalsRepositoryProvider)
          .addComment(approval: approval, body: body);
      _commentController.clear();
      await _refresh();
    } catch (_) {
      if (mounted) {
        setState(() {
          _optimisticComments.remove(optimistic);
          _actionError = 'Comment bheja nahi ja saka. Dobara koshish karein.';
        });
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  List<ClientComment> _visibleComments(List<ClientComment> comments) {
    final confirmed = comments.where(
      (comment) => !_optimisticComments.any(
        (optimistic) =>
            optimistic.body == comment.body &&
            optimistic.authorType == comment.authorType,
      ),
    );
    return [...confirmed, ..._optimisticComments];
  }

  Widget _messageList(String message, {bool retry = false}) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 96),
        Text(message, textAlign: TextAlign.center),
        if (retry) ...[
          const SizedBox(height: 12),
          Center(
            child: FilledButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _refreshable(Widget child) {
    return RefreshIndicator(onRefresh: _refresh, child: child);
  }
}

class _ApprovalDetailData {
  const _ApprovalDetailData({required this.approval, required this.comments});

  final ClientApproval? approval;
  final List<ClientComment> comments;
}

class _CommentCard extends StatelessWidget {
  const _CommentCard({required this.comment});

  final ClientComment comment;

  @override
  Widget build(BuildContext context) {
    final author = switch (comment.authorType) {
      'client' => 'Aap',
      'team' => 'Team',
      _ => '-',
    };

    final isClient = comment.authorType == 'client';
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: isClient ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Card(
          color: isClient ? scheme.primaryContainer : scheme.surface,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      author,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 8),
                    Flexible(child: Text(formatAppDateTime(comment.createdAt))),
                  ],
                ),
                const SizedBox(height: 8),
                Text(comment.body ?? '-'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ApprovalCardSkeleton extends StatelessWidget {
  const _ApprovalCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSkeleton(width: 180, height: 20),
            SizedBox(height: 12),
            AppSkeleton(width: double.infinity),
            SizedBox(height: 8),
            AppSkeleton(width: 120),
          ],
        ),
      ),
    );
  }
}
