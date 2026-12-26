import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:karmaa_client/client_services_repository.dart';
import 'package:karmaa_client/main.dart';
import 'package:karmaa_client/payments_repository.dart';
import 'package:karmaa_client/payments_screen.dart';
import 'package:karmaa_client/service_screens.dart';

void main() {
  testWidgets('payments show Indian currency and receipt details at 360px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = _testClient();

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
                  PaymentReceipt(
                    date: DateTime(2026, 12, 1),
                    amount: 78000,
                    status: 'Paid',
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
    expect(find.text('01 Dec 2026'), findsOneWidget);
    expect(find.text('Paid'), findsNWidgets(2));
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
    expect(find.text('01 Dec 2026'), findsOneWidget);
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
