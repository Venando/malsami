import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

/// A pronunciation dictionary read straight from its JSON text.
///
/// Decoding a dictionary builds hundreds of thousands of objects, although a
/// sentence needs only a few words of it. This keeps the text as it is, with
/// a hash index of where each word is, and decodes an entry when it is asked
/// for.
///
/// Words are also found by their other capitalization: "hello" gives "Hello",
/// and "Dorothy" gives "dorothy". An entry written in the dictionary itself
/// goes first. Entries added with `[]=` are found only as they are spelled.
class CompactDictionary extends MapBase<String, dynamic> {
  /// Indexes [json], an object whose values are strings, null or objects that
  /// hold no further objects.
  CompactDictionary(String json) : _json = json {
    _index();
  }

  final String _json;

  /// Open-addressing hash table: the position after the opening quote of a
  /// key in [_json], or 0 for an empty slot (position 0 is the brace).
  Int32List _slots = Int32List(1 << 10);
  int _count = 0;

  /// Entries that were added later, or whose key has JSON escapes.
  final Map<String, dynamic> _added = {};

  static const _quote = 0x22, _backslash = 0x5C;

  @override
  dynamic operator [](Object? key) {
    if (key is! String) return null;
    if (_added.containsKey(key)) return _added[key];
    final position = _find(key);
    if (position != 0) return _valueOf(position);
    final other = _otherCase(key);
    final otherPosition = other == null ? 0 : _find(other);
    return otherPosition == 0 ? null : _valueOf(otherPosition);
  }

  @override
  bool containsKey(Object? key) {
    if (key is! String) return false;
    if (_added.containsKey(key) || _find(key) != 0) return true;
    final other = _otherCase(key);
    return other != null && _find(other) != 0;
  }

  @override
  void operator []=(String key, dynamic value) => _added[key] = value;

  /// All words, including the ones found by their other capitalization.
  /// Meant for checks: it walks the whole dictionary.
  @override
  Iterable<String> get keys sync* {
    yield* _added.keys;
    for (final position in _slots) {
      if (position == 0) continue;
      final key = _json.substring(position, _endOfString(position));
      if (!_added.containsKey(key)) yield key;
      final other = _otherCase(key);
      if (other != null && !_added.containsKey(other) && _find(other) == 0) {
        yield other;
      }
    }
  }

  @override
  dynamic remove(Object? key) =>
      throw UnsupportedError('Entries of a dictionary cannot be removed');

  @override
  void clear() =>
      throw UnsupportedError('Entries of a dictionary cannot be removed');

  /// "Hello" for "hello" and the other way round; null for words that have no
  /// such pair (single letters, "USA", "McDonald").
  static String? _otherCase(String key) {
    if (key.length < 2) return null;
    final lower = key.toLowerCase();
    final capitalized = lower[0].toUpperCase() + lower.substring(1);
    if (lower == capitalized) return null;
    if (key == lower) return capitalized;
    if (key == capitalized) return lower;
    return null;
  }

  void _index() {
    final escaped = <String, dynamic>{};
    _indexEntries(escaped);
    for (final MapEntry(:key, :value) in escaped.entries) {
      final other = _otherCase(key);
      if (other != null && !escaped.containsKey(other) && _find(other) == 0) {
        _added[other] = value;
      }
      _added[key] = value;
    }
  }

  /// Fills the index; entries whose key has JSON escapes go to [escaped].
  void _indexEntries(Map<String, dynamic> escaped) {
    var i = _skipSpace(0);
    if (!_json.startsWith('{', i)) _fail(i);
    i = _skipSpace(i + 1);
    if (_json.startsWith('}', i)) return;
    while (true) {
      if (!_json.startsWith('"', i)) _fail(i);
      final start = i + 1;
      final end = _endOfString(start);
      final value = _startOfValue(end);
      final valueEnd = _endOfValue(value);
      if (_hasEscape(start, end)) {
        escaped[json.decode(_json.substring(i, end + 1)) as String] = json
            .decode(_json.substring(value, valueEnd));
      } else {
        _insert(start, end);
      }
      i = _skipSpace(valueEnd);
      if (_json.startsWith('}', i)) return;
      if (!_json.startsWith(',', i)) _fail(i);
      i = _skipSpace(i + 1);
    }
  }

  bool _hasEscape(int start, int end) {
    for (var i = start; i < end; i++) {
      if (_json.codeUnitAt(i) == _backslash) return true;
    }
    return false;
  }

  void _insert(int start, int end) {
    if (_count * 2 >= _slots.length) _grow();
    final mask = _slots.length - 1;
    var slot = _hash(_json, start, end) & mask;
    while (_slots[slot] != 0) {
      if (_sameKey(_slots[slot], _json, start, end)) {
        _slots[slot] = start; // The last of repeated keys counts, as in JSON.
        return;
      }
      slot = (slot + 1) & mask;
    }
    _slots[slot] = start;
    _count++;
  }

  void _grow() {
    final old = _slots;
    _slots = Int32List(old.length * 2);
    final mask = _slots.length - 1;
    for (final position in old) {
      if (position == 0) continue;
      var slot = _hash(_json, position, _endOfString(position)) & mask;
      while (_slots[slot] != 0) {
        slot = (slot + 1) & mask;
      }
      _slots[slot] = position;
    }
  }

  /// Where [key] is in [_json], or 0.
  int _find(String key) {
    final mask = _slots.length - 1;
    var slot = _hash(key, 0, key.length) & mask;
    while (_slots[slot] != 0) {
      if (_sameKey(_slots[slot], key, 0, key.length)) return _slots[slot];
      slot = (slot + 1) & mask;
    }
    return 0;
  }

  /// Whether the key at [position] is [text] from [start] to [end].
  bool _sameKey(int position, String text, int start, int end) {
    for (var i = start; i < end; i++, position++) {
      final unit = text.codeUnitAt(i);
      if (unit == _quote || _json.codeUnitAt(position) != unit) return false;
    }
    return _json.codeUnitAt(position) == _quote;
  }

  static int _hash(String text, int start, int end) {
    var hash = 17;
    for (var i = start; i < end; i++) {
      // Stays far below 2^53, so it is the same on the web.
      hash = (hash * 31 + text.codeUnitAt(i)) & 0x3FFFFFFF;
    }
    return hash ^ (hash >> 15);
  }

  dynamic _valueOf(int position) {
    final start = _startOfValue(_endOfString(position));
    return json.decode(_json.substring(start, _endOfValue(start)));
  }

  /// The closing quote of the string whose text begins at [i].
  int _endOfString(int i) {
    for (; i < _json.length; i++) {
      final unit = _json.codeUnitAt(i);
      if (unit == _quote) return i;
      if (unit == _backslash) i++;
    }
    _fail(_json.length);
  }

  /// The start of the value after the key that ends with the quote at [i].
  int _startOfValue(int i) {
    i = _skipSpace(i + 1);
    if (!_json.startsWith(':', i)) _fail(i);
    return _skipSpace(i + 1);
  }

  int _endOfValue(int i) {
    if (_json.startsWith('"', i)) return _endOfString(i + 1) + 1;
    if (_json.startsWith('null', i)) return i + 4;
    if (!_json.startsWith('{', i)) _fail(i);
    for (i++; i < _json.length; i++) {
      final unit = _json.codeUnitAt(i);
      if (unit == _quote) {
        i = _endOfString(i + 1);
      } else if (unit == 0x7D) {
        return i + 1; // }
      } else if (unit == 0x7B) {
        _fail(i); // {
      }
    }
    _fail(_json.length);
  }

  int _skipSpace(int i) {
    for (; i < _json.length; i++) {
      final unit = _json.codeUnitAt(i);
      if (unit != 0x20 && unit != 0x0A && unit != 0x0D && unit != 0x09) break;
    }
    if (i >= _json.length) _fail(_json.length);
    return i;
  }

  Never _fail(int i) =>
      throw FormatException('Not a pronunciation dictionary', _json, i);
}
