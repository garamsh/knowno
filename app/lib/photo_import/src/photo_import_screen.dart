import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart' hide Card;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../deck/deck.dart';
import '../../design/app_notice.dart';
import '../../design/app_sheet.dart';
import '../../l10n/app_localizations.dart';
import 'allowance_words.dart';
import 'extraction_client.dart';
import 'failure.dart';
import 'failure_message.dart';
import 'failure_view.dart';
import 'gather_view.dart';
import 'gathered_photos.dart';
import 'import_job.dart';
import 'import_list.dart';
import 'import_list_view.dart';
import 'limit_dialog.dart';
import 'making_view.dart';
import 'open_pdf.dart';
import 'pages_view.dart';
import 'pdf_source.dart';
import 'photo.dart';
import 'photo_imports.dart';
import 'photo_origins.dart';
import 'photo_source.dart';
import 'photo_viewer.dart';
import 'providers.dart';
import 'source_words.dart';

/// The keys the storage given to photo import must be opened to cache.
const photoImportStorageKeys = {photoImportFormsKey, pickedPdfsKey};

/// Every deck, kept current, for the target chip.
final _decksProvider = StreamProvider.autoDispose<List<Deck>>(
  (ref) => ref.watch(deckRepositoryProvider).watchDecks(),
);

/// Asks over [context] where photos come from, takes them, and opens the
/// screen that gathers them, reads candidate cards from them as [imports]'s job
/// and saves the ones the user keeps into [deck], or into a new deck when it is
/// null. While a job is under way, it opens that job instead, as
/// [openPhotoImport] does, and takes no photo. A cancel opens nothing. Nothing
/// is sent before the user asks for cards, nor written before they confirm
/// them; resolves to how the import ended, or to null, also when the user
/// leaves the screen with the job still reading.
Future<PhotoImportOutcome?> importFromPhoto(
  BuildContext context, {
  required PhotoImports imports,
  required DeckId? deck,
}) async {
  if (imports.job != null) return openPhotoImport(context, imports);
  final user = imports.user;
  if (user == null) return null;
  final navigator = Navigator.of(context);
  final origin = await showPhotoOrigins(
    context,
    title: AppLocalizations.of(context).photosFrom,
  );
  if (origin == null) return null;
  final take = await _takePhotos(imports.photos, origin, imports.pickable);
  // The photos are of the account that asked for them, which may have gone.
  if (take == null || imports.user != user) return null;
  return imports.showScreen(
    navigator,
    MaterialPageRoute<PhotoImportOutcome>(
      builder: (_) => PhotoImportScreen(
        imports: imports,
        job: null,
        deck: deck,
        picked: switch (take) {
          _Picked(:final picked) => picked,
          _Taken() => const [],
        },
        failure: switch (take) {
          _Picked() => null,
          _Taken(:final failure) => failure,
        },
      ),
    ),
  );
}

/// Lets the user pick a PDF over [context] and opens the screen that shows its
/// pages, from which it goes on as [importFromPhoto] does from the photos
/// gathered.
Future<PhotoImportOutcome?> importFromPdf(
  BuildContext context, {
  required PhotoImports imports,
  required DeckId? deck,
}) async {
  if (imports.job != null) return openPhotoImport(context, imports);
  final user = imports.user;
  if (user == null) return null;
  final navigator = Navigator.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final pdf = await pickPdf(
    context,
    imports,
    onLearnPlus: container.read(photoLimitOfferProvider),
    offeredMegabytes: container.read(offeredPdfProvider),
  );
  if (pdf == null) return null;
  if (imports.user != user || !navigator.mounted) {
    await pdf.close();
    return null;
  }
  return imports.showScreen(
    navigator,
    MaterialPageRoute<PhotoImportOutcome>(
      builder: (_) =>
          PhotoImportScreen(imports: imports, job: null, deck: deck, pdf: pdf),
    ),
  );
}

/// Opens [imports]'s job over [context], first asking to resume one restored
/// with photos still to read; resolves to how the import ended, or to null.
Future<PhotoImportOutcome?> openPhotoImport(
  BuildContext context,
  PhotoImports imports,
) async {
  final job = imports.job;
  if (job == null) return null;
  final navigator = Navigator.of(context);
  if (job.paused && !await offerPhotoImportResume(context, imports, job)) {
    return null;
  }
  return imports.showScreen(
    navigator,
    MaterialPageRoute<PhotoImportOutcome>(
      builder: (_) =>
          PhotoImportScreen(imports: imports, job: job, deck: job.target),
    ),
  );
}

/// What a take of photos came to.
sealed class _Take {
  const _Take();
}

final class _Picked extends _Take {
  const _Picked(this.picked);

  final List<PickedPhoto> picked;
}

/// The failure that came instead of a photo.
final class _Taken extends _Take {
  const _Taken(this.failure);

  final PhotoImportFailure failure;
}

/// Takes one photo by [origin] from [photos], or up to [limit] from the
/// album; null when the camera or the picker is cancelled.
Future<_Take?> _takePhotos(
  PhotoSource photos,
  PhotoOrigin origin,
  int limit,
) async {
  try {
    final picked = switch (origin) {
      PhotoOrigin.camera => switch (await photos.takePhoto()) {
        final photo? => [() async => photo],
        null => null,
      },
      // Some of the pickers let more be picked than asked for.
      PhotoOrigin.album => (await photos.pickFromLibrary(
        limit: limit,
      ))?.take(limit).toList(),
    };
    return switch (picked) {
      null || [] => null,
      final picked => _Picked(picked),
    };
  } on PhotoImportFailure catch (failure) {
    return _Taken(failure);
  }
}

/// A photo import's screen: the photos gathered, or a PDF's pages, then, over [job], those being
/// read, a failure, or the list. Leaving it leaves [job] reading, or
/// ends it once every photo failed; "취소" ends it.
class PhotoImportScreen extends ConsumerStatefulWidget {
  const PhotoImportScreen({
    super.key,
    required this.imports,
    required this.job,
    required this.deck,
    this.picked = const [],
    this.pdf,
    this.failure,
  });

  final PhotoImports imports;

  /// The job shown; null while the photos are gathered, or [failure] came
  /// instead of one.
  final ImportJob? job;

  final DeckId? deck;

  /// The photos it opens on, to gather more of before cards are made.
  final List<PickedPhoto> picked;

  /// The PDF it opens on, to choose the pages of; the screen closes it.
  final OpenPdf? pdf;

  /// The failure that came instead of a photo, before any job.
  final PhotoImportFailure? failure;

  @override
  ConsumerState<PhotoImportScreen> createState() => _PhotoImportScreenState();
}

class _PhotoImportScreenState extends ConsumerState<PhotoImportScreen> {
  late ImportJob? _job = widget.job;
  late PhotoImportFailure? _failure = widget.failure;

  /// The photos gathered, until cards are made of them; null before and after.
  GatheredPhotos? _gathered;

  /// The PDF whose pages are chosen, kept open while the screen is, so that
  /// others can be chosen after those read; null for photos.
  late OpenPdf? _pdf = widget.pdf;

  /// The pages of [_pdf] chosen, while they are; null before and after.
  late Set<int>? _pages = widget.pdf == null ? null : {};

  /// How many of [_pages] are turned into pictures, while they are.
  int? _preparing;

  /// What no job was made of as the period leaves nothing, kept while a plan
  /// with more is offered.
  ({List<PickedPhoto> picked, List<int>? pages})? _stopped;

  /// Whether the job of the photos gathered is about to begin.
  bool _starting = false;

  bool _saving = false;

  /// Whether the user looks at the cards made so far while photos are read.
  bool _showCards = false;

  @override
  void initState() {
    super.initState();
    _job?.addListener(_jobChanged);
    if (widget.picked.isNotEmpty) _gather(widget.picked);
    unawaited(widget.imports.readAllowance());
    ref.listenManual(photoLimitOfferProvider, (before, now) {
      if (before != null && now == null) unawaited(_goOn());
    });
  }

  @override
  void dispose() {
    _job?.removeListener(_jobChanged);
    _gathered?.dispose();
    unawaited(_pdf?.close());
    super.dispose();
  }

  void _jobChanged() {
    final job = _job;
    if (!mounted || job == null) return;
    if (job.deckFailure case final failure?) {
      job.deckFailure = null;
      _showDeckFailure(failure);
    }
    if (job.empty) {
      _watch(null);
      unawaited(widget.imports.end(job));
      Navigator.of(context).pop();
      return;
    }
    if (!job.reading) _showCards = false;
    setState(() {});
  }

  /// Gathers [picked], from which cards are made once the user asks.
  void _gather(List<PickedPhoto> picked) {
    _gathered = GatheredPhotos()
      ..addListener(_gatheredChanged)
      ..add(picked);
  }

  void _gatheredChanged() {
    final gathered = _gathered;
    if (!mounted || gathered == null) return;
    final failure = gathered.failure;
    gathered.failure = null;
    if (gathered.photos.isEmpty) {
      // The last could not be read.
      _letGo();
      setState(() => _failure = failure);
      return;
    }
    if (failure != null) _showImportFailure(failure);
    setState(() {});
  }

  /// Gathers no more: its photos are the job's, or left.
  void _letGo() {
    // It may be telling its listeners now, which it cannot be disposed in.
    final gathered = _gathered?..removeListener(_gatheredChanged);
    _gathered = null;
    if (gathered != null) scheduleMicrotask(gathered.dispose);
  }

  /// Makes cards of the photos gathered.
  Future<void> _make() async {
    final gathered = _gathered;
    if (gathered == null) return;
    await _begin([
      for (final photo in gathered.photos.take(widget.imports.pickable))
        photo.taken,
    ]);
  }

  /// Chooses [page], or no longer; on a plan of one page at a time a second is
  /// not chosen, and that is said.
  void _choose(int page) {
    final chosen = _pages;
    if (chosen == null) return;
    if ((widget.imports.allowance?.single ?? false) &&
        chosen.isNotEmpty &&
        !chosen.contains(page)) {
      unawaited(_pastOnePage(page));
      return;
    }
    setState(() {
      if (!chosen.remove(page)) chosen.add(page);
    });
  }

  /// Says that the plan takes one page at a time, and chooses [page] too once
  /// one that takes several is bought there.
  Future<void> _pastOnePage(int page) async {
    if (!await _pastOne(pages: true) || !mounted) return;
    final chosen = _pages;
    if (chosen == null || chosen.length >= widget.imports.pickablePages) return;
    setState(() => chosen.add(page));
  }

  /// Says that the plan takes one photo at a time, and adds photos once one that
  /// takes several is bought there.
  Future<void> _pastOnePhoto() async {
    if (await _pastOne(pages: false) && mounted) await _addGathered();
  }

  /// Whether the plan takes several once that it does not is said.
  Future<bool> _pastOne({required bool pages}) async {
    final offer = ref.read(photoLimitOfferProvider);
    await showLimit(
      context,
      widget.imports,
      describeOneAtOnce(
        AppLocalizations.of(context),
        pages: pages,
        offered: offer != null,
      ),
      offer: offer,
    );
    return !(widget.imports.allowance?.single ?? true);
  }

  /// Makes cards of the pages chosen, in the file's order, once each is a
  /// picture; those the device cannot draw are said and chosen no longer, and
  /// nothing is sent.
  Future<void> _makeOfPages() async {
    final pdf = _pdf;
    final chosen = _pages;
    if (pdf == null || chosen == null || _preparing != null || _starting) {
      return;
    }
    final pages = chosen.toList()..sort();
    final drawn = <JpegPhoto>[];
    final not = <int>[];
    for (final (i, page) in pages.indexed) {
      setState(() => _preparing = i);
      try {
        drawn.add(await pdf.pages.draw(page, longSide: maxLongSide));
      } on PageNotDrawn {
        not.add(page);
      }
      if (!mounted) return;
    }
    setState(() {
      _preparing = null;
      chosen.removeAll(not);
    });
    if (not.isNotEmpty) {
      _say(AppLocalizations.of(context).pagesNotDrawn(not.join(', ')));
      return;
    }
    await _begin([for (final photo in drawn) () async => photo], pages: pages);
  }

  /// Begins a job of [picked], [pages] of a PDF where given. What the period
  /// leaves of several is asked first, so one left meanwhile makes none.
  Future<void> _begin(List<PickedPhoto> picked, {List<int>? pages}) async {
    final imports = widget.imports;
    final user = imports.user;
    if (user == null || _starting) return;
    setState(() => _starting = true);
    final allowance = picked.length > 1
        ? await imports.client.allowance()
        : null;
    if (!mounted || !_open) return;
    final job = imports.create(user, widget.deck);
    final failure = imports.user == user
        ? job.take(picked, allowance, pages: pages)
        : null;
    if (failure != null || imports.user != user) {
      setState(() {
        _starting = false;
        _letGo();
        _pages = null;
        _failure = failure;
        _stopped = (picked: picked, pages: pages);
      });
      return;
    }
    imports.attach(job);
    setState(() {
      _stopped = null;
      _starting = false;
      _letGo();
      _pages = null;
      _watch(job);
    });
  }

  /// Leaves the photos gathered, once the user confirms it where there are
  /// several to gather again.
  Future<void> _leaveGathered() async {
    final count = _gathered?.photos.length ?? 0;
    if (count > 1) {
      final l10n = AppLocalizations.of(context);
      final discard = await showAppConfirm(
        context,
        title: l10n.discardPhotosTitle,
        consequence: l10n.discardPhotosBody(count),
        confirmLabel: l10n.discardImport,
      );
      if (!discard || !mounted) return;
    }
    Navigator.of(context).pop();
  }

  void _watch(ImportJob? job) {
    _job?.removeListener(_jobChanged);
    _job = job;
    job?.addListener(_jobChanged);
  }

  /// Whether [job] holds only photos that failed, with no list: leaving it
  /// then dismisses it, as nothing is left to read (#690).
  static bool _failed(ImportJob job) =>
      job.list == null &&
      job.photos.isNotEmpty &&
      job.failures.length == job.photos.length;

  /// Whether the screen, still mounted, is not closing.
  bool get _open => ModalRoute.of(context)?.isActive ?? false;

  /// Closes the screen with [outcome], and what is open over it, where it was
  /// not closed meanwhile: the one below would close in its place.
  void _close([PhotoImportOutcome? outcome]) {
    if (!mounted || !_open) return;
    final screen = ModalRoute.of(context);
    Navigator.of(context)
      ..popUntil((route) => identical(route, screen))
      ..pop(outcome);
  }

  /// Ends the job once the screen is left with it failed, by the close, the
  /// system back or the edge swipe; a job still reading goes on.
  void _popped() {
    final job = _job;
    if (job == null || !_failed(job)) return;
    _watch(null);
    unawaited(widget.imports.end(job));
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving && (_gathered?.photos.length ?? 0) < 2,
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) return _popped();
      if (!_saving) unawaited(_leaveGathered());
    },
    child: _view(context),
  );

  Widget _view(BuildContext context) {
    if (_gathered case final gathered?) {
      return ListenableBuilder(
        listenable: widget.imports,
        builder: (context, _) => GatherView(
          gathered: gathered,
          allowance: widget.imports.allowance,
          most: widget.imports.pickable,
          starting: _starting,
          onClose: () => unawaited(_leaveGathered()),
          onAdd: _addGathered,
          onMake: _make,
          onPastOne: _pastOnePhoto,
        ),
      );
    }
    if ((_pdf, _pages) case (final pdf?, final pages?)) {
      return ListenableBuilder(
        listenable: widget.imports,
        builder: (context, _) => PagesView(
          pdf: pdf,
          chosen: pages,
          allowance: widget.imports.allowance,
          most: widget.imports.pickablePages,
          preparing: _preparing,
          starting: _starting,
          onClose: () => Navigator.of(context).pop(),
          onChoose: _choose,
          onMake: _makeOfPages,
        ),
      );
    }
    final decks = ref.watch(_decksProvider);
    final job = _job;
    final target = switch (decks) {
      AsyncData(:final value) => value.where((deck) => deck.id == _target),
      _ => const <Deck>[],
    }.firstOrNull;
    final l10n = AppLocalizations.of(context);
    final failure = job == null
        ? _failure
        : _failed(job)
        ? sharedFailure(job.failures)
        : null;
    if (failure != null) {
      final images = [
        for (final photo in job?.photos ?? const <JobPhoto>[])
          job?.imageOf(photo),
      ];
      return FailureView(
        failure: failure,
        pdf: _ofPdf,
        // "직접 입력" adds to a note, so a new one has none.
        writes: _target != null,
        unread: switch (job) {
          null => null,
          ImportJob(pdf: false, photos: [_]) => l10n.photoUnread,
          _ => SourceWords.of(l10n, job.photos).notRead(job.photos.length),
        },
        image: images.firstOrNull,
        onOpenPhoto: () => showPhotoViewer(
          context,
          images,
          0,
          words: SourceWords.of(l10n, job?.photos ?? const []),
        ),
        actions: _ways(l10n, failure),
      );
    }
    if (job == null) return const Scaffold();
    final list = job.list;
    if (job.reading && (list == null || !_showCards)) {
      return MakingView(
        job: job,
        onClose: () => Navigator.of(context).pop(),
        onCancel: _cancel,
        onShowCards: () => setState(() => _showCards = true),
      );
    }
    if (list == null) return const Scaffold();
    return ImportListView(
      job: job,
      list: list,
      decks: decks.value ?? const [],
      target: target,
      onTarget: (deck) => unawaited(job.chooseTarget(deck)),
      saving: _saving,
      onCancel: () =>
          job.reading ? Navigator.of(context).pop() : unawaited(_leave(job)),
      // A retake replaces a single photo; with several, photos are added.
      onRetake: job.photos.length == 1 && !job.reading && !_saving
          ? () => _retakeList(job)
          : null,
      retakeLabel: _retakeLabel(l10n),
      onReport: switch (ref.watch(cardReportProvider)) {
        final report? when list.rows.any((row) => row.savable) => () => report(
          context,
          [
            for (final section in list.sections)
              for (final row in section.rows)
                if (row.savable) row.cards(section.form).first,
          ],
        ),
        _ => null,
      },
      onAddPhotos:
          job.photos.length < maxPhotosPerImport &&
              !job.reading &&
              !job.pdf &&
              !_saving
          ? () => _addPhotos(job)
          : null,
      onEditCells: ref.watch(cardEditingProvider),
      onSave: () => _save(job, list),
      now: widget.imports.clock,
    );
  }

  /// The note the cards go into, or null for a new one: the job's once there
  /// is one, whose null is a new note chosen on the list.
  DeckId? get _target => switch (_job) {
    final job? => job.target,
    null => widget.deck,
  };

  /// Whether what is read are pages of a PDF.
  bool get _ofPdf => _pdf != null || (_job?.pdf ?? false);

  /// What reading something else in place of what was read is called: a PDF no
  /// longer open is picked again.
  String _retakeLabel(AppLocalizations l10n) => _pdf != null
      ? l10n.pickAnotherPage
      : _ofPdf
      ? l10n.pickAnotherFile
      : l10n.pickAnother;

  /// What can be done about [failure], the best way first, two at most.
  List<FailureAction> _ways(AppLocalizations l10n, PhotoImportFailure failure) {
    final job = _job;
    // The note's cards are added another way, leaving this screen.
    final deck = _target;
    final byHand = deck == null
        ? null
        : (
            label: l10n.createManually,
            onTap: () => _addInstead(AddByHandInstead(deck)),
          );
    final retake = isRetakeable(failure)
        ? (
            // Only the album is left where the camera cannot open.
            label: failure is CameraUnavailable
                ? l10n.photoAlbum
                : _retakeLabel(l10n),
            onTap: () => _retake(failure),
          )
        : null;
    final learnPlus = _learnPlus(failure);
    return switch (failure) {
      ExtractionUnavailable() => [
        ?byHand,
        if (deck != null)
          (
            label: l10n.spreadsheetPick,
            onTap: () => _addInstead(AddFromSpreadsheetInstead(deck)),
          ),
      ],
      PhotoLimitReached() => [
        if (learnPlus != null) (label: l10n.planLearnPlus, onTap: learnPlus),
        ?byHand,
      ],
      PhotoAccessDenied() => [
        (label: l10n.openSettings, onTap: _openSettings),
        ?retake,
      ],
      NoCardsFound() => [?retake, ?byHand],
      _ => [
        if (job != null && isRetryable(failure)) ...[
          (label: l10n.reread, onTap: job.retryFailed),
          (
            label: _ofPdf ? _retakeLabel(l10n) : l10n.imageRetake,
            onTap: () => _retake(failure),
          ),
        ] else
          ?retake,
      ],
    };
  }

  /// The cards [job] has read and would be lost by ending it.
  int _cardsAtStake(ImportJob job) => job.list?.cardCount ?? 0;

  /// Ends [job] and closes the screen, once the user confirms discarding the
  /// cards it holds.
  Future<void> _leave(ImportJob job) async {
    if (!await _discardConfirmed(_cardsAtStake(job)) || !mounted) return;
    _watch(null);
    await widget.imports.end(job);
    _close();
  }

  /// Ends the job, once the user confirms discarding the cards it holds, and
  /// leaves the screen with [outcome], another way to add the note's cards.
  Future<void> _addInstead(PhotoImportOutcome outcome) async {
    final job = _job;
    if (job != null) {
      if (!await _discardConfirmed(_cardsAtStake(job)) || !mounted) return;
      _watch(null);
      await widget.imports.end(job);
    }
    _close(outcome);
  }

  /// Sends no more photos: those not sent yet are left out, and the list
  /// shows, which those being read still join; with none read, the job ends,
  /// as [_leave] does.
  Future<void> _cancel() async {
    final job = _job;
    if (job == null) return;
    if (job.list != null) {
      setState(() => _showCards = true);
      job.dropWaiting();
      return;
    }
    await _leave(job);
  }

  /// Takes another photo in place of [job]'s, once the user confirms
  /// discarding its cards.
  Future<void> _retakeList(ImportJob job) async {
    if (await _discardConfirmed(_cardsAtStake(job)) && mounted) {
      await _retake(null);
    }
  }

  /// Whether [count] cards may go: at once when there are none, else as the
  /// user answers, since reading the photos again counts against the plan's
  /// limit again.
  Future<bool> _discardConfirmed(int count) async {
    if (count == 0) return true;
    final l10n = AppLocalizations.of(context);
    return showAppConfirm(
      context,
      title: l10n.discardImportTitle,
      consequence: _ofPdf
          ? l10n.discardPdfBody(count)
          : l10n.discardImportBody(count, switch (widget.imports.allowance) {
              ExtractionAllowance(limit: _?, :final period) => period.name,
              _ => 'unknown',
            }),
      confirmLabel: l10n.discardImport,
    );
  }

  /// Goes back to the PDF's pages, picking it again where it is open no more; a
  /// cancel leaves the screen as it was.
  Future<void> _retakePages() async {
    final pdf =
        _pdf ??
        await pickPdf(
          context,
          widget.imports,
          onLearnPlus: ref.read(photoLimitOfferProvider),
          offeredMegabytes: ref.read(offeredPdfProvider),
        );
    if (pdf == null) return;
    if (!mounted) return pdf.close();
    final job = _job;
    _watch(null);
    if (job != null) await widget.imports.end(job);
    if (!mounted) return identical(pdf, _pdf) ? null : pdf.close();
    setState(() {
      _failure = null;
      _stopped = null;
      _pdf = pdf;
      _pages = {};
    });
    unawaited(widget.imports.readAllowance());
  }

  /// Gathers other photos in place of those there are, or goes back to a PDF's
  /// pages; a cancel leaves the screen as it was.
  Future<void> _retake(PhotoImportFailure? failure) async {
    if (_ofPdf) return _retakePages();
    final take = await _askForPhotos(
      AppLocalizations.of(context).photosFrom,
      widget.imports.pickable,
      from: failure is CameraUnavailable ? PhotoOrigin.album : null,
    );
    if (take == null || !mounted) return;
    final job = _job;
    _watch(null);
    if (job != null) await widget.imports.end(job);
    if (!mounted) return;
    setState(() {
      _stopped = null;
      switch (take) {
        case _Taken(:final failure):
          _failure = failure;
        case _Picked(:final picked):
          _failure = null;
          _gather(picked);
      }
    });
  }

  /// Takes photos, up to [limit], [from] the camera or the album, or, where it
  /// is null, from what a sheet under [title] is answered; null once cancelled.
  Future<_Take?> _askForPhotos(
    String title,
    int limit, {
    PhotoOrigin? from,
  }) async {
    final origin = from ?? await showPhotoOrigins(context, title: title);
    if (origin == null || !mounted) return null;
    return _takePhotos(widget.imports.photos, origin, limit);
  }

  /// Adds photos to those gathered.
  Future<void> _addGathered() async {
    final gathered = _gathered;
    if (gathered == null) return;
    switch (await _askForPhotos(
      AppLocalizations.of(context).gatherAdd,
      widget.imports.pickable - gathered.photos.length,
    )) {
      case _Taken(:final failure):
        _showImportFailure(failure);
      case _Picked(:final picked) when identical(gathered, _gathered):
        gathered.add(picked);
      case _:
        return;
    }
  }

  /// Opens the offer of a higher limit when [failure] is the limit and the
  /// app makes one; otherwise null.
  VoidCallback? _learnPlus(PhotoImportFailure failure) {
    final offer = ref.watch(photoLimitOfferProvider);
    if (failure is! PhotoLimitReached || offer == null) return null;
    return () => offer(context);
  }

  /// Goes on with what the plan before stopped, now that a higher one is no
  /// longer offered, as once it is bought: what the plan lets through is read
  /// again, and where photos are left, those the limit stopped are read.
  Future<void> _goOn() async {
    if (!await widget.imports.readLeft() || !mounted || !_open) return;
    if (_job case final job?) {
      job.retryLimited();
    } else if (_stopped case (:final picked, :final pages)) {
      await _begin(picked, pages: pages);
    }
  }

  Future<void> _openSettings() async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    if (!await widget.imports.photos.openSettings()) {
      messenger.showSnackBar(AppNotice(l10n.settingsNotOpened));
    }
  }

  /// Takes more photos into [job]'s list, up to [maxPhotosPerImport] in all; a
  /// cancel leaves the list as it was.
  Future<void> _addPhotos(ImportJob job) async {
    final take = await _askForPhotos(
      AppLocalizations.of(context).addPhotos,
      min(widget.imports.pickable, maxPhotosPerImport - job.photos.length),
    );
    switch (take) {
      case null:
        return;
      case _Taken(:final failure):
        _showImportFailure(failure);
      case _Picked(:final picked):
        if (await job.add(picked) case final failure?) {
          _showImportFailure(failure);
        }
    }
  }

  void _showImportFailure(PhotoImportFailure failure) {
    if (!mounted) return;
    _say(describePhotoImportFailure(AppLocalizations.of(context), failure));
  }

  void _say(String words) =>
      ScaffoldMessenger.of(context).showSnackBar(AppNotice(words));

  Future<void> _save(ImportJob job, ImportList list) async {
    if (_saving) return;
    final l10n = AppLocalizations.of(context);
    final AddTarget target;
    if (job.target case final deck?) {
      target = AddToDeck(deck);
    } else {
      final name = await showNameSheet(
        context,
        title: l10n.newDeck,
        action: l10n.create,
      );
      if (name == null || !mounted) return;
      target = AddToNewDeck(name);
    }
    setState(() => _saving = true);
    try {
      final result = await ref
          .read(deckRepositoryProvider)
          .addCards(target, list.toImport());
      await job.savedInto(result.deck.id);
      // The cards are saved; a form that cannot be stored says so and is
      // used only until the app closes.
      try {
        await widget.imports.preferences.setString(
          photoImportFormsKey,
          job.forms.remember(list, result.deck.id),
        );
      } on Exception catch (cause) {
        _showDeckFailure(StorageFailure(cause));
      }
      _watch(null);
      await widget.imports.end(job);
      // A new deck is offered 노트 꾸미기 once it exists, as one made by hand
      // is; dismissing the sheet keeps the cover it has.
      if (target is AddToNewDeck && mounted) {
        await showDeckAppearanceSheet(context, deck: result.deck);
      }
      _close(PhotoImportSaved(result.deck));
    } on DeckFailure catch (failure) {
      _showDeckFailure(failure);
    } finally {
      // One that closes stays still until it is gone.
      if (mounted && _open) setState(() => _saving = false);
    }
  }

  void _showDeckFailure(DeckFailure failure) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      AppNotice(describeFailure(AppLocalizations.of(context), failure)),
    );
  }
}
