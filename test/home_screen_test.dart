import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:karmaa_client/client_services_repository.dart';
import 'package:karmaa_client/client_profile_repository.dart';
import 'package:karmaa_client/approvals_repository.dart';
import 'package:karmaa_client/app_ui.dart';
import 'package:karmaa_client/home_screen.dart';
import 'package:karmaa_client/main.dart';
import 'package:karmaa_client/payments_repository.dart';

void main() {
  testWidgets('shows inline skeleton while Home is loading', (tester) async {
    final client = _testClient();
    final completer = Completer<ClientServicesData>();
    final repository = _FakeRepository(() => completer.future);

    await tester.pumpWidget(_app(client, repository));
    await tester.pump();

    expect(find.byType(AppSkeleton), findsAtLeastNWidgets(1));
    completer.complete(
      const ClientServicesData(services: [], total: 0, paid: 0, pending: 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('Abhi koi service nahi hai'), findsOneWidget);
  });

  testWidgets('shows payment summary and service details safely', (
    tester,
  ) async {
    final client = _testClient();
    final data = ClientServicesData(
      services: [
        ClientService(
          id: 'service-1',
          businessId: 'business-1',
          name: 'Website',
          startDate: DateTime(2027, 4, 3),
          endDate: DateTime(2040, 4, 3),
          daysLeft: 0,
          progressPercent: 42.5,
          pending: 1234.5,
        ),
        ClientService(
          id: 'service-2',
          businessId: 'business-1',
          name: 'Archive',
          startDate: DateTime(2020, 1, 1),
          endDate: DateTime(2040, 2, 1),
          daysLeft: -2,
          progressPercent: 100,
          pending: 0,
        ),
        ClientService(
          id: 'service-4',
          businessId: 'business-1',
          name: 'Expired',
          startDate: DateTime(2020, 1, 1),
          endDate: DateTime(2020, 2, 1),
          daysLeft: 10,
          progressPercent: 80,
          pending: 300,
        ),
        const ClientService(
          id: 'service-3',
          businessId: null,
          name: null,
          startDate: null,
          endDate: null,
          daysLeft: null,
          progressPercent: null,
          pending: null,
        ),
      ],
      total: 1234567.5,
      paid: 1000000,
      pending: 234567.5,
    );

    await tester.pumpWidget(_app(client, _FakeRepository(() async => data)));
    await tester.pumpAndSettle();

    expect(find.text('Namaste, Client'), findsOneWidget);
    expect(find.textContaining('₹12,34,567.50'), findsOneWidget);
    expect(find.text('₹10,00,000'), findsOneWidget);
    expect(find.text('₹2,34,567.50'), findsOneWidget);
    expect(find.text('Website'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('03 Apr 2027'), 250);
    expect(find.text('Aaj aakhri din'), findsOneWidget);
    expect(find.text('42.5%'), findsOneWidget);
    expect(find.text('₹1,234.50'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Archive'), 250);
    expect(find.text('Khatam'), findsAtLeastNWidgets(1));
    await tester.scrollUntilVisible(find.text('Expired'), 250);
    expect(find.text('Khatam'), findsAtLeastNWidgets(1));
    await tester.scrollUntilVisible(find.text('0%'), 250);
    expect(find.text('0%'), findsOneWidget);
    expect(find.text('-'), findsNWidgets(6));
    expect(find.textContaining('receipt'), findsNothing);
  });

  testWidgets('shows Home action strip only when work is pending', (
    tester,
  ) async {
    final client = _testClient();
    final payments = [
      ClientPayment(
        serviceId: 'service-1',
        businessId: 'business-1',
        total: 1000,
        paid: 500,
        pending: 500,
        receipts: [
          PaymentReceipt(
            date: DateTime(2027, 1, 5),
            amount: 500,
            status: 'pending',
          ),
        ],
      ),
    ];
    await tester.pumpWidget(
      _app(
        client,
        _FakeRepository(
          () async => const ClientServicesData(
            services: [],
            total: 1000,
            paid: 500,
            pending: 500,
          ),
        ),
        payments: payments,
        pendingCount: 2,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 pending approvals'), findsOneWidget);
    expect(find.textContaining('Next payment due'), findsOneWidget);

    await tester.pumpWidget(
      _app(
        client,
        _FakeRepository(
          () async => const ClientServicesData(
            services: [],
            total: 0,
            paid: 0,
            pending: 0,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2 pending approvals'), findsNothing);
    expect(find.textContaining('Next payment due'), findsNothing);
  });

  testWidgets('shows empty state and retries a failed request', (tester) async {
    final client = _testClient();
    var attempts = 0;
    final repository = _FakeRepository(() async {
      attempts++;
      if (attempts == 1) throw Exception('network unavailable');
      return const ClientServicesData(
        services: [],
        total: null,
        paid: null,
        pending: null,
      );
    });

    await tester.pumpWidget(_app(client, repository));
    await tester.pumpAndSettle();

    expect(find.text('Retry'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.text('Abhi koi service nahi hai'), findsOneWidget);
    expect(find.textContaining('Total'), findsOneWidget);
    expect(find.text('-'), findsAtLeastNWidgets(1));

    await tester.drag(find.byType(ListView), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(attempts, 3);
  });
}

SupabaseClient _testClient() => SupabaseClient(
  'http://127.0.0.1:8000',
  '',
  authOptions: const AuthClientOptions(autoRefreshToken: false),
);

Widget _app(
  SupabaseClient client,
  ClientServicesRepository repository, {
  List<ClientPayment> payments = const [],
  int pendingCount = 0,
}) {
  return ProviderScope(
    key: ValueKey(pendingCount),
    overrides: [
      supabaseClientProvider.overrideWithValue(client),
      clientServicesRepositoryProvider.overrideWithValue(repository),
      clientServicesDataProvider.overrideWith((ref) => repository.fetch()),
      clientBusinessNameProvider.overrideWith((ref) async => null),
      clientPaymentsProvider.overrideWith((ref) async => payments),
      pendingApprovalCountProvider.overrideWith((ref) async => pendingCount),
      approvalsRepositoryProvider.overrideWithValue(_FakeApprovalsRepository()),
    ],
    child: const MaterialApp(home: HomeScreen()),
  );
}

class _FakeRepository implements ClientServicesRepository {
  _FakeRepository(this._fetch);

  final Future<ClientServicesData> Function() _fetch;

  @override
  Future<ClientServicesData> fetch() => _fetch();
}

class _FakeApprovalsRepository implements ApprovalsRepository {
  @override
  Future<void> addComment({
    required ClientApproval approval,
    required String body,
  }) async {}

  @override
  Future<List<ClientApproval>> fetchApprovals() async => const [];

  @override
  Future<ClientApproval?> fetchApproval(String id) async => null;

  @override
  Future<List<ClientComment>> fetchComments(String approvalId) async =>
      const [];

  @override
  Future<void> decideApproval({
    required String approvalId,
    required String decision,
    required String? comment,
  }) async {}
}
