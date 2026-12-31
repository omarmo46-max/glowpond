import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/device.dart';

void main() {
  test('only well formed post links are opened', () {
    expect(postIdFromLink(Uri.parse(postLink('abc-123'))), 'abc-123');
    expect(postIdFromLink(Uri.parse('https://post/abc')), isNull);
    expect(postIdFromLink(Uri.parse('glowpond://post/a/b')), isNull);
  });

  test('places are rounded and range checked', () {
    final p = parsePlace(placeMessage(30.123456, -31.987654));
    expect((p!.lat, p.lng), (30.123, -31.988));
    expect(parsePlace('[loc:99.0,0.0]'), isNull);
  });
}
