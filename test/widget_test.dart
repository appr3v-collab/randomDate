import 'package:flutter_test/flutter_test.dart';
import 'package:random_date/main.dart';

void main() {
  testWidgets('Random date app launches', (WidgetTester tester) async {
    await tester.pumpWidget(const RandomDateApp());
    await tester.pump();

    expect(find.text('Random Date Generator'), findsOneWidget);
  });
}
