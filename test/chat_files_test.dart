import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/chat_files.dart';

void main() {
  test('file messages round trip and reject odd names', () {
    const id = '12345678-1234-1234-1234-123456789012.pdf';
    expect(parseFile(fileMessage(id, 'تقرير [1]: final.pdf'))?.id, id);
    expect(parseFile('[file:../../x.pdf:a]'), isNull);
    expect(parseFile('hello'), isNull);
  });
}
