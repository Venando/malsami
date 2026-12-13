import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:malsami/malsami.dart';

/// Forms that are in neither dictionary are built from the known stem the way
/// misaki does (stem_s, stem_ed, stem_ing). The expected values follow misaki's
/// rules; for words the British dictionary has (washed, wanted, carrying ...)
/// they equal its entries.
Future<Lexicon> lexicon({required bool british}) async {
  final prefix = british ? 'gb' : 'us';
  final lexicon = Lexicon(british);
  await lexicon.initializeWithData(
    File('assets/${prefix}_gold.json').readAsStringSync(),
    File('assets/${prefix}_silver.json').readAsStringSync(),
  );
  return lexicon;
}

String? pronounce(Lexicon lexicon, String word) =>
    lexicon.lookup(word, 'NN', null, const TokenContext()).$1;

void main() {
  test(
    '-ed after voiceless sounds is t, after voiced d, after t/d a vowel',
    () async {
      final us = await lexicon(british: false);
      expect(pronounce(us, 'expressed'), 'ɪkspɹˈɛst');
      expect(pronounce(us, 'washed'), 'wˈɔʃt');
      expect(pronounce(us, 'remarked'), 'ɹəmˈɑɹkt');
      expect(pronounce(us, 'discussed'), 'dəskˈʌst');
      expect(pronounce(us, 'described'), 'dəskɹˈIbd');
      expect(pronounce(us, 'lived'), 'lˈIvd');
      expect(pronounce(us, 'opened'), 'ˈOpᵊnd');
      expect(pronounce(us, 'wanted'), 'wˈɑntᵻd');

      final gb = await lexicon(british: true);
      expect(pronounce(gb, 'wanted'), 'wˈɒntɪd');
      expect(pronounce(gb, 'expressed'), 'ɪkspɹˈɛst');
      expect(pronounce(gb, 'lived'), 'lˈIvd');
    },
  );

  test('-s and -es forms of known words', () async {
    final us = await lexicon(british: false);
    expect(pronounce(us, 'makes'), 'mˌAks');
    expect(pronounce(us, 'animals'), 'ˈænəmᵊlz');
    expect(pronounce(us, 'becomes'), 'bəkˈʌmz');
    expect(pronounce(us, 'questions'), 'kwˈɛsʧᵊnz');
    final gb = await lexicon(british: true);
    expect(pronounce(gb, 'makes'), 'mˌAks');
    expect(pronounce(gb, 'questions'), 'kwˈɛsʧᵊnz');
  });

  test('-ing finds stems with a dropped e or a doubled letter', () async {
    final us = await lexicon(british: false);
    expect(pronounce(us, 'carrying'), 'kˈɛɹiɪŋ');
    expect(pronounce(us, 'hurrying'), 'hˈɜɹiɪŋ');
    expect(pronounce(us, 'arriving'), 'əɹˈIvɪŋ'); // arrive
  });

  test('a word without a known stem stays unknown', () async {
    final us = await lexicon(british: false);
    expect(pronounce(us, 'zzxqeds'), isNull);
    expect(pronounce(us, 'qxzing'), isNull);
  });

  test(
    '"to" is only special for TO, never for other words tagged IN',
    () async {
      final us = await lexicon(british: false);
      const context = TokenContext();
      expect(us.getSpecialCase('of', 'IN', null, context).$1, isNull);
      expect(us.getSpecialCase('OF', 'IN', null, context).$1, isNull);
      expect(us.getSpecialCase('TO', 'IN', null, context).$1, isNotNull);
      expect(us.getSpecialCase('TO', 'TO', null, context).$1, isNotNull);
      expect(us.getSpecialCase('to', 'IN', null, context).$1, isNotNull);
    },
  );

  test(
    'added pronunciations count as known words, dictionary entries stay',
    () async {
      final us = await lexicon(british: false);
      expect(pronounce(us, 'dorothy'), isNull);
      us.addPronunciations({'dorothy': 'dˈɔɹəθi', 'the': 'zzz'});
      expect(pronounce(us, 'dorothy'), 'dˈɔɹəθi');
      expect(pronounce(us, 'Dorothy'), 'dˈɔɹəθi');
      expect(pronounce(us, "Dorothy's"), 'dˈɔɹəθiz'); // -s from the added stem
      expect(pronounce(us, 'the'), isNot('zzz')); // the dictionary wins

      // Added before the dictionaries are loaded: still there afterwards.
      final early = Lexicon(false)..addPronunciations({'kipps': 'kˈɪps'});
      await early.initializeWithData(
        File('assets/us_gold.json').readAsStringSync(),
        File('assets/us_silver.json').readAsStringSync(),
      );
      expect(pronounce(early, 'kipps'), 'kˈɪps');
    },
  );

  test("a trailing apostrophe after a plural built from a stem", () async {
    final us = await lexicon(british: false);
    expect(pronounce(us, "characters'"), isNotNull);
    expect(pronounce(us, "characters'"), pronounce(us, 'characters'));
    expect(pronounce(us, "boys'"), pronounce(us, 'boys'));
    expect(pronounce(us, "zzxqs'"), isNull);
  });
}
