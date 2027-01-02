/// Small helpers for the comment list: ages, what is new, and a pause before an angry reply.
library;

/// A short age such as "5m" or "3د". Days are enough for anything older.
String shortAge(DateTime at, DateTime now, {required bool arabic}) {
  final d = now.difference(at);
  if (d.inMinutes < 1) return arabic ? 'الآن' : 'now';
  if (d.inHours < 1) return '${d.inMinutes}${arabic ? 'د' : 'm'}';
  if (d.inDays < 1) return '${d.inHours}${arabic ? 'س' : 'h'}';
  return '${d.inDays}${arabic ? 'ي' : 'd'}';
}

/// True for shouting: repeated exclamation or question marks, or a long text all in capitals.
bool soundsHeated(String text) {
  if (RegExp(r'[!؟?]{3,}').hasMatch(text)) return true;
  final letters = text.replaceAll(RegExp('[^A-Za-z]'), '');
  return letters.length >= 12 && letters == letters.toUpperCase();
}
