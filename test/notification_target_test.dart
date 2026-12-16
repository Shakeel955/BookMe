import 'package:flutter_test/flutter_test.dart';
import 'package:book_me/services/notification_service.dart';

void main() {
  test('a target survives the notification payload round trip', () {
    const target = NotificationTarget('booking', 'BM-abc123');
    final parsed = NotificationTarget.parse(target.payload)!;
    expect(parsed.type, 'booking');
    expect(parsed.id, 'BM-abc123');
  });

  test('payloads that are not targets are ignored', () {
    expect(NotificationTarget.parse(null), isNull);
    expect(NotificationTarget.parse(''), isNull);
    expect(NotificationTarget.parse('booking'), isNull);
    expect(NotificationTarget.parse('booking|'), isNull);
    expect(NotificationTarget.parse('|id'), isNull);
  });
}
