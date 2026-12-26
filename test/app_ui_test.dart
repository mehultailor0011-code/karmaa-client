import 'package:flutter_test/flutter_test.dart';

import 'package:karmaa_client/app_ui.dart';

void main() {
  test('currency and date formatting use Indian grouping consistently', () {
    expect(formatRupees(78000), '₹78,000');
    expect(formatRupees(null), '-');
    expect(formatAppDate(DateTime(2026, 12, 1)), '01 Dec 2026');
    expect(formatAppDate(null), '-');
  });
}
