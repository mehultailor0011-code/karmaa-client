import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'main.dart' show supabaseClientProvider;

final paymentsRepositoryProvider = Provider<PaymentsRepository>(
  (ref) => SupabasePaymentsRepository(ref.watch(supabaseClientProvider)),
);

final clientPaymentsProvider = FutureProvider<List<ClientPayment>>((ref) {
  return ref.watch(paymentsRepositoryProvider).fetchPayments();
}, retry: (retryCount, error) => null);

abstract interface class PaymentsRepository {
  Future<List<ClientPayment>> fetchPayments();
}

class SupabasePaymentsRepository implements PaymentsRepository {
  const SupabasePaymentsRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<ClientPayment>> fetchPayments() async {
    final rows = await _client
        .from('client_payments')
        .select('service_id,business_id,total,paid,pending,receipts');
    return rows.map(ClientPayment.fromRow).toList(growable: false);
  }
}

class ClientPayment {
  const ClientPayment({
    required this.serviceId,
    required this.businessId,
    required this.total,
    required this.paid,
    required this.pending,
    required this.receipts,
  });

  factory ClientPayment.fromRow(Map<String, dynamic> row) {
    return ClientPayment(
      serviceId: _string(row['service_id']),
      businessId: _string(row['business_id']),
      total: _number(row['total']),
      paid: _number(row['paid']),
      pending: _number(row['pending']),
      receipts: _readReceipts(row['receipts']),
    );
  }

  final String? serviceId;
  final String? businessId;
  final num? total;
  final num? paid;
  final num? pending;
  final List<PaymentReceipt> receipts;
}

class PaymentReceipt {
  const PaymentReceipt({
    required this.date,
    required this.amount,
    required this.status,
    this.serviceName,
  });

  final DateTime? date;
  final num? amount;
  final String? status;
  final String? serviceName;

  bool get isPaid {
    final normalized = status?.trim().toLowerCase();
    return normalized == 'paid' ||
        normalized == 'completed' ||
        normalized == 'success';
  }

  bool isOverdue(DateTime now) {
    final normalized = status?.trim().toLowerCase();
    if (isPaid) return false;
    if (normalized == 'overdue') return true;
    final dueDate = date;
    if (dueDate == null) return false;
    final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
    final today = DateTime(now.year, now.month, now.day);
    return dueDay.isBefore(today);
  }

  bool get isOutstanding => !isPaid && amount != 0;

  String statusFor(DateTime now) {
    if (isPaid) return 'Paid';
    return isOverdue(now) ? 'Overdue' : 'Pending';
  }
}

List<PaymentReceipt> _readReceipts(Object? value) {
  final entries = switch (value) {
    List<Object?> list => list,
    Map<String, dynamic> map when map['items'] is List =>
      map['items'] as List<Object?>,
    Map<String, dynamic> map when map['receipts'] is List =>
      map['receipts'] as List<Object?>,
    Map<String, dynamic> map => [map],
    _ => const <Object?>[],
  };

  return entries
      .whereType<Map>()
      .map((entry) {
        final receipt = Map<String, dynamic>.from(entry);
        return PaymentReceipt(
          date: _date(
            receipt['due_date'] ??
                receipt['dueDate'] ??
                receipt['next_due_date'] ??
                receipt['payment_date'] ??
                receipt['date'] ??
                receipt['receipt_date'] ??
                receipt['created_at'],
          ),
          amount: _number(
            receipt['amount'] ?? receipt['pending'] ?? receipt['paid'],
          ),
          status: _string(receipt['status']),
          serviceName: _string(
            receipt['service_name'] ?? receipt['serviceName'],
          ),
        );
      })
      .toList(growable: false);
}

String? _string(Object? value) => value is String ? value : null;

num? _number(Object? value) {
  if (value is num) return value;
  if (value is String) return num.tryParse(value);
  return null;
}

DateTime? _date(Object? value) {
  if (value is! String) return null;
  return DateTime.tryParse(value);
}
