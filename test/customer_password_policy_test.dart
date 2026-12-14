import 'package:flutter_test/flutter_test.dart';
import 'package:lmd_app/screens/auth.dart';

void main() {
  test('Customer password checks symbols, length and each required class', () {
    const cases = <List<Object>>[
      ["Good#123", true],
      ["Good!123", true],
      ["Good_123", true],
      [
        "A1aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa?",
        true
      ],
      [
        "A1aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa?",
        false
      ],
      ["Aa#1234", false],
      ["GOOD#123", false],
      ["good#123", false],
      ["Good#abc", false],
      ["Good1234", false],
      ["Go od#123", false],
      ["Good#123\n", false],
      ["Good#123é", false],
      ["Good#123\t", false]
    ];
    for (var i = 0; i < cases.length; i++) {
      expect(okPass(cases[i][0] as String), cases[i][1], reason: 'case $i');
    }
  });
}
