import 'package:flutter/material.dart' hide Card;

import '../../deck/deck.dart';
import '../../design/app_button.dart';
import '../../design/app_choice.dart';
import '../../design/app_icon.dart';
import '../../design/app_menu.dart';
import '../../design/faded_end.dart';
import '../../design/raised_icon_button.dart';
import '../../design/side_by_side.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import '../../refinement/refinement.dart';
import 'allowance_words.dart';
import 'card_edit_sheet.dart';
import 'card_tile.dart';
import 'failure.dart';
import 'failure_message.dart';
import 'import_job.dart';
import 'import_list.dart';
import 'list_header.dart';
import 'photo_panel.dart';
import 'photo_viewer.dart';
import 'reread_footer.dart';
import 'source_photos_link.dart';
import 'source_words.dart';
import 'unread_place.dart';

/// The least height, in the units of the text size, that leaves the list room
/// under a header that stays in sight.
const _listRoom = 480.0;

/// Edits a card that stands as its 칸; resolves to them, or to null when the
/// user changed nothing.
typedef CardEditing = Future<List<Cell>?> Function(
  BuildContext context,
  List<Cell> cells,
);

/// The cards made, over the button that adds them to the note.
///
/// The title counts them, or says what a refinement does or did; under it the
/// note they go into, a tap away from another, and the refining actions, all in
/// sight over the list while it has the room ([_listRoom]). What of the photos was not read comes first, then
/// each card, every one drawn one way ([cardLayoutOf]), with several topics
/// or photos under a heading each. A tap edits a card; a swipe left leaves it
/// out. While a refinement or a second reading is under way the cards stand
/// dimmed and still.
class ImportListView extends StatefulWidget {
  const ImportListView({
    super.key,
    required this.job,
    required this.list,
    required this.decks,
    required this.target,
    required this.onTarget,
    required this.saving,
    required this.onCancel,
    required this.onRetake,
    required this.retakeLabel,
    required this.onReport,
    required this.onAddPhotos,
    required this.onEditCells,
    required this.onSave,
    required this.now,
  });

  final ImportJob job;

  /// [job]'s list.
  final ImportList list;
  final List<Deck> decks;

  /// The deck the cards go into; null for a new deck.
  final Deck? target;

  /// Chooses the deck the cards go into; null for a new deck.
  final ValueChanged<DeckId?> onTarget;

  final bool saving;

  final VoidCallback onCancel;

  /// Chooses other photos in place of the one there is; null with several.
  final VoidCallback? onRetake;

  /// What [onRetake] is called.
  final String retakeLabel;

  /// Reports one of the cards; null where none can be.
  final VoidCallback? onReport;

  /// Adds more photos to the import; null once it holds as many as it can.
  final VoidCallback? onAddPhotos;

  /// Edits a card that stands as its 칸; null where nothing can.
  final CardEditing? onEditCells;

  final VoidCallback onSave;

  /// The time, for when a used-up limit ends.
  final DateTime Function() now;

  @override
  State<ImportListView> createState() => _ImportListViewState();
}

class _ImportListViewState extends State<ImportListView> {
  ImportJob get _job => widget.job;
  ImportList get _list => widget.list;

  /// The photos whose groups are collapsed, counted from 0.
  final _collapsed = <int>{};

  /// What the user wrote of each unread place, and asked in words, so that a
  /// sheet opened again after a failure holds it.
  final _written = <UnreadPlace, String>{};
  var _asked = '';

  final _scroll = ScrollController();

  /// On each photo's heading, where several stand.
  final _headings = <JobPhoto, GlobalKey>{};

  /// The last photo read again that the list was brought to.
  PhotoReread? _shown;

  @override
  void initState() {
    super.initState();
    _shown = _job.reread;
    _job.addListener(_followReread);
  }

  @override
  void dispose() {
    _job.removeListener(_followReread);
    _scroll.dispose();
    super.dispose();
  }

  /// Brings the heading of the photo counted [index] to the top, its group
  /// open, so that what stands under it is seen with its name.
  Future<void> _showPhotoGroup(int index) async {
    setState(() => _collapsed.remove(index));
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    if (_list.photoCount <= 1) {
      _scroll.jumpTo(0);
      return;
    }
    final heading = _headings[_job.listed[index]]!;
    // The list builds only what is near, so it is walked down to the heading.
    if (heading.currentContext == null) _scroll.jumpTo(0);
    while (mounted &&
        heading.currentContext == null &&
        _scroll.position.extentAfter > 0) {
      _scroll.jumpTo(_scroll.offset + _scroll.position.viewportDimension);
      await WidgetsBinding.instance.endOfFrame;
    }
    if (heading.currentContext case final found? when found.mounted) {
      await Scrollable.ensureVisible(found);
    }
  }

  /// Brings the list to a photo just read again: the panel that asked for it
  /// may be gone, which would leave its first new card out of sight.
  void _followReread() {
    final reread = _job.reread;
    if (identical(reread, _shown)) return;
    _shown = reread;
    if (reread == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showPhotoGroup(_job.listed.indexOf(reread.photo));
    });
  }

  /// The photos, counted from 0, whose panel says something was not read.
  List<int> get _unreadPhotos => [
    for (final (i, photo) in _job.listed.indexed)
      if (photo.unread.isNotEmpty && _job.imageOf(photo) != null) i,
  ];

  void _change(VoidCallback change) {
    setState(change);
    _job.listEdited();
  }

  /// Opens [row] for editing. The row keeps the state it had, so an edit whose
  /// front the deck holds is not left out: it merges back when saved.
  Future<void> _edit(ImportRow row, SectionForm form) async {
    final included = _list.isIncluded(row);
    if (row.cells == null && row.wholeFront == null) {
      if (await showCardEditSheet(
        context,
        row,
        onLeaveOut: included ? () => _include(row, false) : null,
      )) {
        _change(() => row.included ??= included);
      }
      return;
    }
    final cells = await widget.onEditCells?.call(
      context,
      row.cards(form).first,
    );
    if (cells == null || !mounted) return;
    _change(() {
      row.cells = cells;
      row.included ??= included;
    });
  }

  void _include(ImportRow row, bool include) =>
      _change(() => row.included = include);

  List<ImageProvider?> get _images => [
    for (final photo in _job.listed) _job.imageOf(photo),
  ];

  SourceWords get _words => SourceWords.of(
    AppLocalizations.of(context),
    _job.listed,
    among: _job.photos,
  );

  Future<void> _askInWords() async {
    final asked = await showAskSheet(
      context,
      draft: _asked,
      onDraft: (draft) => _asked = draft,
    );
    if (asked != null) await _job.refine(InWords(asked));
  }

  /// Makes more cards of the one photo, or of the one the user chooses.
  Future<void> _more() async {
    final photos = [
      for (final (i, photo) in _job.listed.indexed)
        if (_job.canRefine(photo)) (i, photo),
    ];
    final photo = photos.length == 1
        ? photos.single.$2
        : (await showAppChoice<JobPhoto>(
            context,
            title: _words.moreFrom,
            options: [
              for (final (i, photo) in photos)
                (title: _words.name(i), value: photo),
            ],
          ))?.value;
    if (photo != null) await _job.makeMore(photo);
  }

  /// Opens the photos full screen on the one counted [index], each over the way
  /// to read it again.
  Future<void> _openPhoto(int index) => showPhotoViewer(
    context,
    _images,
    index,
    words: _words,
    footer: (index) => RereadFooter(
      job: _job,
      photo: _job.listed[index],
      words: _words,
      now: widget.now,
    ),
  );

  Future<void> _writePlace(int index) async {
    final photo = _job.listed[index];
    final place = photo.unread.first;
    final image = _job.imageOf(photo);
    if (image == null) return;
    final written = await showWritePlaceSheet(
      context,
      photo: photo,
      image: image,
      place: place,
      words: _words,
      index: index,
      draft: _written[place] ?? '',
      onDraft: (draft) => _written[place] = draft,
      onOpenPhoto: () =>
          showPhotoViewer(context, _images, index, words: _words),
    );
    if (written != null) {
      await _job.makeMore(photo, place: place, written: written);
    }
  }

  /// What of the photo counted [index] was not read, and that it held more
  /// cards than were made.
  List<Widget> _panelsOf(int index) {
    final l10n = AppLocalizations.of(context);
    final photo = _job.listed[index];
    final image = _job.imageOf(photo);
    return [
      if (photo.cut)
        PhotoPanel(
          picture: PhotoPile(images: [image]),
          message: l10n.photoCut,
        ),
      if (photo.unread.isNotEmpty && image != null)
        PhotoPanel(
          note: _job.rereadAlready(photo)
              ? _words.rereadAlready
              : !_job.canReread(photo) && _job.rereadsUsedUp(photo)
              ? describeRereadUsedUp(l10n, widget.now())
              : null,
          picture: PlacePhoto(
            photo: photo,
            image: image,
            place: photo.unread.first,
            width: AppSize.placePhoto.width,
            height: AppSize.placePhoto.height,
            label: _words.view(index),
            onTap: () => _openPhoto(index),
          ),
          message: l10n.unreadPlaces(photo.unread.length),
          actions: [
            if (_job.canReread(photo))
              (
                label: l10n.reread,
                onTap: _job.changing || _job.reading
                    ? null
                    : () => _job.rereadPhoto(photo),
              ),
            if (_job.canRefine(photo) && !_job.refineUsedUp)
              (
                label: l10n.unreadWrite,
                onTap: _job.changing ? null : () => _writePlace(index),
              ),
          ],
        ),
    ].map(_belowPanel).toList();
  }

  static Widget _belowPanel(Widget panel) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.s12),
    child: panel,
  );

  /// The photos that gave no card, with why where one reason is all theirs.
  Widget? get _failedPanel {
    final failures = _job.failures;
    if (failures.isEmpty) return null;
    final l10n = AppLocalizations.of(context);
    final shared = sharedFailure(failures);
    return _belowPanel(
      PhotoPanel(
        picture: PhotoPile(
          images: [for (final photo in _job.failed) _job.imageOf(photo)],
        ),
        message: SourceWords.of(
          l10n,
          _job.failed,
          among: _job.photos,
        ).noCardsFrom([for (var i = 0; i < failures.length; i++) i]),
        note: switch (describeNoCards(l10n, shared, pdf: _job.pdf)) {
          (final title, _)
              when title == l10n.makingFailedTitle &&
                  isRetryable(shared) &&
                  shared is! NoAnswerInTime =>
            l10n.photoNotCounted,
          _ => describePhotoImportFailure(
            l10n,
            shared,
            pdf: _job.pdf,
            writes: false,
          ),
        },
        actions: [
          if (failures.any(isRetryable))
            (label: l10n.retry, onTap: _job.retryFailed),
          (label: l10n.photoDrop, onTap: _job.dropFailed),
        ],
      ),
    );
  }

  /// The section chosen in the ⋯ menu, whose form it shows until it closes;
  /// null while it shows them all.
  ImportSection? _menuSection;

  /// The form of the one of [sections] chosen, or of the only one; with several
  /// and none chosen, each by its photo and its topic, where more than one has
  /// them.
  List<Widget> _formMenu(AppLocalizations l10n, List<ImportSection> sections) {
    final chosen = sections.length == 1 ? sections.single : _menuSection;
    if (chosen != null && sections.contains(chosen)) {
      return _formItems(context, _list, chosen, () => _change(() {}));
    }
    return [
      for (final section in sections)
        MenuItemButton(
          closeOnActivate: false,
          onPressed: () => setState(() => _menuSection = section),
          leadingIcon: const SizedBox(width: AppSize.smallIcon),
          child: AppMenuLabel(
            [
              if (_list.photoCount > 1) _words.name(section.photo),
              if (_list.photoCount == 1 ||
                  _list.sectionsOf(section.photo).length > 1)
                _topicOf(l10n, section),
            ].join(', '),
          ),
        ),
    ];
  }

  /// A section's topic, where [titled], and its cards.
  List<Widget> _section(
    ImportSection section, {
    required bool titled,
    required CardLayout layout,
  }) {
    final changed = _job.refined;
    return [
      if (titled) _TopicLine(section: section),
      for (final row in section.rows)
        // Made as it scrolls into view, so a long list costs no more.
        Builder(
          key: ObjectKey(row),
          builder: (_) => CardTile(
            key: ObjectKey(row),
            sides: sidesOf(row.cards(section.form).first),
            wholeFront: row.wholeFront,
            layout: layout,
            included: _list.isIncluded(row, section),
            inDeck: _list.isDuplicate(row, section),
            changed:
                changed != null &&
                (changed.changed.contains(row) || changed.added.contains(row)),
            onInclude: row.savable ? (include) => _include(row, include) : null,
            onEdit:
                (row.cells == null && row.wholeFront == null) ||
                    widget.onEditCells != null
                ? () => _edit(row, section.form)
                : null,
          ),
        ),
      const SizedBox(height: AppSpace.s8),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final sections = _list.sections;
    final actions = [
      if (widget.onRetake case final onRetake?) (widget.retakeLabel, onRetake),
      if (widget.onReport case final onReport?) (l10n.reportCardMenu, onReport),
    ];
    final room =
        MediaQuery.sizeOf(context).height -
        MediaQuery.paddingOf(context).top -
        AppButton.barHeight(context);
    final stays = room >= MediaQuery.textScalerOf(context).scale(_listRoom);
    final menu = [
      ..._formMenu(l10n, sections),
      if (actions.isNotEmpty && _menuSection == null) ...[
        _menuRule(colors),
        for (final (label, onPressed) in actions)
          MenuItemButton(
            onPressed: onPressed,
            leadingIcon: const SizedBox(width: AppSize.smallIcon),
            child: AppMenuLabel(label),
          ),
      ],
    ];
    return Scaffold(
      // A sheet's keyboard over the list takes none of its room.
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        leading: IconButton(
          tooltip: l10n.close,
          icon: const AppIcon(AppGlyph.close),
          onPressed: widget.saving ? null : widget.onCancel,
        ),
        toolbarHeight: AppButton.barHeight(context),
        actions: [
          SourcePhotosLink(
            icon: _job.pdf ? AppGlyph.pdf : AppGlyph.photo,
            label: _words.source,
            onTap: widget.saving ? null : () => _openPhoto(0),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: AppSpace.s8,
              end: AppSpace.gutter,
            ),
            child: AppMenu(
              items: menu,
              onClose: () => setState(() => _menuSection = null),
              builder: (context, controller, _) => RaisedIconButton(
                tooltip: _words.actions,
                icon: AppGlyph.more,
                onPressed: widget.saving
                    ? null
                    : () => controller.isOpen
                          ? controller.close()
                          : controller.open(),
              ),
            ),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final layout = cardLayoutOf(
            context,
            constraints.maxWidth - 2 * AppSpace.gutter,
          );
          final header = ListHeader(
            job: _job,
            cards: _list.rows.length,
            deck: widget.target?.name,
            stays: stays,
            saving: widget.saving,
            onDeck: () => _chooseTarget(context),
            onAsk: _job.refine,
            onMore: _more,
            onInWords: _askInWords,
          );
          final held = _job.changing || widget.saving;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (stays)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.gutter,
                  ),
                  child: header,
                ),
              Expanded(
                child: FadedEnd(
                  child: ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.gutter,
                      0,
                      AppSpace.gutter,
                      AppSpace.s28,
                    ),
                    children: [
                      if (!stays) header,
                      for (final child in _children(l10n, layout))
                        _Held(key: child.key, held: held, child: child),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
      // Its place keeps a notice over the button, not on it.
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.gutter,
            AppSpace.s12,
            AppSpace.gutter,
            AppSpace.s16,
          ),
          child: _addButton(l10n),
        ),
      ),
    );
  }

  Widget _addButton(AppLocalizations l10n) {
    final count = _list.cardCount;
    return AppButton(
      // The largest text sizes leave the whole label no room on one line.
      label: MediaQuery.textScalerOf(context).scale(1) >= 2.5
          ? l10n.importAddShort(count)
          : l10n.importAdd(count),
      size: AppButtonSize.cta,
      loading: widget.saving,
      // The cards a refinement still holds would be saved as they were, and
      // those of a photo still being read not at all.
      onPressed: count == 0 || _job.changing || _job.reading
          ? null
          : widget.onSave,
    );
  }

  List<Widget> _children(AppLocalizations l10n, CardLayout layout) {
    final (words, images) = (_words, _images);
    final unread = _list.photoCount > 1 ? _unreadPhotos : const <int>[];
    return [
      if (unread.isNotEmpty)
        _UnreadLine(
          words: words,
          photos: unread,
          onTap: () => _showPhotoGroup(unread.first),
        ),
      ?_failedPanel,
      if (_list.photoCount <= 1) ...[
        ..._panelsOf(0),
        for (final section in _list.sections)
          ..._section(
            section,
            titled: _list.sections.length > 1,
            layout: layout,
          ),
      ] else
        for (var photo = 0; photo < _list.photoCount; photo++) ...[
          // The key is inside, since the list gives each child's key to what
          // wraps it.
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s8),
            child: _PhotoHeader(
              key: _headings.putIfAbsent(_job.listed[photo], GlobalKey.new),
              index: photo,
              words: words,
              photos: images,
              onPhoto: () => _openPhoto(photo),
              rows: _list
                  .sectionsOf(photo)
                  .fold(0, (count, section) => count + section.rows.length),
              shared: _list.sharedOf(photo),
              expanded: !_collapsed.contains(photo),
              onToggle: () => setState(
                () => _collapsed.contains(photo)
                    ? _collapsed.remove(photo)
                    : _collapsed.add(photo),
              ),
            ),
          ),
          ..._panelsOf(photo),
          if (!_collapsed.contains(photo))
            for (final section in _list.sectionsOf(photo))
              ..._section(
                section,
                titled: _list.sectionsOf(photo).length > 1,
                layout: layout,
              ),
        ],
      if (widget.onAddPhotos case final onAddPhotos?) ...[
        const SizedBox(height: AppSpace.s8),
        AppButton(
          label: l10n.addPhotos,
          glyph: AppGlyph.photoAdd,
          variant: AppButtonVariant.flat,
          onPressed: onAddPhotos,
        ),
      ],
    ];
  }

  Future<void> _chooseTarget(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final chosen = await showAppChoice<DeckId?>(
      context,
      title: l10n.photoTargetTitle,
      options: [
        for (final deck in widget.decks) (title: deck.name, value: deck.id),
        (title: l10n.newDeck, value: null),
      ],
      current: (value: widget.target?.id),
    );
    if (chosen != null) widget.onTarget(chosen.value);
  }
}

/// The one line that says which of several photos have writing not read; a tap
/// goes to the first's group.
class _UnreadLine extends StatelessWidget {
  const _UnreadLine({
    required this.words,
    required this.photos,
    required this.onTap,
  });

  final SourceWords words;

  /// The photos, counted from 0.
  final List<int> photos;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final style = DefaultTextStyle.of(context).style.merge(
      AppType.note.copyWith(color: colors.ink, fontWeight: FontWeight.w600),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.field),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSize.tapTarget),
          child: Row(
            spacing: AppSpace.s8,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final said = _fitting(
                      context,
                      l10n,
                      style,
                      constraints.maxWidth,
                    );
                    return Text(
                      keepWords(said),
                      semanticsLabel: words.unreadOn(photos, photos.length),
                      style: style,
                    );
                  },
                ),
              ),
              AppIcon(
                AppGlyph.chevronDown,
                size: AppSize.smallIcon,
                color: colors.ink2,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The line with as many photos named as [width] takes, one at the least.
  String _fitting(
    BuildContext context,
    AppLocalizations l10n,
    TextStyle style,
    double width,
  ) {
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    var named = photos.length;
    var said = words.unreadOn(photos, named);
    while (named > 1) {
      painter
        ..text = TextSpan(text: said, style: style)
        ..layout();
      if (painter.width <= width) break;
      said = words.unreadOn(photos, --named);
    }
    painter.dispose();
    return said;
  }
}

/// [child] of the list, dimmed and out of reach while [held]; the list still
/// scrolls.
class _Held extends StatelessWidget {
  const _Held({super.key, required this.held, required this.child});

  final bool held;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: held,
    child: Opacity(opacity: held ? AppFade.held : 1, child: child),
  );
}

/// The heavier rule between a menu's groups.
Widget _menuRule(AppColors colors) => Divider(
  height: AppSpace.s4,
  thickness: AppSpace.s4,
  color: colors.hairline,
);

/// The menu of [section]'s form and of its rows as one, which calls [onChanged]
/// after a change.
List<Widget> _formItems(
  BuildContext context,
  ImportList list,
  ImportSection section,
  VoidCallback onChanged,
) {
  final l10n = AppLocalizations.of(context);
  final colors = AppColors.of(context);
  final form = section.form;
  void set(SectionForm next) {
    section.form = next;
    onChanged();
  }

  /// A menu item that does [onTap]: a choice, read as checked or not, when
  /// [checked] is given, else a plain action.
  Widget item(String label, {bool? checked, required VoidCallback onTap}) {
    final button = MenuItemButton(
      onPressed: onTap,
      leadingIcon: SizedBox(
        width: AppSize.smallIcon,
        child: checked == true
            ? const AppIcon(AppGlyph.check, size: AppSize.smallIcon)
            : null,
      ),
      child: AppMenuLabel(label),
    );
    // One node, so a screen reader hears a choice's state with its label.
    return checked == null
        ? button
        : MergeSemantics(
            child: Semantics(checked: checked, child: button),
          );
  }

  final separator = _menuRule(colors);
  final anyIncluded = section.rows.any((row) => list.isIncluded(row, section));
  final pronunciations = section.rows.any((row) => row.pronunciation != null);
  final extras = section.rows.any((row) => row.extras.isNotEmpty);
  return [
    if (form case final VocabularyForm vocabulary) ...[
      for (final (direction, label) in [
        (Direction.forward, l10n.importForward),
        (Direction.backward, l10n.importBackward),
        (Direction.both, l10n.importBoth),
      ])
        item(
          label,
          checked: vocabulary.direction == direction,
          onTap: () => set(vocabulary.copyWith(direction: direction)),
        ),
      separator,
      item(
        l10n.importFirstSense,
        checked: vocabulary.firstSenseOnly,
        onTap: () => set(
          vocabulary.copyWith(firstSenseOnly: !vocabulary.firstSenseOnly),
        ),
      ),
      item(
        l10n.importShowPos,
        checked: vocabulary.showPos,
        onTap: () => set(vocabulary.copyWith(showPos: !vocabulary.showPos)),
      ),
      if (pronunciations)
        item(
          l10n.importShowPronunciation,
          checked: vocabulary.showPronunciation,
          onTap: () => set(
            vocabulary.copyWith(
              showPronunciation: !vocabulary.showPronunciation,
            ),
          ),
        ),
      if (extras)
        item(
          l10n.importShowExtras,
          checked: vocabulary.showExtras,
          onTap: () =>
              set(vocabulary.copyWith(showExtras: !vocabulary.showExtras)),
        ),
    ],
    if (form case NoteForm(:final swapped)
        when section.rows.any((row) => row.wholeFront == null))
      item(
        l10n.importSwap,
        checked: swapped,
        onTap: () => set(NoteForm(swapped: !swapped)),
      ),
    separator,
    item(
      anyIncluded ? l10n.importDropSection : l10n.importKeepSection,
      onTap: () {
        list.toggleSection(section);
        onChanged();
      },
    ),
  ];
}

/// The topic and row count of a section, over its cards, where one photo's
/// stand under several.
class _TopicLine extends StatelessWidget {
  const _TopicLine({required this.section});

  final ImportSection section;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.s4,
        AppSpace.s12,
        AppSpace.s4,
        AppSpace.s12,
      ),
      child: Text(
        l10n.importSection(_topicOf(l10n, section), section.rows.length),
        style: AppType.note.copyWith(color: AppColors.of(context).muted),
      ),
    );
  }
}

/// What the cards of [section] are about, and that they are to be told apart
/// where they are.
String _topicOf(AppLocalizations l10n, ImportSection section) =>
    section.identify
    ? l10n.importIdentifySection(section.topic)
    : section.topic;

/// One photo's group: its thumbnail, "사진 n" as a heading and its card
/// count, and a chevron; a tap collapses or expands the photo's sections.
class _PhotoHeader extends StatelessWidget {
  const _PhotoHeader({
    super.key,
    required this.index,
    required this.words,
    required this.photos,
    required this.onPhoto,
    required this.rows,
    required this.shared,
    required this.expanded,
    required this.onToggle,
  });

  final int index;

  /// What [photos] are called.
  final SourceWords words;

  /// Every photo of the import in pick order; this group's is [index]'s.
  final List<ImageProvider?> photos;
  final VoidCallback onPhoto;
  final int rows;

  /// How many more of its cards stand under another photo.
  final int shared;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final cards = shared == 0
        ? l10n.cardCount(rows)
        : l10n.photoCardsShared(rows, shared);
    final header = Semantics(
      header: true,
      button: true,
      expanded: expanded,
      label: '${words.name(index)}, $cards',
      excludeSemantics: true,
      onTap: onToggle,
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(AppRadius.field),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSize.tapTarget + AppSpace.s4,
          ),
          child: Row(
            spacing: AppSpace.s12,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      words.name(index),
                      style: AppType.bodyStrong.copyWith(color: colors.ink),
                    ),
                    Text(
                      cards,
                      style: AppType.note.copyWith(color: colors.ink2),
                    ),
                  ],
                ),
              ),
              AppIcon(
                expanded ? AppGlyph.chevronUp : AppGlyph.chevronDown,
                size: AppSize.smallIcon,
                color: colors.ink2,
              ),
            ],
          ),
        ),
      ),
    );
    return Row(
      spacing: AppSpace.s8,
      children: [
        PhotoThumbnail(
          photos: photos,
          index: index,
          words: words,
          onTap: onPhoto,
          width: 48,
          height: 56,
        ),
        Expanded(child: header),
      ],
    );
  }
}
