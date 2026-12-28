import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../account/account.dart';
import '../../deck/deck.dart';
import '../../design/app_button.dart';
import '../../design/app_icon.dart';
import '../../design/app_sheet.dart';
import '../../design/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../refinement/refinement.dart';
import 'extraction_client.dart';
import 'import_job.dart';
import 'import_list.dart';
import 'job_store.dart';
import 'pdf_source.dart';
import 'photo_source.dart';
import 'source_words.dart';

/// The section forms the device remembers, per deck and section, as JSON.
const photoImportFormsKey = 'photoImportForms';

/// The app's photo import: at most one [ImportJob] at a time, which belongs
/// to the app so it reads while the user is anywhere in it, and what it is
/// made from. Listeners hear every change of the job.
final class PhotoImports extends ChangeNotifier {
  PhotoImports({
    required this.client,
    required this.photos,
    required this.pdfs,
    required this.preferences,
    required this.store,
    required this.decks,
    required this.refiner,
    required this.newId,
    this.clock = DateTime.now,
  });

  final ExtractionClient client;

  /// The time, for when a used-up limit ends.
  final DateTime Function() clock;

  /// Refines the cards made; null while the app has no client for it.
  final RefineClient? refiner;

  /// Names a 칸 the device keeps before a deck does.
  final String Function() newId;
  final PhotoSource photos;
  final PdfSource pdfs;

  /// Device storage opened to cache [photoImportFormsKey].
  final SharedPreferencesWithCache preferences;
  final ImportJobStore store;
  final DeckRepository decks;

  ImportJob? _job;

  /// The import under way, or with its list waiting; null when there is
  /// none.
  ImportJob? get job => _job;

  UserId? _user;

  /// The account signed in, whose [job] alone is shown; null while none is.
  UserId? get user => _user;

  /// What the account's plan lets through, as [readAllowance] last read it; null
  /// until it is read.
  ExtractionAllowance? get allowance => _allowance;
  ExtractionAllowance? _allowance;

  /// How many photos the account may pick now. Where none is left, or that is
  /// not known, the function still refuses what is past the limit.
  int get pickable =>
      max(1, _allowance?.pickable ?? ExtractionAllowance.defaultPhotosAtOnce);

  /// How many pages of a PDF the account may choose now, as [pickable] is of
  /// photos.
  int get pickablePages => max(1, _allowance?.pickablePages ?? 1);

  Future<void>? _reading;

  /// Reads [allowance] again; it stays as it was where it cannot be read.
  Future<void> readAllowance() => _reading ??= () async {
    final user = _user;
    final read = await client.allowance();
    _reading = null;
    if (read == null || user != _user || read == _allowance) return;
    _allowance = read;
    notifyListeners();
  }();

  /// Whether photos are left to read now that the plan may have changed:
  /// [allowance] is read again first. One never read leaves none.
  Future<bool> readLeft() async {
    // One asked for before the change would answer with the plan before it.
    await _reading;
    await readAllowance();
    return !(_allowance?.usedUp ?? true);
  }

  /// A new job of [owner]'s into [target], with the forms the device
  /// remembers; not yet the app's [job].
  ImportJob create(UserId owner, DeckId? target) => ImportJob(
    owner: owner,
    target: target,
    client: client,
    store: store,
    decks: decks,
    forms: SectionForms.parse(preferences.getString(photoImportFormsKey)),
    refiner: refiner,
    newId: newId,
  );

  /// Makes [job] the app's job.
  void attach(ImportJob job) => _set(job);

  /// Goes on for [user], the account signed in from now on, or null once none
  /// is: the job of the one before stops at once and is not shown, and the one
  /// [user] left on the device, if any, is read back; [restored] completes once
  /// it has. A session that ends leaves the job for the same account's return.
  Future<void> openFor(UserId? user) {
    if (user == _user) return restored;
    _user = user;
    _allowance = null;
    _reading = null;
    final left = _job?.leave();
    _set(null);
    return _restored = _restored.then((_) async {
      await left;
      if (user == null || user != _user) return;
      final job = await ImportJob.restore(
        owner: user,
        client: client,
        store: store,
        decks: decks,
        forms: SectionForms.parse(preferences.getString(photoImportFormsKey)),
        refiner: refiner,
        newId: newId,
      );
      if (job != null && user == _user) _set(job);
    });
  }

  Future<void> _restored = Future.value();

  /// Completes once the job the account left on the device is read back.
  Future<void> get restored => _restored;

  /// Forgets the job on the device with its photos and cards and the sections'
  /// forms, as the account that signs out has them; [DevicePdfSource.forget]
  /// forgets the files picked.
  Future<void> forget() async {
    await openFor(null);
    try {
      await store.clear();
    } finally {
      await preferences.remove(photoImportFormsKey);
    }
  }

  /// Ends [job], forgetting it and its photos on the device.
  Future<void> end(ImportJob job) async {
    await job.end();
    if (identical(_job, job)) _set(null);
  }

  VoidCallback? _opener;

  /// Opens [job] the signed-in shell's way, from [PhotoImportFrame]'s bar
  /// over any screen; null while no shell is up, when the frame draws no
  /// bar. The shell sets it while it is built.
  VoidCallback? get opener => _opener;

  set opener(VoidCallback? opener) {
    _opener = opener;
    // The shell sets it while the tree builds, and the frame above it
    // rebuilds after.
    scheduleMicrotask(notifyListeners);
  }

  var _screens = 0;

  /// Whether the import's screen is open, which the bar is not drawn over.
  bool get screenOpen => _screens > 0;

  /// Pushes [route], the import's screen, on [navigator], [screenOpen] until
  /// it pops; resolves to what it pops with.
  Future<T?> showScreen<T>(NavigatorState navigator, Route<T> route) async {
    _screens++;
    notifyListeners();
    try {
      return await navigator.push(route);
    } finally {
      _screens--;
      notifyListeners();
    }
  }

  void _set(ImportJob? job) {
    _job?.removeListener(notifyListeners);
    _job = job;
    job?.addListener(notifyListeners);
    notifyListeners();
  }
}

/// Asks whether to resume [job], restored with photos still to read, or to
/// discard it; a dismissal decides nothing. Resolves to whether it resumed.
Future<bool> offerPhotoImportResume(
  BuildContext context,
  PhotoImports imports,
  ImportJob job,
) async {
  final l10n = AppLocalizations.of(context);
  final unread = job.batch.where((photo) => photo.state is! PhotoRead).length;
  final resume = await showAppSheet<bool>(
    context,
    builder: (context) => AppSheet(
      title: job.pdf
          ? l10n.resumePdfTitle(unread)
          : l10n.resumeImportTitle(unread),
      body: job.pdf ? l10n.resumePdfBody : l10n.resumeImportBody,
      actions: [
        AppButton(
          label: l10n.discardImport,
          variant: AppButtonVariant.secondary,
          size: AppButtonSize.cta,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        AppButton(
          label: l10n.resumeImport,
          size: AppButtonSize.cta,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    ),
  );
  switch (resume) {
    case true:
      job.resume();
      return true;
    case false when job.list != null:
      // The list it made before stays; only the photos not in it are left out.
      job.dropUnread();
      job.resume();
      return true;
    case false:
      await imports.end(job);
    case null:
  }
  return false;
}

/// Draws [child], the app's navigator, under [PhotoImportBar] while the
/// signed-in shell is up and [imports] holds a job whose screen is not open,
/// so the bar shows over every screen, study included, and covers none: the
/// screens lay out below it. A tap opens the job by [PhotoImports.opener].
/// While the app is not in front, which it may be closed from, what the job
/// still waits to write is written.
class PhotoImportFrame extends StatefulWidget {
  const PhotoImportFrame({
    super.key,
    required this.imports,
    required this.child,
  });

  final PhotoImports imports;
  final Widget child;

  @override
  State<PhotoImportFrame> createState() => _PhotoImportFrameState();
}

class _PhotoImportFrameState extends State<PhotoImportFrame> {
  PhotoImports get imports => widget.imports;

  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (state != AppLifecycleState.resumed) imports.job?.keepNow();
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: imports,
    builder: (context, child) {
      final opener = imports.opener;
      final shown = opener != null && PhotoImportBar._shows(imports);
      return Column(
        children: [
          if (opener != null && shown)
            PhotoImportBar(imports: imports, onOpen: opener),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: shown,
              child: child!,
            ),
          ),
        ],
      );
    },
    child: widget.child,
  );
}

/// A bar at the top of the screen while [imports] holds a job whose screen is
/// not open: the photos read of all while it reads, "사진 n장을 읽지
/// 못했어요" once only failed photos are left to read, "카드 n장 확인하기"
/// once its list waits, or the photos left while a restored job waits to
/// resume. [onOpen] opens it.
class PhotoImportBar extends StatelessWidget {
  const PhotoImportBar({
    super.key,
    required this.imports,
    required this.onOpen,
  });

  final PhotoImports imports;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: imports,
    builder: (context, _) {
      final job = imports.job;
      if (job == null || !_shows(imports)) return const SizedBox.shrink();
      final l10n = AppLocalizations.of(context);
      final colors = AppColors.of(context);
      final total = job.batch.length;
      final left = job.batch.where((photo) => photo.state is! PhotoRead).length;
      final (String label, double? progress) = switch (job) {
        ImportJob(paused: true) => (
          job.pdf ? l10n.importBarPausedPdf(left) : l10n.importBarPaused(left),
          null,
        ),
        ImportJob(reading: true) => (
          job.pdf
              ? l10n.importBarReadingPdf(job.read, total)
              : l10n.importBarReading(job.read, total),
          total == 0 ? 0.0 : job.read / total,
        ),
        ImportJob(:final list?) => (l10n.importBarReady(list.cardCount), null),
        _ => (
          SourceWords.of(l10n, job.failed).notRead(job.failed.length),
          null,
        ),
      };
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: Theme.of(context).brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: ColoredBox(
          color: colors.ground,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.gutter,
                AppSpace.s8,
                AppSpace.gutter,
                AppSpace.s8,
              ),
              child: Material(
                color: colors.surface,
                borderRadius: BorderRadius.circular(AppRadius.field),
                child: Semantics(
                  button: true,
                  liveRegion: true,
                  label: label,
                  excludeSemantics: true,
                  onTap: onOpen,
                  child: InkWell(
                    onTap: onOpen,
                    borderRadius: BorderRadius.circular(AppRadius.field),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: AppSize.tapTarget,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.s16,
                          vertical: AppSpace.s8,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: AppSpace.s4,
                          children: [
                            Row(
                              spacing: AppSpace.s8,
                              children: [
                                Expanded(
                                  child: Text(
                                    label,
                                    style: AppType.bodyStrong.copyWith(
                                      color: colors.ink,
                                    ),
                                  ),
                                ),
                                AppIcon(
                                  AppGlyph.chevronRight,
                                  size: AppSize.smallIcon,
                                  color: colors.ink2,
                                ),
                              ],
                            ),
                            if (progress != null)
                              LinearProgressIndicator(
                                value: progress,
                                color: colors.accent,
                                backgroundColor: colors.edge,
                                borderRadius: BorderRadius.circular(
                                  AppSpace.s4,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  /// Whether the bar shows: while [imports] holds a job whose screen is not
  /// open.
  static bool _shows(PhotoImports imports) => switch (imports.job) {
    final job? => !job.empty && !imports.screenOpen,
    null => false,
  };
}
