import 'package:flutter/cupertino.dart';
import 'theme.dart';

final _short = RegExp(r'\b(bit\.ly|tinyurl\.com|t\.co|goo\.gl|is\.gd|cutt\.ly|rb\.gy|shorturl\.at|ow\.ly)/', caseSensitive: false);

/// Shortened links hide where they lead.
bool hasShortLink(String text) => _short.hasMatch(text);

class LinkWarning extends StatelessWidget {
  const LinkWarning({super.key});
  @override
  Widget build(BuildContext context) => Text(
      t(context, '⚠ Shortened link. Open only if you trust the sender.', '⚠ رابط مختصر. لا تفتحه إلا إذا كنت تثق بصاحبه.'),
      style: const TextStyle(color: yellow, fontSize: 12));
}
