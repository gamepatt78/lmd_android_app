import 'package:flutter_test/flutter_test.dart';
import 'package:lmd_app/data/live_region.dart';

void main() {
  test('regional boundary and invalid coordinates', () {
    expect(inLiveRegion(18.5204, 73.8567), isTrue);
    expect(inLiveRegion(30.9, 75.8), isFalse);
    expect(inLiveRegion(null, 73), isFalse);
    expect(isLive({'city': 'Malvan'}), isFalse);
  });
  test('pagination total is not replaced by current page length', () {
    final r = onlyLive({
      'items': [
        {'lat': 18.52, 'lng': 73.85},
        {'lat': 30.9, 'lng': 75.8}
      ],
      'total': 100,
      'next': 'cursor'
    });
    expect(r['total'], 100);
    expect(r['items'].length, 1);
  });
}
