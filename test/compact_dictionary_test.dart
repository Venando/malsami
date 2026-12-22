import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:malsami/malsami.dart';
import 'package:malsami/src/compact_dictionary.dart';

void main() {
  final lexicon = Lexicon(false);

  /// What [CompactDictionary] stands for: the decoded and grown dictionary.
  Map<String, dynamic> decoded(String text) =>
      lexicon.growDictionary(json.decode(text) as Map<String, dynamic>);

  for (final name in ['us_gold', 'us_silver', 'gb_gold', 'gb_silver']) {
    test('$name has the same words and values as when decoded', () {
      final text = File('assets/$name.json').readAsStringSync();
      final expected = decoded(text);
      final actual = CompactDictionary(text);
      final different = [
        for (final MapEntry(:key, :value) in expected.entries)
          if (!actual.containsKey(key) ||
              json.encode(actual[key]) != json.encode(value))
            key,
      ];
      expect(different, isEmpty);

      final keys = actual.keys.toList();
      expect(keys.length, expected.length);
      expect(keys.toSet().difference(expected.keys.toSet()), isEmpty);

      final wrong = [
        for (final key in expected.keys)
          for (final probe in [key.toUpperCase(), '${key}x'])
            if (actual.containsKey(probe) != expected.containsKey(probe)) probe,
      ];
      expect(wrong, isEmpty);
    });
  }

  test('spacing, escapes, null, nested and repeated entries', () {
    const text = '''
 { "a" : "1", "hello":"2" ,"Dorothy":"3","USA":"4", "none":null,
   "used":{"DEFAULT":"5","VBD":null, "x}":"}"}, "Hello": "6",
   "say \\"hi\\"":"7", "caf\\u00e9":"\\u0259\\\\", "twice":"8","twice":"9"} ''';
    final expected = decoded(text);
    final actual = CompactDictionary(text);
    expect(Map<String, dynamic>.fromEntries(actual.entries), expected);
    expect(actual['Café'], 'ə\\');
    expect(actual['twice'], '9');
    expect(actual.containsKey('None'), isTrue);
    expect(actual['A'], isNull);
    expect(actual['usa'], isNull);
    expect(CompactDictionary('{}'), isEmpty);
  });

  test('added entries are found only as they are spelled', () {
    const text = '{"hello":"old"}';
    final expected = decoded(text);
    final actual = CompactDictionary(text);
    for (final dictionary in [expected, actual]) {
      dictionary['hello'] = 'new';
      dictionary['kipps'] = 'k';
    }
    expect(Map<String, dynamic>.fromEntries(actual.entries), expected);
    expect(actual['Hello'], 'old');
    expect(actual.containsKey('Kipps'), isFalse);
  });

  test('a damaged dictionary is refused', () {
    for (final text in [
      '',
      '[]',
      '{',
      '{"a"}',
      '{"a":"b"',
      '{"a":"b" "c":"d"}',
      '{"a":1}',
    ]) {
      expect(
        () => CompactDictionary(text),
        throwsFormatException,
        reason: text,
      );
    }
  });
}
