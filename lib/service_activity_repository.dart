import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'approvals_repository.dart';
import 'main.dart' show supabaseClientProvider;

final serviceActivityRepositoryProvider = Provider<ServiceActivityRepository>(
  (ref) => SupabaseServiceActivityRepository(ref.watch(supabaseClientProvider)),
);

final clientFilesProvider = FutureProvider.family<List<ClientFile>, String>((
  ref,
  serviceId,
) {
  return ref.watch(serviceActivityRepositoryProvider).fetchFiles(serviceId);
}, retry: (retryCount, error) => null);

final serviceCommentsProvider =
    FutureProvider.family<List<ClientComment>, String>((ref, serviceId) {
      return ref
          .watch(serviceActivityRepositoryProvider)
          .fetchServiceComments(serviceId);
    }, retry: (retryCount, error) => null);

final clientUpdatesProvider = FutureProvider.family<List<ClientUpdate>, String>(
  (ref, serviceId) {
    return ref.watch(serviceActivityRepositoryProvider).fetchUpdates(serviceId);
  },
  retry: (retryCount, error) => null,
);

abstract interface class ServiceActivityRepository {
  Future<List<ClientFile>> fetchFiles(String serviceId);

  Future<List<ClientUpdate>> fetchUpdates(String serviceId);

  Future<List<ClientComment>> fetchServiceComments(String serviceId);

  Future<void> addServiceComment({
    required String? businessId,
    required String serviceId,
    required String body,
  });

  Future<Uri> createSignedUrl(ClientFile file);
}

class SupabaseServiceActivityRepository implements ServiceActivityRepository {
  const SupabaseServiceActivityRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<ClientFile>> fetchFiles(String serviceId) async {
    try {
      final rows = await _client
          .from('client_files')
          .select('*')
          .eq('service_id', serviceId);
      return rows
          .whereType<Map>()
          .map((row) => ClientFile.fromRow(Map<String, dynamic>.from(row)))
          .toList(growable: false);
    } on PostgrestException catch (error, stackTrace) {
      _logPostgrestFailure(
        operation: "client_files.select('*').eq('service_id', ...)",
        error: error,
        stackTrace: stackTrace,
      );
      rethrow;
    } catch (error, stackTrace) {
      _logFailure(
        operation: "client_files.select('*').eq('service_id', ...)",
        error: error,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  @override
  Future<List<ClientUpdate>> fetchUpdates(String serviceId) async {
    final rows = await _client
        .from('client_updates')
        .select('*')
        .eq('service_id', serviceId);
    final updates = rows
        .whereType<Map>()
        .map((row) => ClientUpdate.fromRow(Map<String, dynamic>.from(row)))
        .toList();
    updates.sort((a, b) {
      if (a.createdAt == null) return 1;
      if (b.createdAt == null) return -1;
      return a.createdAt!.compareTo(b.createdAt!);
    });
    return updates;
  }

  @override
  Future<List<ClientComment>> fetchServiceComments(String serviceId) async {
    final rows = await _client
        .from('client_comments')
        .select(
          'id,business_id,service_id,task_id,approval_id,author_type,'
          'author_id,body,created_at',
        )
        .eq('service_id', serviceId)
        .isFilter('approval_id', null)
        .order('created_at');
    return rows.map(ClientComment.fromRow).toList(growable: false);
  }

  @override
  Future<void> addServiceComment({
    required String? businessId,
    required String serviceId,
    required String body,
  }) async {
    await _client.rpc(
      'client_add_comment',
      params: {
        'p_business_id': businessId,
        'p_service_id': serviceId,
        'p_task_id': null,
        'p_approval_id': null,
        'p_body': body,
      },
    );
  }

  @override
  Future<Uri> createSignedUrl(ClientFile file) async {
    final bucket = file.bucket?.trim();
    final path = file.storagePath?.trim();
    if (bucket == null || bucket.isEmpty || path == null || path.isEmpty) {
      throw StateError('File ka storage bucket ya path nahi mila.');
    }

    try {
      final signedUrl = await _client.storage
          .from(bucket)
          .createSignedUrl(path, 60);
      return Uri.parse(signedUrl);
    } on StorageException catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint(
          '[ServiceActivity] storage.from("$bucket").createSignedUrl(..., 60) '
          'failed: statusCode=${error.statusCode}, error=${error.error}, '
          'message=${error.message}',
        );
        debugPrintStack(stackTrace: stackTrace);
      }
      rethrow;
    } catch (error, stackTrace) {
      _logFailure(
        operation: 'storage.from("$bucket").createSignedUrl(..., 60)',
        error: error,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }
}

class ClientFile {
  const ClientFile({
    required this.id,
    required this.name,
    required this.bucket,
    required this.storagePath,
    required this.createdAt,
  });

  factory ClientFile.fromRow(Map<String, dynamic> row) {
    return ClientFile(
      id: _readString(row['id']),
      name: _readFirstString(row, const [
        'file_name',
        'name',
        'original_name',
        'title',
      ]),
      bucket: _readFirstString(row, const [
        'storage_bucket',
        'bucket_name',
        'bucket_id',
        'bucket',
      ]),
      storagePath: _readFirstString(row, const [
        'storage_path',
        'file_path',
        'object_path',
        'path',
      ]),
      createdAt: _readDate(row['created_at']),
    );
  }

  final String? id;
  final String? name;
  final String? bucket;
  final String? storagePath;
  final DateTime? createdAt;
}

class ClientUpdate {
  const ClientUpdate({
    required this.title,
    required this.body,
    required this.kind,
    required this.createdAt,
  });

  factory ClientUpdate.fromRow(Map<String, dynamic> row) {
    return ClientUpdate(
      title: _readFirstString(row, const ['title', 'name', 'label']),
      body: _readFirstString(row, const [
        'body',
        'message',
        'description',
        'content',
      ]),
      kind: _readFirstString(row, const [
        'type',
        'kind',
        'category',
        'update_type',
      ]),
      createdAt: _readDate(
        row['created_at'] ?? row['updated_at'] ?? row['date'],
      ),
    );
  }

  final String? title;
  final String? body;
  final String? kind;
  final DateTime? createdAt;

  bool get isMilestone => kind?.toLowerCase().contains('milestone') ?? false;
}

String? _readString(Object? value) => value is String ? value : null;

String? _readFirstString(Map<String, dynamic> row, List<String> keys) {
  for (final key in keys) {
    final value = row[key];
    if (value is String && value.trim().isNotEmpty) return value.trim();
  }
  return null;
}

DateTime? _readDate(Object? value) {
  if (value is! String) return null;
  return DateTime.tryParse(value);
}

void _logPostgrestFailure({
  required String operation,
  required PostgrestException error,
  required StackTrace stackTrace,
}) {
  if (!kDebugMode) return;
  final status = int.tryParse(error.code ?? '');
  final statusLabel =
      status?.toString() ?? 'not exposed by PostgREST exception';
  debugPrint(
    '[ServiceActivity] $operation failed: httpStatus=$statusLabel, '
    'apiCode=${status == null ? error.code : null}, '
    'message=${error.message}, '
    'details=${error.details}, hint=${error.hint}',
  );
  debugPrintStack(stackTrace: stackTrace);
}

void _logFailure({
  required String operation,
  required Object error,
  required StackTrace stackTrace,
}) {
  if (!kDebugMode) return;
  debugPrint('[ServiceActivity] $operation failed: $error');
  debugPrintStack(stackTrace: stackTrace);
}
