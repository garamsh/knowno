import 'package:unorm_dart/unorm_dart.dart' as unorm;

import 'model.dart';

part 'cover_words.dart';

/// What the owner chose and what a card's text chose, each before its cover's
/// key in the deck's stored icon (ADR 0325).
const _chosen = 'cover:';
const _auto = 'auto:';

/// What a deck stores as its icon once its owner chose [cover].
String chosenCoverKey(Cover cover) => '$_chosen${cover.key}';

/// What a deck stores as its icon once its cards chose [cover]
/// ([coverOfCards]).
String autoCoverKey(Cover cover) => '$_auto${cover.key}';

/// The words that choose a cover: [words] first, [weak] only where no cover's
/// [words] are in the name, and none inside one of [not]. A space at a word's
/// end stands for the end of a word of the name.
final class _Words {
  const _Words({
    this.words = const [],
    this.weak = const [],
    this.not = const [],
  });

  final List<String> words;
  final List<String> weak;
  final List<String> not;
}

/// The cover of the note [id] named [name]: the one its owner chose in
/// [icon], a tile's icon of before the covers included; else the one its name
/// says; its [subject], chosen when publishing; the one its cards chose in
/// [icon]; and else one of those of a note nothing is known of, the same for
/// the same [id]. A key this build does not know counts as none.
Cover coverOf({
  required DeckId id,
  required String name,
  String? icon,
  String? subject,
}) =>
    _keyed(icon, _chosen) ??
    _iconCovers[icon] ??
    coverOfName(name) ??
    _subjectCovers[subject] ??
    _keyed(icon, _auto) ??
    _unknownCover(id);

Cover? _keyed(String? icon, String prefix) {
  if (icon == null || !icon.startsWith(prefix)) return null;
  final key = icon.substring(prefix.length);
  for (final cover in Cover.values) {
    if (cover.key == key) return cover;
  }
  return null;
}

final _between = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// The cover whose longest word in [name] is the longest of all; null where
/// two covers' are, where there is none, and for a name that is no study
/// note's.
Cover? coverOfName(String name) {
  final text =
      ' ${unorm.nfc(name).toLowerCase().replaceAll(_between, ' ').trim()} ';
  if (_never.any(text.contains)) return null;
  for (final listed in [(_Words w) => w.words, (_Words w) => w.weak]) {
    var longest = 0;
    Cover? cover;
    for (final MapEntry(key: each, value: words) in _coverWords.entries) {
      final open = words.not.fold(
        text,
        (text, not) => text.replaceAll(not, '\n'),
      );
      var length = 0;
      for (final word in listed(words)) {
        final size = word.trim().length;
        if (size > length && open.contains(word)) length = size;
      }
      if (length > longest) {
        (longest, cover) = (length, each);
      } else if (length > 0 && length == longest) {
        cover = null;
      }
    }
    if (longest > 0) return cover;
  }
  return null;
}

/// The fewest cards that say what a note is of.
const _fewestCards = 4;

final _kana = RegExp('[\u3041-\u3096\u30a1-\u30fa]');
final _hangul = RegExp('[\uac00-\ud7a3]');
final _latinWord = RegExp('[a-z]{3}');
final _englishOnly = RegExp(r"^[A-Za-z\d\s.,!?'’()/~-]+$");
final _notEnglish = RegExp(
  '[\u00c0-\u024f]|^(?:el|la|los|las|un|una|le|les|une|der|das|il|lo|gli|os) ',
  caseSensitive: false,
);
final _formula = RegExp(
  r'[\u221a\u222b\u2211]|\\(?:frac|sqrt|int|sum)|[a-z\d)] ?[+*/^-] ?[a-z\d(].*=|=.*[a-z\d)] ?[+*/^-] ?[a-z\d(]',
);

/// The cover more than half of [cards], each side as plain text, say: Japanese
/// by the kana of a front, English by an English front over a Korean back, and
/// mathematics by a formula. Null for fewer than four, and where no more than
/// half agree.
Cover? coverOfCards(Iterable<({String front, String back})> cards) {
  var (total, japanese, english, formulas) = (0, 0, 0, 0);
  var foreign = false;
  for (final (:front, :back) in cards) {
    total++;
    if (_kana.hasMatch(front)) japanese++;
    if (_notEnglish.hasMatch(front)) foreign = true;
    if (_englishOnly.hasMatch(front) &&
        _latinWord.hasMatch(front) &&
        _hangul.hasMatch(back)) {
      english++;
    }
    if (_formula.hasMatch(front) || _formula.hasMatch(back)) formulas++;
  }
  if (total < _fewestCards) return null;
  if (japanese * 2 > total) return Cover.daruma;
  if (formulas * 2 > total) return Cover.abacus;
  if (english * 2 > total && !foreign) return Cover.teapot;
  return null;
}

/// The cover of [_unknownCovers] whose hash with [id] is the highest, so that
/// a cover added to them changes only the notes it takes.
Cover _unknownCover(DeckId id) {
  var cover = _unknownCovers.first;
  var highest = -1;
  for (final each in _unknownCovers) {
    final hash = _hash('${each.key} ${id.value}');
    if (hash > highest) (highest, cover) = (hash, each);
  }
  return cover;
}

/// 32-bit FNV-1a over [text], which is ASCII.
int _hash(String text) => text.codeUnits.fold(
  0x811c9dc5,
  (hash, unit) => ((hash ^ unit) * 0x01000193) & 0xffffffff,
);
