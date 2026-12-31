import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/design/word_break.dart';

/// [text] as it breaks: `|` where a line may break, `_` where two words are
/// kept together.
String _breaks(String text, {int room = 9}) => keepLastWords(
  text,
  room: room,
).replaceAll('\u2060', '').replaceAll(' ', '|').replaceAll('\u00a0', '_');

void main() {
  test('a last word of one or two characters stays with the one before it, on '
      'every line', () {
    expect(_breaks('광합성이 일어나는 곳'), '광합성이|일어나는_곳');
    expect(_breaks('광합성에 필요한 것?'), '광합성에|필요한_것?');
    expect(_breaks('피할 수 없는\n견딜 수 있는 것'), '피할|수_없는\n견딜|수|있는_것');
  });

  test('a longer last word, and one alone, stand as they are', () {
    expect(_breaks('빛이 필요한 까닭은'), '빛이|필요한|까닭은');
    expect(_breaks('곳'), '곳');
    expect(_breaks(''), '');
  });

  test('two words with no room for both on a line stay apart', () {
    expect(_breaks('산화적인산화가 일어나는곳은 막', room: 8), '산화적인산화가|일어나는곳은_막');
    expect(_breaks('산화적인산화가 일어나는곳은 막', room: 7), '산화적인산화가|일어나는곳은|막');
  });
}
