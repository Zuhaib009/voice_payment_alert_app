/// "Announce only between [start] and [end]" (minutes after midnight, local
/// time). Mirrors android/.../pipeline/AnnouncementHours.kt.
///
/// * start < end: same day, e.g. 09:00–22:00.
/// * start > end: overnight, e.g. 22:00–06:00.
/// * start == end: the whole day.
abstract final class AnnouncementHours {
  static bool isWithin(int minuteOfDay, int start, int end) {
    if (start == end) return true;
    if (start < end) return minuteOfDay >= start && minuteOfDay < end;
    return minuteOfDay >= start || minuteOfDay < end;
  }

  static int minuteOfDay(DateTime t) => t.hour * 60 + t.minute;
}
