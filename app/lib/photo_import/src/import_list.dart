import 'dart:convert';
import 'dart:math' show min;

import 'package:flutter/foundation.dart' show listEquals;

import '../../deck/deck.dart';
import 'extraction_client.dart';

/// Which cards a vocabulary row makes: word to meaning, meaning to word, or
/// both.
enum Direction { forward, backward, both }

/// How the cards of one section read. A vocabulary section's form decides
/// the direction and what its meanings show; a note section's whether front
/// and back are swapped. The user picks it from the section's menu, and the
/// device remembers it per deck and topic.
sealed class SectionForm {
  const SectionForm();

  /// The form [json] stores, or null when it is not one.
  static SectionForm? fromJson(Object? json) => switch (json) {
    {
      'direction': final String direction,
      'firstSenseOnly': final bool firstSenseOnly,
      'showPos': final bool showPos,
      'showPronunciation': final bool showPronunciation,
      'showExtras': final bool showExtras,
    } =>
      switch (Direction.values.where((d) => d.name == direction).firstOrNull) {
        final direction? => VocabularyForm(
          direction: direction,
          firstSenseOnly: firstSenseOnly,
          showPos: showPos,
          showPronunciation: showPronunciation,
          showExtras: showExtras,
        ),
        null => null,
      },
    {'swapped': final bool swapped} => NoteForm(swapped: swapped),
    _ => null,
  };

  Map<String, Object> toJson();
}

/// How a vocabulary section's cards read: by default word to meaning, every
/// sense with its part of speech, and no pronunciation or extras.
final class VocabularyForm extends SectionForm {
  const VocabularyForm({
    this.direction = Direction.forward,
    this.firstSenseOnly = false,
    this.showPos = true,
    this.showPronunciation = false,
    this.showExtras = false,
  });

  final Direction direction;
  final bool firstSenseOnly;
  final bool showPos;
  final bool showPronunciation;
  final bool showExtras;

  VocabularyForm copyWith({
    Direction? direction,
    bool? firstSenseOnly,
    bool? showPos,
    bool? showPronunciation,
    bool? showExtras,
  }) => VocabularyForm(
    direction: direction ?? this.direction,
    firstSenseOnly: firstSenseOnly ?? this.firstSenseOnly,
    showPos: showPos ?? this.showPos,
    showPronunciation: showPronunciation ?? this.showPronunciation,
    showExtras: showExtras ?? this.showExtras,
  );

  @override
  Map<String, Object> toJson() => {
    'direction': direction.name,
    'firstSenseOnly': firstSenseOnly,
    'showPos': showPos,
    'showPronunciation': showPronunciation,
    'showExtras': showExtras,
  };
}

/// How a note section's cards read: front and back as the page gave them, or
/// swapped.
final class NoteForm extends SectionForm {
  const NoteForm({this.swapped = false});

  final bool swapped;

  @override
  Map<String, Object> toJson() => {'swapped': swapped};
}

/// One sense of a row, which the user keeps or drops, edits and reorders.
final class RowSense {
  RowSense(this.labels, this.meaning, this.examples);

  final List<SenseLabel> labels;
  String meaning;
  final List<String> examples;
  bool kept = true;

  /// The labels as a card shows them, `[명] [사물]`; null without one.
  String? get labelText => labels.isEmpty
      ? null
      : [for (final label in labels) '[${label.shown}]'].join(' ');
}

/// The two sides a row draws in the list, the projection of its first card.
typedef CardSides = ({List<Content> front, List<Content> back});

/// One row the user includes or leaves out, and edits: the candidates of one
/// card key on one photo, combined, or a card that stands as its [cells] say.
final class ImportRow {
  ImportRow(this.sources)
    : kind = sources.first.kind,
      type = sources.first.type,
      topic = sources.first.topic,
      front = sources.first.front,
      senses = [
        for (final sense in {for (final card in sources) ...card.senses})
          RowSense(sense.labels, sense.meaning, sense.examples),
      ],
      answer = _mergedAnswer(sources);

  /// A row of the one card [cells], which no candidate is read into.
  ImportRow.settled(
    List<Cell> this.cells, {
    required this.kind,
    required this.type,
    required this.topic,
    this.included,
  }) : sources = const [],
       front = plainText(sidesOf(cells).front),
       senses = [],
       answer = plainText(sidesOf(cells).back);

  /// Every candidate with this row's key, in the order the photo gave them;
  /// none for a row made as its [cells].
  final List<CandidateCard> sources;

  final CardKind kind;
  final CardType type;
  final String topic;

  /// The 칸 of the one card the row makes, whatever its section's form, once
  /// the row was edited or refined as a card; null while the row makes its
  /// cards from its fields in that form.
  List<Cell>? cells;

  String front;

  /// A vocabulary row's senses in their order, each kept or dropped.
  final List<RowSense> senses;

  /// A note row's answer: the first candidate's, with each later one's joined
  /// by the merge-back rule.
  String answer;

  /// The other photos the same card was found on, counted from 0: it stands in
  /// the list once, and is theirs as much as its section's.
  final alsoOn = <int>{};

  /// Whether the user included the row (true) or left it out (false); null
  /// until they do either, when [ImportList.isIncluded] decides.
  bool? included;

  String? get pronunciation => sources.firstOrNull?.pronunciation;
  List<Extra> get extras => sources.firstOrNull?.extras ?? const [];

  /// Whether the row has anything to save: a note or a card of [cells] always,
  /// a vocabulary row while it keeps a sense.
  bool get savable =>
      cells != null ||
      kind == CardKind.note ||
      senses.any((sense) => sense.kept);

  /// Whether [other], a card of another photo, is this one: the same front and
  /// the same answer as the photo gave them, whatever the user made of them
  /// since. A front with another answer is another card.
  bool isSameCard(ImportRow other) =>
      _printed == other._printed && kind == other.kind;

  /// The front and the answer the row was made with, compared as cards are.
  late final (CardKey, CardKey, CardKey) _printed = (
    CardKey.fromFront(sources.firstOrNull?.front ?? front),
    CardKey.fromFront(sources.isEmpty ? answer : _mergedAnswer(sources)),
    CardKey.fromFront(plainText(sources.firstOrNull?.wholeFront ?? const [])),
  );

  static String _mergedAnswer(List<CandidateCard> sources) {
    var blocks = <Content>[TextContent(sources.first.answer)];
    for (final card in sources.skip(1)) {
      blocks = mergeBack(blocks, card.answer) ?? blocks;
    }
    return plainText(blocks);
  }

  /// The 칸 of a vocabulary row in [form], [ask] naming the side shown first:
  /// a 단어 of the kept senses, or the first alone, each without its
  /// part-of-speech labels when the form hides them, its other labels kept;
  /// then a 글 of a back alone of what the form shows of the pronunciation and
  /// the extras (ADR 0075, ADR 0137). With no sense kept nothing is saved, and
  /// a 글 of the word stands for the 단어 in the list.
  List<Cell> _word(VocabularyForm form, WordAsk ask) {
    final kept = senses.where((sense) => sense.kept);
    final shown = form.firstSenseOnly ? kept.take(1) : kept;
    final added = [
      if (form.showPronunciation) ?pronunciation,
      if (form.showExtras)
        for (final extra in extras) '${extra.label} ${extra.text}',
    ];
    return [
      if (shown.isEmpty)
        ask == WordAsk.term
            ? TextCell.literal(front: front)
            : TextCell.literal(back: front)
      else
        WordCell(
          term: front,
          senses: [
            for (final sense in shown)
              CardSense(
                labels: [
                  for (final label in sense.labels)
                    if (form.showPos || label is! PartOfSpeechLabel) label,
                ],
                meaning: sense.meaning,
                examples: sense.examples,
              ),
          ],
          ask: ask,
        ),
      if (added.isNotEmpty) TextCell.literal(back: added.join('\n')),
    ];
  }

  /// A table or cloze row's front blocks, drawn whole; null for any other
  /// row (ADR 0068).
  List<Content>? get wholeFront => switch (cells) {
    final cells? => isDrawnWhole(cells) ? sidesOf(cells).front : null,
    null => sources.first.wholeFront,
  };

  /// The 칸 of a [wholeFront]; null without one, or for one holding a block
  /// this build does not know.
  List<Cell>? get _wholeCells => switch (wholeFront) {
    final blocks? => cellsFromSides(blocks, const []),
    null => null,
  };

  /// The keys of [cards] in [form], one for each. They are made again only once
  /// the row or the form is not as it was, since a list counts all of its rows
  /// at every change.
  List<CardKey> keys(SectionForm form) {
    final as = <Object?>[
      form,
      cells,
      front,
      answer,
      for (final sense in senses) ...[sense, sense.meaning, sense.kept],
    ];
    if (_keyed case (as: final before, :final keys)
        when listEquals(before, as)) {
      return keys;
    }
    final keys = [for (final cells in cards(form)) frameKey(cells)];
    _keyed = (as: as, keys: keys);
    return keys;
  }

  ({List<Object?> as, List<CardKey> keys})? _keyed;

  /// The cards the row saves in [form], each a list of 칸. A row of [cells]
  /// saves them, and a table or cloze row one, its [wholeFront] alone, in any
  /// form.
  List<List<Cell>> cards(SectionForm form) =>
      switch ((cells ?? _wholeCells, form)) {
        (final cells?, _) => [cells],
        (_, final VocabularyForm form) when kind == CardKind.vocabulary => [
          if (form.direction != Direction.backward) _word(form, WordAsk.term),
          if (form.direction != Direction.forward) _word(form, WordAsk.meaning),
        ],
        (_, NoteForm(swapped: true)) => [
          [TextCell(front: answer, back: front)],
        ],
        _ => [
          [TextCell(front: front, back: answer)],
        ],
      };
}

/// The rows of one topic of one photo, of one kind, identify cards apart,
/// with the form their cards take.
final class ImportSection {
  ImportSection({
    required this.topic,
    required this.kind,
    required this.identify,
    this.photo = 0,
  }) : form = kind == CardKind.vocabulary && !identify
           ? const VocabularyForm()
           : const NoteForm();

  /// The topic's name.
  final String topic;

  final CardKind kind;

  /// Whether the section holds the topic's identify cards.
  final bool identify;

  /// The photo the rows come from, counted from 0 in the order picked; one
  /// more once a photo before it is added.
  int photo;

  final rows = <ImportRow>[];

  SectionForm form;

  /// The key the device remembers the section's form under, within a deck.
  String get formKey => '${identify ? 'identify:' : ''}${kind.name}:$topic';
}

/// The rows of one or more photos, by photo and then in sections by topic,
/// against the keys the deck they go into already holds.
final class ImportList {
  /// The rows of one photo's [cards]; [addPhoto] adds each later photo.
  ImportList(List<CandidateCard> cards, this.existingKeys) {
    addPhoto(cards);
  }

  /// The list of [sections], from [photoCount] photos, as one was kept.
  ImportList.kept(
    List<ImportSection> sections,
    this.photoCount,
    this.existingKeys,
  ) {
    this.sections.addAll(sections);
  }

  /// The sections, photo by photo, each photo's in the order each first
  /// appears, identify cards after the page's own.
  final sections = <ImportSection>[];

  /// How many photos the rows come from.
  int photoCount = 0;

  /// Adds the rows of another photo's [cards] in sections of their own, as the
  /// photo counted [at] from 0, or the last; returns those sections. A card
  /// another photo already gave is not added again: its row is also this
  /// photo's.
  List<ImportSection> addPhoto(List<CandidateCard> cards, {int? at}) {
    final photo = at ?? photoCount;
    photoCount++;
    for (final section in sections) {
      if (section.photo >= photo) section.photo++;
      for (final row in section.rows) {
        final others = [
          for (final other in row.alsoOn) other >= photo ? other + 1 : other,
        ];
        row.alsoOn
          ..clear()
          ..addAll(others);
      }
    }
    return _insert(photo, cards);
  }

  /// Adds the rows of [cards] in sections of the photo counted [photo], which
  /// has none, before those of the next.
  List<ImportSection> _insert(int photo, List<CandidateCard> cards) {
    final added = <ImportSection>[];
    final groups = <CardKey, List<CandidateCard>>{};
    for (final card in cards) {
      (groups[CardKey.fromFront(card.front)] ??= []).add(card);
    }
    for (final group in groups.values) {
      final row = ImportRow(group);
      final same = rows.where(row.isSameCard).firstOrNull;
      if (same != null) {
        same.alsoOn.add(photo);
        continue;
      }
      final identify = row.type == CardType.identify;
      var section = added
          .where(
            (section) =>
                section.topic == row.topic &&
                section.kind == row.kind &&
                section.identify == identify,
          )
          .firstOrNull;
      if (section == null) {
        section = ImportSection(
          topic: row.topic,
          kind: row.kind,
          identify: identify,
          photo: photo,
        );
        added.add(section);
      }
      section.rows.add(row);
    }
    final next = sections.indexWhere((section) => section.photo > photo);
    sections.insertAll(next < 0 ? sections.length : next, added);
    return added;
  }

  /// Puts the rows of [cards] in the place of every row of the photo counted
  /// [photo], whatever the user or a refinement made of them, and returns the
  /// way back. The other photos' cards stay: one that was also theirs and stood
  /// under this photo goes to the first of them, as the user left it.
  /// [cardsOf] are the cards another photo gave.
  ReplacedPhoto replacePhoto(
    int photo,
    List<CandidateCard> cards, {
    required List<CandidateCard> Function(int photo) cardsOf,
  }) {
    final before = ReplacedPhoto._(this);
    final leaving = sectionsOf(photo).toList();
    sections.removeWhere(leaving.contains);
    for (final row in rows) {
      row.alsoOn.remove(photo);
    }
    for (final section in leaving) {
      for (final row in section.rows) {
        final others = {...row.alsoOn}..remove(photo);
        if (others.isEmpty) continue;
        final to = others.reduce(min);
        final moved = _givenBy(cardsOf(to), row);
        if (moved == null) continue;
        moved.alsoOn
          ..clear()
          ..addAll(others.where((other) => other != to));
        _sectionLike(section, to).rows.add(moved);
      }
    }
    _insert(photo, cards);
    return before;
  }

  /// [row] as made of [cards], which hold the same card, with what the user
  /// made of it; [row] itself where it is made of no card, and null where
  /// [cards] do not hold it.
  static ImportRow? _givenBy(List<CandidateCard> cards, ImportRow row) {
    if (row.sources.isEmpty) return row;
    final key = CardKey.fromFront(row.sources.first.front);
    final group = [
      for (final card in cards)
        if (CardKey.fromFront(card.front) == key) card,
    ];
    if (group.isEmpty) return null;
    final made = ImportRow(group)
      ..front = row.front
      ..answer = row.answer
      ..cells = row.cells
      ..included = row.included;
    made.senses
      ..clear()
      ..addAll(row.senses);
    return made;
  }

  /// The section of the photo counted [photo] for the rows of [section], made
  /// at the end of the photo's where it has none.
  ImportSection _sectionLike(ImportSection section, int photo) {
    final its = sectionsOf(photo);
    final same = its
        .where((other) => other.formKey == section.formKey)
        .firstOrNull;
    if (same != null) return same;
    final made = ImportSection(
      topic: section.topic,
      kind: section.kind,
      identify: section.identify,
      photo: photo,
    )..form = section.form;
    final next = sections.indexWhere((section) => section.photo > photo);
    sections.insert(next < 0 ? sections.length : next, made);
    return made;
  }

  /// How many cards of the photo counted [photo] stand under another photo.
  int sharedOf(int photo) =>
      rows.where((row) => row.alsoOn.contains(photo)).length;

  /// The sections of the photo counted [photo] from 0.
  Iterable<ImportSection> sectionsOf(int photo) =>
      sections.where((section) => section.photo == photo);

  /// The keys the deck the rows go into holds; replaced when the user
  /// chooses another deck.
  Set<CardKey> existingKeys;

  Iterable<ImportRow> get rows => sections.expand((section) => section.rows);

  ImportSection sectionOf(ImportRow row) =>
      sections.firstWhere((section) => section.rows.contains(row));

  /// Whether the deck already holds [row]'s first card in its form, the
  /// word to its meaning unless the form turns it. A further card, such as
  /// "양쪽 다"'s reversed one, whose key the deck holds merges back when
  /// saved, as any duplicate does, and leaves the row included. [section] is
  /// [row]'s, where it is known.
  bool isDuplicate(ImportRow row, [ImportSection? section]) =>
      existingKeys.contains(row.keys((section ?? sectionOf(row)).form).first);

  /// Whether [row] is saved: as the user set it, else unless it is an
  /// identify card or the deck holds it. A row with nothing to save is not.
  /// [section] is [row]'s, where it is known.
  bool isIncluded(ImportRow row, [ImportSection? section]) =>
      row.savable &&
      (row.included ??
          (row.type != CardType.identify && !isDuplicate(row, section)));

  /// The cards to import, each as its section's form shows it. Each merges
  /// back into a card with its key, the deck's or one written before it.
  List<IncomingCard> toImport() => [
    for (final section in sections)
      for (final row in section.rows)
        if (isIncluded(row, section))
          for (final cells in row.cards(section.form))
            IncomingCard.framed(cells, onDuplicate: DuplicateChoice.mergeBack),
  ];

  /// How many cards saving writes or merges into: one per card key among
  /// [toImport], since cards of one key merge into one.
  int get cardCount => {
    for (final section in sections)
      for (final row in section.rows)
        if (isIncluded(row, section)) ...row.keys(section.form),
  }.length;

  /// Includes every row of [section], or leaves every one out when any is
  /// included.
  void toggleSection(ImportSection section) {
    final include = !section.rows.any((row) => isIncluded(row, section));
    for (final row in section.rows) {
      row.included = include;
    }
  }
}

/// An [ImportList] as it was before [ImportList.replacePhoto], for [undo] while
/// no photo was added to it since.
final class ReplacedPhoto {
  ReplacedPhoto._(this._list)
    : _sections = [
        for (final section in _list.sections)
          (
            section: section,
            rows: [
              for (final row in section.rows)
                (row: row, alsoOn: {...row.alsoOn}),
            ],
          ),
      ];

  final ImportList _list;

  final List<
    ({ImportSection section, List<({ImportRow row, Set<int> alsoOn})> rows})
  >
  _sections;

  /// Puts back the sections and the rows there were. What the user did since to
  /// a card that was there before stays.
  void undo() {
    _list.sections
      ..clear()
      ..addAll([for (final (:section, rows: _) in _sections) section]);
    for (final (:section, :rows) in _sections) {
      section.rows
        ..clear()
        ..addAll([for (final (:row, alsoOn: _) in rows) row]);
      for (final (:row, :alsoOn) in rows) {
        row.alsoOn
          ..clear()
          ..addAll(alsoOn);
      }
    }
  }
}

/// The section forms the device remembers, per deck and section, in one
/// stored JSON value.
final class SectionForms {
  SectionForms(this._stored);

  /// Every form the device holds: deck id → section key → form.
  final Map<String, Map<String, Object?>> _stored;

  /// The forms [json] stores; none when it is absent or not a map of maps.
  factory SectionForms.parse(String? json) {
    final Object? decoded;
    try {
      decoded = json == null ? null : jsonDecode(json);
    } on FormatException {
      return SectionForms({});
    }
    return SectionForms({
      if (decoded case final Map<String, Object?> decks)
        for (final MapEntry(:key, :value) in decks.entries)
          if (value case final Map<String, Object?> sections) key: sections,
    });
  }

  /// Applies the forms remembered for [deck] to [sections], [list]'s every
  /// section unless given, where they are of the same kind; a section with
  /// none keeps its own.
  void applyTo(
    ImportList list,
    DeckId deck, {
    Iterable<ImportSection>? sections,
  }) {
    final remembered = _stored[deck.value] ?? const {};
    for (final section in sections ?? list.sections) {
      final form = SectionForm.fromJson(remembered[section.formKey]);
      if (form != null && form.runtimeType == section.form.runtimeType) {
        section.form = form;
      }
    }
  }

  /// Remembers [list]'s section forms for [deck], and returns the JSON to
  /// store.
  String remember(ImportList list, DeckId deck) {
    _stored[deck.value] = {
      ...?_stored[deck.value],
      for (final section in list.sections)
        section.formKey: section.form.toJson(),
    };
    return jsonEncode(_stored);
  }
}
