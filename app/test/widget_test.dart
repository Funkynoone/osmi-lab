import 'package:flutter_test/flutter_test.dart';
import 'package:osmi_app/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const OsmiApp());
    expect(find.byType(OsmiApp), findsOneWidget);
  });
}
