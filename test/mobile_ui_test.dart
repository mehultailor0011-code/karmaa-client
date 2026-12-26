import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:karmaa_client/client_services_repository.dart';
import 'package:karmaa_client/main.dart';
import 'package:karmaa_client/payments_repository.dart';
import 'package:karmaa_client/payments_screen.dart';
import 'package:karmaa_client/service_screens.dart';

void main() {
  testWidgets('payment schedule groups months and hides zero rows at 320px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = _testClient();
    final now = DateTime.now();
    final paidDate = DateTime(now.year, now.month, 1);
    final overdueDate = DateTime(now.year, now.month, now.day - 2);
    final nextDueDate = DateTime(now.year, now.month + 1, 5);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(client),
          paymentsRepositoryProvider.overrideWithValue(
            _FakePaymentsRepository([
              ClientPayment(
                serviceId: 'service',
                businessId: 'business',
                total: 100000,
                paid: 78000,
                pending: 22000,
                receipts: [
                  PaymentReceipt(date: paidDate, amount: 78000, status: 'Paid'),
                  PaymentReceipt(
                    date: nextDueDate,
                    amount: 10000,
                    status: 'pending',
                  ),
                  PaymentReceipt(
                    date: overdueDate,
                    amount: 3000,
                    status: 'pending',
                  ),
                  PaymentReceipt(
                    date: DateTime(now.year, now.month + 2, 1),
                    amount: 0,
                    status: 'pending',
                  ),
                ],
              ),
            ]),
          ),
        ],
        child: const MaterialApp(home: PaymentsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('₹78,000'), findsAtLeastNWidgets(1));
    final paidDateLabel = DateFormat('dd MMM yyyy').format(paidDate);
    await tester.scrollUntilVisible(find.text(paidDateLabel), 200);
    expect(find.text(paidDateLabel), findsOneWidget);
    expect(find.text('Payment schedule'), findsOneWidget);
    expect(find.text('Next due'), findsOneWidget);
    expect(find.text('Overdue'), findsAtLeastNWidgets(1));
    expect(find.text('Upcoming'), findsOneWidget);
    expect(find.text('Paid'), findsAtLeastNWidgets(2));
    expect(
      find.text(DateFormat('MMMM yyyy').format(paidDate)),
      findsAtLeastNWidgets(1),
    );
    expect(
      find.text(DateFormat('MMMM yyyy').format(nextDueDate)),
      findsOneWidget,
    );
    expect(find.text('₹0'), findsNothing);
    expect(
      find.text(DateFormat('dd MMM yyyy').format(nextDueDate)),
      findsAtLeastNWidgets(2),
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('service cards keep zero progress visible on narrow screens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = _testClient();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(client),
          clientServicesRepositoryProvider.overrideWithValue(
            _FakeServicesRepository(
              ClientServicesData(
                services: [
                  ClientService(
                    id: 'service',
                    businessId: 'business',
                    name: 'Website service',
                    startDate: DateTime(2026, 12, 1),
                    endDate: DateTime(2027, 1, 1),
                    daysLeft: 6,
                    progressPercent: 0,
                    pending: 78000,
                  ),
                ],
                total: 100000,
                paid: 22000,
                pending: 78000,
              ),
            ),
          ),
        ],
        child: const MaterialApp(home: ServicesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('0%'), findsOneWidget);
    expect(find.text('6 din baaki'), findsOneWidget);
    expect(
      find.text(DateFormat('dd MMM yyyy').format(DateTime(2026, 12, 1))),
      findsOneWidget,
    );
    expect(find.text('₹78,000'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

SupabaseClient _testClient() => SupabaseClient(
  'http://127.0.0.1:8000',
  '',
  authOptions: const AuthClientOptions(autoRefreshToken: false),
);

class _FakePaymentsRepository implements PaymentsRepository {
  const _FakePaymentsRepository(this.payments);

  final List<ClientPayment> payments;

  @override
  Future<List<ClientPayment>> fetchPayments() async => payments;
}

class _FakeServicesRepository implements ClientServicesRepository {
  const _FakeServicesRepository(this.data);

  final ClientServicesData data;

  @override
  Future<ClientServicesData> fetch() async => data;
}
