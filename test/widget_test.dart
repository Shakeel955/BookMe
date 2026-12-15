import 'package:flutter_test/flutter_test.dart';
import 'package:book_me/main.dart';

void main() {
  testWidgets('An unconfigured build cannot create a simulated account', (
    tester,
  ) async {
    await tester.pumpWidget(const BookMeApp());
    expect(find.text('BookMe is unavailable.'), findsOneWidget);
    expect(find.text('Create account'), findsNothing);
  });
}
