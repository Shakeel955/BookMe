import 'package:book_me/models/booking_model.dart';
import 'package:book_me/theme/app_theme.dart';
import 'package:book_me/widgets/app_button.dart';
import 'package:book_me/widgets/empty_state.dart';
import 'package:book_me/widgets/error_state.dart';
import 'package:book_me/widgets/price_tag.dart';
import 'package:book_me/widgets/rating_badge.dart';
import 'package:book_me/widgets/skeleton_box.dart';
import 'package:book_me/widgets/status_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  for (final entry in {
    'light': (
      AppTheme.lightTheme,
      AppColors.lightSurface,
      AppColors.lightBackground,
    ),
    'dark': (
      AppTheme.darkTheme,
      AppColors.darkSurface,
      AppColors.darkBackground,
    ),
  }.entries) {
    final (theme, surface, background) = entry.value;
    final palette = theme.extension<AppPalette>()!;
    final scheme = theme.colorScheme;

    test('${entry.key} theme text has at least 4.5:1 contrast', () {
      final pairs = <String, (Color, Color)>{
        'body on surface': (scheme.onSurface, surface),
        'body on background': (scheme.onSurface, background),
        'muted on surface': (palette.muted, surface),
        'muted on background': (palette.muted, background),
        'primary on surface': (scheme.primary, surface),
        'on primary': (scheme.onPrimary, scheme.primary),
        'error on surface': (scheme.error, surface),
        'success chip': (palette.success, palette.successContainer),
        'warning chip': (palette.warning, palette.warningContainer),
        'info chip': (palette.info, palette.infoContainer),
        'error chip': (scheme.onErrorContainer, scheme.errorContainer),
        'neutral chip': (palette.muted, palette.surfaceAlt),
        'on primary container': (
          scheme.onPrimaryContainer,
          scheme.primaryContainer,
        ),
      };
      pairs.forEach((name, colors) {
        expect(
          contrast(colors.$1, colors.$2),
          greaterThanOrEqualTo(4.5),
          reason: '${entry.key}: $name',
        );
      });
    });
  }

  for (final dark in [false, true]) {
    testWidgets(
      'shared widgets fit at 1.3x text in ${dark ? 'dark' : 'light'} mode',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 640),
                textScaler: TextScaler.linear(1.3),
              ),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: const [
                          Flexible(child: PriceTag(amount: 4500)),
                          RatingBadge(rating: 4.5, count: 12),
                        ],
                      ),
                      Wrap(
                        children: [
                          for (final status in BookingStatus.values)
                            StatusChip.booking(status),
                          StatusChip.listing('pending'),
                        ],
                      ),
                      AppButton(
                        label: 'Reserve',
                        onPressed: () {},
                        expand: true,
                      ),
                      const AppButton(
                        label: 'Saving',
                        onPressed: null,
                        loading: true,
                      ),
                      const EmptyState(message: 'Nothing here yet.'),
                      ErrorState(message: 'Could not load.', onRetry: () {}),
                      const SkeletonCard(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Retry'), findsOneWidget);
        expect(find.text('Reserve'), findsOneWidget);
        expect(find.text('Cancelled'), findsOneWidget);
      },
    );
  }
}
