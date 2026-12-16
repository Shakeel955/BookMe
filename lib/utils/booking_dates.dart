import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

DateTime pakistanToday() {
  final now = DateTime.now().toUtc().add(const Duration(hours: 5));
  return DateTime(now.year, now.month, now.day);
}

/// Days since 1970-01-01 for a calendar date (the date, not the instant).
int dayNumber(DateTime value) => DateTime.utc(
  value.year,
  value.month,
  value.day,
).difference(DateTime.utc(1970)).inDays;

DateTime dateFromDayNumber(int day) {
  final utc = DateTime.utc(1970).add(Duration(days: day));
  return DateTime(utc.year, utc.month, utc.day);
}

int pakistanTodayNumber() => dayNumber(pakistanToday());

String dateKey(DateTime value) => DateFormat('yyyy-MM-dd').format(value);

DateTime calendarDate(DateTime value) =>
    DateTime(value.year, value.month, value.day);

String displayDate(DateTime value) => DateFormat.yMMMd().format(value);

String rupees(num value) => 'PKR ${NumberFormat('#,##0.##').format(value)}';

class DateTimeRangeInput {
  final DateTime start;
  final DateTime end;
  const DateTimeRangeInput(this.start, this.end);

  int get nights => DateTime.utc(
    end.year,
    end.month,
    end.day,
  ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;

  Map<String, Object?> toMap() => {
    'checkIn': dateKey(start),
    'checkOut': dateKey(end),
  };
}

Future<DateTimeRangeInput?> selectStayDates(
  BuildContext context, {
  DateTimeRangeInput? initial,
}) async {
  final today = pakistanToday();
  final selection = await showDateRangePicker(
    context: context,
    firstDate: today,
    lastDate: today.add(const Duration(days: 379)),
    initialDateRange: initial == null || initial.start.isBefore(today)
        ? null
        : DateTimeRange(start: initial.start, end: initial.end),
  );
  if (selection == null) return null;
  final dates = DateTimeRangeInput(selection.start, selection.end);
  if (dates.nights >= 1 &&
      dates.nights <= 14 &&
      !dates.start.isAfter(today.add(const Duration(days: 365)))) {
    return dates;
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Choose 1–14 nights and a check-in within the next year.',
        ),
      ),
    );
  }
  return null;
}
