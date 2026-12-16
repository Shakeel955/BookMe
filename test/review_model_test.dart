import 'package:flutter_test/flutter_test.dart';
import 'package:book_me/models/stay_model.dart';

void main() {
  test('a review keeps its hidden flag through a round trip', () {
    final review = StayReview.fromMap({
      'id': 'BM-1',
      'userName': 'Ayesha',
      'rating': 4,
      'comment': 'Nice',
      'date': '2026-01-01',
      'hidden': true,
    });
    expect(review.hidden, isTrue);
    expect(StayReview.fromMap(review.toMap()).hidden, isTrue);
    expect(StayReview.fromMap({'id': 'BM-2'}).hidden, isFalse);
  });
}
