import 'package:flutter_test/flutter_test.dart';
import 'package:book_me/main.dart';

void main() {
  testWidgets('BookMeApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const BookMeApp());
    await tester.pumpAndSettle(const Duration(seconds: 3));
    expect(find.byType(BookMeApp), findsOneWidget);
  });
}
