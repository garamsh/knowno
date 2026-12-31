import 'dart:async';

import 'package:flutter/material.dart';

import '../../design/app_choice.dart';
import '../../design/app_icon.dart';
import '../../design/app_search_field.dart';
import '../../design/empty_state.dart';
import '../../design/screen_skeleton.dart';
import '../../design/theme.dart';
import '../../l10n/app_localizations.dart';
import 'failure.dart';
import 'failure_message.dart';
import 'list_message.dart';
import 'model.dart';
import 'public_deck_row.dart';
import 'public_deck_screen.dart';
import 'sharing_service.dart';

/// Other users' public decks, most recent first, of every subject or one;
/// opens one for a preview. Past [_few] decks it is also searched by name and
/// description and sorted.
class BrowseScreen extends StatefulWidget {
  const BrowseScreen({super.key, required this.sharing});

  final SharingService sharing;

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

/// The most public decks that are read through with no search and no sort.
const _few = 20;

class _BrowseScreenState extends State<BrowseScreen> {
  /// How long typing pauses before the search runs.
  static const _searchDelay = Duration(milliseconds: 300);

  final _field = TextEditingController();
  late final StreamSubscription<bool> _online;

  /// Whether the device is online; null until the first report.
  bool? _isOnline;
  String _search = '';
  BrowseSort _sort = BrowseSort.newest;
  DeckSubject? _subject;
  Timer? _typing;

  /// The decks read so far, each once; null while the first are read.
  List<PublicDeckSummary>? _decks;

  /// How many the server sent of them, a deck sent twice counted twice.
  int _offset = 0;

  /// Whether every deck has been read.
  bool _ended = false;

  /// Why the last read failed; null while one is under way.
  SharingFailure? _failure;

  /// The read under way: an earlier one's answer is dropped.
  Object? _read;

  /// Whether there are more than [_few] decks, and whether the server keeps to
  /// a subject and sorts by use, as the last read of every deck found.
  bool _many = false;
  bool _narrows = false;

  @override
  void initState() {
    super.initState();
    _online = widget.sharing.watchOnline().listen((online) {
      final cameOnline = online && _isOnline != true;
      setState(() => _isOnline = online);
      if (cameOnline) _load();
    });
  }

  @override
  void dispose() {
    _typing?.cancel();
    _online.cancel();
    _field.dispose();
    super.dispose();
  }

  /// Reads the decks from the first. The rows stay until the answer comes, but
  /// not what was said of none.
  void _load() {
    if (_decks?.isEmpty ?? false) _decks = null;
    _readFrom(0);
  }

  Future<void> _readFrom(int offset) async {
    final read = Object();
    setState(() {
      _read = read;
      _failure = null;
    });
    final (search, subject) = (_search.trim(), _subject);
    try {
      final page = await widget.sharing.listDecks(
        search,
        _sort,
        subject: subject,
        offset: offset,
      );
      if (!mounted || _read != read) return;
      setState(() {
        // A deck comes again where one was published, or the users counted,
        // between two reads.
        _decks = {
          for (final deck in [if (offset > 0) ...?_decks, ...page.decks])
            deck.id: deck,
        }.values.toList();
        _offset = offset + page.decks.length;
        _ended = page.decks.length < SharingService.listPage;
        if (offset == 0 && search.isEmpty && subject == null) {
          _many = page.decks.length > _few;
          _narrows = page.narrows;
        }
      });
    } on SharingFailure catch (failure) {
      if (!mounted || _read != read) return;
      setState(() {
        if (offset == 0) _decks = null;
        _failure = failure;
      });
    }
  }

  void _onSearch(String search) {
    _typing?.cancel();
    _typing = Timer(_searchDelay, () {
      _search = search;
      _load();
    });
  }

  void _clearSearch() {
    _typing?.cancel();
    _field.clear();
    _search = '';
    _load();
  }

  Future<void> _open(PublicDeckSummary deck) async {
    final blocked = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => PublicDeckScreen(sharing: widget.sharing, deck: deck),
      ),
    );
    if (blocked == true && mounted) _load();
  }

  Future<void> _chooseSubject(AppLocalizations l10n) async {
    final chosen = await showAppChoice<DeckSubject?>(
      context,
      title: l10n.deckSubject,
      options: [
        (title: l10n.everySubject, value: null),
        for (final subject in DeckSubject.values)
          (title: l10n.deckSubjectName(subject.name), value: subject),
      ],
      current: (value: _subject),
    );
    if (chosen == null || chosen.value == _subject || !mounted) return;
    _subject = chosen.value;
    _load();
  }

  Future<void> _chooseSort(AppLocalizations l10n) async {
    final chosen = await showAppChoice(
      context,
      title: l10n.sortTitle,
      options: [
        for (final sort in BrowseSort.values)
          (title: _sortName(l10n, sort), value: sort),
      ],
      current: (value: _sort),
    );
    if (chosen == null || chosen.value == _sort || !mounted) return;
    _sort = chosen.value;
    _load();
  }

  String _sortName(AppLocalizations l10n, BrowseSort sort) => switch (sort) {
    BrowseSort.newest => l10n.sortNewest,
    BrowseSort.mostUsed => l10n.sortMostUsed,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final decks = _decks ?? const <PublicDeckSummary>[];
    final ours =
        !_many && decks.isNotEmpty && decks.every((deck) => deck.official);
    final subject = _subject;
    return ScreenSkeleton(
      title: l10n.browse,
      search: _many
          ? AppSearchField(
              hint: l10n.searchPublicDecks,
              controller: _field,
              onChanged: _onSearch,
              onSubmitted: (search) {
                _typing?.cancel();
                _search = search;
                _load();
              },
            )
          : null,
      body: [
        // With no deck at all there is nothing to narrow.
        if (ours || (_narrows && (decks.isNotEmpty || _narrowed)))
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.s8),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpace.s8,
                children: [
                  if (ours) OfficialMark(l10n.officialDecks(decks.length)),
                  if (_narrows)
                    _Pick(
                      hint: l10n.deckSubject,
                      value: subject == null
                          ? l10n.everySubject
                          : l10n.deckSubjectName(subject.name),
                      onTap: () => _chooseSubject(l10n),
                    ),
                  if (_narrows && _many)
                    _Pick(
                      hint: l10n.sortTitle,
                      value: _sortName(l10n, _sort),
                      onTap: () => _chooseSort(l10n),
                    ),
                ],
              ),
            ),
          ),
        ..._results(l10n, ours: ours),
      ],
    );
  }

  /// Whether the list is of a search or a subject.
  bool get _narrowed => _search.trim().isNotEmpty || _subject != null;

  List<Widget> _results(AppLocalizations l10n, {required bool ours}) {
    if (_isOnline == false) {
      return [
        SliverEmptyState(
          title: l10n.browseOffline,
          line: l10n.browseOfflineLine,
        ),
      ];
    }
    final decks = _decks;
    final failure = _failure;
    if (decks == null) {
      return [
        if (failure == null)
          const _Progress()
        else
          SliverEmptyState(
            title: l10n.browseFailed,
            line: describeSharingFailure(l10n, failure),
            action: (label: l10n.retry, onPressed: _load),
          ),
      ];
    }
    if (decks.isEmpty) return [_empty(l10n)];
    return [
      SliverList.builder(
        itemCount: decks.length + (_ended && failure == null ? 0 : 1),
        itemBuilder: (context, index) {
          if (index < decks.length) {
            final deck = decks[index];
            return PublicDeckRow(
              key: ValueKey(deck.id),
              deck: deck,
              showOwner: !ours,
              onOpen: () => _open(deck),
            );
          }
          return failure == null
              ? _Reached(
                  key: ValueKey(_offset),
                  onReached: () => _readFrom(_offset),
                )
              : ListMessage(
                  describeSharingFailure(l10n, failure),
                  onRetry: () => _readFrom(_offset),
                );
        },
      ),
    ];
  }

  Widget _empty(AppLocalizations l10n) {
    final search = _search.trim();
    if (search.isNotEmpty) {
      return SliverEmptyState(
        title: l10n.noDeckMatches(search),
        line: l10n.searchOtherWords,
        action: (label: l10n.clearSearch, onPressed: _clearSearch),
      );
    }
    if (_subject != null) {
      return SliverEmptyState(
        title: l10n.noDeckOfSubject,
        action: (
          label: l10n.showEverySubject,
          onPressed: () {
            _subject = null;
            _load();
          },
        ),
      );
    }
    return SliverEmptyState(
      title: l10n.noPublicDecks,
      line: l10n.noPublicDecksLine,
    );
  }
}

/// What the list keeps to now, [value], over a chevron: a tap opens the
/// choices, which [hint] names to a screen reader.
class _Pick extends StatelessWidget {
  const _Pick({required this.hint, required this.value, required this.onTap});

  final String hint;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      hint: hint,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: kMinInteractiveDimension,
            minWidth: kMinInteractiveDimension,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpace.s4,
            children: [
              Flexible(child: Text(value, style: AppType.body)),
              const AppIcon(AppGlyph.chevronDown, size: AppSize.smallIcon),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Progress at the end of the list, which calls [onReached] once it is built.
class _Reached extends StatefulWidget {
  const _Reached({super.key, required this.onReached});

  final VoidCallback onReached;

  @override
  State<_Reached> createState() => _ReachedState();
}

class _ReachedState extends State<_Reached> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onReached();
    });
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpace.s16),
    child: Center(
      child: CircularProgressIndicator(
        semanticsLabel: AppLocalizations.of(context).loading,
      ),
    ),
  );
}

/// Progress while a list loads.
class _Progress extends StatelessWidget {
  const _Progress();

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: const EdgeInsets.symmetric(vertical: AppSpace.s40),
    sliver: SliverToBoxAdapter(
      child: Center(
        child: CircularProgressIndicator(
          semanticsLabel: AppLocalizations.of(context).loading,
        ),
      ),
    ),
  );
}
