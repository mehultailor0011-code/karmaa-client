import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'main.dart' show supabaseClientProvider;

final approvalsRepositoryProvider = Provider<ApprovalsRepository>(
  (ref) => SupabaseApprovalsRepository(ref.watch(supabaseClientProvider)),
);

final clientApprovalsProvider = FutureProvider<List<ClientApproval>>((ref) {
  return ref.watch(approvalsRepositoryProvider).fetchApprovals();
}, retry: (retryCount, error) => null);

final pendingApprovalCountProvider = FutureProvider<int>((ref) async {
  final approvals = await ref.watch(clientApprovalsProvider.future);
  return approvals.where((approval) => approval.status == 'pending').length;
}, retry: (retryCount, error) => null);

final approvalDetailProvider =
    FutureProvider.family<ApprovalDetailData, String>((ref, id) async {
      final repository = ref.watch(approvalsRepositoryProvider);
      final approval = await repository.fetchApproval(id);
      if (approval == null) {
        return const ApprovalDetailData(approval: null, comments: []);
      }
      final comments = await repository.fetchComments(id);
      return ApprovalDetailData(approval: approval, comments: comments);
    }, retry: (retryCount, error) => null);

class ApprovalDetailData {
  const ApprovalDetailData({required this.approval, required this.comments});

  final ClientApproval? approval;
  final List<ClientComment> comments;
}

abstract interface class ApprovalsRepository {
  Future<List<ClientApproval>> fetchApprovals();

  Future<ClientApproval?> fetchApproval(String id);

  Future<List<ClientComment>> fetchComments(String approvalId);

  Future<void> decideApproval({
    required String approvalId,
    required String decision,
    required String? comment,
  });

  Future<void> addComment({
    required ClientApproval approval,
    required String body,
  });
}

class SupabaseApprovalsRepository implements ApprovalsRepository {
  const SupabaseApprovalsRepository(this._client);

  final SupabaseClient _client;

  static const _approvalColumns =
      'id,business_id,service_id,task_id,title,description,status,'
      'client_comment,decided_at,created_at,updated_at';
  static const _commentColumns =
      'id,business_id,service_id,task_id,approval_id,author_type,'
      'author_id,body,created_at';

  @override
  Future<List<ClientApproval>> fetchApprovals() async {
    final rows = await _client
        .from('client_approvals')
        .select(_approvalColumns)
        .order('created_at', ascending: false);
    return rows.map(ClientApproval.fromRow).toList(growable: false);
  }

  @override
  Future<ClientApproval?> fetchApproval(String id) async {
    final row = await _client
        .from('client_approvals')
        .select(_approvalColumns)
        .eq('id', id)
        .maybeSingle();
    return row == null ? null : ClientApproval.fromRow(row);
  }

  @override
  Future<List<ClientComment>> fetchComments(String approvalId) async {
    final rows = await _client
        .from('client_comments')
        .select(_commentColumns)
        .eq('approval_id', approvalId)
        .order('created_at');
    return rows.map(ClientComment.fromRow).toList(growable: false);
  }

  @override
  Future<void> decideApproval({
    required String approvalId,
    required String decision,
    required String? comment,
  }) async {
    if (decision != 'approved' && decision != 'changes_requested') {
      throw ArgumentError.value(decision, 'decision');
    }
    await _client.rpc(
      'client_decide_approval',
      params: {
        'p_approval_id': approvalId,
        'p_decision': decision,
        'p_comment': comment,
      },
    );
  }

  @override
  Future<void> addComment({
    required ClientApproval approval,
    required String body,
  }) async {
    await _client.rpc(
      'client_add_comment',
      params: {
        'p_business_id': approval.businessId,
        'p_service_id': approval.serviceId,
        'p_task_id': approval.taskId,
        'p_approval_id': approval.id,
        'p_body': body,
      },
    );
  }
}

class ClientApproval {
  const ClientApproval({
    required this.id,
    required this.businessId,
    required this.serviceId,
    required this.taskId,
    required this.title,
    required this.description,
    required this.status,
    required this.clientComment,
    required this.decidedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ClientApproval.fromRow(Map<String, dynamic> row) {
    return ClientApproval(
      id: _string(row['id']),
      businessId: _string(row['business_id']),
      serviceId: _string(row['service_id']),
      taskId: _string(row['task_id']),
      title: _string(row['title']),
      description: _string(row['description']),
      status: _string(row['status']),
      clientComment: _string(row['client_comment']),
      decidedAt: _date(row['decided_at']),
      createdAt: _date(row['created_at']),
      updatedAt: _date(row['updated_at']),
    );
  }

  final String? id;
  final String? businessId;
  final String? serviceId;
  final String? taskId;
  final String? title;
  final String? description;
  final String? status;
  final String? clientComment;
  final DateTime? decidedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}

class ClientComment {
  const ClientComment({
    required this.id,
    required this.businessId,
    required this.serviceId,
    required this.taskId,
    required this.approvalId,
    required this.authorType,
    required this.authorId,
    required this.body,
    required this.createdAt,
  });

  factory ClientComment.fromRow(Map<String, dynamic> row) {
    return ClientComment(
      id: _string(row['id']),
      businessId: _string(row['business_id']),
      serviceId: _string(row['service_id']),
      taskId: _string(row['task_id']),
      approvalId: _string(row['approval_id']),
      authorType: _string(row['author_type']),
      authorId: _string(row['author_id']),
      body: _string(row['body']),
      createdAt: _date(row['created_at']),
    );
  }

  final String? id;
  final String? businessId;
  final String? serviceId;
  final String? taskId;
  final String? approvalId;
  final String? authorType;
  final String? authorId;
  final String? body;
  final DateTime? createdAt;
}

String? _string(Object? value) => value is String ? value : null;

DateTime? _date(Object? value) {
  if (value is! String) return null;
  return DateTime.tryParse(value);
}
