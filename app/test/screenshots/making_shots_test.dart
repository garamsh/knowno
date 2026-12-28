import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart' hide Card;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/design/app_button.dart';
import 'package:knowno/design/app_icon.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/home/src/add_card_sheet.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/photo_import/photo_import.dart';
import 'package:knowno/refinement/refinement.dart';
import 'package:knowno/sharing/sharing.dart';

import '../find_glyph.dart';
import '../app_fonts.dart';
import '../photo_import/fakes.dart';
import '../sharing/fakes.dart';
import '../word_breaks.dart';

/// Draws each state of the making of cards from photos, with no service behind
/// it, as an image under `build/making/<theme>/`, and fails on an overflow.
///
/// `flutter test test/screenshots/making_shots_test.dart` draws every one.
/// These settings of the environment change what is drawn:
///
/// - `MAKING_PHOTOS`: the photos to make cards of, paths split by `:`, in place
///   of a drawn page;
/// - `MAKING_SIZE`: the screen as `<width>x<height>x<density>` in place of
///   `390x844x2`.
///
/// `--plain-name` draws one alone: `--plain-name 'light 1.0 making'`.
void main() {
  final environment = Platform.environment;
  final [width, height, density] = [
    for (final part in (environment['MAKING_SIZE'] ?? '390x844x2').split('x'))
      double.parse(part),
  ];
  late List<JpegPhoto> pages;

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final base = goldenFileComparator as LocalFileComparator;
    goldenFileComparator = _Written(
      base.basedir.resolve('making_shots_test.dart'),
    );
    await loadAppFonts();
    pages = switch (environment['MAKING_PHOTOS']) {
      final paths? => [
        for (final path in paths.split(':'))
          jpegOf(File(path).readAsBytesSync()),
      ],
      null => [_drawnPage()],
    };
  });

  for (final (theme, scales) in [
    (ThemeMode.light, [1.0, 2.0, 3.12]),
    (ThemeMode.dark, [1.0]),
  ]) {
    for (final scale in scales) {
      for (final MapEntry(key: name, value: play) in _states.entries) {
        testWidgets('${theme.name} $scale $name', (tester) async {
          tester.view
            ..physicalSize = Size(width * density, height * density)
            ..devicePixelRatio = density
            ..padding = FakeViewPadding(
              top: 44 * density,
              bottom: 20 * density,
            );
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final stage = await _Stage.open(tester, theme, pages);

          await play(stage);

          await stage.shoot(
            '../../build/making/${theme.name}/$scale-$name.png',
          );
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 1));
        });
      }
    }
  }
}

/// The photo numbered [number] in a strip.
Finder _numbered(int number) => find.text('$number');

ExtractionAllowance _free(int used) => ExtractionAllowance(
  limit: 1,
  period: LimitPeriod.month,
  used: used,
  photosAtOnce: 1,
  pdf: (pagesAtOnce: 1, megabytes: 10),
);

ExtractionAllowance _plus(int used) => ExtractionAllowance(
  limit: 100,
  period: LimitPeriod.month,
  used: used,
  pdf: (pagesAtOnce: 20, megabytes: 20),
);

/// How each state is reached, by its image's name.
final _states = <String, Future<void> Function(_Stage)>{
  'add': (stage) => stage.addSheet(_free(0), sold: true),
  'add-free-used-up': (stage) => stage.addSheet(_free(1), sold: true),
  'add-plus-used-up': (stage) => stage.addSheet(_plus(100), sold: false),
  'gather-4': (stage) async {
    await stage.gather(4, allowance: _plus(4));
    await stage.press(_numbered(2));
  },
  'gather-4-turned': (stage) async {
    await stage.gather(4, allowance: _plus(4));
    await stage.tap(stage.l10n.photoTurn);
  },
  'gather-10': (stage) async {
    await stage.gather(10, allowance: _plus(4));
    await stage.press(_numbered(5));
  },
  'gather-more': (stage) async {
    await stage.gather(2, allowance: _plus(4));
    await stage.press(findGlyph(AppGlyph.plus));
  },
  'gather-free': (stage) => stage.gather(1, allowance: _free(0)),
  'pages-4': (stage) => stage.choosePages(_plus(4), [2, 3, 4, 5]),
  'pages-full': (stage) => stage.choosePages(_plus(98), [2, 3]),
  'pages-free': (stage) => stage.choosePages(_free(0), [2]),
  'pages-preparing': (stage) async {
    final file = stage.file();
    await stage.choosePages(_plus(4), [2, 3], file: file);
    file.hold = Completer();
    await stage.ask(stage.l10n.makeCardsOfPages(2));
  },
  'pdf-too-large': (stage) =>
      stage.openPdf(_free(0), stage.file(bytes: 18 * 1024 * 1024)),
  'pdf-password': (stage) =>
      stage.openPdf(_plus(4), stage.file(refused: PdfRefusal.password)),
  'making-pdf': (stage) async {
    await stage.choosePages(_plus(4), [2, 5]);
    await stage.ask(stage.l10n.makeCardsOfPages(2));
    await stage.read(_biology);
  },
  'result-pdf': (stage) async {
    await stage.choosePages(_plus(4), [2, 5]);
    await stage.ask(stage.l10n.makeCardsOfPages(2));
    await stage.read(_biology);
    await stage.read(_words);
  },
  'making': (stage) => stage.pick(1),
  'making-4': (stage) async {
    await stage.pick(4);
    await stage.read(_biology);
    await stage.read(_words);
  },
  'making-4-cards': (stage) async {
    await stage.pick(4);
    await stage.read(_biology);
    await stage.read(_words);
    await stage.ask(stage.l10n.makingShowCards(16));
  },
  'result-8': (stage) async {
    await stage.pick(1);
    await stage.read(_biology);
  },
  'result-mixed': (stage) async {
    await stage.pick(1);
    await stage.read(_mixed);
    await stage.ask(stage.l10n.refineShorter);
    await stage.refined({2: '점진적인, 조금씩 이루어지는'});
  },
  'result-mixed-end': (stage) async {
    await stage.pick(1);
    await stage.read(_mixed);
    await stage.tester.drag(find.byType(ListView), const Offset(0, -20000));
    await stage.tester.pumpAndSettle();
  },
  'result-40': (stage) async {
    await stage.pick(1);
    await stage.read(_many(40));
  },
  'result-100-end': (stage) async {
    await stage.pick(1);
    await stage.read(_many(100));
    await stage.tester.drag(find.byType(ListView), const Offset(0, -20000));
    await stage.tester.pumpAndSettle();
  },
  'result-photos': (stage) async {
    await stage.pick(3);
    await stage.read(_biology, unread: [_note]);
    await stage.read(_words);
    await stage.read(_respiration);
  },
  'result-shared': (stage) async {
    await stage.pick(2);
    await stage.read(_biology);
    await stage.read({..._respiration, '캘빈 회로가 일어나는 곳': '스트로마'});
    await stage.tester.drag(find.byType(ListView), const Offset(0, -20000));
    await stage.tester.pumpAndSettle();
  },
  'refine-before': (stage) async {
    await stage.pick(1);
    await stage.read(_biology);
  },
  'refining': (stage) async {
    await stage.pick(1);
    await stage.read(_biology);
    await stage.ask(stage.l10n.refineShorter);
    await stage.toTop();
  },
  'refined': (stage) async {
    await stage.pick(1);
    await stage.read(_biology);
    await stage.ask(stage.l10n.refineShorter);
    await stage.refined({
      1: '틸라코이드 막 (엽록체 속 납작한 주머니의 막)',
      2: 'ATP, NADPH(다음 단계에 쓰는 에너지), 산소',
      3: '스트로마 (엽록체 안을 채운 액체)',
    });
    await stage.toTop();
  },
  'refine-failed': (stage) async {
    await stage.pick(1);
    await stage.read(_biology);
    await stage.ask(stage.l10n.refineShorter);
    stage.refiner.calls.last.answer.completeError(const RefineModelFailed());
    await stage.tester.pumpAndSettle();
  },
  'refine-busy': (stage) async {
    await stage.pick(1);
    await stage.read(_biology);
    await stage.ask(stage.l10n.refineShorter);
    stage.refiner.calls.last.answer.completeError(const RefineBusy());
    await stage.tester.pumpAndSettle();
  },
  'refine-used-up': (stage) async {
    stage.refiner.standing = (open: true, notes: false, setLimit: 10, used: 10);
    await stage.pick(1);
    await stage.read(_biology);
  },
  'refine-closed': (stage) async {
    stage.refiner.standing = null;
    await stage.pick(1);
    await stage.read(_biology, unread: [_note]);
  },
  'unread': (stage) async {
    await stage.pick(1);
    await stage.read(_biology, unread: [_note]);
  },
  'unread-write': (stage) async {
    await stage.pick(1);
    await stage.read(_biology, unread: [_note]);
    await stage.tap(stage.l10n.unreadWrite);
    await stage.tester.enterText(find.byType(TextField), '엽록소는 빛을 흡수한다');
    await stage.tester.pumpAndSettle();
  },
  'reread-photo': (stage) async {
    stage.client.rereads = _rereads;
    await stage.pick(1);
    await stage.read(_biology, unread: [_note]);
    await stage.tester.tap(shownText(stage.l10n.sourcePhotos));
    await stage.tester.pumpAndSettle();
  },
  'reread-unread': (stage) async {
    stage.client.rereads = _rereads;
    await stage.pick(1);
    await stage.read(_biology, unread: [_note]);
  },
  'rereading': (stage) async {
    stage.client.rereads = _rereads;
    await stage.pick(1);
    await stage.read(_biology, unread: [_note]);
    await stage.reach(shownText(stage.l10n.reread));
    await stage.tester.tap(shownText(stage.l10n.reread));
    await stage._frames();
    await stage.toTop();
  },
  'reread-done': (stage) async {
    stage.client.rereads = _rereads;
    await stage.pick(1);
    await stage.read(_biology, unread: [_note]);
    await stage.reach(shownText(stage.l10n.reread));
    await stage.tester.tap(shownText(stage.l10n.reread));
    await stage._frames();
    stage.client.rereads = _rereadsUsedUp;
    await stage.read({..._biology, '필기한 내용': '엽록소는 빛을 흡수한다'});
    await stage.toTop();
  },
  'reread-used-up': (stage) async {
    stage.client.rereads = _rereadsUsedUp;
    await stage.pick(1);
    await stage.read(_biology, unread: [_note]);
    await stage.tester.tap(shownText(stage.l10n.sourcePhotos));
    await stage.tester.pumpAndSettle();
  },
  'ask': (stage) async {
    await stage.pick(1);
    await stage.read(_biology);
    await stage.ask(stage.l10n.refineInWords);
  },
  'cut': (stage) async {
    await stage.pick(1);
    await stage.read(_many(40), cut: true);
  },
  'left-out': (stage) async {
    await stage.pick(1);
    await stage.read(_biology);
    await stage.reach(shownText('명반응이 일어나는 곳'));
    await stage.tester.drag(shownText('명반응이 일어나는 곳'), const Offset(-300, 0));
    await stage.tester.pumpAndSettle();
  },
  'report-menu': (stage) async {
    await stage.pick(1);
    await stage.read(_biology);
    await stage.press(find.byTooltip(stage.l10n.importActions));
    await stage.tester.ensureVisible(shownText(stage.l10n.reportCardMenu));
    await stage.tester.pumpAndSettle();
  },
  'report-card': (stage) async {
    await stage.report(_biology);
    await stage.press(shownText('명반응이 일어나는 곳').last);
  },
  'report-reason': (stage) => stage.report({'광합성이 일어나는 곳': '엽록체'}),
  'report-sent': (stage) async {
    await stage.report({'광합성이 일어나는 곳': '엽록체'});
    await stage.press(shownText(stage.l10n.reportWrong));
    await stage.press(shownText(stage.l10n.reportConfirm));
  },
  'source-photo': (stage) async {
    await stage.pick(1);
    await stage.read(_biology);
    await stage.tap(stage.l10n.sourcePhotos);
  },
  'some-failed': (stage) async {
    await stage.pick(4);
    await stage.read(_biology);
    await stage.read(_respiration);
    await stage.fail(const ModelFailed());
    await stage.fail(const ModelFailed());
  },
  'all-failed': (stage) async {
    await stage.pick(1);
    await stage.fail(const ModelFailed());
  },
  'nothing-to-learn': (stage) async {
    await stage.pick(1);
    await stage.fail(const NoCardsFound());
  },
};

const _biology = {
  '광합성이 일어나는 곳': '엽록체',
  '명반응이 일어나는 곳': '틸라코이드 막',
  '명반응에서 만들어지는 것': 'ATP, NADPH, 산소',
  '캘빈 회로가 일어나는 곳': '스트로마',
  '캘빈 회로에 쓰이는 기체': '이산화 탄소',
  '광합성에 필요한 것': '빛, 물, 이산화 탄소',
  '엽록소가 잘 흡수하는 빛': '붉은빛과 푸른빛',
  '캘빈 회로에서 만들어지는 것': '포도당',
};

const _respiration = {
  '세포 호흡이 일어나는 곳': '미토콘드리아',
  '해당 과정이 일어나는 곳': '세포질',
  'TCA 회로에서 나오는 기체': '이산화 탄소',
};

const _words = {
  'abundant': '풍부한',
  'reluctant': '꺼리는',
  'inevitable': '피할 수 없는',
  'conceal': '숨기다',
  'gradual': '점진적인',
  'sustain': '지속하다',
  'vague': '모호한',
  'endure': '견디다',
};

/// Short words, long questions and answers of several lines in one list.
const _mixed = {
  'vague': '모호한',
  '광합성이 일어나는 곳': '엽록체',
  'gradual': '점진적인',
  '명반응과 캘빈 회로는 각각 엽록체의 어느 부분에서 일어나나요?': '명반응은 틸라코이드 막, 캘빈 회로는 스트로마',
  'conceal': '숨기다, 감추다',
  '세포 호흡의 세 단계':
      '1. 해당 과정 (세포질)\n2. TCA 회로 (미토콘드리아 기질)\n3. 산화적 인산화 (미토콘드리아 내막)',
  '포도당의 분자식': 'C6H12O6',
  'inevitable': '피할 수 없는',
  '식물의 잎이 초록색으로 보이는 까닭은 무엇인가요?':
      '엽록소가 붉은빛과 푸른빛을 흡수하고 초록빛은 반사하기 때문이에요. 그래서 우리 눈에는 초록빛이 들어와요.',
  'endure': '견디다',
};

/// [count] words, those of [_words] over and over under a number.
Map<String, String> _many(int count) => {
  for (var i = 0; i < count; i++)
    '${_words.keys.elementAt(i % _words.length)}'
        '${i < _words.length ? '' : ' ${i ~/ _words.length + 1}'}': _words
        .values
        .elementAt(i % _words.length),
};

/// The handwriting on the upper right of the page.
/// That the one photo may be read again, and that no photo may this month.
const RereadAllowance _rereads = (
  open: true,
  leftMonth: 10,
  done: <String>{},
  available: {'set0'},
);
const RereadAllowance _rereadsUsedUp = (
  open: true,
  leftMonth: 0,
  done: <String>{},
  available: <String>{},
);

const _note = UnreadPlace(
  line: '오른쪽 위의 필기는 읽지 못했어요',
  kind: '필기',
  box: Rect.fromLTWH(0.6, 0.18, 0.26, 0.12),
);

/// A page of lines, for a run with no photo given.
JpegPhoto _drawnPage() {
  final page = img.Image(width: 900, height: 1200)
    ..clear(img.ColorRgb8(246, 241, 228));
  for (var line = 0; line < 20; line++) {
    img.fillRect(
      page,
      x1: 90,
      y1: 120 + line * 50,
      x2: 90 + 420 + (line * 137) % 300,
      y2: 132 + line * 50,
      color: img.ColorRgb8(120, 126, 140),
    );
  }
  return jpegOf(img.encodePng(page));
}

/// Photo import over one note, its photos and answers the test's.
final class _Stage {
  _Stage._(this.tester, this.pages, this._photos);

  final WidgetTester tester;
  final List<JpegPhoto> pages;
  final client = FakeExtractionClient();
  final refiner = FakeRefineClient();
  final FakePhotoSource _photos;
  final pdfs = FakePdfSource();
  late final PhotoImports _imports;
  final l10n = lookupAppLocalizations(const Locale('ko'));

  static Future<_Stage> open(
    WidgetTester tester,
    ThemeMode theme,
    List<JpegPhoto> pages,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    var ids = 0;
    final decks = DeckRepository(
      db,
      clock: () => DateTime.utc(2027),
      newId: () => 'id${ids++}',
    );
    final deck = (await tester.runAsync(() => decks.createDeck('생명과학')))!;
    final preferences = await openPreferences(tester);
    final stage = _Stage._(tester, pages, FakePhotoSource());
    final imports = stage._imports = PhotoImports(
      pdfs: stage.pdfs,
      client: stage.client,
      photos: stage._photos,
      preferences: preferences,
      store: MemoryImportJobStore(),
      decks: decks,
      refiner: stage.refiner,
      clock: () => DateTime.utc(2026, 12, 27),
      newId: () => 'cell${ids++}',
    )..openFor(testUser);
    final sharing = SharingService(
      server: FakeSharingServer(),
      decks: decks,
      reachability: FakeReachability(),
      clock: () => DateTime.utc(2026, 12, 27),
    );
    WidgetsApp.debugAllowBannerOverride = false;
    debugDisableShadows = false;
    addTearDown(() => WidgetsApp.debugAllowBannerOverride = true);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deckRepositoryProvider.overrideWithValue(decks),
          photoLimitOfferProvider.overrideWithValue((_) async {}),
          cardReportProvider.overrideWithValue(sharing.reportMadeCard),
        ],
        child: MaterialApp(
          theme: lightTheme,
          darkTheme: darkTheme,
          themeMode: theme,
          locale: const Locale('ko'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  for (final (label, start) in [
                    ('open', importFromPhoto),
                    ('open a PDF', importFromPdf),
                  ])
                    TextButton(
                      onPressed: () =>
                          start(context, imports: imports, deck: deck.id),
                      child: Text(label),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return stage;
  }

  /// Picks [count] photos and starts reading them.
  Future<void> pick(int count) async {
    await gather(count);
    await tester.tap(
      find.byWidgetPredicate(
        (widget) => widget is AppButton && widget.size == AppButtonSize.cta,
      ),
    );
    await _frames();
  }

  /// Opens the report of one of the [cards] read from a photo.
  Future<void> report(Map<String, String> cards) async {
    await pick(1);
    await read(cards);
    await press(find.byTooltip(l10n.importActions));
    await tester.ensureVisible(shownText(l10n.reportCardMenu));
    await tester.pumpAndSettle();
    await press(shownText(l10n.reportCardMenu));
  }

  /// Opens the sheet of ways to add a card, under [allowance].
  Future<void> addSheet(
    ExtractionAllowance allowance, {
    required bool sold,
  }) async {
    client.todayAllowance = allowance;
    await _imports.readAllowance();
    unawaited(
      showAddCardSheet(
        tester.element(find.text('open')),
        photos: true,
        imports: _imports,
        offersPlus: sold,
        clock: () => DateTime.utc(2026, 12, 27),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Picks [count] photos, and makes no cards of them yet.
  Future<void> gather(int count, {ExtractionAllowance? allowance}) async {
    client.todayAllowance = allowance;
    await _imports.readAllowance();
    _photos.libraryPhotos = [
      for (var i = 0; i < count; i++) Future.value(pages[i % pages.length]),
    ];
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(shownText(l10n.photoAlbum));
    await tester.pumpAndSettle();
  }

  /// A PDF of 24 pages, each one of [pages].
  FakePdf file({int bytes = 1024, PdfRefusal? refused}) => FakePdf(
    name: '생명과학 3단원.pdf',
    count: 24,
    bytes: bytes,
    refused: refused,
    page: (page) => pages[page % pages.length],
  );

  Future<void> openPdf(ExtractionAllowance allowance, FakePdf file) async {
    client.todayAllowance = allowance;
    await _imports.readAllowance();
    pdfs.picks.add(file);
    await tester.tap(find.text('open a PDF'));
    await tester.pumpAndSettle();
  }

  /// Opens a PDF and chooses the pages of these [numbers].
  Future<void> choosePages(
    ExtractionAllowance allowance,
    List<int> numbers, {
    FakePdf? file,
  }) async {
    await openPdf(allowance, file ?? this.file());
    for (final number in numbers) {
      await reach(find.text('$number'));
      await press(find.text('$number'));
    }
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 20000));
    await tester.pumpAndSettle();
  }

  /// The oldest photo being read gives [cards].
  Future<void> read(
    Map<String, String> cards, {
    List<UnreadPlace> unread = const [],
    bool cut = false,
  }) async {
    final call = client.open.first;
    call
      ..setId = 'set${client.calls.indexOf(call)}'
      ..unread = unread
      ..cut = cut
      ..answer.complete([
        for (final MapEntry(key: front, value: answer) in cards.entries)
          CandidateCard(front: front, answer: answer, topic: '정리'),
      ]);
    await _frames();
  }

  Future<void> fail(PhotoImportFailure failure) async {
    client.open.first.answer.completeError(failure);
    await _frames();
  }

  /// Taps the refining action [label], in sight or a scroll of its bar away.
  Future<void> ask(String label) async {
    await tester.ensureVisible(shownText(label));
    await tester.pump();
    await tester.tap(shownText(label));
    await _frames();
  }

  /// Scrolls the list until [finder] is in sight, which a large text size
  /// puts further down.
  Future<void> reach(Finder finder) async {
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        finder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(finder);
    await tester.pump();
  }

  Future<void> press(Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> tap(String label) async {
    await reach(shownText(label));
    await tester.tap(shownText(label));
    await tester.pumpAndSettle();
  }

  /// Answers the refinement with new answers for the cards at their places.
  Future<void> refined(Map<int, String> answers) async {
    final call = refiner.calls.last;
    call.answer.complete(
      Refinement(
        changed: {
          for (final MapEntry(key: place, value: answer) in answers.entries)
            place: [TextCell.literal(front: call.fronts[place], back: answer)],
        },
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Frames rather than a settling, which a progress bar never comes to.
  Future<void> _frames() async {
    for (var frame = 0; frame < 6; frame++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// Scrolls back to the title, which a large text size lets go of.
  Future<void> toTop() async {
    await tester.drag(find.byType(ListView), const Offset(0, 20000));
    await _frames();
  }

  Future<void> shoot(String path) async {
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await _frames();
    await expectLater(find.byType(MaterialApp).first, matchesGoldenFile(path));
    debugDisableShadows = true;
  }
}

/// Writes each image rather than comparing it.
class _Written extends LocalFileComparator {
  _Written(super.testFile);

  @override
  Future<bool> compare(List<int> imageBytes, Uri golden) async {
    final file = File.fromUri(basedir.resolveUri(golden))
      ..createSync(recursive: true);
    await file.writeAsBytes(imageBytes);
    return true;
  }
}
