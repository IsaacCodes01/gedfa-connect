// MS-d Help & contact (mockup S8, Isaac 21 Dec 2026): the small sums
// behind the page. Pure Dart, so they are tested without a phone.

const _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// Days as people write them: runs of 3 or more get a dash. [1,2,3,4,5]
/// → "Mon–Fri", [1,3,5] → "Mon, Wed, Fri", [1,2,3,6] → "Mon–Wed, Sat".
String daysText(List<int> days) {
  final sorted = {...days}.where((d) => d >= 1 && d <= 7).toList()..sort();
  final parts = <String>[];
  var i = 0;
  while (i < sorted.length) {
    var j = i;
    while (j + 1 < sorted.length && sorted[j + 1] == sorted[j] + 1) {
      j++;
    }
    final from = _dayNames[sorted[i] - 1];
    final to = _dayNames[sorted[j] - 1];
    parts.add(j - i >= 2 ? '$from–$to' : (j == i ? from : '$from, $to'));
    i = j + 1;
  }
  return parts.join(', ');
}

/// Minutes after midnight as people say it: 480 → "8 am", 510 → "8:30 am",
/// 720 → "12 pm", 1020 → "5 pm".
String clockText(int minutes) {
  final h = (minutes ~/ 60) % 24;
  final m = minutes % 60;
  final hour = h % 12 == 0 ? 12 : h % 12;
  final half = h < 12 ? 'am' : 'pm';
  return m == 0 ? '$hour $half' : '$hour:${m.toString().padLeft(2, '0')} $half';
}

/// "Mon–Fri, 8 am – 5 pm", or null when the FA hasn't added the days.
String? hoursText(List<int> days, int opens, int closes) => days.isEmpty
    ? null
    : '${daysText(days)}, ${clockText(opens)} – ${clockText(closes)}';

/// Is the office open at [now] (the phone's own time)?
bool isOfficeOpen(List<int> days, int opens, int closes, DateTime now) {
  if (!days.contains(now.weekday)) return false;
  final minute = now.hour * 60 + now.minute;
  return minute >= opens && minute < closes;
}

/// WhatsApp's chat link for a Ghana number ("024 123 4567" →
/// "https://wa.me/233241234567"); null when it isn't a phone number.
String? whatsAppChatLink(String phone) {
  final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return null;
  final international = digits.startsWith('0')
      ? '233${digits.substring(1)}'
      : digits;
  return international.length < 9 ? null : 'https://wa.me/$international';
}

/// An email to the FA ("Write to us"); with [subject] and [body] for
/// Report a problem.
String mailLink(String email, {String? subject, String? body}) => Uri(
  scheme: 'mailto',
  path: email,
  query: [
    if (subject != null) 'subject=${Uri.encodeComponent(subject)}',
    if (body != null) 'body=${Uri.encodeComponent(body)}',
  ].join('&').ifEmptyNull,
).toString();

/// Google Maps searching for the office ("FA office, Apam").
String mapLink(String place) =>
    'https://www.google.com/maps/search/?api=1&query='
    '${Uri.encodeComponent(place)}';

extension on String {
  String? get ifEmptyNull => isEmpty ? null : this;
}
