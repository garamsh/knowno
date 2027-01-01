import 'package:flutter/widgets.dart';

/// Before a space of a sentence, where its line breaks first when it does not
/// fit: a zero-width space.
const clauseBreak = '\u200b';

/// [text] with a word joiner between the characters of each word, so a line
/// breaks only at a space: Flutter otherwise breaks Korean between any two
/// syllables, which can leave one alone on a line.
String keepWords(String text) =>
    text.split(' ').map((word) => word.characters.join('⁠')).join(' ');

/// [text] with the last word of each line kept to the one before it where it is
/// of one or two characters, so none is left alone on a line: "일어나는 곳"
/// breaks before both. Two words longer than [room] characters together stay
/// apart, since they would then break inside a word. Drawn as [keepWords] draws
/// it.
String keepLastWords(String text, {required int room}) => text
    .split('\n')
    .map((line) {
      final words = line.split(' ');
      if (words.length < 2) return keepWords(line);
      final [...rest, before, last] = words;
      final length = last.characters.length;
      if (length == 0 ||
          length > 2 ||
          before.isEmpty ||
          before.characters.length + 1 + length > room) {
        return keepWords(line);
      }
      return [
        ...rest.map(keepWords),
        keepWords('$before\u00a0$last'),
      ].join(' ');
    })
    .join('\n');

/// [text] centred. A line of it that holds [clauseBreak] and does not fit
/// breaks there first, each side wrapping on its own only if it still does not.
class ClauseLine extends StatelessWidget {
  const ClauseLine(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    Widget said(String words, {String? label}) => Text(
      keepWords(words),
      semanticsLabel: label,
      textAlign: TextAlign.center,
      style: style,
    );
    if (!text.contains(clauseBreak)) return said(text, label: text);
    return Semantics(
      label: text.replaceAll(clauseBreak, ''),
      excludeSemantics: true,
      child: Column(
        children: [
          for (final line in text.split('\n'))
            Wrap(
              alignment: WrapAlignment.center,
              // The space stays with the clause before it, to part the two.
              children: line
                  .replaceAll('$clauseBreak ', '\u00a0\n')
                  .split('\n')
                  .map(said)
                  .toList(),
            ),
        ],
      ),
    );
  }
}
