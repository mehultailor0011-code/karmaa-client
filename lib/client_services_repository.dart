import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'main.dart' show supabaseClientProvider;

final clientServicesRepositoryProvider = Provider<ClientServicesRepository>(
  (ref) => SupabaseClientServicesRepository(ref.watch(supabaseClientProvider)),
);

final clientServicesDataProvider = FutureProvider<ClientServicesData>(
  (ref) => ref.watch(clientServicesRepositoryProvider).fetch(),
  retry: (retryCount, error) => null,
);

final clientServiceProvider = FutureProvider.family<ClientService?, String>((
  ref,
  id,
) async {
  final data = await ref.watch(clientServicesDataProvider.future);
  for (final service in data.services) {
    if (service.id == id) return service;
  }
  return null;
}, retry: (retryCount, error) => null);

abstract interface class ClientServicesRepository {
  Future<ClientServicesData> fetch();
}

class SupabaseClientServicesRepository implements ClientServicesRepository {
  const SupabaseClientServicesRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<ClientServicesData> fetch() async {
    final results = await Future.wait([
      _client
          .from('client_services')
          .select(
            'id,business_id,name,start_date,end_date,days_left,progress_percent',
          ),
      _client
          .from('client_payments')
          .select('service_id,business_id,total,paid,pending'),
    ]);

    final serviceRows = results[0] as List;
    final paymentRows = results[1] as List;
    final paymentsByService = <String, _ServicePayment>{};
    num? total;
    num? paid;
    num? pending;

    for (final value in paymentRows) {
      final row = Map<String, dynamic>.from(value as Map);
      final rowTotal = _readNumber(row['total']);
      final rowPaid = _readNumber(row['paid']);
      final rowPending = _readNumber(row['pending']);
      total = _addNullable(total, rowTotal);
      paid = _addNullable(paid, rowPaid);
      pending = _addNullable(pending, rowPending);

      final serviceId = row['service_id'];
      if (serviceId is String) {
        paymentsByService[serviceId] = _ServicePayment(rowPending);
      }
    }

    final services = serviceRows
        .map((value) {
          final row = Map<String, dynamic>.from(value as Map);
          final id = row['id'];
          final serviceId = id is String ? id : null;

          return ClientService(
            id: serviceId,
            businessId: _readString(row['business_id']),
            name: _readString(row['name']),
            startDate: _readDate(row['start_date']),
            endDate: _readDate(row['end_date']),
            daysLeft: _readInteger(row['days_left']),
            progressPercent: _readNumber(row['progress_percent']),
            pending: serviceId == null
                ? null
                : paymentsByService[serviceId]?.pending,
          );
        })
        .toList(growable: false);

    return ClientServicesData(
      services: services,
      total: total,
      paid: paid,
      pending: pending,
    );
  }
}

class ClientServicesData {
  const ClientServicesData({
    required this.services,
    required this.total,
    required this.paid,
    required this.pending,
  });

  final List<ClientService> services;
  final num? total;
  final num? paid;
  final num? pending;
}

class ClientService {
  const ClientService({
    required this.id,
    required this.businessId,
    required this.name,
    required this.startDate,
    required this.endDate,
    required this.daysLeft,
    required this.progressPercent,
    required this.pending,
  });

  final String? id;
  final String? businessId;
  final String? name;
  final DateTime? startDate;
  final DateTime? endDate;
  final int? daysLeft;
  final num? progressPercent;
  final num? pending;
}

class _ServicePayment {
  const _ServicePayment(this.pending);

  final num? pending;
}

num? _addNullable(num? current, num? value) {
  if (value == null) return current;
  return (current ?? 0) + value;
}

String? _readString(Object? value) => value is String ? value : null;

num? _readNumber(Object? value) {
  if (value is num) return value;
  if (value is String) return num.tryParse(value);
  return null;
}

int? _readInteger(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

DateTime? _readDate(Object? value) {
  if (value is! String) return null;
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return null;
  return DateTime(parsed.year, parsed.month, parsed.day);
}
