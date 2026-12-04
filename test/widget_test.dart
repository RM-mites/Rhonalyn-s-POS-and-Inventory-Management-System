import 'package:flutter_test/flutter_test.dart';

import 'package:rhonalyns_system/main.dart';

void main() {
  testWidgets('shows the sign-in screen on launch', (tester) async {
    await tester.pumpWidget(const RhonalynApp());
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Create an account'), findsOneWidget);
  });
}
