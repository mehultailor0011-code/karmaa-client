import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'main.dart' show supabaseClientProvider;

final clientProfileRepositoryProvider = Provider<ClientProfileRepository>(
  (ref) => SupabaseClientProfileRepository(ref.watch(supabaseClientProvider)),
);

final clientBusinessNameProvider = FutureProvider<String?>((ref) {
  return ref.watch(clientProfileRepositoryProvider).fetchBusinessName();
}, retry: (retryCount, error) => null);

abstract interface class ClientProfileRepository {
  Future<String?> fetchBusinessName();
}

class SupabaseClientProfileRepository implements ClientProfileRepository {
  const SupabaseClientProfileRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<String?> fetchBusinessName() async {
    try {
      final row = await _client
          .from('client_profile')
          .select('business_name')
          .maybeSingle();
      final value = row?['business_name'];
      if (value is String && value.trim().isNotEmpty) return value.trim();
      return null;
    } on PostgrestException {
      return null;
    }
  }
}
