import 'package:flutter_test/flutter_test.dart';
import 'dart:developer' as developer;
import 'package:malsami/malsami.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('initializes EnglishG2P', () async {
    final g2p = EnglishG2P();
    // Just testing that initialization doesn't throw an error
    // Full tests will be added once dictionary files are created
    expect(g2p, isNotNull);
  });

  test('converts text to phonemes with markdown links', () async {
    final g2p = EnglishG2P();
    await g2p.initialize();
    final text =
        '[Malsami](/misˈɑki/) is a G2P engine designed for [Kokoro](/kˈOkəɹO/) models.';
    final (phonemes, tokens) = await g2p.convert(text);
    developer.log('Phonemes: $phonemes', name: 'malsami_dart_test');
    developer.log(
      'Tokens: ${tokens.map((t) => t.text).join(', ')}',
      name: 'malsami_dart_test',
    );
    // Optionally, check that the output contains the expected phonemes for the marked words
    expect(phonemes, contains('misˈɑki'));
    expect(phonemes, contains('kˈOkəɹO'));
  });

  test('complex sentence with multiple special cases', () async {
    final g2p = EnglishG2P();
    await g2p.initialize();
    final text =
        'I am an engineer by day and a musician by night. The match is Team A vs. Team B. Give it to Anna in Paris. [Malsami](/misˈɑki/) loves the unique engine.';
    final (phonemes, tokens) = await g2p.convert(text);
    // Check for various special-case outputs
    expect(
      phonemes,
      anyOf(contains('æm'), contains('ɐm'), contains('ˈɛm')),
    ); // am
    expect(phonemes, contains('ɐn')); // an
    expect(phonemes, anyOf(contains('bˈI'), contains('bI'))); // by
    expect(phonemes, contains('v')); // vs (at least v, ideally 'vɜrsəs')
    expect(phonemes, contains('tʊ')); // to before vowel (Anna)
    expect(phonemes, contains('ɪn')); // in
    expect(phonemes, contains('misˈɑki')); // markdown phoneme link
    expect(phonemes, anyOf(contains('ðə'), contains('ði'))); // the
    expect(
      phonemes,
      anyOf(contains('juˈnik'), contains('jˌunˈik')),
    ); // unique (should be tokenized and pronounced correctly)
  });

  test('complex sentence with punctuation and capitalization', () async {
    final g2p = EnglishG2P();
    await g2p.initialize();
    final text =
        'THE QUICK BROWN FOX JUMPS OVER THE LAZY DOG. I AM HERE! Give it to Bob.';
    final (phonemes, tokens) = await g2p.convert(text);
    // Check that all-caps words are handled, and special-case words still work
    expect(phonemes, anyOf(contains('ðə'), contains('ði'))); // the
    expect(
      phonemes,
      anyOf(contains('æm'), contains('ɐm'), contains('ˈɛm')),
    ); // am
    expect(phonemes, contains('tə')); // to before consonant (Bob)
    expect(phonemes, contains('I'));
  });

  test('sentence with multiple markdown phoneme links', () async {
    final g2p = EnglishG2P();
    await g2p.initialize();
    final text = '[Alpha](/ˈælfə/) and [Omega](/oʊˈmeɪɡə/) are Greek letters.';
    final (phonemes, tokens) = await g2p.convert(text);
    expect(phonemes, contains('ˈælfə'));
    expect(phonemes, contains('oʊˈmeɪɡə'));
  });

  test('Simple sentence with Malsami and Kokoro', () async {
    final g2p = EnglishG2P();
    await g2p.initialize();
    // Inject custom lexicon entries to mimic Tokenizer behavior
    g2p.lexicon.golds['malsami'] = 'misˈɑki';
    g2p.lexicon.golds['Malsami'] = 'misˈɑki'; // Handle capitalization
    g2p.lexicon.golds['kokoro'] = 'kˈOkəɹO';
    g2p.lexicon.golds['Kokoro'] = 'kˈOkəɹO'; // Handle capitalization

    final text = 'Malsami is a G2P engine designed for Kokoro models.';
    final (phonemes, tokens) = await g2p.convert(text);
    expect(phonemes, contains('misˈɑki'));
    expect(phonemes, anyOf(contains('ɪz'), contains('ɪs')));
    expect(phonemes, contains('ˈɛnʤən'));
    expect(phonemes, contains('kˈOkəɹO'));
  });

  test('converts numbers to phonemes', () async {
    final g2p = EnglishG2P();
    await g2p.initialize();
    final text = 'The numbers are 1, 2, 3, 4, 5, 10, 100, and 1000.';
    final (phonemes, tokens) = await g2p.convert(text);

    // Test basic single-digit numbers (with stress marks from dictionary)
    expect(phonemes, contains('wˈʌn')); // 1 -> one
    expect(phonemes, contains('tˈu')); // 2 -> two
    expect(phonemes, contains('θɹˈi')); // 3 -> three
    expect(phonemes, contains('fˈɔɹ')); // 4 -> four
    expect(phonemes, contains('fˈIv')); // 5 -> five
    expect(phonemes, contains('tˈɛn')); // 10 -> ten

    // Test compound numbers
    expect(phonemes, contains('hˈʌndɹəd')); // 100 -> one hundred
    expect(phonemes, contains('θˈWzᵊnd')); // 1000 -> one thousand

    // Test other words in the sentence
    expect(phonemes, anyOf(contains('ðə'), contains('ði'))); // the
    expect(phonemes, contains('ɑɹ')); // are
    expect(phonemes, contains('ænd')); // and
  });

  test('mamma is stressed on the second syllable, as in older books', () async {
    final us = EnglishG2P();
    await us.initialize();
    expect((await us.convert('mamma')).$1, equals('məmˈɑ'));
    final gb = EnglishG2P(british: true);
    await gb.initialize();
    expect((await gb.convert('mamma')).$1, equals('məmˈɑː'));
  });

  test('specific word pronunciations - hijacked, illuminates, retrieved', () async {
    final g2p = EnglishG2P();
    await g2p.initialize();
    
    // Test hijacked - should produce hˈIʤˌækt
    final (phonemes1, tokens1) = await g2p.convert('hijacked');
    expect(phonemes1, equals('hˈIʤˌækt'));
    
    // Test illuminates - should produce ɪlˈumənˌAts
    final (phonemes2, tokens2) = await g2p.convert('illuminates');
    expect(phonemes2, equals('ɪlˈumənˌAts'));
    
    // Test retrieved - should produce ɹətɹˈivd
    final (phonemes3, tokens3) = await g2p.convert('retrieved');
    expect(phonemes3, equals('ɹətɹˈivd'));
  });

  test('sentence with hijacked, illuminates, retrieved', () async {
    final g2p = EnglishG2P();
    await g2p.initialize();
    
    final text = 'When your attention is steady, so is your mind: not rattled or hijacked by whatever pops into awareness, but stably present, grounded, and unshakeable. Attention is like a spotlight, and what it illuminates streams into your mind and shapes your brain. Whatever you call it, it is a space that holds incoming information, old information retrieved from memory, and mental operations on both.';
    final (phonemes, tokens) = await g2p.convert(text);
    
    // Test that specific words produce expected phonemes
    expect(phonemes, contains('hˈIʤˌækt')); // hijacked
    expect(phonemes, contains('ɪlˈumənˌAts')); // illuminates
    expect(phonemes, contains('ɹətɹˈivd')); // retrieved
  });
}
