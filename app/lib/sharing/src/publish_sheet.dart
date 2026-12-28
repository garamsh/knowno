import 'dart:convert';

import 'package:flutter/material.dart' hide Card;

import '../../deck/deck.dart';
import '../../design/app_button.dart';
import '../../design/app_chip.dart';
import '../../design/app_icon.dart';
import '../../design/app_list_row.dart';
import '../../design/app_notice.dart';
import '../../design/app_sheet.dart';
import '../../design/app_text_field.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'failure.dart';
import 'failure_message.dart';
import 'model.dart';
import 'sharing_service.dart';

/// Publishes [deck]: asks for the user's display name the first time, the
/// deck's subject, an optional description, and the agreement not to publish inappropriate or
/// copyrighted content, which "공개" requires. Waits for the server's check
/// and says in a snack bar once published; a note held or refused says why in
/// the sheet, and a finding opens its card through [openCard].
Future<void> showPublishSheet(
  BuildContext context, {
  required SharingService sharing,
  required Deck deck,
  required void Function(CardId card) openCard,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final message = await showAppSheet<String>(
    context,
    builder: (_) =>
        _PublishSheet(sharing: sharing, deck: deck, openCard: openCard),
  );
  if (message != null) {
    messenger.showSnackBar(AppNotice(message));
  }
}

class _PublishSheet extends StatefulWidget {
  const _PublishSheet({
    required this.sharing,
    required this.deck,
    required this.openCard,
  });

  final SharingService sharing;
  final Deck deck;
  final void Function(CardId card) openCard;

  @override
  State<_PublishSheet> createState() => _PublishSheetState();
}

class _PublishSheetState extends State<_PublishSheet> {
  late var _held = _readHeld();

  /// The subject chosen, or the one the deck was published with before.
  DeckSubject? _subject;
  final _nameField = TextEditingController();
  late final _descriptionField = TextEditingController(
    text: widget.deck.description,
  );
  bool _agreed = false;
  bool _saving = false;
  bool _showErrors = false;
  String? _error;

  /// What the server answered when it did not publish the note.
  Screening? _screening;

  /// The deck's cards, read once a finding needs them.
  Future<List<Card>>? _cards;

  @override
  void dispose() {
    _nameField.dispose();
    _descriptionField.dispose();
    super.dispose();
  }

  Future<({DisplayName? name, ({DeckSubject? subject})? subject})>
  _readHeld() async {
    final held = await widget.sharing.heldToPublish(widget.deck.id);
    _subject = held.subject?.subject;
    return held;
  }

  String get _description => _descriptionField.text.trim();

  bool get _descriptionTooLong =>
      _description.runes.length > maxDescriptionLength;

  Future<void> _publish(
    AppLocalizations l10n, {
    required bool askName,
    required bool askSubject,
  }) async {
    final name = askName ? DisplayName.tryParse(_nameField.text) : null;
    if ((askName && name == null) ||
        (askSubject && _subject == null) ||
        _descriptionTooLong) {
      setState(() => _showErrors = true);
      return;
    }
    final navigator = Navigator.of(context);
    setState(() {
      _saving = true;
      _error = null;
      _screening = null;
    });
    String? done;
    Screening? screening;
    final message = await describing(l10n, () async {
      screening = await widget.sharing.makePublic(
        widget.deck.id,
        name: name,
        description: _description.isEmpty ? null : _description,
        subject: _subject,
      );
      if (screening?.state == DeckPublication.public) done = l10n.published;
      return '';
    });
    if (!mounted) return;
    if (done != null) {
      navigator.pop(done);
    } else {
      setState(() {
        _saving = false;
        _error = screening == null ? message : null;
        _screening = screening;
        if (screening?.findings.isNotEmpty ?? false) {
          _cards = widget.sharing.cardsOf(widget.deck.id);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = l10n.publishTitle(widget.deck.name);
    return FutureBuilder(
      future: _held,
      builder: (context, snapshot) => switch (snapshot) {
        AsyncSnapshot(
          connectionState: ConnectionState.done,
          :final error?,
          :final stackTrace,
        ) =>
          AppSheet(
            title: title,
            titleWritten: true,
            body: switch (error) {
              SharingFailure() => describeSharingFailure(l10n, error),
              _ => Error.throwWithStackTrace(
                error,
                stackTrace ?? StackTrace.current,
              ),
            },
            actions: [
              AppButton(
                label: l10n.retry,
                variant: AppButtonVariant.secondary,
                size: AppButtonSize.cta,
                onPressed: () => setState(() {
                  // Shown by the builder, which subscribes a frame later.
                  _held = _readHeld()..ignore();
                }),
              ),
            ],
          ),
        AsyncSnapshot(connectionState: ConnectionState.done, :final data?) =>
          switch (_screening?.state) {
            final state? when state != DeckPublication.refused => AppSheet(
              title: title,
              titleWritten: true,
              body: _why(l10n, state),
              actions: [
                AppButton(
                  label: l10n.close,
                  size: AppButtonSize.cta,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            _ => _form(
              l10n,
              title,
              askName: data.name == null,
              // A server of before migration 098000 keeps none.
              askSubject: data.subject != null,
            ),
          },
        _ => AppSheet(
          title: title,
          titleWritten: true,
          content: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.s32),
            child: Center(
              child: CircularProgressIndicator(semanticsLabel: l10n.loading),
            ),
          ),
        ),
      },
    );
  }

  Widget _form(
    AppLocalizations l10n,
    String title, {
    required bool askName,
    required bool askSubject,
  }) {
    final colors = AppColors.of(context);
    final error = _error;
    final nameInvalid =
        _showErrors && DisplayName.tryParse(_nameField.text) == null;
    return AppSheet(
      title: title,
      titleWritten: true,
      body: askName ? l10n.displayNameHelp : null,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.s16,
        children: [
          if (askName)
            AppTextField(
              label: l10n.displayName,
              controller: _nameField,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() {}),
              errorText: nameInvalid ? l10n.displayNameLength : null,
            ),
          if (askSubject) _subjects(l10n, colors),
          AppTextField(
            label: l10n.deckDescription,
            controller: _descriptionField,
            minLines: 2,
            maxLines: 5,
            maxLength: maxDescriptionLength,
            onChanged: (_) => setState(() {}),
            errorText: _descriptionTooLong
                ? l10n.deckDescriptionTooLong(maxDescriptionLength)
                : null,
          ),
          CheckboxListTile(
            value: _agreed,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: _saving
                ? null
                : (agreed) => setState(() => _agreed = agreed ?? false),
            title: Text(
              keepWords(l10n.publishAgreement),
              semanticsLabel: l10n.publishAgreement,
              style: AppType.body,
            ),
          ),
          if (_saving)
            Semantics(
              liveRegion: true,
              child: Text(
                l10n.publicationCheckingWhy,
                style: AppType.caption.copyWith(color: colors.muted),
              ),
            )
          else if (_screening?.state == DeckPublication.refused ||
              widget.deck.visibility is RefusedDeck)
            _refused(l10n, colors),
          if (error != null)
            Semantics(
              liveRegion: true,
              child: Text(
                error,
                style: AppType.caption.copyWith(color: colors.dontKnowText),
              ),
            ),
        ],
      ),
      actions: [
        AppButton(
          label: l10n.publishConfirm,
          size: AppButtonSize.cta,
          loading: _saving,
          onPressed: _agreed
              ? () => _publish(l10n, askName: askName, askSubject: askSubject)
              : null,
        ),
      ],
    );
  }

  /// The subjects, one of which the deck takes.
  Widget _subjects(AppLocalizations l10n, AppColors colors) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpace.s8,
    children: [
      Text(
        l10n.deckSubject,
        style: AppType.section.copyWith(color: colors.muted),
      ),
      Wrap(
        spacing: AppSpace.s8,
        // The chips' tap targets add the rest of the 8 between two lines.
        runSpacing: AppSpace.s4,
        children: [
          for (final subject in DeckSubject.values)
            AppChip.action(
              label: l10n.deckSubjectName(subject.name),
              selected: subject == _subject,
              tall: true,
              onPressed: _saving
                  ? null
                  : () => setState(() => _subject = subject),
            ),
        ],
      ),
      if (_showErrors && _subject == null)
        Semantics(
          liveRegion: true,
          child: Text(
            keepWords(l10n.deckSubjectMissing),
            semanticsLabel: l10n.deckSubjectMissing,
            style: AppType.caption.copyWith(color: colors.dontKnowText),
          ),
        ),
    ],
  );

  /// The one sentence of why a note is not public yet.
  String _why(AppLocalizations l10n, DeckPublication state) => switch (state) {
    DeckPublication.refused => l10n.publicationRefusedWhy,
    DeckPublication.held => l10n.publicationHeldWhy,
    DeckPublication.checking => l10n.publicationCheckingWhy,
    DeckPublication.private || DeckPublication.public => '',
  };

  /// Why the note was refused and, once the server has said, where.
  Widget _refused(AppLocalizations l10n, AppColors colors) {
    final cards = _cards;
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.s8,
        children: [
          Text(
            l10n.publicationRefusedWhy,
            style: AppType.caption.copyWith(color: colors.dontKnowText),
          ),
          if (cards != null)
            FutureBuilder(
              future: cards,
              builder: (context, snapshot) => AppGroup(
                children: [
                  for (final finding
                      in _screening?.findings ?? const <ScreeningFinding>[])
                    _findingRow(l10n, finding, snapshot.data ?? const []),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _findingRow(
    AppLocalizations l10n,
    ScreeningFinding finding,
    List<Card> cards,
  ) {
    final place = l10n.findingPlace(finding.place.name);
    final category = l10n.findingCategory(finding.category.key);
    final card = cards.where((card) => card.id == finding.card).firstOrNull;
    final passage = card == null ? null : _passage(card, finding);
    return AppListRow(
      title: card == null
          ? place
          : describeContent(l10n, card.front.isEmpty ? card.back : card.front),
      subtitle: passage == null
          ? l10n.findingLine(category, place)
          : l10n.findingLinePassage(category, passage, place),
      trailing: card == null
          ? null
          : AppIcon(AppGlyph.chevronRight, color: AppColors.of(context).muted),
      onTap: card == null
          ? null
          : () {
              Navigator.of(context).pop();
              widget.openCard(card.id);
            },
    );
  }
}

/// The text a finding points at: the string at its field, or, for a finding
/// without one, the block's only string; null where neither can be read.
String? _passage(Card card, ScreeningFinding finding) {
  final (block, start, end) = (finding.block, finding.start, finding.end);
  if (block == null || start == null || end == null) return null;
  final text = switch (finding.field) {
    final field? => _stringAt(card, finding.place, block, field),
    null => _onlyString(card, finding.place, block),
  };
  if (text == null || start < 0 || start >= end || end > text.length) {
    return null;
  }
  return text.substring(start, end);
}

/// The string at [field] in the stored payload of [card]'s [block]; null
/// where the path leads to none.
String? _stringAt(Card card, FindingPlace place, int block, String field) {
  final stored = switch ((card.cells, place)) {
    (final cells?, _) => encodeCells(cells, newId: () => ''),
    (null, FindingPlace.front) => encodeContent(card.front),
    (null, FindingPlace.back) => encodeContent(card.back),
    _ => null,
  };
  if (stored == null) return null;
  Object? value = switch (jsonDecode(stored)) {
    final List<Object?> blocks when block >= 0 && block < blocks.length =>
      blocks[block],
    _ => null,
  };
  value = value is Map<String, Object?> ? value['payload'] : null;
  for (final key in field.split('.')) {
    value = switch (value) {
      final Map<String, Object?> map => map[key],
      final List<Object?> list => switch (int.tryParse(key)) {
        final index? when index >= 0 && index < list.length => list[index],
        _ => null,
      },
      _ => null,
    };
  }
  return value is String ? value : null;
}

/// The block's text when it holds one string; null where it holds several (a
/// 글's two sides) or none.
String? _onlyString(Card card, FindingPlace place, int block) {
  final cells = card.cells;
  return switch ((cells, place)) {
    (final cells?, _) when block < cells.length => switch (cells[block]) {
      TextCell(:final front, back: '') => front,
      TextCell(front: '', :final back) => back,
      _ => null,
    },
    (null, FindingPlace.front) when block < card.front.length =>
      switch (card.front[block]) {
        TextContent(:final text) => text,
        _ => null,
      },
    (null, FindingPlace.back) when block < card.back.length =>
      switch (card.back[block]) {
        TextContent(:final text) => text,
        _ => null,
      },
    _ => null,
  };
}
