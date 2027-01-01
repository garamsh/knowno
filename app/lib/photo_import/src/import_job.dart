import 'dart:async';
import 'dart:convert';
import 'dart:io' show FileSystemException;
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../account/account.dart';
import '../../deck/deck.dart';
import '../../refinement/refinement.dart';
import 'candidate_json.dart';
import 'extraction_client.dart';
import 'failure.dart';
import 'failure_message.dart';
import 'import_list.dart';
import 'import_list_json.dart';
import 'import_refinement.dart';
import 'job_store.dart';
import 'photo.dart';
import 'photo_source.dart';
import 'unread_place.dart';

/// The most photos one import reads, the first pick and every later one
/// together.
const maxPhotosPerImport = 50;

/// The most photos read at once; the rest wait their turn.
const photosReadAtOnce = 3;

/// How often a photo the function had no room for is sent again by itself.
const timesSentAgain = 2;

/// The widest a thumbnail is decoded, in pixels, whatever it is drawn at.
const thumbnailDecodeWidth = 192;

/// Where one photo of a job stands.
sealed class PhotoState {
  const PhotoState();
}

/// Waiting to be prepared, or for its turn to be read.
final class PhotoWaiting extends PhotoState {
  const PhotoWaiting();
}

/// Being read by `extract-cards`.
final class PhotoReading extends PhotoState {
  const PhotoReading();
}

/// Read, with the cards found on it.
final class PhotoRead extends PhotoState {
  const PhotoRead(this.cards);

  final List<CandidateCard> cards;
}

/// Not read, for [failure].
final class PhotoFailed extends PhotoState {
  const PhotoFailed(this.failure);

  final PhotoImportFailure failure;
}

/// One photo of a job: prepared into the job's store, where it waits for its
/// turn, so no more than a few photos are ever held in memory.
final class JobPhoto {
  JobPhoto._pending(PickedPhoto this._prepare, {this.page});

  JobPhoto._stored(this._kept, {this.page});

  /// The page of a PDF it is, by its number in the file; null for a photo.
  final int? page;

  /// Prepares the photo; null once it is kept in the store.
  PickedPhoto? _prepare;

  /// The photo's key in the store and its size; null until it is kept.
  ({String key, int width, int height})? _kept;

  PhotoState state = const PhotoWaiting();

  /// Whether its cards are in the job's list.
  bool _listed = false;

  /// Whether it is of the photos read together now.
  bool _current = true;

  /// The cards read off the page so far, before it is read to its end.
  List<CandidateCard> _readSoFar = const [];

  /// The sets the function made of the cards, one for each time the page was
  /// read from its start; none where it gave none, and the cards are then not
  /// refined.
  List<String> _sets = const [];

  /// What the function could not read of the photo, without what the user has
  /// written by hand since.
  List<UnreadPlace> get unread => _unread;
  List<UnreadPlace> _unread = const [];

  /// Whether more of the page was left unread, which reading it again does not
  /// change.
  bool get cut => _cut;
  bool _cut = false;

  /// Whether a place of it was ever not read, or it was read again, by either of
  /// which it was not read whole. Nothing takes it back.
  bool get readShort => _readShort;
  bool _readShort = false;

  /// The photo's size in pixels; null until it is kept.
  Size? get size => switch (_kept) {
    (key: _, :final width, :final height) => Size(
      width.toDouble(),
      height.toDouble(),
    ),
    null => null,
  };

  /// The cursor to read the page on from; null to read it from the start.
  String? _cursor;

  Completer<void>? _cancel;

  /// What it ends as with the cards read so far, no more of it being read.
  PhotoRead _endHere() {
    _cursor = null;
    _cut = true;
    return PhotoRead(_readSoFar);
  }

  /// Whether the function reads the photo no more: it was read again, or that was
  /// refused for good.
  bool _rereadOver = false;

  /// Whether it was read again, which is once for each.
  bool _reread = false;

  /// How often in a row the function had no room for it.
  int _busy = 0;

  /// Whether it waits, still as one being read, to be sent once the job's rest
  /// is over, and the timer that then sends it.
  bool _held = false;
  Timer? _sending;

  /// Gives up the sending it waits for.
  void _letGo() {
    _held = false;
    _sending?.cancel();
    _sending = null;
  }
}

/// What reading a photo again replaced, for the way back.
final class PhotoReread {
  PhotoReread._(this.photo, this.cards, this._list)
    : _state = photo.state,
      _unread = photo._unread,
      _cut = photo._cut;

  final JobPhoto photo;

  /// How many cards the photo has since.
  final int cards;

  final ReplacedPhoto _list;
  final PhotoState _state;
  final List<UnreadPlace> _unread;
  final bool _cut;

  void _undo() {
    _list.undo();
    photo
      ..state = _state
      .._unread = _unread
      .._cut = _cut;
  }
}

/// Rows of a list being refined.
final class RefiningRows {
  RefiningRows._(this._result, this.waiting);

  /// What the refinement did so far.
  final ImportRefinement _result;

  RefineAsk get ask => _result.ask;

  /// The rows whose cards have no answer yet. The user may still change them,
  /// and what they make of them stands.
  final Set<ImportRow> waiting;

  final _cancel = Completer<void>();
}

/// One photo import, from the photos picked to the cards saved. It belongs
/// to the app rather than to a screen: it reads at most [photosReadAtOnce]
/// photos at a time, in pick order, while the user is anywhere in the app,
/// and keeps its photos and every photo's cards in [ImportJobStore] after
/// each change, so a closed app resumes it. A photo once read is never sent
/// again.
final class ImportJob extends ChangeNotifier {
  ImportJob({
    required this.owner,
    required this.target,
    required this._client,
    required this._store,
    required this._decks,
    required this.forms,
    required this._refiner,
    required this._newId,
  });

  /// Whose job it is: the account that picked its photos, to whom alone it is
  /// shown.
  final UserId owner;

  final ExtractionClient _client;

  /// Refines the list's cards; null while the app has no client for it.
  final RefineClient? _refiner;

  /// Names a 칸 the device keeps before a deck does.
  final String Function() _newId;
  final ImportJobStore _store;
  final DeckRepository _decks;

  /// The section forms the device remembers, applied to the list per deck.
  final SectionForms forms;

  /// The deck the cards go into; null for a new deck.
  DeckId? target;

  /// Every photo, in pick order.
  final photos = <JobPhoto>[];

  /// The cards of every photo read so far, once the first is read. The cards of
  /// a photo join it as soon as it is read, in the photo's place.
  ImportList? list;

  /// How many photos the period's limit left when it cut the last pick, and
  /// the period; null when it cut nothing.
  ({int count, LimitPeriod period})? limitLeft;

  /// Restored from the device with photos still to read, waiting for the
  /// user to resume or discard it.
  bool paused = false;

  /// A failure to read the deck's cards, for the screen to show once.
  DeckFailure? deckFailure;

  var _ended = false;
  var _preparing = false;

  /// The waits the function asked for that are not over: while there is one,
  /// the job sends nothing.
  final _rests = <Timer>{};
  final _random = Random();

  /// The photos read together now, those of them already in [list] among them;
  /// once none is left to read, those that failed.
  List<JobPhoto> get batch => [
    for (final photo in photos)
      if (photo._current) photo,
  ];

  /// The photos [list] was made of, in its order.
  List<JobPhoto> get listed => [
    for (final photo in photos)
      if (photo._listed) photo,
  ];

  /// Whether photos are being read or wait to be.
  bool get reading =>
      photos.any((photo) => !photo._listed && photo.state is! PhotoFailed);

  /// Whether the photos are pages of a PDF.
  bool get pdf => photos.any((photo) => photo.page != null);

  /// The photos that failed.
  List<JobPhoto> get failed => [
    for (final photo in photos)
      if (photo.state is PhotoFailed) photo,
  ];

  /// Why each of [failed] was not read.
  List<PhotoImportFailure> get failures => [
    for (final photo in photos)
      if (photo.state case PhotoFailed(:final failure)) failure,
  ];

  /// Whether the job holds nothing: no photo, and no list.
  bool get empty => photos.isEmpty && list == null;

  /// The photos of the batch read so far.
  int get read => batch.where((photo) => photo.state is PhotoRead).length;

  /// [photo]'s image, drawn at most [width] wide; null until it is kept.
  ImageProvider? imageOf(JobPhoto photo, {int? width}) => switch (photo._kept) {
    (:final key, width: _, height: _) => _store.image(key, width: width),
    null => null,
  };

  /// Adds [picked] to the list's photos as [take] does, by the period's limit
  /// as it is now.
  Future<PhotoLimitReached?> add(List<PickedPhoto> picked) async =>
      take(picked, await _client.allowance());

  /// Adds [picked] to the batch and starts reading, as many as [allowance]
  /// leaves: with none left it returns [PhotoLimitReached] and adds nothing;
  /// with fewer left than picked, only the first ones are added and [limitLeft]
  /// says so. Where no limit applies, or it is not known, every photo is added.
  /// Those that are pages of a PDF come with their numbers, [pages].
  PhotoLimitReached? take(
    List<PickedPhoto> picked,
    ExtractionAllowance? allowance, {
    List<int>? pages,
  }) {
    if (_ended) return null;
    var take = picked;
    limitLeft = null;
    if (allowance case ExtractionAllowance(
      limit: final limit?,
      :final period,
      left: final left?,
    )) {
      if (left == 0) return PhotoLimitReached(limit: limit, period: period);
      if (left < picked.length) {
        take = picked.take(left).toList();
        limitLeft = (count: left, period: period);
      }
    }
    if (photos.isEmpty) _store.claim(this);
    photos.addAll([
      for (final (i, photo) in take.indexed)
        JobPhoto._pending(photo, page: pages?[i]),
    ]);
    _changed();
    return null;
  }

  /// Starts reading again a job restored with photos still to read.
  void resume() {
    paused = false;
    _changed();
  }

  /// Reads again, in pick order, every photo of the batch whose failure
  /// [isRetryable]; a photo read or waiting is left as it is.
  void retryFailed() => _retry(isRetryable);

  /// Reads the photos the period's limit stopped, once the plan leaves more.
  void retryLimited() => _retry((failure) => failure is PhotoLimitReached);

  void _retry(bool Function(PhotoImportFailure failure) again) {
    for (final photo in batch) {
      if (photo.state case PhotoFailed(:final failure) when again(failure)) {
        photo.state = const PhotoWaiting();
      }
    }
    _changed();
  }

  /// Whether a photo waits that was not sent yet, or that is to be sent again.
  bool get waiting => photos.any((photo) => photo._held || _unsent(photo));

  /// Whether [photo] waits and the function has seen nothing of it.
  static bool _unsent(JobPhoto photo) =>
      photo.state is PhotoWaiting && photo._cursor == null;

  /// Leaves out the photos not sent yet, which then count for nothing. Those
  /// sent are counted already: they are read on, and their cards join [list].
  /// One the function had no room for is not sent again: it is left out, or,
  /// where a part of its page was read, ends with those cards.
  void dropWaiting() {
    for (final photo in photos.where((photo) => photo._held)) {
      photo
        .._letGo()
        ..state = const PhotoWaiting();
      if (photo._cursor != null) photo.state = photo._endHere();
    }
    photos.removeWhere(_unsent);
    _changed();
  }

  /// Leaves out every photo not in [list], none of which is being read: a
  /// restored job's that the user does not resume.
  void dropUnread() {
    photos.removeWhere((photo) => !photo._listed);
    _changed();
  }

  /// Leaves out the photos that failed; those being read go on.
  void dropFailed() {
    photos.removeWhere((photo) => photo.state is PhotoFailed);
    _changed();
  }

  /// Saves into [deck] from now on, with the rows checked against its keys
  /// and the forms it remembers applied.
  Future<void> chooseTarget(DeckId? deck) async {
    target = deck;
    notifyListeners();
    final existing = await _existingKeys(deck);
    if (_ended || target != deck) return;
    if (list case final list?) {
      list.existingKeys = existing;
      if (deck != null) forms.applyTo(list, deck);
    }
    _listChanged();
  }

  /// Keeps [list] as the user changed it in place, in one write with what they
  /// change in the next half second, since each writes the whole of it.
  void listEdited() {
    if (_ended) return;
    notifyListeners();
    _soon ??= Timer(const Duration(milliseconds: 500), _keep);
  }

  /// The write [listEdited] waits to begin; null while it waits for none.
  Timer? _soon;

  /// Begins the write that [listEdited] waits for, if any: the app may be closed
  /// next.
  void keepNow() {
    if (_soon != null) _keep();
  }

  void _listChanged() {
    if (_ended) return;
    notifyListeners();
    _keep();
  }

  /// What the user may refine; null while it is not read, or cannot be, when
  /// nothing is offered.
  RefineAllowance? refineAllowance;

  /// The refinement under way; null while there is none.
  RefiningRows? refining;

  /// The last refinement that changed the list, which [undoRefinement] takes
  /// back; null once it has, or before any. The device does not keep it.
  ImportRefinement? refined;

  /// The refinement asked for last, whatever it did; null before any, and once
  /// one is taken back.
  ImportRefinement? lastRefinement;

  /// Why [lastRefinement] ended short, whatever it had changed by then; null
  /// when it did not.
  RefineFailure? refineFailure;

  /// Asks again for what [lastRefinement] was asked for.
  Future<void> Function()? _askAgain;

  /// The photo a place was last written for by hand, with the places it had:
  /// [refined]'s, for the undo.
  (JobPhoto, List<UnreadPlace>)? _written;

  /// Which of the list's photos may be read again; null while it is not read,
  /// or cannot be, when nothing is offered.
  RereadAllowance? rereadAllowance;

  /// The photo being read again; null while none is.
  JobPhoto? get rereading => _rereading?.photo;
  ({JobPhoto photo, Completer<void> cancel})? _rereading;

  /// The last change of the list where that was a photo read again, which
  /// [undoReread] takes back; null once it has, or once the cards were refined
  /// or a photo's added since. The device does not keep it.
  PhotoReread? reread;

  /// The photo last asked to be read again, and why it was not; null when it
  /// was.
  ({JobPhoto photo, PhotoImportFailure failure})? rereadFailure;

  /// Whether the list waits for an answer that changes its cards.
  bool get changing => refining != null || rereading != null;

  /// Whether [photo] may be read again.
  bool canReread(JobPhoto photo) => switch (rereadAllowance) {
    final allowance? =>
      allowance.open &&
          !photo._rereadOver &&
          allowance.available.contains(photo._sets.lastOrNull),
    null => false,
  };

  /// Whether [photo] was read again, and so may not be once more.
  bool rereadAlready(JobPhoto photo) =>
      !canReread(photo) &&
      (photo._reread ||
          (rereadAllowance?.done.contains(photo._sets.lastOrNull) ?? false));

  /// Whether [photo] could be read again but for the month's limit.
  bool rereadsUsedUp(JobPhoto photo) => switch (rereadAllowance) {
    (:final open, leftMonth: 0, :final done, available: _) =>
      open &&
          !photo._rereadOver &&
          photo._sets.isNotEmpty &&
          !done.contains(photo._sets.last),
    _ => false,
  };

  /// Reads [photo] again and puts the cards found in the place of all it has in
  /// [list]; on a failure those stay. It counts as no photo. Nothing is done
  /// while another answer is waited for, or where [canReread] says no.
  Future<void> rereadPhoto(JobPhoto photo) async {
    final list = this.list;
    final kept = photo._kept;
    if (list == null ||
        kept == null ||
        changing ||
        reading ||
        !canReread(photo)) {
      return;
    }
    final run = _rereading = (photo: photo, cancel: Completer<void>());
    rereadFailure = null;
    lastRefinement = null;
    refineFailure = null;
    notifyListeners();
    Extracted? read;
    PhotoImportFailure? failure;
    try {
      read = await _client.reread(
        JpegPhoto.stored(await _store.photo(kept.key), kept.width, kept.height),
        set: photo._sets.last,
        cancel: run.cancel.future,
      );
    } on PhotoImportFailure catch (refused) {
      failure = refused;
    }
    if (!identical(_rereading, run)) return;
    _rereading = null;
    if (read != null) {
      _replace(list, photo, read);
      photo
        .._rereadOver = true
        .._reread = true;
    } else if (failure != null) {
      rereadFailure = (photo: photo, failure: failure);
      photo._rereadOver = failure is RereadRefused;
    }
    _listChanged();
    if (read != null ||
        failure is RereadRefused ||
        failure is RereadLimitReached) {
      await _readRereadAllowance();
    }
  }

  /// Puts what was [read] of [photo] into [list] in the place of what was.
  void _replace(ImportList list, JobPhoto photo, Extracted read) {
    final at = listed.indexOf(photo);
    final forms = {
      for (final section in list.sectionsOf(at)) section.formKey: section.form,
    };
    final before = list.replacePhoto(at, read.cards, cardsOf: _cardsOf);
    reread = PhotoReread._(
      photo,
      list
              .sectionsOf(at)
              .fold(0, (count, section) => count + section.rows.length) +
          list.sharedOf(at),
      before,
    );
    photo
      ..state = PhotoRead(read.cards)
      .._readShort = true
      .._unread = read.unread
      .._cut = read.cut;
    refined = null;
    _written = null;
    if (target case final deck?) {
      this.forms.applyTo(list, deck, sections: list.sectionsOf(at));
    }
    for (final section in list.sectionsOf(at)) {
      section.form = forms[section.formKey] ?? section.form;
    }
  }

  /// The cards the photo counted [photo] in the list gave.
  List<CandidateCard> _cardsOf(int photo) => switch (listed[photo].state) {
    PhotoRead(:final cards) => cards,
    _ => const [],
  };

  /// Waits no longer for the photo being read again, whose cards stay.
  void stopRereading() {
    final run = _rereading;
    if (run == null) return;
    _rereading = null;
    run.cancel.complete();
    notifyListeners();
    unawaited(_readRereadAllowance());
  }

  /// Takes [reread] back: the photo has the cards it had, as they were then. It
  /// is read again no more.
  void undoReread() {
    final reread = this.reread;
    if (reread == null || changing) return;
    reread._undo();
    this.reread = null;
    rereadFailure = null;
    lastRefinement = null;
    refineFailure = null;
    _listChanged();
  }

  /// Reads which photos of [list] may be read again; what was read last stays
  /// where it cannot be read.
  Future<void> _readRereadAllowance() async {
    final sets = [for (final photo in listed) ?photo._sets.lastOrNull];
    if (list == null || sets.isEmpty || _ended) return;
    final allowance = await _client.rereadAllowance(
      sets.sublist(max(0, sets.length - maxRereadSets)),
    );
    if (_ended || allowance == null) return;
    rereadAllowance = allowance;
    notifyListeners();
  }

  /// Whether refining is open to the user.
  bool get refineOpen => refineAllowance?.open ?? false;

  /// Whether the list's cards were refined as often as the plan lets them.
  bool get refineUsedUp =>
      refineFailure is RefineLimitReached ||
      refineFailure is RefineMonthLimitReached ||
      switch (refineAllowance) {
        (setLimit: final int limit, used: final int used, open: _, notes: _) =>
          used >= limit,
        _ => false,
      };

  /// Asks again for the refinement that failed last.
  Future<void> retryRefinement() async => _askAgain?.call();

  /// Whether [photo]'s cards can be refined, and more made of it.
  bool canRefine(JobPhoto photo) => refineOpen && photo._sets.isNotEmpty;

  /// The rows a refinement of no rows in particular takes: those included, of
  /// photos whose cards can be refined.
  Iterable<ImportRow> get refinableRows sync* {
    final list = this.list;
    if (list == null) return;
    final listed = this.listed;
    for (final section in list.sections) {
      if (!canRefine(listed[section.photo])) continue;
      yield* section.rows.where((row) => list.isIncluded(row, section));
    }
  }

  /// Does [ask] to [rows]' cards, [refinableRows]' unless given, and puts what
  /// comes back into [list], one request after another where one cannot hold
  /// them, for an ask other than [MakeMore], which [makeMore] does. The user
  /// may go on changing the list meanwhile, but not start another refinement:
  /// asked while one is under way, or with no card to send, it does nothing.
  Future<void> refine(RefineAsk ask, {Iterable<ImportRow>? rows}) async {
    final list = this.list;
    if (list == null) return;
    final sent = (rows ?? refinableRows)
        .where((row) => row.savable && canRefine(_photoOf(list, row)))
        .toList();
    _askAgain = () => refine(ask, rows: rows);
    await _refine(
      ask,
      refineBatches(sent, (row) => row.cards(list.sectionOf(row).form)),
    );
  }

  /// Makes more cards from [photo], none the list already holds: from the whole
  /// of it, or, with [written], from what the user wrote of [place], which is
  /// then no longer unread once cards came of it. The new cards go to the end
  /// of its rows. It counts as no photo.
  Future<void> makeMore(
    JobPhoto photo, {
    UnreadPlace? place,
    String? written,
  }) async {
    final list = this.list;
    if (list == null || changing || !canRefine(photo)) return;
    _askAgain = () => makeMore(photo, place: place, written: written);
    final RefineMaterial material;
    if (written case final text?) {
      material = TextMaterial(text);
    } else {
      try {
        material = PhotoMaterial(await _store.photo(photo._kept!.key));
      } on PhotoNotKept catch (failure) {
        lastRefinement = ImportRefinement(
          list,
          const MakeMore(TextMaterial('')),
        );
        refineFailure = RefineServiceFailed('$failure');
        rereadFailure = null;
        notifyListeners();
        return;
      }
    }
    // The list may have gone, or a refinement started, during the read.
    if (_ended || !identical(this.list, list)) return;
    await _refine(
      MakeMore(material),
      [
        [...list.rows.where((row) => row.savable)],
      ],
      photo: photo,
      place: place,
    );
  }

  /// Stops the refinement under way; what it changed so far stays.
  void stopRefining() {
    final run = refining;
    if (run == null) return;
    refining = null;
    run._cancel.complete();
    notifyListeners();
  }

  /// Takes [refined] back, stopping it first while it is under way.
  void undoRefinement() {
    final refined = this.refined;
    if (refined == null) return;
    if (identical(refining?._result, refined)) stopRefining();
    refined.undo();
    if (_written case (final photo, final unread)) photo._unread = unread;
    this.refined = null;
    lastRefinement = null;
    refineFailure = null;
    rereadFailure = null;
    _written = null;
    _listChanged();
  }

  JobPhoto _photoOf(ImportList list, ImportRow row) =>
      listed[list.sectionOf(row).photo];

  /// Sends each of [batches] with [ask], one after another, since the function
  /// takes one at a time of a user. One that changed nothing, or that the
  /// model failed, does not keep the next from its turn; any other failure
  /// ends them.
  Future<void> _refine(
    RefineAsk ask,
    List<List<ImportRow>> batches, {
    JobPhoto? photo,
    UnreadPlace? place,
  }) async {
    final list = this.list;
    final refiner = _refiner;
    final rows = {for (final batch in batches) ...batch};
    if (list == null || refiner == null || changing || rows.isEmpty) {
      return;
    }
    final result = ImportRefinement(list, ask);
    final run = refining = RefiningRows._(result, rows);
    lastRefinement = result;
    refineFailure = null;
    rereadFailure = null;
    notifyListeners();
    RefineFailure? failure;
    for (final batch in batches) {
      // As the rows are by now, for those an undo has not taken back.
      final present = {...list.rows};
      final sent = ImportRefinement.cardsOf(
        list,
        batch.where(present.contains),
      );
      Refinement? answer;
      var stop = false;
      if (sent.isNotEmpty) {
        try {
          answer = await refiner.refine(
            [for (final card in sent) card.cells],
            ask,
            sets: _sets,
            cancel: run._cancel.future,
          );
        } on NothingToRefine catch (refused) {
          failure ??= refused;
        } on RefineModelFailed catch (refused) {
          failure = refused;
        } on RefineFailure catch (refused) {
          failure = refused;
          stop = true;
        }
      }
      if (!identical(refining, run)) return;
      if (answer != null) {
        result.apply(
          answer,
          sent,
          photo: photo == null ? null : listed.indexOf(photo),
        );
        _answered(answer, result, photo, place);
      }
      if (failure is RefineNotOpen) refineAllowance = null;
      run.waiting.removeAll(batch);
      _listChanged();
      if (stop) break;
    }
    refining = null;
    // A batch with nothing to change is no failure beside one that changed.
    refineFailure = failure is NothingToRefine && result.didChange
        ? null
        : failure;
    notifyListeners();
  }

  /// Takes note of what [answer], put into the list by [result], says beside
  /// its cards, and of [place] of [photo] once cards were made of it.
  void _answered(
    Refinement answer,
    ImportRefinement result,
    JobPhoto? photo,
    UnreadPlace? place,
  ) {
    if ((answer.use, refineAllowance) case (final use?, final allowance?)) {
      refineAllowance = (
        open: allowance.open,
        notes: allowance.notes,
        setLimit: use.limit,
        used: use.used,
      );
    }
    if (!result.didChange) return;
    if (!identical(refined, result)) {
      refined = result;
      reread = null;
      _written = null;
    }
    if (place == null || photo == null || result.added.isEmpty) return;
    _written = (photo, photo._unread);
    photo._unread = [
      for (final other in photo._unread)
        if (!identical(other, place)) other,
    ];
  }

  /// The newest sets of [list]'s photos, as many as a request may name.
  List<String> get _sets {
    final sets = [for (final photo in listed) ...photo._sets];
    return sets.sublist(max(0, sets.length - maxRefineSets));
  }

  /// Reads what the user may refine of [list], again after each change of its
  /// photos.
  Future<void> _readRefineAllowance() async {
    final sets = _sets;
    if (list == null || sets.isEmpty) return;
    final allowance = await _refiner?.allowance(sets: sets);
    if (_ended) return;
    refineAllowance = allowance;
    notifyListeners();
  }

  /// Stops every read and starts no other, and changes nothing from then on,
  /// whatever still arrives. The device keeps it as it is, for [restore].
  /// Completes once nothing more of it is written.
  Future<void> leave() async {
    if (_ended) return;
    keepNow();
    _stopReading(photos);
    for (final rest in _rests) {
      rest.cancel();
    }
    _rests.clear();
    stopRefining();
    _ended = true;
    stopRereading();
    await _writing;
    try {
      await _putting;
    } on PhotoNotKept {
      // Nothing was written.
    }
  }

  /// Leaves the job, and forgets it on the device, unless that keeps a later
  /// one; one left before is no longer the device's to forget.
  Future<void> end() async {
    if (_ended) return;
    _soon?.cancel();
    _soon = null;
    await leave();
    try {
      await _store.clear(of: this);
    } on FileSystemException {
      // Nothing reads it any more; the next job, or signing out, forgets it.
    }
  }

  /// Takes note on the device that the cards were saved into [deck], so a job
  /// left by an app closed before it [end]s does not save them into another.
  Future<void> savedInto(DeckId deck) async {
    target = deck;
    _keep();
    await _writing;
  }

  /// Cancels the reads in progress of [these], and those to be sent again.
  void _stopReading(Iterable<JobPhoto> these) {
    for (final photo in these) {
      photo._letGo();
      final cancel = photo._cancel;
      if (cancel != null && !cancel.isCompleted) cancel.complete();
    }
  }

  void _changed() {
    if (_ended) return;
    notifyListeners();
    _keep();
    if (paused) return;
    _prepareNext();
    _sendHeld();
    for (final photo in batch) {
      // Those the function had no room for go first.
      if (_rests.isNotEmpty || photos.any((photo) => photo._held)) break;
      if (batch.where((p) => p.state is PhotoReading).length >=
          photosReadAtOnce) {
        break;
      }
      if (photo.state is PhotoWaiting &&
          photo._kept != null &&
          photo._cancel == null) {
        unawaited(_read(photo));
      }
    }
    unawaited(_listRead());
  }

  /// Sends each photo held, once no rest is left, at a time of its own within
  /// 3 seconds, so that they do not arrive together.
  void _sendHeld() {
    if (_rests.isNotEmpty) return;
    for (final photo in photos) {
      if (!photo._held || photo._sending != null) continue;
      photo._sending = Timer(Duration(milliseconds: _random.nextInt(3001)), () {
        photo._sending = null;
        // Another was refused meanwhile.
        if (_rests.isNotEmpty) return;
        photo._held = false;
        unawaited(_read(photo));
        _changed();
      });
    }
  }

  /// Sends nothing for [wait].
  void _rest(Duration wait) {
    late final Timer rest;
    rest = Timer(wait, () {
      _rests.remove(rest);
      _changed();
    });
    _rests.add(rest);
  }

  /// The write of a photo into the store last begun.
  Future<void>? _putting;

  /// Prepares the next photo picked into the store, one at a time.
  void _prepareNext() {
    if (_preparing) return;
    final next = batch
        .where((photo) => photo._prepare != null && photo.state is PhotoWaiting)
        .firstOrNull;
    final prepare = next?._prepare;
    if (next == null || prepare == null) return;
    _preparing = true;
    unawaited(() async {
      try {
        final photo = await prepare();
        if (_ended) return;
        final putting = _putting = _store.putPhoto(photo.bytes);
        final key = await putting;
        next
          .._kept = (key: key, width: photo.width, height: photo.height)
          .._prepare = null;
      } on PhotoImportFailure catch (failure) {
        next.state = PhotoFailed(failure);
      } finally {
        _preparing = false;
      }
      _changed();
    }());
  }

  Future<void> _read(JobPhoto photo) async {
    final kept = photo._kept;
    if (kept == null) return;
    final cancel = photo._cancel = Completer<void>();
    photo.state = const PhotoReading();
    notifyListeners();
    PhotoState next;
    try {
      final jpeg = JpegPhoto.stored(
        await _store.photo(kept.key),
        kept.width,
        kept.height,
      );
      // A page the function leaves unread past a request's cards is read on
      // with its cursor, kept on the device after each answer (ADR 0138).
      do {
        if (_rests.isNotEmpty) {
          photo._held = true;
          notifyListeners();
          return;
        }
        final read = await _client.extract(
          jpeg,
          cursor: photo._cursor,
          cancel: cancel.future,
        );
        if (read == null) return;
        // Only a page's first answer says what of it was not read.
        if (photo._cursor == null) {
          photo
            .._unread = read.unread
            .._readShort = read.unread.isNotEmpty;
        }
        if (read.setId case final set? when !photo._sets.contains(set)) {
          photo._sets = [...photo._sets, set];
        }
        photo
          .._busy = 0
          .._readSoFar = _appended(photo._readSoFar, read.cards)
          .._cut = read.cut
          .._cursor = read.cursor;
        _keep();
      } while (photo._cursor != null && !_ended && photos.contains(photo));
      next = PhotoRead(photo._readSoFar);
    } on ExtractionBusy catch (busy) {
      // Nothing of the request was read, so it can be sent as it was.
      if (_ended || !photos.contains(photo)) return;
      _rest(busy.retryAfter);
      if (photo._busy < timesSentAgain) {
        photo
          .._busy += 1
          .._held = true;
        notifyListeners();
        return;
      }
      photo._busy = 0;
      next = _endOf(photo, busy);
    } on PhotoImportFailure catch (failure) {
      next = _endOf(photo, failure);
    } finally {
      photo._cancel = null;
    }
    if (_ended || !photos.contains(photo)) return;
    photo.state = next;
    _changed();
  }

  /// What reading [photo] ends as once [failure] stops it: a page read in part
  /// is counted already, so its cards stand and it is not sent again.
  static PhotoState _endOf(JobPhoto photo, PhotoImportFailure failure) =>
      photo._readSoFar.isEmpty ? PhotoFailed(failure) : photo._endHere();

  /// [read] followed by those of [more] whose front none of [read] has, as
  /// the function compares the fronts a request reads on past.
  static List<CandidateCard> _appended(
    List<CandidateCard> read,
    List<CandidateCard> more,
  ) {
    final fronts = {for (final card in read) CardKey.fromFront(card.front)};
    return [
      ...read,
      ...more.where((card) => !fronts.contains(CardKey.fromFront(card.front))),
    ];
  }

  /// Puts the cards of each photo read into the list, making it with the first,
  /// without waiting for the photos still being read. Once none is, what is
  /// left of the batch is what failed, to be read again or left out.
  Future<void> _listRead() async {
    if (_listing) return;
    bool isNew(JobPhoto photo) => photo.state is PhotoRead && !photo._listed;
    final added = photos.any(isNew);
    if (added) {
      _listing = true;
      final keys = list?.existingKeys ?? await _existingKeys(target);
      _listing = false;
      if (_ended) return;
      for (final photo in photos.where(isNew)) {
        if (photo.state case PhotoRead(:final cards)) _list(photo, cards, keys);
      }
    }
    final settled =
        !reading &&
        (limitLeft != null ||
            photos.any((photo) => photo._listed && photo._current));
    if (settled) {
      for (final photo in photos) {
        photo._current = !photo._listed;
      }
      limitLeft = null;
      unawaited(_readRefineAllowance());
      unawaited(_readRereadAllowance());
    }
    if (added) {
      _changed();
    } else if (settled) {
      notifyListeners();
    }
  }

  var _listing = false;

  /// Puts [cards] of [photo] into the list in the photo's place, making it
  /// against [keys] when it is the first.
  void _list(JobPhoto photo, List<CandidateCard> cards, Set<CardKey> keys) {
    final ImportList made;
    final List<ImportSection> sections;
    if (list case final existing?) {
      made = existing;
      final at = photos
          .takeWhile((other) => !identical(other, photo))
          .where((other) => other._listed)
          .length;
      sections = made.addPhoto(cards, at: at);
    } else {
      made = list = ImportList(cards, keys);
      sections = made.sections;
    }
    if (target case final deck?) {
      forms.applyTo(made, deck, sections: sections);
    }
    photo._listed = true;
    // What it put back would not know of this photo.
    reread = null;
  }

  /// The card keys [deck] holds; none for a new deck, or when they cannot be
  /// read, which [deckFailure] holds.
  Future<Set<CardKey>> _existingKeys(DeckId? deck) async {
    if (deck == null) return const {};
    try {
      return {for (final card in await _decks.listCards(deck)) card.cardKey};
    } on DeckFailure catch (failure) {
      deckFailure = failure;
      return const {};
    }
  }

  /// The write of the job's state under way; null while none is.
  Future<void>? _writing;

  /// Whether the job changed while [_writing] was under way.
  var _keepAgain = false;

  /// Writes the job to the store one write at a time: a change during a
  /// write is written once it ends, from the job as it is then, so the last
  /// state written is the latest.
  void _keep() {
    _soon?.cancel();
    _soon = null;
    if (_ended) return;
    if (_writing != null) {
      _keepAgain = true;
      return;
    }
    _writing = () async {
      do {
        _keepAgain = false;
        await _writeState();
      } while (_keepAgain);
      _writing = null;
    }();
  }

  /// Writes the job's owner and target, and each kept photo with its
  /// cards once read, or, before then, those read so far and its
  /// cursor; and the list with every change the user made to it. A photo not
  /// yet prepared is not kept.
  Future<void> _writeState() async {
    final state = jsonEncode({
      'version': 1,
      'owner': owner.value,
      'target': target?.value,
      'photos': [
        for (final photo in photos)
          if (photo._kept case (:final key, :final width, :final height))
            {
              if (photo._listed) 'listed': true,
              'key': key,
              'page': ?photo.page,
              'width': width,
              'height': height,
              if (photo._sets.isNotEmpty) 'sets': photo._sets,
              if (photo._cut) 'cut': true,
              if (photo._readShort) 'readShort': true,
              if (photo._unread.isNotEmpty)
                'unread': [for (final place in photo._unread) place.toJson()],
              if (photo.state case PhotoRead(:final cards))
                'cards': [for (final card in cards) encodeCandidate(card)]
              else if (photo._readSoFar.isNotEmpty) ...{
                'readSoFar': [
                  for (final card in photo._readSoFar) encodeCandidate(card),
                ],
                'cursor': ?photo._cursor,
              },
            },
      ],
      if (list case final list?)
        'list': encodeImportList(list, cardsOf: _cardsOf, newId: _newId),
    });
    try {
      await _store.writeState(state);
    } on Exception {
      // A job that cannot be kept still reads; only a resume is lost.
    }
  }

  /// The job [_store] keeps, as [_keep] wrote it: paused while it holds
  /// photos still to read, and with its list as the user left it, or, where the
  /// list was not kept or cannot be read, made again from the cards; null when
  /// none is kept. One that is not [owner]'s, that names no one or that cannot
  /// be read is no longer kept.
  static Future<ImportJob?> restore({
    required UserId owner,
    required ExtractionClient client,
    required ImportJobStore store,
    required DeckRepository decks,
    required SectionForms forms,
    required RefineClient? refiner,
    required String Function() newId,
  }) async {
    final String? state;
    try {
      state = await store.readState();
    } on Exception {
      return null;
    }
    if (state == null) return null;
    Object? json;
    try {
      json = jsonDecode(state);
    } on FormatException {
      // Not one of this owner's either.
    }
    if (json
        case {
          'version': 1,
          'owner': final String kept,
          'photos': final List<Object?> photos,
        }
        when kept == owner.value) {
      final target = switch (json['target']) {
        final String id => DeckId(id),
        _ => null,
      };
      final job = ImportJob(
        owner: owner,
        target: target,
        client: client,
        store: store,
        decks: decks,
        forms: forms,
        refiner: refiner,
        newId: newId,
      );
      for (final photo in photos) {
        if (photo is! Map<String, Object?>) continue;
        final stored = switch (photo) {
          {
            'key': final String key,
            'width': final int width,
            'height': final int height,
          } =>
            (key: key, width: width, height: height),
          _ => null,
        };
        if (stored != null) {
          final PhotoState state = switch (photo['cards']) {
            final List<Object?> cards => switch ([
              for (final card in cards) decodeCandidate(card),
            ]) {
              final decoded when decoded.every((card) => card != null) =>
                PhotoRead(decoded.whereType<CandidateCard>().toList()),
              _ => const PhotoWaiting(),
            },
            _ => const PhotoWaiting(),
          };
          final restored =
              JobPhoto._stored(
                  stored,
                  page: switch (photo['page']) {
                    final int page => page,
                    _ => null,
                  },
                )
                ..state = state
                .._sets = switch (photo['sets']) {
                  final List<Object?> sets => sets.whereType<String>().toList(),
                  _ => const [],
                }
                .._listed = photo['listed'] == true && state is PhotoRead
                .._cut = photo['cut'] == true
                .._unread = unreadPlaces(photo['unread']);
          restored._readShort =
              photo['readShort'] == true || restored._unread.isNotEmpty;
          // A page left unread past its cards goes on from its cursor; one
          // whose cards cannot be read back is read again from the start.
          if (photo['readSoFar'] case final List<Object?> cards
              when state is PhotoWaiting) {
            final decoded = [for (final card in cards) decodeCandidate(card)];
            if (decoded.every((card) => card != null)) {
              restored
                .._readSoFar = decoded.whereType<CandidateCard>().toList()
                .._cursor = switch (photo['cursor']) {
                  final String cursor => cursor,
                  _ => null,
                };
            }
          }
          job.photos.add(restored);
        }
      }
      if (job.photos.isEmpty) return _refused(store);
      store.claim(job);
      if (job.listed.isNotEmpty) {
        job.list = decodeImportList(
          json['list'],
          cards: [
            for (final photo in job.listed)
              if (photo.state case PhotoRead(:final cards)) cards,
          ],
          existingKeys: await job._existingKeys(target),
        );
      }
      for (final photo in job.photos) {
        if (job.list == null) photo._listed = false;
        photo._current = !photo._listed;
      }
      job.paused = job.photos.any((photo) => photo.state is! PhotoRead);
      job._changed();
      unawaited(job._readRefineAllowance());
      unawaited(job._readRereadAllowance());
      return job;
    }
    return _refused(store);
  }

  /// No job, what [store] keeps being forgotten.
  static Future<ImportJob?> _refused(ImportJobStore store) async {
    try {
      await store.clear();
    } on Exception {
      // It is asked for and refused again at the next open.
    }
    return null;
  }
}
