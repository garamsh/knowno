import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_icon.dart';

/// The family of the bundled Pretendard, declared in `pubspec.yaml`: body
/// text, and everything a user wrote, in any style.
const appFontFamily = 'Pretendard';

/// The family of the bundled Jua, declared in `pubspec.yaml`: the titles,
/// figures and buttons we write, and never a user's text. Its styles ask for
/// [FontWeight.w400], its one face's own, since Flutter thickens it at any
/// heavier weight.
const appDisplayFontFamily = 'Jua';

/// Pretendard ExtraBold as a family of one face, which draws a character Jua
/// lacks at a Jua style's weight.
const appDisplayFallbackFamily = 'PretendardExtraBold';

const _displayFallback = [appDisplayFallbackFamily];

/// The spacing scale, on a 4 px base. Every padding, margin and gap in the
/// app is one of these.
abstract final class AppSpace {
  static const s4 = 4.0;
  static const s8 = 8.0;
  static const s12 = 12.0;
  static const s16 = 16.0;
  static const s20 = 20.0;
  static const s24 = 24.0;
  static const s28 = 28.0;
  static const s32 = 32.0;
  static const s40 = 40.0;

  /// Space between the screen's left and right edges and its content.
  static const gutter = s20;

  /// Space between two rows of a list.
  static const rowGap = s12;

  /// Space between two sections of a screen.
  static const sectionGap = s28;
}

/// How much of what cannot be pressed for now shows.
abstract final class AppFade {
  /// A row of a list, or an accent button's fill.
  static const held = 0.5;

  /// An accent button's label, a link's, and a plan to choose.
  static const heldLabel = 0.45;
}

/// The corner radii of the app's rounded surfaces, on one scale: group and
/// card 28, button 24, row 22, sheet 32, and a chip and a field 16 to 18
/// (ADR 0147).
abstract final class AppRadius {
  /// The bottom corners of the sign-in screen's brand panel.
  static const panel = 40.0;

  /// A sheet's top corners.
  static const sheet = 32.0;

  /// A card: a study card, the today card, or a card preview.
  static const card = 28.0;

  /// A previous card in the study stack.
  static const previous = 28.0;

  /// A row in a list that stands alone on the ground.
  static const row = 22.0;

  /// A group of rows split by hairlines: a settings section, a deck's cards.
  static const group = 28.0;

  /// A button.
  static const button = 24.0;

  /// A chip, and a label before a meaning.
  static const chip = 16.0;

  /// A small photo standing alone.
  static const smallPhoto = 12.0;

  /// A note's cover, inside a row.
  static const cover = 14.0;

  /// The tab bar.
  static const bar = 28.0;

  /// A group of rows in 설정.
  static const settingsGroup = 14.0;

  /// A field, and a button that is its icon alone in a screen's header.
  static const field = 18.0;

  /// A pull-down menu, such as a photo import section's form menu.
  static const menu = 16.0;
}

/// The heights and sizes of the app's controls and brand marks.
abstract final class AppSize {
  /// The screen's or the sheet's primary action, at the bottom.
  static const cta = 64.0;

  /// Every other button.
  static const button = 64.0;

  /// A flat button's height, and a bar's of the import list.
  static const flatButton = 56.0;
  static const bar = 48.0;

  /// The least a row of 설정 and its account card take, the card's avatar,
  /// and the icon and chevron of a row.
  static const settingsRow = 54.0;
  static const settingsAccount = 84.0;
  static const avatar = 50.0;
  static const settingsIcon = 24.0;
  static const settingsChevron = 17.0;

  /// The least a made card takes in a list of them.
  static const cardRow = 52.0;

  /// A bar beside a state, and the least a photo shown large takes.
  static const stateBar = 6.0;
  static const largePhotoMin = 240.0;

  /// The photo no card came of, and the round mark at its corner.
  static const failedPhoto = Size(106, 122);
  static const failedMark = 32.0;

  /// A photo in a pile of those that failed.
  static const pilePhoto = Size(46, 58);

  /// The mascot beside a state.
  static const mascotState = 52.0;

  /// A photo in a strip of several, its number, and an unread place's
  /// picture in the list and in its sheet.
  static const stripPhoto = Size(60, 78);
  static const stripNumber = 22.0;
  static const placePhoto = Size(72, 52);
  static const placePhotoHeight = 150.0;

  /// The shape of a PDF's page in the grid they are chosen from, and the ring
  /// round one chosen.
  static const pageCell = Size(3, 4);
  static const pageRing = 2.5;

  /// A one-line field.
  static const field = 50.0;

  /// The search field over a list.
  static const search = 48.0;

  /// The least width and height of anything tapped.
  static const tapTarget = 44.0;

  /// A sheet's drag handle.
  static const handle = Size(44, 5);

  /// A note's cover on its row.
  static const cover = 56.0;

  /// The cover of the note 새 노트 is making, and a cover to choose.
  static const coverPreview = 96.0;
  static const coverChoice = 62.0;

  /// A button of a list screen's header that is its icon alone.
  static const headerButton = 48.0;

  /// The height a photo is drawn at in a note's card list, its width
  /// following from its aspect ratio (#629).
  static const listedPhoto = 96.0;

  /// A small icon, inside a button or a line of text.
  static const smallIcon = 18.0;

  /// The tick inside a row's round check, such as a photo import row's.
  static const checkIcon = 14.0;

  /// A coach's step dot, and its height when it is the current step's.
  static const coachDot = 6.0;

  /// The current step's dot, drawn long.
  static const coachDotCurrent = 16.0;

  /// How high a pull-down menu floats, which sets its shadow.
  static const menuElevation = 12.0;

  /// The shadow under a notice, light enough to end above what is under it.
  static const noticeElevation = 2.0;

  /// The stacked lockup's width on the sign-in screen.
  static const stackedLockupWidth = 150.0;

  /// The mascot on 홈's hill, in every state and on every screen (#742).
  static const mascotHero = 140.0;

  /// The mascot beside words: the backlog card's, or a photo being read.
  static const mascotGuide = 64.0;

  /// The study progress bar's thickness.
  static const progress = 10.0;

  /// The least height of a plan to choose, its line, and the line of the one
  /// chosen.
  static const planChoice = 76.0;
  static const planLine = 1.5;
  static const planLineChosen = 2.0;

  /// The mascot on the card that says a limit is met, the card's greatest
  /// width, and the least height of a screen it has room on.
  static const mascotDialog = 104.0;
  static const mascotDialogWidth = 322.0;
  static const mascotDialogScreen = 560.0;

  /// The tab bar's height, before a larger text size grows it.
  static const tabBar = 66.0;

  /// The edge a card, a group or a quiet button sits on.
  static const edgeCard = 6.0;

  /// The edge a primary button sits on.
  static const edgeButton = 7.0;

  /// The edge a list row or the tab bar sits on.
  static const edgeRow = 5.0;

  /// What is left of an edge while its object is pressed down onto it.
  static const edgePressed = 2.0;
}

/// Digits of one width, so a figure keeps its place as it changes. Kept out
/// of [AppType]'s styles, which the web's token test reads.
const _tabularDigits = [FontFeature.tabularFigures()];

/// The app's type scale, with explicit line heights: Jua for the titles,
/// figures and buttons we write, Pretendard for body text and for everything
/// a user wrote, whatever its rank (ADR 0147). A style without a colour takes
/// the text colour of where it is drawn.
abstract final class AppType {
  /// A home screen's title: 28/36, Jua.
  static const display = TextStyle(
    fontFamily: appDisplayFontFamily,
    fontFamilyFallback: _displayFallback,
    fontSize: 28,
    height: 36 / 28,
    fontWeight: FontWeight.w400,
  );

  /// A pushed screen's and a sheet's title: 26/34, Jua.
  static const title = TextStyle(
    fontFamily: appDisplayFontFamily,
    fontFamilyFallback: _displayFallback,
    fontSize: 26,
    height: 34 / 26,
    fontWeight: FontWeight.w400,
  );

  /// A tab's title: 28/36, Jua.
  static const deckTitle = TextStyle(
    fontFamily: appDisplayFontFamily,
    fontFamilyFallback: _displayFallback,
    fontSize: 28,
    height: 36 / 28,
    fontWeight: FontWeight.w400,
  );

  /// A title a user wrote, such as a deck's name: 28/36, extra bold
  /// Pretendard, never Jua.
  static const deckName = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 28,
    height: 36 / 28,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.8,
  );

  /// A large figure, such as the today card's count: 38/46, Jua, its digits
  /// tabular.
  static const figure = TextStyle(
    fontFamily: appDisplayFontFamily,
    fontFamilyFallback: _displayFallback,
    fontSize: 38,
    height: 46 / 38,
    fontWeight: FontWeight.w400,
    fontFeatures: _tabularDigits,
  );

  /// Today's count on 홈's hero: 58/68, Jua.
  static const heroFigure = TextStyle(
    fontFamily: appDisplayFontFamily,
    fontFamilyFallback: _displayFallback,
    fontSize: 58,
    height: 68 / 58,
    fontWeight: FontWeight.w400,
  );

  /// Words in a figure's place on 홈's hero, "다 했어요": 44/68, Jua, on the
  /// count's line, narrow enough for the clouds beside them.
  static const heroWords = TextStyle(
    fontFamily: appDisplayFontFamily,
    fontFamilyFallback: _displayFallback,
    fontSize: 44,
    height: 68 / 44,
    fontWeight: FontWeight.w400,
  );

  /// What a session finished, in two lines on the sky: 40/50, Jua.
  static const heroTitle = TextStyle(
    fontFamily: appDisplayFontFamily,
    fontFamilyFallback: _displayFallback,
    fontSize: 40,
    height: 50 / 40,
    fontWeight: FontWeight.w400,
  );

  /// A section's title and a figure's unit: 20/28, Jua.
  static const headline = TextStyle(
    fontFamily: appDisplayFontFamily,
    fontFamilyFallback: _displayFallback,
    fontSize: 20,
    height: 28 / 20,
    fontWeight: FontWeight.w400,
  );

  /// Running text: 16/24, medium.
  static const body = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w500,
  );

  /// A row's title: 16/24, bold.
  static const bodyStrong = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w700,
  );

  /// A quiet label we write, such as a tab's or a chart's heading: 16/24,
  /// Jua.
  static const label = TextStyle(
    fontFamily: appDisplayFontFamily,
    fontFamilyFallback: _displayFallback,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w400,
  );

  /// A primary or quiet button's label: 23/28, Jua.
  static const button = TextStyle(
    fontFamily: appDisplayFontFamily,
    fontFamilyFallback: _displayFallback,
    fontSize: 23,
    height: 28 / 23,
    fontWeight: FontWeight.w400,
  );

  /// A line under a screen's title, a bar's words and actions, a state: 15.
  static const note = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 15,
    height: 22 / 15,
    fontWeight: FontWeight.w500,
  );

  /// Secondary text, such as a sheet's body or a line under a title: the
  /// caption size, 13/18.
  static const secondary = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w400,
  );

  /// Small supporting text: 13/18.
  static const caption = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w400,
  );

  /// 설정's own title: 28/36, bold Pretendard. 설정 and the screens it opens
  /// draw in three sizes of their own, this, [settingsRow] and
  /// [settingsNote] (ADR 0369).
  static const settingsTitle = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 28,
    height: 36 / 28,
    fontWeight: FontWeight.w700,
  );

  /// The title in the bar of a screen 설정 opens: 17/24, semibold.
  static const settingsBar = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 17,
    height: 24 / 17,
    fontWeight: FontWeight.w600,
  );

  /// A row of 설정: 17/24, regular.
  static const settingsRow = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 17,
    height: 24 / 17,
    fontWeight: FontWeight.w400,
  );

  /// A group's name, a note under it and a row's second line in 설정: 14/21.
  static const settingsNote = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 14,
    height: 21 / 14,
    fontWeight: FontWeight.w400,
  );

  /// A section label and a hint: 13/18, semibold.
  static const section = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w600,
  );

  /// Chips and notes: the caption size, 13/18.
  static const micro = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w400,
  );

  /// An action the screen offers in passing: 14/20, semibold.
  static const offer = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w600,
  );

  /// Study's count of the day's cards beside its bar: 16/20, medium, the cards
  /// done in extra bold.
  static const count = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 16,
    height: 20 / 16,
    fontWeight: FontWeight.w500,
  );

  /// A study card's front: 42/50, extra bold Pretendard, never Jua, so a
  /// card's text is one face whatever its script.
  static const front = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 42,
    height: 50 / 42,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.6,
  );

  /// The front of the card answered last, over its back: 30/38, extra bold.
  static const previousFront = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 30,
    height: 38 / 30,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.6,
  );

  /// The back of the card answered last, under its front: 19/28, medium.
  static const previousBack = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 19,
    height: 28 / 19,
    fontWeight: FontWeight.w500,
  );

  /// A study card's back: 20/28, semibold.
  static const back = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 20,
    height: 28 / 20,
    fontWeight: FontWeight.w600,
  );

  /// A 글's front on a whole card: 20/28, bold, above its added part.
  static const wholeFront = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 20,
    height: 28 / 20,
    fontWeight: FontWeight.w700,
  );

  /// The part the reveal adds to a whole card: 18/26, semibold (ADR 0145).
  static const wholeAdded = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 18,
    height: 26 / 18,
    fontWeight: FontWeight.w600,
  );

  /// A study card's text too long for [back]: 17/27, medium, read as a
  /// paragraph (ADR 0123).
  static const cardBody = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 17,
    height: 27 / 17,
    fontWeight: FontWeight.w500,
  );

  /// The smallest a card's front and back shrink to so they fit their
  /// half.
  static const frontFloor = 18.0;
  static const backFloor = 15.0;

  /// The scale as Material's text theme, so Material widgets draw in it.
  static const textTheme = TextTheme(
    displayLarge: display,
    displayMedium: display,
    displaySmall: display,
    headlineLarge: display,
    headlineMedium: title,
    headlineSmall: headline,
    titleLarge: title,
    titleMedium: bodyStrong,
    titleSmall: section,
    bodyLarge: body,
    bodyMedium: secondary,
    bodySmall: caption,
    labelLarge: label,
    labelMedium: section,
    labelSmall: micro,
  );
}

/// The brand's marks, drawn from the files under `assets/brand/`.
abstract final class AppBrand {
  /// The mark on its circle over one name, 알아몰라 for a Korean [locale] and
  /// knowno for any other, in a light-ground or a dark-ground version.
  static String stacked(Brightness brightness, Locale locale) {
    final name = locale.languageCode == 'ko' ? 'ko' : 'en';
    return 'assets/brand/knowno-stacked-$name-${brightness.name}.png';
  }

  /// The mascot in its [expression], the same on either ground.
  static String mascot(String expression) =>
      'assets/brand/knowno-$expression.png';
}

/// The edges solid objects sit on: a hard offset of a darker colour, with no
/// blur (ADR 0147).
abstract final class AppShadow {
  /// An edge of [color], [height] tall.
  static List<BoxShadow> edge(Color color, double height) => [
    BoxShadow(color: color, offset: Offset(0, height)),
  ];

  /// A card resting on the ground: the today card, a study card, a group.
  static List<BoxShadow> card(AppColors colors) =>
      edge(colors.edge, AppSize.edgeCard);
}

/// The status bar over a screen that runs under it: clear, with glyphs that
/// read on what is drawn there.
abstract final class AppStatusBar {
  /// Light glyphs over a dark [ground], such as 홈's sky, and dark ones over
  /// a light one.
  static SystemUiOverlayStyle over(Brightness ground) => SystemUiOverlayStyle(
    statusBarColor: const Color(0x00000000),
    statusBarIconBrightness: ground == Brightness.dark
        ? Brightness.light
        : Brightness.dark,
    statusBarBrightness: ground,
  );
}

/// The card list's one mark for what study hides until the reveal: a light
/// hatch of [AppColors.hatchStripe] over [AppColors.hatch], stripes 6 wide
/// every 12 across their own direction, running up to the right, as the
/// web's `hatch` utility draws it (#629).
abstract final class AppHatch {
  /// The distance between two stripes, across them.
  static const period = 12.0;

  /// The hatch as a paint, for a run of text and for a box; its stripes are
  /// fixed to the canvas, so neighbouring marks line up.
  static Paint paint(AppColors colors) {
    // A gradient from corner to corner of a square repeats every diagonal.
    final side = period / math.sqrt2;
    return Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          colors.hatch,
          colors.hatch,
          colors.hatchStripe,
          colors.hatchStripe,
        ],
        stops: const [0, 0.5, 0.5, 1],
        tileMode: TileMode.repeated,
      ).createShader(Rect.fromLTWH(0, 0, side, side));
  }
}

/// A box filled with [AppHatch], in [colors], with [borderRadius] corners and
/// an optional [border].
final class HatchDecoration extends Decoration {
  const HatchDecoration(
    this.colors, {
    this.borderRadius = BorderRadius.zero,
    this.border,
  });

  final AppColors colors;
  final BorderRadius borderRadius;
  final BorderSide? border;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _HatchPainter(this);

  @override
  bool operator ==(Object other) =>
      other is HatchDecoration &&
      other.colors == colors &&
      other.borderRadius == borderRadius &&
      other.border == border;

  @override
  int get hashCode => Object.hash(colors, borderRadius, border);
}

final class _HatchPainter extends BoxPainter {
  _HatchPainter(this.decoration);

  final HatchDecoration decoration;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null) return;
    final box = decoration.borderRadius.toRRect(offset & size);
    canvas.drawRRect(box, AppHatch.paint(decoration.colors));
    final border = decoration.border;
    if (border != null) {
      canvas.drawRRect(box.deflate(border.width / 2), border.toPaint());
    }
  }
}

/// The app's colour tokens. Every colour a screen draws comes from here or
/// from the [ColorScheme] built from it.
@immutable
final class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.ground,
    required this.surface,
    required this.raised,
    required this.notice,
    required this.noticeLine,
    required this.noticeButton,
    required this.onNoticeButton,
    required this.ink,
    required this.onInk,
    required this.primary,
    required this.primaryEdge,
    required this.onPrimary,
    required this.accent,
    required this.edge,
    required this.ink2,
    required this.muted,
    required this.hairline,
    required this.outline,
    required this.line,
    required this.lineOnTint,
    required this.brandTint,
    required this.hatch,
    required this.hatchStripe,
    required this.hero,
    required this.onHero,
    required this.onHeroEdge,
    required this.heroButton,
    required this.onHeroButton,
    required this.bar,
    required this.quietIcon,
    required this.scrim,
    required this.brand,
    required this.know,
    required this.onKnow,
    required this.dontKnow,
    required this.dontKnowText,
    required this.dontKnowEdge,
    required this.onDontKnowText,
    required this.knowLine,
    required this.dontKnowLine,
    required this.shadow,
    required this.progressLearning,
    required this.progressNew,
    required this.heat0,
    required this.heat1,
    required this.heat2,
    required this.heat3,
    required this.tintAmber,
    required this.tintGreen,
    required this.tintRed,
    required this.onKnowTint,
    required this.onDontKnowTint,
    required this.todayMark,
    required this.todayText,
    required this.dayFull,
    required this.dayCheck,
    required this.dayEmpty,
    required this.dayPart,
    required this.dayRing,
    required this.dayText,
    required this.todayRing,
    required this.streakNumber,
    required this.deckPeach,
    required this.plain,
    required this.onPlain,
    required this.plainMuted,
    required this.plainLine,
    required this.settingsGround,
    required this.settingsGroup,
    required this.settingsChevron,
  });

  /// Light tokens: navy ink on white surfaces over a pale blue ground, each
  /// solid object on a darker [edge]; coral is the mascot's alone.
  static const light = AppColors(
    ground: Color(0xFFEEF3FF),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFFFFFFF),
    notice: Color(0xFFFFFFFF),
    noticeLine: Color(0xFFC9D6FB),
    noticeButton: Color(0xFFDCE5FD),
    onNoticeButton: Color(0xFF2547D0),
    ink: Color(0xFF13224A),
    onInk: Color(0xFFFFFFFF),
    primary: Color(0xFF2547D0),
    primaryEdge: Color(0xFF172E94),
    onPrimary: Color(0xFFFFFFFF),
    accent: Color(0xFF2547D0),
    edge: Color(0xFFC9D6FB),
    ink2: Color(0xFF44527A),
    muted: Color(0xFF44527A),
    hairline: Color(0xFFDCE5FD),
    outline: Color(0xFFC9D6FB),
    line: Color(0xFFC9D6FB),
    lineOnTint: Color(0xFFA9BCF3),
    brandTint: Color(0xFFDCE5FD),
    hatch: Color(0xFFEEF3FF),
    hatchStripe: Color(0xFFDCE5FD),
    hero: Color(0xFF2547D0),
    onHero: Color(0xFFFFFFFF),
    onHeroEdge: Color(0xFFC9D6FB),
    heroButton: Color(0xFFFFFFFF),
    onHeroButton: Color(0xFF2547D0),
    bar: Color(0xFFFFFFFF),
    quietIcon: Color(0xFF8492BE),
    scrim: Color(0x66000000),
    brand: Color(0xFF2547D0),
    know: Color(0xFF14683F),
    onKnow: Color(0xFFFFFFFF),
    dontKnow: Color(0xFFA3202F),
    dontKnowText: Color(0xFFA3202F),
    dontKnowEdge: Color(0xFF7A1622),
    onDontKnowText: Color(0xFFFFFFFF),
    knowLine: Color(0xFF1D8A54),
    dontKnowLine: Color(0xFFD4483A),
    shadow: Color(0xFF13224A),
    progressLearning: Color(0xFFA9BDF7),
    progressNew: Color(0xFFDCE5FD),
    heat0: Color(0xFFE9EEFB),
    heat1: Color(0xFFC3D1FB),
    heat2: Color(0xFF7F9BEF),
    heat3: Color(0xFF2547D0),
    tintAmber: Color(0xFFFFE9A8),
    tintGreen: Color(0xFFBFF0DC),
    tintRed: Color(0xFFFFD2DE),
    onKnowTint: Color(0xFF14683F),
    onDontKnowTint: Color(0xFFA3202F),
    todayMark: Color(0xFFFB7262),
    todayText: Color(0xFF8A2114),
    dayFull: Color(0xFF2547D0),
    dayCheck: Color(0xFFFFFFFF),
    dayEmpty: Color(0xFFF4FAF3),
    dayPart: Color(0xFF8FA9F2),
    dayRing: Color(0xFF4A69DC),
    dayText: Color(0xFF26325C),
    todayRing: Color(0xFFCF4434),
    streakNumber: Color(0xFF2140C0),
    deckPeach: Color(0xFFFFE3DC),
    plain: Color(0xFFFFFFFF),
    onPlain: Color(0xFF17181A),
    plainMuted: Color(0xFF63666C),
    plainLine: Color(0xFFE3E4E6),
    settingsGround: Color(0xFFF4F4F5),
    settingsGroup: Color(0xFFFFFFFF),
    settingsChevron: Color(0xFFB4B7BC),
  );

  /// Dark tokens: pale ink on deep navy surfaces, the primary lightened, and
  /// the greens and reds lightened to meet WCAG AA on [surface].
  static const dark = AppColors(
    ground: Color(0xFF111A2E),
    surface: Color(0xFF232F4E),
    raised: Color(0xFF2E3B60),
    notice: Color(0xFF34405F),
    noticeLine: Color(0xFF5A6A95),
    noticeButton: Color(0xFF4B5A85),
    onNoticeButton: Color(0xFFDCE8FF),
    ink: Color(0xFFEEF2FF),
    onInk: Color(0xFF0D1424),
    primary: Color(0xFF8AB4FF),
    primaryEdge: Color(0xFF4A78D6),
    onPrimary: Color(0xFF0D1424),
    accent: Color(0xFF8AB4FF),
    edge: Color(0xFF0A1020),
    ink2: Color(0xFFB3BEDC),
    muted: Color(0xFFB3BEDC),
    hairline: Color(0xFF34405F),
    outline: Color(0xFF34405F),
    line: Color(0xFF4A587D),
    lineOnTint: Color(0xFF6377A6),
    brandTint: Color(0xFF34405F),
    hatch: Color(0xFF2B3757),
    hatchStripe: Color(0xFF354262),
    hero: Color(0xFF1A2F78),
    onHero: Color(0xFFFFFFFF),
    onHeroEdge: Color(0xFFC9D6FB),
    heroButton: Color(0xFFFFFFFF),
    onHeroButton: Color(0xFF2547D0),
    bar: Color(0xFF2C3A60),
    quietIcon: Color(0xFF7F8DBA),
    scrim: Color(0x99000000),
    brand: Color(0xFF1A2F78),
    know: Color(0xFF8CE6BC),
    onKnow: Color(0xFF1D1833),
    dontKnow: Color(0xFFFFA8BA),
    dontKnowText: Color(0xFFFFA8BA),
    dontKnowEdge: Color(0xFFD97C92),
    onDontKnowText: Color(0xFF1D1833),
    knowLine: Color(0xFF55B784),
    dontKnowLine: Color(0xFFFF9C8C),
    shadow: Color(0xFF000000),
    progressLearning: Color(0xFF5571B8),
    progressNew: Color(0xFF46557F),
    heat0: Color(0xFF2C3859),
    heat1: Color(0xFF3E5490),
    heat2: Color(0xFF5F82CF),
    heat3: Color(0xFF8AB4FF),
    tintAmber: Color(0xFF4A3B1E),
    tintGreen: Color(0xFF1F5A44),
    tintRed: Color(0xFF6B2331),
    onKnowTint: Color(0xFF8CE6BC),
    onDontKnowTint: Color(0xFFFFA8BA),
    todayMark: Color(0xFFFB7262),
    todayText: Color(0xFFFFB3A6),
    dayFull: Color(0xFF8AB4FF),
    dayCheck: Color(0xFF10204A),
    dayEmpty: Color(0xFF101C2E),
    dayPart: Color(0xFF4C6BBE),
    dayRing: Color(0xFF7D9FEE),
    dayText: Color(0xFFD5DEF5),
    todayRing: Color(0xFFFF9C8C),
    streakNumber: Color(0xFF9CC0FF),
    deckPeach: Color(0xFF4A3330),
    plain: Color(0xFF121315),
    onPlain: Color(0xFFF2F3F4),
    plainMuted: Color(0xFFA4A8AF),
    plainLine: Color(0xFF303338),
    settingsGround: Color(0xFF121315),
    settingsGroup: Color(0xFF1D1F22),
    settingsChevron: Color(0xFF6C7077),
  );

  /// The screen's background, under every surface.
  final Color ground;

  /// Cards, rows, sheets and bars.
  final Color surface;

  /// A surface raised over [surface], such as a study card in the dark theme.
  final Color raised;

  /// A notice, a snack bar: its fill, under [ink], and its hairline edge.
  final Color notice;
  final Color noticeLine;

  /// A notice's action, a tonal button on it, and the word on that button.
  final Color noticeButton;
  final Color onNoticeButton;

  /// Primary text, and the quiet fills: a bar, a selection, an avatar.
  final Color ink;

  /// Text and icons on an [ink] fill.
  final Color onInk;

  /// The primary action's fill, under its [onPrimary] label; text and marks
  /// take [accent] (ADR 0147).
  final Color primary;

  /// The edge [primary] sits on.
  final Color primaryEdge;

  /// A primary action's label on [primary].
  final Color onPrimary;

  /// Coloured text, a count, the current tab, and a chart's or a progress
  /// bar's stressed mark: never [primary].
  final Color accent;

  /// The edge a [surface] sits on: a card, a row, a quiet button, the tab bar.
  /// Decoration, so no contrast is asked of it.
  final Color edge;

  /// Text one step quieter than [ink], such as a card's back in a list.
  final Color ink2;

  /// Secondary text.
  final Color muted;

  /// Dividers and the line around a card.
  final Color hairline;

  /// The outline of a field, and the track of a progress bar.
  final Color outline;

  /// The line between a made card's front and its answer, on [surface], and
  /// between two actions of one bar.
  final Color line;

  /// [line] on [brandTint], the fill of a card just changed.
  final Color lineOnTint;

  /// A quiet tint of the ground: a chip, an avatar's circle, a filled blank.
  final Color brandTint;

  /// The card list's hatch, its ground and its stripes: what study hides
  /// until the reveal, drawn by [AppHatch] (#629).
  final Color hatch;
  final Color hatchStripe;

  /// A full-screen colour surface, and the study coach's fill and the study
  /// screen's notice, apart from [primary].
  final Color hero;

  /// Text and the button fill on [hero].
  final Color onHero;

  /// The edge a button on [hero] sits on.
  final Color onHeroEdge;

  /// A button or a chip on [hero], and its label: never white under a
  /// light blue.
  final Color heroButton;
  final Color onHeroButton;

  /// The tab bar's fill: the surface in the light theme, a step lighter in
  /// the dark.
  final Color bar;

  /// The icon of a tab that is not the current one.
  final Color quietIcon;

  /// What a sheet or a dialog dims the screen behind it with: black at 40% in
  /// the light theme and 60% in the dark, never a brand tint (issue #717).
  final Color scrim;

  /// A photo's box outline and its hidden fill.
  final Color brand;

  /// "Know", as text and icons on [surface] or [ground], and as a fill under [onKnow].
  final Color know;
  final Color onKnow;

  /// "Don't know", as the tint over a dragged card; never as text.
  final Color dontKnow;

  /// "Don't know" and destruction, as text on [surface] and as a fill under [onDontKnowText].
  final Color dontKnowText;

  /// The edge a destructive fill sits on.
  final Color dontKnowEdge;
  final Color onDontKnowText;

  /// The line around a card answered "Know" and the mark at its corner; 3:1 on
  /// [surface] and [ground], never text (ADR 0339).
  final Color knowLine;

  /// The same of a card answered "Don't know".
  final Color dontKnowLine;

  /// The colour of every shadow, before its opacity.
  final Color shadow;

  /// A progress bar's learning and new parts, lighter than [accent], its
  /// mastered part; the counts are told in words too (ADR 0318).
  final Color progressLearning;
  final Color progressNew;

  /// The study days' four cobalt steps, from a day without a card to the
  /// busiest third, each 1.5:1 from the next; [heat1] is also a past week's
  /// mastered bar (ADR 0151).
  final Color heat0;
  final Color heat1;
  final Color heat2;
  final Color heat3;

  /// An amber tint: the backlog card's check and a chart's shortfall.
  final Color tintAmber;

  /// A green tint, behind a study card dragged toward "Know".
  final Color tintGreen;

  /// A red tint, behind a study card dragged toward "Don't know".
  final Color tintRed;

  /// "Know" as text on [tintGreen], the tint behind a card dragged toward it.
  final Color onKnowTint;

  /// "Don't know" as text on [tintRed], the tint behind a card dragged toward
  /// it.
  final Color onDontKnowTint;

  /// How far today's day on 홈 is filled, in the mascot's coral, within
  /// [todayRing].
  final Color todayMark;

  /// Today's label under its day on 홈 until the day's goal is met.
  final Color todayText;

  /// A day of 홈's streak whose goal was met, and the check on it.
  final Color dayFull;
  final Color dayCheck;

  /// A day of 홈's streak not met: its ground, how far it is filled, its ring
  /// and the label under it, which a day met has too.
  final Color dayEmpty;
  final Color dayPart;
  final Color dayRing;
  final Color dayText;

  /// Today's ring on 홈 until the day's goal is met.
  final Color todayRing;

  /// The count in 홈's "n일 연속".
  final Color streakNumber;

  /// What a pressed row draws over itself: [ink] at the 10% a pressed
  /// button's label colour is drawn at, so a press dims either alike.
  /// Derived, so the web's token set needs no colour of its own.
  Color get pressed => ink.withValues(alpha: 0.1);

  /// The peach behind 말랑이's face beside the chat.
  final Color deckPeach;

  /// The ground of the Plus page, which has no blue of its own (ADR 0361), its
  /// text, its quieter text and the line around its boxes.
  final Color plain;
  final Color onPlain;
  final Color plainMuted;
  final Color plainLine;

  /// 설정's ground, the groups of rows on it, and the chevron at a row's end
  /// (ADR 0369).
  final Color settingsGround;
  final Color settingsGroup;
  final Color settingsChevron;

  /// These colours with the neutral ones in the places of the ground, the
  /// surfaces, the text and the lines, for a screen drawn on [plain].
  AppColors get onPlainGround => copyWith(
    ground: plain,
    surface: plain,
    ink: onPlain,
    ink2: plainMuted,
    muted: plainMuted,
    hairline: plainLine,
    outline: plainLine,
    brandTint: plainLine,
  );

  /// The tokens of [context]'s theme.
  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>() ??
      (throw StateError('the app theme carries no AppColors'));

  @override
  AppColors copyWith({
    Color? ground,
    Color? surface,
    Color? raised,
    Color? notice,
    Color? noticeLine,
    Color? noticeButton,
    Color? onNoticeButton,
    Color? ink,
    Color? onInk,
    Color? primary,
    Color? primaryEdge,
    Color? onPrimary,
    Color? accent,
    Color? edge,
    Color? ink2,
    Color? muted,
    Color? hairline,
    Color? outline,
    Color? line,
    Color? lineOnTint,
    Color? brandTint,
    Color? hatch,
    Color? hatchStripe,
    Color? hero,
    Color? onHero,
    Color? onHeroEdge,
    Color? heroButton,
    Color? onHeroButton,
    Color? bar,
    Color? quietIcon,
    Color? scrim,
    Color? brand,
    Color? know,
    Color? onKnow,
    Color? dontKnow,
    Color? dontKnowText,
    Color? dontKnowEdge,
    Color? onDontKnowText,
    Color? knowLine,
    Color? dontKnowLine,
    Color? shadow,
    Color? progressLearning,
    Color? progressNew,
    Color? heat0,
    Color? heat1,
    Color? heat2,
    Color? heat3,
    Color? tintAmber,
    Color? tintGreen,
    Color? tintRed,
    Color? onKnowTint,
    Color? onDontKnowTint,
    Color? todayMark,
    Color? todayText,
    Color? dayFull,
    Color? dayCheck,
    Color? dayEmpty,
    Color? dayPart,
    Color? dayRing,
    Color? dayText,
    Color? todayRing,
    Color? streakNumber,
    Color? deckPeach,
    Color? plain,
    Color? onPlain,
    Color? plainMuted,
    Color? plainLine,
    Color? settingsGround,
    Color? settingsGroup,
    Color? settingsChevron,
  }) => AppColors(
    ground: ground ?? this.ground,
    surface: surface ?? this.surface,
    raised: raised ?? this.raised,
    notice: notice ?? this.notice,
    noticeLine: noticeLine ?? this.noticeLine,
    noticeButton: noticeButton ?? this.noticeButton,
    onNoticeButton: onNoticeButton ?? this.onNoticeButton,
    ink: ink ?? this.ink,
    onInk: onInk ?? this.onInk,
    primary: primary ?? this.primary,
    primaryEdge: primaryEdge ?? this.primaryEdge,
    onPrimary: onPrimary ?? this.onPrimary,
    accent: accent ?? this.accent,
    edge: edge ?? this.edge,
    ink2: ink2 ?? this.ink2,
    muted: muted ?? this.muted,
    hairline: hairline ?? this.hairline,
    outline: outline ?? this.outline,
    line: line ?? this.line,
    lineOnTint: lineOnTint ?? this.lineOnTint,
    brandTint: brandTint ?? this.brandTint,
    hatch: hatch ?? this.hatch,
    hatchStripe: hatchStripe ?? this.hatchStripe,
    hero: hero ?? this.hero,
    onHero: onHero ?? this.onHero,
    onHeroEdge: onHeroEdge ?? this.onHeroEdge,
    heroButton: heroButton ?? this.heroButton,
    onHeroButton: onHeroButton ?? this.onHeroButton,
    bar: bar ?? this.bar,
    quietIcon: quietIcon ?? this.quietIcon,
    scrim: scrim ?? this.scrim,
    brand: brand ?? this.brand,
    know: know ?? this.know,
    onKnow: onKnow ?? this.onKnow,
    dontKnow: dontKnow ?? this.dontKnow,
    dontKnowText: dontKnowText ?? this.dontKnowText,
    dontKnowEdge: dontKnowEdge ?? this.dontKnowEdge,
    onDontKnowText: onDontKnowText ?? this.onDontKnowText,
    knowLine: knowLine ?? this.knowLine,
    dontKnowLine: dontKnowLine ?? this.dontKnowLine,
    shadow: shadow ?? this.shadow,
    progressLearning: progressLearning ?? this.progressLearning,
    progressNew: progressNew ?? this.progressNew,
    heat0: heat0 ?? this.heat0,
    heat1: heat1 ?? this.heat1,
    heat2: heat2 ?? this.heat2,
    heat3: heat3 ?? this.heat3,
    tintAmber: tintAmber ?? this.tintAmber,
    tintGreen: tintGreen ?? this.tintGreen,
    tintRed: tintRed ?? this.tintRed,
    onKnowTint: onKnowTint ?? this.onKnowTint,
    onDontKnowTint: onDontKnowTint ?? this.onDontKnowTint,
    todayMark: todayMark ?? this.todayMark,
    todayText: todayText ?? this.todayText,
    dayFull: dayFull ?? this.dayFull,
    dayCheck: dayCheck ?? this.dayCheck,
    dayEmpty: dayEmpty ?? this.dayEmpty,
    dayPart: dayPart ?? this.dayPart,
    dayRing: dayRing ?? this.dayRing,
    dayText: dayText ?? this.dayText,
    todayRing: todayRing ?? this.todayRing,
    streakNumber: streakNumber ?? this.streakNumber,
    deckPeach: deckPeach ?? this.deckPeach,
    plain: plain ?? this.plain,
    onPlain: onPlain ?? this.onPlain,
    plainMuted: plainMuted ?? this.plainMuted,
    plainLine: plainLine ?? this.plainLine,
    settingsGround: settingsGround ?? this.settingsGround,
    settingsGroup: settingsGroup ?? this.settingsGroup,
    settingsChevron: settingsChevron ?? this.settingsChevron,
  );

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t) ?? b;
    return AppColors(
      ground: mix(ground, other.ground),
      surface: mix(surface, other.surface),
      raised: mix(raised, other.raised),
      notice: mix(notice, other.notice),
      noticeLine: mix(noticeLine, other.noticeLine),
      noticeButton: mix(noticeButton, other.noticeButton),
      onNoticeButton: mix(onNoticeButton, other.onNoticeButton),
      ink: mix(ink, other.ink),
      onInk: mix(onInk, other.onInk),
      primary: mix(primary, other.primary),
      primaryEdge: mix(primaryEdge, other.primaryEdge),
      onPrimary: mix(onPrimary, other.onPrimary),
      accent: mix(accent, other.accent),
      edge: mix(edge, other.edge),
      ink2: mix(ink2, other.ink2),
      muted: mix(muted, other.muted),
      hairline: mix(hairline, other.hairline),
      outline: mix(outline, other.outline),
      line: mix(line, other.line),
      lineOnTint: mix(lineOnTint, other.lineOnTint),
      brandTint: mix(brandTint, other.brandTint),
      hatch: mix(hatch, other.hatch),
      hatchStripe: mix(hatchStripe, other.hatchStripe),
      hero: mix(hero, other.hero),
      onHero: mix(onHero, other.onHero),
      onHeroEdge: mix(onHeroEdge, other.onHeroEdge),
      heroButton: mix(heroButton, other.heroButton),
      onHeroButton: mix(onHeroButton, other.onHeroButton),
      bar: mix(bar, other.bar),
      quietIcon: mix(quietIcon, other.quietIcon),
      scrim: mix(scrim, other.scrim),
      brand: mix(brand, other.brand),
      know: mix(know, other.know),
      onKnow: mix(onKnow, other.onKnow),
      dontKnow: mix(dontKnow, other.dontKnow),
      dontKnowText: mix(dontKnowText, other.dontKnowText),
      dontKnowEdge: mix(dontKnowEdge, other.dontKnowEdge),
      onDontKnowText: mix(onDontKnowText, other.onDontKnowText),
      knowLine: mix(knowLine, other.knowLine),
      dontKnowLine: mix(dontKnowLine, other.dontKnowLine),
      shadow: mix(shadow, other.shadow),
      progressLearning: mix(progressLearning, other.progressLearning),
      progressNew: mix(progressNew, other.progressNew),
      heat0: mix(heat0, other.heat0),
      heat1: mix(heat1, other.heat1),
      heat2: mix(heat2, other.heat2),
      heat3: mix(heat3, other.heat3),
      tintAmber: mix(tintAmber, other.tintAmber),
      tintGreen: mix(tintGreen, other.tintGreen),
      tintRed: mix(tintRed, other.tintRed),
      onKnowTint: mix(onKnowTint, other.onKnowTint),
      onDontKnowTint: mix(onDontKnowTint, other.onDontKnowTint),
      todayMark: mix(todayMark, other.todayMark),
      todayText: mix(todayText, other.todayText),
      dayFull: mix(dayFull, other.dayFull),
      dayCheck: mix(dayCheck, other.dayCheck),
      dayEmpty: mix(dayEmpty, other.dayEmpty),
      dayPart: mix(dayPart, other.dayPart),
      dayRing: mix(dayRing, other.dayRing),
      dayText: mix(dayText, other.dayText),
      todayRing: mix(todayRing, other.todayRing),
      streakNumber: mix(streakNumber, other.streakNumber),
      deckPeach: mix(deckPeach, other.deckPeach),
      plain: mix(plain, other.plain),
      onPlain: mix(onPlain, other.onPlain),
      plainMuted: mix(plainMuted, other.plainMuted),
      plainLine: mix(plainLine, other.plainLine),
      settingsGround: mix(settingsGround, other.settingsGround),
      settingsGroup: mix(settingsGroup, other.settingsGroup),
      settingsChevron: mix(settingsChevron, other.settingsChevron),
    );
  }
}

/// The light theme.
final lightTheme = _theme(Brightness.light, AppColors.light);

/// The dark theme.
final darkTheme = _theme(Brightness.dark, AppColors.dark);

/// The two themes of a screen drawn on [AppColors.plain].
final _lightPlainTheme = _theme(
  Brightness.light,
  AppColors.light.onPlainGround,
);
final _darkPlainTheme = _theme(Brightness.dark, AppColors.dark.onPlainGround);

/// The theme of a screen drawn on [AppColors.plain], by [brightness].
ThemeData plainTheme(Brightness brightness) => switch (brightness) {
  Brightness.light => _lightPlainTheme,
  Brightness.dark => _darkPlainTheme,
};

final _lightSettingsTheme = _settingsTheme(Brightness.light, AppColors.light);
final _darkSettingsTheme = _settingsTheme(Brightness.dark, AppColors.dark);

ThemeData _settingsTheme(Brightness brightness, AppColors colors) => _theme(
  brightness,
  colors.onPlainGround.copyWith(
    ground: colors.settingsGround,
    surface: colors.settingsGroup,
  ),
);

/// The theme of 설정 and the screens it opens, by [brightness].
ThemeData settingsTheme(Brightness brightness) => switch (brightness) {
  Brightness.light => _lightSettingsTheme,
  Brightness.dark => _darkSettingsTheme,
};

ThemeData _theme(Brightness brightness, AppColors colors) {
  final scheme = ColorScheme(
    brightness: brightness,
    primary: colors.accent,
    onPrimary: colors.onInk,
    secondary: colors.ink2,
    onSecondary: colors.surface,
    error: colors.dontKnowText,
    onError: colors.onDontKnowText,
    surface: colors.surface,
    onSurface: colors.ink,
    onSurfaceVariant: colors.muted,
    surfaceContainerLowest: colors.surface,
    surfaceContainerLow: colors.surface,
    surfaceContainer: colors.surface,
    surfaceContainerHigh: colors.surface,
    surfaceContainerHighest: colors.ground,
    outline: colors.outline,
    outlineVariant: colors.hairline,
    shadow: colors.shadow,
    inverseSurface: colors.ink,
    onInverseSurface: colors.onInk,
  );
  final control = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadius.button),
  );
  const buttonSize = Size(AppSize.tapTarget, AppSize.button);
  final textTheme = AppType.textTheme.apply(
    bodyColor: colors.ink,
    displayColor: colors.ink,
  );
  return ThemeData(
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: appFontFamily,
    textTheme: textTheme,
    scaffoldBackgroundColor: colors.ground,
    extensions: [colors],
    // A pressed row or button dims under its text's colour, at once, with
    // no splash spreading from the finger (#454).
    splashFactory: NoSplash.splashFactory,
    highlightColor: colors.pressed,
    // Stroke icons in place of Material's back and close glyphs.
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => const AppIcon(AppGlyph.back),
      closeButtonIconBuilder: (_) => const AppIcon(AppGlyph.close),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.ground,
      foregroundColor: colors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: AppType.title.copyWith(color: colors.ink),
    ),
    dividerTheme: DividerThemeData(color: colors.hairline),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: buttonSize,
        shape: control,
        textStyle: AppType.button,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: buttonSize,
        shape: control,
        textStyle: AppType.button,
        foregroundColor: colors.ink,
        side: BorderSide.none,
        backgroundColor: colors.surface,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(AppSize.tapTarget, AppSize.tapTarget),
        shape: control,
        textStyle: AppType.label,
        foregroundColor: colors.ink,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surface,
      hintStyle: AppType.body.copyWith(color: colors.muted),
      prefixIconColor: colors.muted,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpace.s16,
        vertical: AppSpace.s12,
      ),
      border: _fieldBorder(colors.outline, 1),
      enabledBorder: _fieldBorder(colors.outline, 1),
      focusedBorder: _fieldBorder(colors.accent, 2),
      errorBorder: _fieldBorder(colors.dontKnowText, 1),
      focusedErrorBorder: _fieldBorder(colors.dontKnowText, 2),
      errorStyle: AppType.caption.copyWith(color: colors.dontKnowText),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.ground,
      modalBackgroundColor: colors.ground,
      modalBarrierColor: colors.scrim,
      showDragHandle: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    // On, the accent track; off, a muted thumb and outline, each at least
    // 3:1 on the ground.
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? colors.onInk : colors.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? colors.accent
            : colors.surface,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? colors.accent
            : colors.muted,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      elevation: AppSize.noticeElevation,
      backgroundColor: colors.notice,
      shape: control.copyWith(side: BorderSide(color: colors.noticeLine)),
      contentTextStyle: AppType.secondary.copyWith(color: colors.ink),
      actionTextColor: colors.onNoticeButton,
      actionBackgroundColor: colors.noticeButton,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: colors.surface,
      textStyle: AppType.body.copyWith(color: colors.ink),
      shape: control,
    ),
    // A pull-down menu: rounded, softly shadowed, with items at least a tap
    // target high, unlike Material's dropdown.
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(colors.raised),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shadowColor: WidgetStatePropertyAll(colors.shadow),
        elevation: const WidgetStatePropertyAll(AppSize.menuElevation),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(AppRadius.menu)),
          ),
        ),
      ),
    ),
    menuButtonTheme: MenuButtonThemeData(
      style: ButtonStyle(
        foregroundColor: WidgetStatePropertyAll(colors.ink),
        iconColor: WidgetStatePropertyAll(colors.ink),
        textStyle: WidgetStatePropertyAll(AppType.body),
        minimumSize: const WidgetStatePropertyAll(Size(0, AppSize.tapTarget)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s8),
        ),
      ),
    ),
  );
}

/// A field's rounded border in [color], [width] pixels wide.
OutlineInputBorder _fieldBorder(Color color, double width) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.field),
      borderSide: BorderSide(color: color, width: width),
    );
