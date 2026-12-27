import 'dart:convert';

import '../../deck/deck.dart';
import 'extraction_client.dart';
import 'import_list.dart';

/// [list] as JSON, which [decodeImportList] reads back, for a job's state kept
/// on the device: its sections, their forms and every row as the user left it.
/// A row names the candidates it was made of by their place among [cardsOf] its
/// photo, which the job keeps beside it. A 칸 with no id takes one from [newId].
Map<String, Object?> encodeImportList(
  ImportList list, {
  required List<CandidateCard> Function(int photo) cardsOf,
  required String Function() newId,
}) {
  final places = [
    for (var photo = 0; photo < list.photoCount; photo++)
      Map<CandidateCard, int>.identity()
        ..addAll({for (final (at, card) in cardsOf(photo).indexed) card: at}),
  ];
  return {
    'photos': list.photoCount,
    'sections': [
      for (final section in list.sections)
        {
          'topic': section.topic,
          'kind': section.kind.name,
          'identify': section.identify,
          'photo': section.photo,
          'form': section.form.toJson(),
          'rows': [
            for (final row in section.rows)
              {
                'type': row.type.name,
                if (row.sources.isNotEmpty) ...{
                  'cards': [
                    for (final card in row.sources) places[section.photo][card],
                  ],
                  'front': row.front,
                  'answer': row.answer,
                  'senses': [
                    for (final sense in row.senses)
                      {
                        'sense': encodeContent([
                          SensesContent([
                            CardSense(
                              labels: sense.labels,
                              meaning: sense.meaning,
                              examples: sense.examples,
                            ),
                          ]),
                        ]),
                        'kept': sense.kept,
                      },
                  ],
                },
                'included': ?row.included,
                if (row.alsoOn.isNotEmpty) 'alsoOn': [...row.alsoOn],
                if (row.cells case final cells?)
                  'cells': jsonDecode(encodeCells(cells, newId: newId)),
              },
          ],
        },
    ],
  };
}

/// The list [json] holds, as [encodeImportList] wrote it, against
/// [existingKeys]; null for anything else, since the state on the device may
/// come from another build.
ImportList? decodeImportList(
  Object? json, {
  required List<List<CandidateCard>> cards,
  required Set<CardKey> existingKeys,
}) {
  try {
    if (json
        case {
          'photos': final int photos,
          'sections': final List<Object?> sections,
        }
        when photos == cards.length) {
      return ImportList.kept(
        [for (final section in sections) _section(section, cards)],
        photos,
        existingKeys,
      );
    }
  } on FormatException {
    // Read as none, as anything else is.
  }
  return null;
}

/// Throws [FormatException] for what is no section of photos of [cards].
ImportSection _section(Object? json, List<List<CandidateCard>> cards) {
  if (json
      case {
        'topic': final String topic,
        'kind': final String kind,
        'identify': final bool identify,
        'photo': final int photo,
        'form': final Object? form,
        'rows': final List<Object?> rows,
      }
      when photo >= 0 && photo < cards.length) {
    final section = ImportSection(
      topic: topic,
      kind: _named(CardKind.values, kind),
      identify: identify,
      photo: photo,
    );
    final read = SectionForm.fromJson(form);
    if (read == null) throw FormatException('not a section form', form);
    section.form = read;
    for (final row in rows) {
      section.rows.add(
        _row(row, section, cards[photo])
          ..alsoOn.addAll(switch (row) {
            {'alsoOn': final List<Object?> others} => others.whereType<int>(),
            _ => const [],
          }),
      );
    }
    return section;
  }
  throw FormatException('not a section', json);
}

ImportRow _row(Object? json, ImportSection section, List<CandidateCard> cards) {
  if (json case {'type': final String type}) {
    final cells = switch (json['cells']) {
      null => null,
      final cells => decodeCells(jsonEncode(cells)),
    };
    final included = switch (json['included']) {
      final bool included => included,
      _ => null,
    };
    if (json
        case {
          'cards': final List<Object?> sources,
          'front': final String front,
          'answer': final String answer,
          'senses': final List<Object?> senses,
        }
        when sources.isNotEmpty) {
      final row =
          ImportRow([
              for (final at in sources)
                if (at is int && at >= 0 && at < cards.length)
                  cards[at]
                else
                  throw FormatException('not a card of the photo', at),
            ])
            ..front = front
            ..answer = answer
            ..included = included
            ..cells = cells;
      row.senses
        ..clear()
        ..addAll([for (final sense in senses) _sense(sense)]);
      return row;
    }
    if (cells != null) {
      return ImportRow.settled(
        cells,
        kind: section.kind,
        type: _named(CardType.values, type),
        topic: section.topic,
        included: included,
      );
    }
  }
  throw FormatException('not a row', json);
}

RowSense _sense(Object? json) {
  if (json case {'sense': final String encoded, 'kept': final bool kept}) {
    if (decodeContent(encoded) case [SensesContent(senses: [final sense])]) {
      return RowSense(sense.labels, sense.meaning, sense.examples)..kept = kept;
    }
  }
  throw FormatException('not a sense', json);
}

T _named<T extends Enum>(List<T> values, String name) =>
    values.asNameMap()[name] ?? (throw FormatException('not one', name));
