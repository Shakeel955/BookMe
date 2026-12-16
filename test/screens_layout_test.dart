import 'package:book_me/models/stay_model.dart';
import 'package:book_me/screens/stay_details/stay_detail_screen.dart';
import 'package:book_me/theme/app_theme.dart';
import 'package:book_me/widgets/stay_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

StayModel sampleStay() => StayModel.fromMap({
  'id': 'stay1',
  'name': 'Margalla View Hostel with a rather long name for testing',
  'type': 'Hostel',
  'area': 'F-7',
  'city': 'Islamabad',
  'address': 'House 12, Street 4, F-7/2',
  'description': 'A friendly hostel close to universities and cafes.',
  'photos': <String>[],
  'amenities': [
    'WiFi',
    'Hot water',
    'Laundry',
    'Study room',
    'Generator backup',
  ],
  'houseRules': ['No smoking', 'Quiet after 11 pm'],
  'approval': 'published',
  'rating': 4.5,
  'reviewCount': 5,
  'ratingSum': 22,
  'startingPricePerNight': 2500,
  'cancellationPolicy': 'Free cancellation before your check-in date.',
  'reviews': [
    for (var i = 0; i < 5; i++)
      {
        'id': 'r$i',
        'userName': 'Guest $i',
        'rating': 4,
        'comment': 'Clean and quiet.',
        'date': '2026-01-01',
        'hidden': i == 4,
      },
  ],
  'rooms': [
    {
      'id': 'room-1',
      'name': 'Shared dorm bed (4 beds)',
      'pricePerNight': 2500,
      'bedsAvailable': 4,
      'guestCapacity': 1,
      'capacityInfo': 'Sleeps 1',
      'features': <String>[],
    },
    {
      'id': 'room-2',
      'name': 'Private room with bath',
      'pricePerNight': 6500,
      'bedsAvailable': 2,
      'guestCapacity': 2,
      'capacityInfo': 'Sleeps 2',
      'features': <String>[],
    },
  ],
});

void main() {
  for (final dark in [false, true]) {
    for (final size in [const Size(360, 640), const Size(412, 915)]) {
      testWidgets(
        'stay detail and cards fit on ${size.width.toInt()} px, ${dark ? 'dark' : 'light'}, 1.3x text',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final stay = sampleStay();
          await tester.pumpWidget(
            MaterialApp(
              theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(1.3)),
                child: child!,
              ),
              home: StayDetailScreen(stay: stay),
            ),
          );
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull);
          expect(find.text('Reserve'), findsOneWidget);
          // Select the second room: the bar shows its price.
          await tester.scrollUntilVisible(
            find.text('Private room with bath'),
            300,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.tap(find.text('Private room with bath'));
          await tester.pump();
          expect(find.textContaining('6,500'), findsWidgets);
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(
            MaterialApp(
              theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(1.3)),
                child: child!,
              ),
              home: Scaffold(
                body: ListView(
                  children: [
                    StayCard(stay: stay, saved: true, onSave: () {}),
                    SizedBox(
                      height: 320,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          StayTile(stay: stay, saved: false, onSave: () {}),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
