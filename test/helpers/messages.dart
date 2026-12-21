import 'package:flutter_test/flutter_test.dart';

/// Lets a message close by itself, so no timer is left when the test ends.
Future<void> waitForMessagesToClose(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}
