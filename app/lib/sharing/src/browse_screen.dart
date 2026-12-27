import 'dart:async';

import 'package:flutter/material.dart';

import '../../design/app_icon.dart';
import '../../design/app_list_row.dart';
import '../../design/app_search_field.dart';
import '../../design/empty_state.dart';
import '../../design/screen_skeleton.dart';
import '../../design/theme.dart';
import '../../l10n/app_localizations.dart';
import 'choices.dart';
import 'failure.dart';
import 'failure_message.dart';
import 'model.dart';
import 'public_deck_screen.dart';
import 'sharing_service.dart';

/// Other users' public decks, searchable by name and description and sorted
/// by newest or most copied; opens one for a preview.
class BrowseScreen extends StatefulWidget {
  const BrowseScreen({super.key, required this.sharing});

  final SharingService sharing;

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  /// How long typing pauses before the search runs.
  static const _searchDelay = Duration(milliseconds: 300);

  final _field = TextEditingController();
  late final StreamSubscription<bool> _online;

  /// Whether the device is online; null until the first report.
  bool? _isOnline;
  String _search = '';
  BrowseSort _sort = BrowseSort.newest;
  Future<List<PublicDeckSummary>>? _decks;
  Timer? _typing;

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

  void _load() => setState(() {
    // The builder shows a failure, but subscribes only at the next frame.
    _decks = widget.sharing.listDecks(_search, _sort)..ignore();
  });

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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ScreenSkeleton(
      title: l10n.browse,
      search: AppSearchField(
        hint: l10n.searchPublicDecks,
        controller: _field,
        onChanged: _onSearch,
        onSubmitted: (search) {
          _typing?.cancel();
          _search = search;
          _load();
        },
      ),
      body: [
        SliverToBoxAdapter(
          child: Segments(
            choices: [
              (title: l10n.sortNewest, value: BrowseSort.newest),
              (title: l10n.sortMostCopied, value: BrowseSort.mostCopied),
            ],
            chosen: _sort,
            onChosen: (sort) {
              if (sort == _sort) return;
              _sort = sort;
              _load();
            },
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.only(top: AppSpace.s16),
          sliver: _results(l10n),
        ),
      ],
    );
  }

  Widget _results(AppLocalizations l10n) {
    if (_isOnline == false) {
      return SliverEmptyState(
        title: l10n.browseOffline,
        line: l10n.browseOfflineLine,
      );
    }
    final decks = _decks;
    if (decks == null) return const _Progress();
    return FutureBuilder(
      future: decks,
      builder: (context, snapshot) => switch (snapshot) {
        // A read under way keeps the last one's rows, but not what it said of
        // another search.
        AsyncSnapshot(
          connectionState: ConnectionState.done,
          hasData: true,
          :final data?,
        )
            when data.isEmpty =>
          _empty(l10n),
        AsyncSnapshot(hasData: true, :final data?) => SliverList.list(
          children: [
            for (final deck in data)
              AppListRow(
                title: deck.name,
                subtitle: l10n.publicDeckLine(
                  deck.ownerName.value,
                  deck.cardCount,
                  deck.copyCount,
                ),
                trailing: AppIcon(
                  AppGlyph.chevronRight,
                  color: AppColors.of(context).muted,
                ),
                onTap: () => _open(deck),
              ),
          ],
        ),
        AsyncSnapshot(:final error?, :final stackTrace) => SliverEmptyState(
          title: l10n.browseFailed,
          line: switch (error) {
            SharingFailure() => describeSharingFailure(l10n, error),
            _ => Error.throwWithStackTrace(
              error,
              stackTrace ?? StackTrace.current,
            ),
          },
          action: (label: l10n.retry, onPressed: _load),
        ),
        _ => const _Progress(),
      },
    );
  }

  Widget _empty(AppLocalizations l10n) {
    final search = _search.trim();
    return search.isEmpty
        ? SliverEmptyState(
            title: l10n.noPublicDecks,
            line: l10n.noPublicDecksLine,
          )
        : SliverEmptyState(
            title: l10n.noDeckMatches(search),
            line: l10n.searchOtherWords,
            action: (label: l10n.clearSearch, onPressed: _clearSearch),
          );
  }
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
