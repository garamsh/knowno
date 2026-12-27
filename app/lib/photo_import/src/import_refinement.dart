import 'package:flutter/foundation.dart' show listEquals;

import '../../deck/deck.dart';
import '../../refinement/refinement.dart';
import 'extraction_client.dart';
import 'import_list.dart';

/// A card of an import list as it was sent to be refined: the [index]th card
/// [row] made then, of [cells].
typedef SentCard = ({ImportRow row, int index, List<Cell> cells});

/// What one refinement did to an import list, over every request it took, and
/// the way back.
///
/// The list is the user's meanwhile: a card changed since it was sent, by an
/// edit, a section's form or an undo, keeps what the user made of it, and what
/// came back for it is left aside and counted in [overtaken].
final class ImportRefinement {
  ImportRefinement(this._list, this.ask);

  final ImportList _list;

  final RefineAsk ask;

  /// The rows whose card reads differently.
  final changed = <ImportRow>{};

  /// The rows of cards there were none of, a split one's further cards among
  /// them.
  final added = <ImportRow>{};

  /// The rows left out as the user asked; they stay in the list.
  final leftOut = <ImportRow>{};

  /// How many cards were to change and could not be.
  int notDone = 0;

  /// How many cards the user changed before their answer came.
  int overtaken = 0;

  /// Whether the list was changed, so there is something to [undo].
  bool get didChange =>
      changed.isNotEmpty || added.isNotEmpty || leftOut.isNotEmpty;

  /// The rows of each section touched, as they were before.
  final _before = <ImportSection, List<ImportRow>>{};

  /// What stands in place of each row replaced.
  final _after = <ImportRow, List<ImportRow>>{};

  /// Whether each row left out, or put in another's place, was included when
  /// that was done.
  final _included = <ImportRow, bool?>{};

  /// The cards [rows] make now, each to be sent.
  static List<SentCard> cardsOf(ImportList list, Iterable<ImportRow> rows) => [
    for (final row in rows)
      for (final (index, cells) in row.cards(list.sectionOf(row).form).indexed)
        (row: row, index: index, cells: cells),
  ];

  /// Puts [answer], which names the cards of [sent] by their place, into the
  /// list. A card added after none goes to the end of the photo counted
  /// [photo]'s rows, or of the list.
  void apply(Refinement answer, List<SentCard> sent, {int? photo}) {
    notDone += answer.notDone.length;
    final places = <ImportRow, List<int>>{};
    for (final (place, card) in sent.indexed) {
      (places[card.row] ??= []).add(place);
    }
    for (final MapEntry(key: row, value: its) in places.entries) {
      _applyTo(row, its, answer, sent);
    }
    final last = [
      for (final card in answer.added)
        if (card.from == null) card.cells,
    ];
    if (last.isNotEmpty) _append(last, photo);
  }

  /// Puts what [answer] holds for [row], sent as the cards at [places], in its
  /// place.
  void _applyTo(
    ImportRow row,
    List<int> places,
    Refinement answer,
    List<SentCard> sent,
  ) {
    final touched = places.where(
      (place) =>
          answer.changed.containsKey(place) ||
          answer.removed.contains(place) ||
          answer.added.any((card) => card.from == place),
    );
    if (touched.isEmpty) return;
    final section = _list.sections
        .where((section) => section.rows.contains(row))
        .firstOrNull;
    final now = section == null ? null : row.cards(section.form);
    if (section == null ||
        now == null ||
        now.length != places.length ||
        places.any(
          (place) => !listEquals(now[sent[place].index], sent[place].cells),
        )) {
      overtaken += touched.length;
      return;
    }
    final rows = <ImportRow>[];
    for (final place in places) {
      final cells = answer.changed[place];
      // A row whose one card reads as it did stays the row it is, its fields
      // still the user's to edit.
      final one = cells == null && places.length == 1
          ? row
          : _settled(cells ?? sent[place].cells, row);
      rows.add(one);
      if (cells != null) changed.add(one);
      if (answer.removed.contains(place)) {
        _included[one] = one.included;
        one.included = false;
        leftOut.add(one);
      }
      for (final card in answer.added) {
        if (card.from != place) continue;
        final further = _settled(card.cells, row);
        rows.add(further);
        added.add(further);
      }
    }
    if (rows case [final one] when identical(one, row)) return;
    _keep(section);
    final at = section.rows.indexOf(row);
    section.rows.replaceRange(at, at + 1, rows);
    _after[row] = rows;
  }

  /// A row of the one card [cells] in place of [row], included as it is.
  ImportRow _settled(List<Cell> cells, ImportRow row) {
    final made = ImportRow.settled(
      cells,
      kind: row.kind,
      type: row.type,
      topic: row.topic,
      included: row.included,
    )..alsoOn.addAll(row.alsoOn);
    _included[made] = made.included;
    return made;
  }

  /// Adds a row for each of [cards] to the end of the photo counted [photo]'s
  /// rows, an identify section's aside, whose cards wait to be chosen.
  void _append(List<List<Cell>> cards, int? photo) {
    final sections = photo == null
        ? _list.sections
        : _list.sectionsOf(photo).toList();
    final section =
        sections.where((section) => !section.identify).lastOrNull ??
        sections.lastOrNull ??
        _list.sections.last;
    _keep(section);
    for (final cells in cards) {
      final row = ImportRow.settled(
        cells,
        kind: section.kind,
        type: CardType.concept,
        topic: section.topic,
      );
      section.rows.add(row);
      added.add(row);
    }
  }

  void _keep(ImportSection section) =>
      _before.putIfAbsent(section, () => [...section.rows]);

  /// Takes the refinement back: every row it touched reads as before. Rows it
  /// did not touch keep what the user did since, and a row the user included or
  /// left out since stays so, where one choice stands for all it became.
  void undo() {
    for (final row in leftOut) {
      if (row.included == false) row.included = _included[row];
    }
    for (final MapEntry(key: row, value: rows) in _after.entries) {
      final chosen = {for (final now in rows) now.included};
      if (chosen.length == 1 &&
          rows.any(
            (now) =>
                _included.containsKey(now) && now.included != _included[now],
          )) {
        row.included = chosen.single;
      }
    }
    for (final MapEntry(key: section, value: rows) in _before.entries) {
      section.rows
        ..clear()
        ..addAll(rows);
    }
  }
}
