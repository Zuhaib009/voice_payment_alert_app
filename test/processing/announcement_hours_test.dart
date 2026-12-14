import 'package:flutter_test/flutter_test.dart';
import 'package:money_reader/processing/announcement_hours.dart';

void main() {
  int t(int h, int m) => h * 60 + m;

  test('same-day window 09:00–22:00', () {
    expect(AnnouncementHours.isWithin(t(8, 59), t(9, 0), t(22, 0)), isFalse);
    expect(AnnouncementHours.isWithin(t(9, 0), t(9, 0), t(22, 0)), isTrue);
    expect(AnnouncementHours.isWithin(t(21, 59), t(9, 0), t(22, 0)), isTrue);
    expect(AnnouncementHours.isWithin(t(22, 0), t(9, 0), t(22, 0)), isFalse);
  });

  test('overnight window 22:00–06:00', () {
    expect(AnnouncementHours.isWithin(t(23, 30), t(22, 0), t(6, 0)), isTrue);
    expect(AnnouncementHours.isWithin(t(2, 0), t(22, 0), t(6, 0)), isTrue);
    expect(AnnouncementHours.isWithin(t(6, 0), t(22, 0), t(6, 0)), isFalse);
    expect(AnnouncementHours.isWithin(t(12, 0), t(22, 0), t(6, 0)), isFalse);
  });

  test('same start and end means the whole day', () {
    expect(AnnouncementHours.isWithin(t(3, 0), t(9, 0), t(9, 0)), isTrue);
  });
}
