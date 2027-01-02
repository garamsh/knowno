import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ko.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ko'),
    Locale('en'),
  ];

  /// The app's name, shown by the operating system.
  ///
  /// In ko, this message translates to:
  /// **'알아몰라'**
  String get appTitle;

  /// Title of the new-deck sheet and of the sheet that names a new deck, and the deck choosers' new deck.
  ///
  /// In ko, this message translates to:
  /// **'새 노트'**
  String get newDeck;

  /// Label of the menu button on a deck.
  ///
  /// In ko, this message translates to:
  /// **'노트 설정'**
  String get deckActions;

  /// Screen-reader name of the ⋯ menu in the photo import list's top bar, which holds the retake and the card report.
  ///
  /// In ko, this message translates to:
  /// **'사진 작업'**
  String get importActions;

  /// Menu item and dialog title for renaming a deck.
  ///
  /// In ko, this message translates to:
  /// **'노트 이름 바꾸기'**
  String get renameDeck;

  /// The deck menu's item, and the title of the sheet in which the user chooses a note's cover.
  ///
  /// In ko, this message translates to:
  /// **'노트 꾸미기'**
  String get deckAppearance;

  /// On 새 노트: the button under the note's cover, and the title of the covers it leads to.
  ///
  /// In ko, this message translates to:
  /// **'표지 바꾸기'**
  String get changeCover;

  /// Over the covers a note can have.
  ///
  /// In ko, this message translates to:
  /// **'외운 만큼 색이 칠해져요'**
  String get coversPaintAsLearned;

  /// Over the covers, for a note that shows a photo in place of one.
  ///
  /// In ko, this message translates to:
  /// **'표지를 고르면 지금 사진은 지워져요'**
  String get coverReplacesPhoto;

  /// On 새 노트: the button that makes the note.
  ///
  /// In ko, this message translates to:
  /// **'만들기'**
  String get makeDeck;

  /// What a screen reader calls a cover among the choices of 노트 꾸미기 and 새 노트, by the cover's name in the code.
  ///
  /// In ko, this message translates to:
  /// **'{cover, select, teapot{주전자} daruma{다루마} lantern{홍등} wordCards{낱말카드} fan{부채} eraser{지우개} inkstone{벼루} combPot{토기} camel{낙타} lighthouse{등대} coinPurse{동전지갑} peas{완두} candle{양초} yoyo{요요} abacus{주판} mortar{약절구} stamp{도장} oldMonitor{옛 모니터} janggu{장구} bundle{보따리} answerSheet{답안지} acorn{도토리} mushroom{버섯} radish{순무} shell{조개} mitten{벙어리장갑} snail{달팽이} other{표지}}'**
  String coverName(String cover);

  /// Menu item for deleting a deck.
  ///
  /// In ko, this message translates to:
  /// **'노트 삭제'**
  String get deleteDeck;

  /// Title of the deck deletion confirmation.
  ///
  /// In ko, this message translates to:
  /// **'\"{name}\" 노트를 삭제할까요?'**
  String deleteDeckTitle(String name);

  /// Body of the deck deletion confirmation, naming how many cards go with the deck.
  ///
  /// In ko, this message translates to:
  /// **'{count, plural, =0{이 노트에는 카드가 없어요.} other{카드 {count}장도 함께 삭제돼요.}}'**
  String deleteDeckBody(int count);

  /// Label of the deck name field.
  ///
  /// In ko, this message translates to:
  /// **'노트 이름'**
  String get deckName;

  /// Error shown when a deck name is empty.
  ///
  /// In ko, this message translates to:
  /// **'이름을 입력해 주세요'**
  String get deckNameRequired;

  /// Shown when a deck has no card.
  ///
  /// In ko, this message translates to:
  /// **'아직 카드가 없어요'**
  String get noCards;

  /// Bottom-bar button for adding a card, and the title of the sheet of ways to add one.
  ///
  /// In ko, this message translates to:
  /// **'카드 추가'**
  String get newCard;

  /// Title of the card editor for a new card.
  ///
  /// In ko, this message translates to:
  /// **'새 카드'**
  String get newCardTitle;

  /// Screen title for editing a card.
  ///
  /// In ko, this message translates to:
  /// **'카드 편집'**
  String get editCard;

  /// Button at the end of the card editor that deletes the card, after a confirmation.
  ///
  /// In ko, this message translates to:
  /// **'카드 삭제'**
  String get deleteCard;

  /// Label of the card front field.
  ///
  /// In ko, this message translates to:
  /// **'앞면'**
  String get cardFront;

  /// Label of the card back field.
  ///
  /// In ko, this message translates to:
  /// **'뒷면'**
  String get cardBack;

  /// Error shown when a card side is empty.
  ///
  /// In ko, this message translates to:
  /// **'내용을 적어 주세요'**
  String get cardSideRequired;

  /// How a screen reader reads an empty blank of a table or cloze card.
  ///
  /// In ko, this message translates to:
  /// **'빈칸'**
  String get blank;

  /// Title of the sheet that shows a card whole: its front and back under labels of the same rank, or a table or cloze card with its blanks filled.
  ///
  /// In ko, this message translates to:
  /// **'카드'**
  String get wholeCard;

  /// Error under the cloze line on save when one of its blanks holds no text.
  ///
  /// In ko, this message translates to:
  /// **'빈칸에 내용을 넣어 주세요'**
  String get clozeBlankEmpty;

  /// Error under the cloze line on save when it has no blank holding text.
  ///
  /// In ko, this message translates to:
  /// **'빈칸을 하나 이상 넣어 주세요'**
  String get clozeBlankRequired;

  /// The row after the card editor's last group, after a +, the sheet of 칸 types it opens, and what a screen reader reads for it.
  ///
  /// In ko, this message translates to:
  /// **'칸 추가'**
  String get addBlock;

  /// A text block's type, in the add sheet and over the block in the card editor.
  ///
  /// In ko, this message translates to:
  /// **'글'**
  String get blockText;

  /// The line under 글 in the add sheet.
  ///
  /// In ko, this message translates to:
  /// **'앞면과 뒷면에 글을 적어요'**
  String get blockTextDescription;

  /// A 단어 칸's type, in the add sheet and over its group in the card editor.
  ///
  /// In ko, this message translates to:
  /// **'단어'**
  String get blockSenses;

  /// The line under 단어 in the add sheet.
  ///
  /// In ko, this message translates to:
  /// **'단어와 뜻을 함께 적어요'**
  String get blockSensesDescription;

  /// A table block's type, in the add sheet and over the block in the card editor.
  ///
  /// In ko, this message translates to:
  /// **'표'**
  String get blockTable;

  /// The line under 표 in the add sheet.
  ///
  /// In ko, this message translates to:
  /// **'가릴 부분을 골라요'**
  String get blockTableDescription;

  /// A cloze block's type, in the add sheet and over the block in the card editor.
  ///
  /// In ko, this message translates to:
  /// **'빈칸 문장'**
  String get blockCloze;

  /// The line under 빈칸 문장 in the add sheet, and the hint of a cloze block's line.
  ///
  /// In ko, this message translates to:
  /// **'문장 속 단어를 가려요'**
  String get blockClozeDescription;

  /// An image block's type, in the add sheet and over the block in the card editor, and what a card side's text and a screen reader say for a photo.
  ///
  /// In ko, this message translates to:
  /// **'사진'**
  String get blockImage;

  /// The line under 사진 in the add sheet.
  ///
  /// In ko, this message translates to:
  /// **'사진 위에 가릴 곳을 그려요'**
  String get blockImageDescription;

  /// In an image block of the card editor: the button that picks the photo from the photo library.
  ///
  /// In ko, this message translates to:
  /// **'앨범에서 고르기'**
  String get imageFromAlbum;

  /// In an image block of the card editor: the button that takes the photo with the camera.
  ///
  /// In ko, this message translates to:
  /// **'사진 찍기'**
  String get imageFromCamera;

  /// In a photo block of the card editor holding a photo: the button that picks another photo from the album in its place, keeping the blanks.
  ///
  /// In ko, this message translates to:
  /// **'다른 사진 고르기'**
  String get imagePickAnother;

  /// In a photo block of the card editor holding a photo: the button that takes a new photo in its place, keeping the blanks.
  ///
  /// In ko, this message translates to:
  /// **'다시 찍기'**
  String get imageRetake;

  /// In a photo block of the card editor holding a photo: the button that deletes the photo and its blanks from the block, offering an undo.
  ///
  /// In ko, this message translates to:
  /// **'사진 삭제'**
  String get imageRemove;

  /// In an image block of the card editor: shown when the picked photo, the camera or the photo library could not be read.
  ///
  /// In ko, this message translates to:
  /// **'사진을 불러오지 못했어요. 다시 시도해 주세요.'**
  String get imageUnreadable;

  /// Error under an image block of the card editor on save while it holds no photo.
  ///
  /// In ko, this message translates to:
  /// **'사진을 골라 주세요'**
  String get imageRequired;

  /// Line under an image block's photo in the card editor, saying how to draw a box over it.
  ///
  /// In ko, this message translates to:
  /// **'사진 위를 끌어서 빈칸을 그리거나 \'빈칸 추가\'를 눌러요'**
  String get imageHint;

  /// Accessible name of a box over a photo in the card editor, and the heading of its tools while it is selected.
  ///
  /// In ko, this message translates to:
  /// **'빈칸 {number}'**
  String imageBox(int number);

  /// Button under an image block's photo that adds a box in its middle, the way to draw one without a drag.
  ///
  /// In ko, this message translates to:
  /// **'빈칸 추가'**
  String get imageAddBox;

  /// Field of the selected box over a photo: the answer shown in it once revealed.
  ///
  /// In ko, this message translates to:
  /// **'정답 (선택)'**
  String get imageBoxAnswer;

  /// Tooltip of the button that moves the selected box over a photo left, without a drag.
  ///
  /// In ko, this message translates to:
  /// **'왼쪽으로 옮기기'**
  String get imageBoxLeft;

  /// Tooltip of the button that moves the selected box over a photo right, without a drag.
  ///
  /// In ko, this message translates to:
  /// **'오른쪽으로 옮기기'**
  String get imageBoxRight;

  /// Tooltip of the button that moves the selected box over a photo up, without a drag.
  ///
  /// In ko, this message translates to:
  /// **'위로 옮기기'**
  String get imageBoxUp;

  /// Tooltip of the button that moves the selected box over a photo down, without a drag.
  ///
  /// In ko, this message translates to:
  /// **'아래로 옮기기'**
  String get imageBoxDown;

  /// Tooltip of the button that widens the selected box over a photo, without a drag.
  ///
  /// In ko, this message translates to:
  /// **'가로 늘리기'**
  String get imageBoxWider;

  /// Tooltip of the button that narrows the selected box over a photo, without a drag.
  ///
  /// In ko, this message translates to:
  /// **'가로 줄이기'**
  String get imageBoxNarrower;

  /// Tooltip of the button that makes the selected box over a photo taller, without a drag.
  ///
  /// In ko, this message translates to:
  /// **'세로 늘리기'**
  String get imageBoxTaller;

  /// Tooltip of the button that makes the selected box over a photo shorter, without a drag.
  ///
  /// In ko, this message translates to:
  /// **'세로 줄이기'**
  String get imageBoxShorter;

  /// Button that removes the selected box over a photo.
  ///
  /// In ko, this message translates to:
  /// **'빈칸 삭제'**
  String get imageBoxDelete;

  /// A sound block's type, in the add sheet and over the block in the card editor, and what a card side's text and a screen reader say for a sound.
  ///
  /// In ko, this message translates to:
  /// **'소리'**
  String get blockAudio;

  /// The line under 소리 in the add sheet.
  ///
  /// In ko, this message translates to:
  /// **'녹음하거나 파일을 넣어요'**
  String get blockAudioDescription;

  /// Accessible name and tooltip of a sound block's play control, and the study cards' screen reader action that plays the card's sound.
  ///
  /// In ko, this message translates to:
  /// **'소리 듣기'**
  String get playAudio;

  /// In a sound block of the card editor: the button that starts recording from the microphone.
  ///
  /// In ko, this message translates to:
  /// **'녹음하기'**
  String get audioRecord;

  /// In a sound block of the card editor: the button that picks an audio file.
  ///
  /// In ko, this message translates to:
  /// **'파일에서 고르기'**
  String get audioPick;

  /// In a sound block of the card editor holding a sound: the button that records a new one in its place.
  ///
  /// In ko, this message translates to:
  /// **'다시 녹음'**
  String get audioRecordAgain;

  /// In a sound block of the card editor holding a sound: the button that picks another audio file in its place.
  ///
  /// In ko, this message translates to:
  /// **'다른 파일 고르기'**
  String get audioPickAnother;

  /// In a sound block of the card editor holding a sound: the button that deletes the sound from the block, offering an undo.
  ///
  /// In ko, this message translates to:
  /// **'소리 삭제'**
  String get audioRemove;

  /// In a sound block of the card editor while recording: the button that stops recording and keeps it.
  ///
  /// In ko, this message translates to:
  /// **'녹음 끝내기'**
  String get audioStopRecording;

  /// In a sound block of the card editor while recording: the time recorded so far and the longest a recording may be, each as m:ss.
  ///
  /// In ko, this message translates to:
  /// **'녹음 중 {elapsed} / {limit}'**
  String audioRecording(String elapsed, String limit);

  /// In a sound block of the card editor: shown when the recording or the picked file could not be read.
  ///
  /// In ko, this message translates to:
  /// **'소리를 불러오지 못했어요. 다시 시도해 주세요.'**
  String get audioUnreadable;

  /// In a sound block of the card editor: shown when the picked file plays longer, or is larger, than a sound may be.
  ///
  /// In ko, this message translates to:
  /// **'{seconds}초, 5MB까지인 파일을 골라 주세요'**
  String audioTooLarge(int seconds);

  /// In a sound block of the card editor: shown when the user has not let the app use the microphone.
  ///
  /// In ko, this message translates to:
  /// **'마이크를 쓸 수 없어요. 설정에서 마이크 접근을 허용해 주세요.'**
  String get microphoneDenied;

  /// Error under a sound block of the card editor on save while it holds no sound.
  ///
  /// In ko, this message translates to:
  /// **'소리를 넣어 주세요'**
  String get audioRequired;

  /// Snack bar shown when a sound cannot be read or played, such as one not yet downloaded while offline.
  ///
  /// In ko, this message translates to:
  /// **'소리를 재생하지 못했어요'**
  String get audioUnplayable;

  /// Settings row: the switch that plays a study card's front sound once when the card appears.
  ///
  /// In ko, this message translates to:
  /// **'앞면 소리 자동 재생'**
  String get autoplayAudio;

  /// Screen-reader name of a 칸's menu in the card editor, which moves it up or down or deletes it.
  ///
  /// In ko, this message translates to:
  /// **'{number}번째 칸 메뉴'**
  String blockMenu(int number);

  /// Error under the card editor's column on save when the card shows nothing before the reveal.
  ///
  /// In ko, this message translates to:
  /// **'앞면에 보일 내용을 하나 이상 넣어 주세요'**
  String get cardNothingBefore;

  /// Error under the card editor's column on save when the reveal adds nothing to the card.
  ///
  /// In ko, this message translates to:
  /// **'뒷면이나 빈칸을 하나 이상 넣어 주세요'**
  String get cardNothingAdded;

  /// The word field of a 단어 칸, and its chip in 앞면에 보일 것.
  ///
  /// In ko, this message translates to:
  /// **'단어'**
  String get wordTerm;

  /// The row of a 단어 칸 choosing whether the word or its meanings show before the reveal.
  ///
  /// In ko, this message translates to:
  /// **'앞면에 보일 것'**
  String get wordAskFirst;

  /// Item of a block's menu in the card editor that deletes the block, and of a sense's menu or a preset's menu that deletes it.
  ///
  /// In ko, this message translates to:
  /// **'삭제'**
  String get deleteBlock;

  /// What a screen reader reads for a 표 block's toolbar over the table.
  ///
  /// In ko, this message translates to:
  /// **'표 도구'**
  String get tableToolbar;

  /// The table toolbar's toggle that makes the selected cell a blank or a plain cell again, shown on or off.
  ///
  /// In ko, this message translates to:
  /// **'빈칸'**
  String get tableBlankToggle;

  /// The action of the snack bar shown after a delete in the card editor, which puts back what was deleted.
  ///
  /// In ko, this message translates to:
  /// **'되돌리기'**
  String get undo;

  /// Snack bar after a block of the card editor is deleted, with an undo.
  ///
  /// In ko, this message translates to:
  /// **'칸을 삭제했어요'**
  String get deletedBlock;

  /// Snack bar after a meaning of a 단어 block is deleted, with an undo.
  ///
  /// In ko, this message translates to:
  /// **'뜻을 삭제했어요'**
  String get deletedSense;

  /// Snack bar after a blank on a photo is deleted, with an undo.
  ///
  /// In ko, this message translates to:
  /// **'빈칸을 삭제했어요'**
  String get deletedBox;

  /// Snack bar after a photo block's photo is deleted, with an undo.
  ///
  /// In ko, this message translates to:
  /// **'사진을 삭제했어요'**
  String get deletedImage;

  /// Snack bar after a sound block's sound is deleted, with an undo.
  ///
  /// In ko, this message translates to:
  /// **'소리를 삭제했어요'**
  String get deletedAudio;

  /// Snack bar after a row of a 표 block is deleted, with an undo.
  ///
  /// In ko, this message translates to:
  /// **'{row}행을 삭제했어요'**
  String deletedRow(int row);

  /// Snack bar after a column of a 표 block is deleted, with an undo.
  ///
  /// In ko, this message translates to:
  /// **'{column}열을 삭제했어요'**
  String deletedColumn(int column);

  /// The table toolbar's button that opens the menu removing the selected cell's row or column.
  ///
  /// In ko, this message translates to:
  /// **'삭제'**
  String get tableRemove;

  /// What a screen reader reads for a column's header field in a 표 block.
  ///
  /// In ko, this message translates to:
  /// **'{column}열 머리글'**
  String tableHeaderCell(int column);

  /// A cell's place in a 표 block, as a screen reader reads it; rows count the table's body from 1.
  ///
  /// In ko, this message translates to:
  /// **'{row}행 {column}열'**
  String tableCell(int row, int column);

  /// Button under a 표 block's grid that adds a row.
  ///
  /// In ko, this message translates to:
  /// **'행 추가'**
  String get addRow;

  /// Button under a 표 block's grid that adds a column.
  ///
  /// In ko, this message translates to:
  /// **'열 추가'**
  String get addColumn;

  /// Item of a 표 block's 삭제 menu that deletes the selected cell's row; a table keeps at least one row.
  ///
  /// In ko, this message translates to:
  /// **'{row}행 삭제'**
  String deleteRow(int row);

  /// Item of a 표 block's 삭제 menu that deletes the selected cell's column; a table keeps at least one column.
  ///
  /// In ko, this message translates to:
  /// **'{column}열 삭제'**
  String deleteColumn(int column);

  /// Error under a 표 block's grid when a table is saved with no blank.
  ///
  /// In ko, this message translates to:
  /// **'빈칸으로 할 칸을 하나 이상 골라 주세요'**
  String get tableBlankRequired;

  /// Error under a 표 block's grid when a cell chosen as a blank holds no text.
  ///
  /// In ko, this message translates to:
  /// **'빈칸으로 고른 칸에 내용을 적어 주세요'**
  String get tableBlankEmpty;

  /// Under a card the card editor shows read-only, because it records a template, or a template version, this build does not know.
  ///
  /// In ko, this message translates to:
  /// **'새 버전의 앱에서 만든 카드라 이 버전에서는 편집할 수 없어요. 앱을 업데이트해 주세요.'**
  String get cardNeedsUpdate;

  /// What a screen reader reads for the deck name at the top of the card editor.
  ///
  /// In ko, this message translates to:
  /// **'{deck} 노트'**
  String cardDeck(String deck);

  /// The card editor's top-bar action that opens the card as study shows it, and that screen's title.
  ///
  /// In ko, this message translates to:
  /// **'미리보기'**
  String get previewCard;

  /// Hint under the preview's card while it shows a card studied front then back as answered, its front over its back.
  ///
  /// In ko, this message translates to:
  /// **'다시 탭하면 앞면으로 돌아가요'**
  String get previewTapToFront;

  /// Hint under the preview's card while it shows the card as study's current card does: a front, or a card studied on one face with its blanks empty.
  ///
  /// In ko, this message translates to:
  /// **'카드를 탭하면 답이 보여요'**
  String get previewTapToReveal;

  /// Hint under the preview's card while it shows a card studied on one face with its blanks filled.
  ///
  /// In ko, this message translates to:
  /// **'다시 탭하면 빈칸으로 돌아가요'**
  String get previewTapToHide;

  /// Hint inside a sense's label field in a 뜻 목록 block, and what a screen reader reads for it while the block is one meaning.
  ///
  /// In ko, this message translates to:
  /// **'라벨'**
  String get senseLabelHint;

  /// What a screen reader reads for the label field of a numbered sense in a 뜻 목록 block.
  ///
  /// In ko, this message translates to:
  /// **'뜻 {number} 라벨'**
  String senseLabelField(int number);

  /// Title of the settings screen of the labels offered above the keyboard, its settings row, and the screen-reader name of that strip.
  ///
  /// In ko, this message translates to:
  /// **'라벨'**
  String get labelPresetsTitle;

  /// The one sentence under the 라벨 screen's title.
  ///
  /// In ko, this message translates to:
  /// **'카드를 만들 때 키보드 위에 이 순서로 나와요.'**
  String get labelPresetsBody;

  /// Button at the end of the label strip above the keyboard that opens the 라벨 screen.
  ///
  /// In ko, this message translates to:
  /// **'관리'**
  String get manageLabelPresets;

  /// The row at the end of the presets on the 라벨 screen that adds one, after a +.
  ///
  /// In ko, this message translates to:
  /// **'라벨 추가'**
  String get addLabelPreset;

  /// Item of a preset's menu, a block's menu or a sense's menu in the card editor, that moves it up one place.
  ///
  /// In ko, this message translates to:
  /// **'위로'**
  String get moveUp;

  /// Item of a preset's menu, a block's menu or a sense's menu in the card editor, that moves it down one place.
  ///
  /// In ko, this message translates to:
  /// **'아래로'**
  String get moveDown;

  /// Screen-reader name of a preset's row, which a tap edits; name may be empty.
  ///
  /// In ko, this message translates to:
  /// **'{label} {name} 편집'**
  String editLabelPreset(String label, String name);

  /// Screen-reader name of a preset's menu on the 라벨 screen, which moves it up or down or deletes it.
  ///
  /// In ko, this message translates to:
  /// **'{label} 메뉴'**
  String labelPresetMenu(String label);

  /// Label of the field of a preset's label, such as 명, while it is edited.
  ///
  /// In ko, this message translates to:
  /// **'라벨'**
  String get labelPresetLabel;

  /// Label of the field of a preset's optional name, such as 명사, while it is edited.
  ///
  /// In ko, this message translates to:
  /// **'이름 (선택)'**
  String get labelPresetName;

  /// Button that ends editing a preset and stores it.
  ///
  /// In ko, this message translates to:
  /// **'완료'**
  String get labelPresetDone;

  /// Error under an empty preset label when its editing is done.
  ///
  /// In ko, this message translates to:
  /// **'라벨을 적어 주세요'**
  String get labelPresetRequired;

  /// Label of a numbered sense's meaning field in a 뜻 목록 block, numbered from 1.
  ///
  /// In ko, this message translates to:
  /// **'뜻 {number}'**
  String senseHeading(int number);

  /// Hint inside the meaning field of a 뜻 목록 block that holds one sense, and what a screen reader reads for it.
  ///
  /// In ko, this message translates to:
  /// **'뜻'**
  String get senseMeaning;

  /// Screen-reader name of a sense's menu in a 뜻 목록 block, which moves the sense up or down or deletes it; numbered from 1.
  ///
  /// In ko, this message translates to:
  /// **'{number}번째 뜻 메뉴'**
  String senseMenu(int number);

  /// Label of the examples field of a sense stored with examples, in a 뜻 목록 block.
  ///
  /// In ko, this message translates to:
  /// **'예문'**
  String get senseExamples;

  /// Hint inside a sense's examples field: one example per line, optional.
  ///
  /// In ko, this message translates to:
  /// **'한 줄에 하나씩, 없으면 비워 두세요'**
  String get senseExamplesHint;

  /// Error under a numbered sense whose meaning is empty when the card is saved.
  ///
  /// In ko, this message translates to:
  /// **'뜻을 적어 주세요'**
  String get senseMeaningRequired;

  /// Button under a 뜻 목록 block's senses that adds a sense.
  ///
  /// In ko, this message translates to:
  /// **'뜻 추가'**
  String get addSense;

  /// Title of the sheet shown when a card's front duplicates another in the deck.
  ///
  /// In ko, this message translates to:
  /// **'이 노트에 이미 있는 카드예요'**
  String get duplicateTitle;

  /// Line under the duplicate sheet's title: comparing fronts ignores case and spacing.
  ///
  /// In ko, this message translates to:
  /// **'대소문자와 띄어쓰기는 구분하지 않아요.'**
  String get duplicateBody;

  /// Duplicate dialog action that opens the existing card.
  ///
  /// In ko, this message translates to:
  /// **'기존 카드 열기'**
  String get openExistingCard;

  /// Duplicate dialog action that adds the new card anyway.
  ///
  /// In ko, this message translates to:
  /// **'그래도 추가'**
  String get addAnyway;

  /// Duplicate dialog action that saves the edited card anyway.
  ///
  /// In ko, this message translates to:
  /// **'그래도 저장'**
  String get saveAnyway;

  /// Stands in for a content block of a type this version cannot show.
  ///
  /// In ko, this message translates to:
  /// **'[이 버전에서 표시할 수 없는 내용: {type}]'**
  String unsupportedContent(String type);

  /// Shown when the local database fails.
  ///
  /// In ko, this message translates to:
  /// **'기기 저장소를 읽거나 쓰지 못했어요. 다시 시도해 주세요.'**
  String get storageFailure;

  /// Shown when a stored card cannot be read.
  ///
  /// In ko, this message translates to:
  /// **'이 노트에 읽을 수 없는 카드가 있어요.'**
  String get unreadableCard;

  /// Dismisses a dialog without acting.
  ///
  /// In ko, this message translates to:
  /// **'취소'**
  String get cancel;

  /// Confirms a dialog.
  ///
  /// In ko, this message translates to:
  /// **'저장'**
  String get save;

  /// Primary button of the sheet that names a new deck.
  ///
  /// In ko, this message translates to:
  /// **'만들기'**
  String get create;

  /// Deck menu item for renaming.
  ///
  /// In ko, this message translates to:
  /// **'이름 바꾸기'**
  String get rename;

  /// Confirms a deletion.
  ///
  /// In ko, this message translates to:
  /// **'삭제'**
  String get delete;

  /// Answer: the user knew the card. Shown on the current card while it is dragged right, and the name of its screen-reader action.
  ///
  /// In ko, this message translates to:
  /// **'안다'**
  String get know;

  /// Answer: the user did not know the card. Shown on the current card while it is dragged left, and the name of its screen-reader action.
  ///
  /// In ko, this message translates to:
  /// **'모른다'**
  String get dontKnow;

  /// Label of the study screen's close button.
  ///
  /// In ko, this message translates to:
  /// **'닫기'**
  String get close;

  /// Accessibility label of the current card, which shows its front alone.
  ///
  /// In ko, this message translates to:
  /// **'앞면: {front}'**
  String currentCardSemantics(String front);

  /// Accessibility label of a card answered earlier in the session; changed is 'yes' when the answer differs from the one first given.
  ///
  /// In ko, this message translates to:
  /// **'앞면: {front}. 뒷면: {back}. 응답: {answer}{changed, select, yes{. 수정됨} other{}}'**
  String previousCardSemantics(
    String front,
    String back,
    String answer,
    String changed,
  );

  /// Accessibility hint of tapping the card answered just before the current one: it opens the whole card.
  ///
  /// In ko, this message translates to:
  /// **'카드 전체 보기'**
  String get showWholeCard;

  /// Screen-reader action on a card answered earlier as Don't know: changes its answer to Know.
  ///
  /// In ko, this message translates to:
  /// **'안다로 바꾸기'**
  String get changeToKnow;

  /// Screen-reader action on a card answered earlier as Know: changes its answer to Don't know.
  ///
  /// In ko, this message translates to:
  /// **'모른다로 바꾸기'**
  String get changeToDontKnow;

  /// Shown behind a card answered earlier while it is dragged right, toward Know.
  ///
  /// In ko, this message translates to:
  /// **'안다로 바꿔요'**
  String get changingToKnow;

  /// Shown behind a card answered earlier while it is dragged left, toward Don't know.
  ///
  /// In ko, this message translates to:
  /// **'모른다로 바꿔요'**
  String get changingToDontKnow;

  /// In the previous card's empty place, under an up arrow, before a session's first answer when no card of the day was answered earlier: answered cards stack up here.
  ///
  /// In ko, this message translates to:
  /// **'응답한 카드가 여기에 쌓여요'**
  String get previousPlaceholder;

  /// Label on the card in the previous card's place when a session opens on a study day with answers: the last card answered in an earlier session.
  ///
  /// In ko, this message translates to:
  /// **'지난번 마지막 카드'**
  String get earlierCard;

  /// First step of the study screen's coach: swipe the card right when you know it.
  ///
  /// In ko, this message translates to:
  /// **'알면 오른쪽으로 밀어요'**
  String get studyCoachKnow;

  /// Second step of the study screen's coach: swipe the card left when you don't know it.
  ///
  /// In ko, this message translates to:
  /// **'모르면 왼쪽으로 밀어요'**
  String get studyCoachDontKnow;

  /// Third step of the study screen's coach: an answered card comes up above, and a swipe changes its answer.
  ///
  /// In ko, this message translates to:
  /// **'응답한 카드는 위로 올라와요. 밀어서 응답을 바꿀 수 있어요'**
  String get studyCoachRedecide;

  /// Small text button alone, centred under the study screen's cards, that shows its coach again.
  ///
  /// In ko, this message translates to:
  /// **'안내 다시 보기'**
  String get studyCoachReplay;

  /// Front of the sample answered card the study screen's coach shows in its third step: an English word.
  ///
  /// In ko, this message translates to:
  /// **'deadline'**
  String get studyCoachSampleFront;

  /// Back of the sample answered card the study screen's coach shows in its third step: the word's meaning.
  ///
  /// In ko, this message translates to:
  /// **'마감 기한'**
  String get studyCoachSampleBack;

  /// Shown when an answer could not be written to the local database.
  ///
  /// In ko, this message translates to:
  /// **'응답을 기기에 저장하지 못했어요. 이 카드의 일정은 그대로예요.'**
  String get answerNotSaved;

  /// The button under the card that stops a session with no card left, which closes the study screen.
  ///
  /// In ko, this message translates to:
  /// **'완료'**
  String get studyDone;

  /// Shown when the scheduling engine refused a review.
  ///
  /// In ko, this message translates to:
  /// **'이 카드의 다음 복습 일정을 계산하지 못했어요. 일정은 그대로예요.'**
  String get schedulingFailure;

  /// Title of the settings screen.
  ///
  /// In ko, this message translates to:
  /// **'설정'**
  String get accountTitle;

  /// Sign-in screen line under the logo, saying what the app does, in two lines.
  ///
  /// In ko, this message translates to:
  /// **'밀어서 응답하고,\n잊을 때쯤 다시 만나는 암기 카드'**
  String get welcomeBody;

  /// Button that opens Google's account picker to sign in.
  ///
  /// In ko, this message translates to:
  /// **'Google로 계속하기'**
  String get signInWithGoogle;

  /// Button on the sign-in screen that opens the email step: sign in with a code sent to an email address.
  ///
  /// In ko, this message translates to:
  /// **'이메일로 계속하기'**
  String get signInWithEmail;

  /// Line under the title of the email step: what the code is, and that a first sign-in creates the account.
  ///
  /// In ko, this message translates to:
  /// **'이메일 주소로 6자리 코드를 보내 드려요. 처음이라면 계정이 만들어져요.'**
  String get emailSignInBody;

  /// Label of the email address field.
  ///
  /// In ko, this message translates to:
  /// **'이메일'**
  String get emailAddress;

  /// Hint inside the email address field.
  ///
  /// In ko, this message translates to:
  /// **'name@example.com'**
  String get emailAddressHint;

  /// Shown under the email field when what was typed is not shaped like an address.
  ///
  /// In ko, this message translates to:
  /// **'이메일 주소를 확인해 주세요.'**
  String get emailAddressInvalid;

  /// Button that sends the sign-in code to the typed address.
  ///
  /// In ko, this message translates to:
  /// **'코드 받기'**
  String get sendEmailCode;

  /// Accessible label of the progress indicator while the code is sent.
  ///
  /// In ko, this message translates to:
  /// **'코드를 보내는 중'**
  String get sendingEmailCode;

  /// Line under the title of the code step, naming the address the code was sent to.
  ///
  /// In ko, this message translates to:
  /// **'{email}로 보낸 6자리 코드를 입력해 주세요.'**
  String emailCodeBody(String email);

  /// Label of the sign-in code field.
  ///
  /// In ko, this message translates to:
  /// **'6자리 코드'**
  String get emailCode;

  /// Button that signs in with the typed code.
  ///
  /// In ko, this message translates to:
  /// **'로그인'**
  String get verifyEmailCode;

  /// Button that sends a new code once the wait is over.
  ///
  /// In ko, this message translates to:
  /// **'코드 다시 받기'**
  String get resendEmailCode;

  /// Muted line under the code field counting down to when a new code can be asked for.
  ///
  /// In ko, this message translates to:
  /// **'{seconds}초 뒤에 코드를 다시 받을 수 있어요'**
  String resendEmailCodeIn(int seconds);

  /// Button on the code step that goes back to the email step.
  ///
  /// In ko, this message translates to:
  /// **'이메일 주소 바꾸기'**
  String get changeEmailAddress;

  /// Shown when Supabase refused a request for coming too often and said how long to wait.
  ///
  /// In ko, this message translates to:
  /// **'요청이 너무 많아요. {seconds}초 뒤에 다시 시도해 주세요.'**
  String accountRateLimited(int seconds);

  /// Shown when Supabase refused a request for coming too often and did not say how long to wait.
  ///
  /// In ko, this message translates to:
  /// **'요청이 너무 많아요. 잠시 뒤에 다시 시도해 주세요.'**
  String get accountRateLimitedLater;

  /// Shown when the sign-in code was refused: Supabase answers a wrong and an expired code alike.
  ///
  /// In ko, this message translates to:
  /// **'코드가 맞지 않거나 만료됐어요. 다시 확인하거나 새 코드를 받아 주세요.'**
  String get accountCodeRefused;

  /// Shown when Supabase refused the email address a code was asked for.
  ///
  /// In ko, this message translates to:
  /// **'이 주소로는 코드를 보낼 수 없어요. 이메일 주소를 확인해 주세요.'**
  String get accountAddressRefused;

  /// Accessible label of the progress indicator while signing in.
  ///
  /// In ko, this message translates to:
  /// **'로그인 중'**
  String get signingIn;

  /// Account screen text while signed in to an account without an email.
  ///
  /// In ko, this message translates to:
  /// **'로그인했어요'**
  String get signedIn;

  /// Button that signs out.
  ///
  /// In ko, this message translates to:
  /// **'로그아웃'**
  String get signOut;

  /// Accessible label of the progress indicator while signing out.
  ///
  /// In ko, this message translates to:
  /// **'로그아웃 중'**
  String get signingOut;

  /// Shown when signing in or out could not reach the server.
  ///
  /// In ko, this message translates to:
  /// **'서버에 연결하지 못했어요. 인터넷 연결을 확인해 주세요.'**
  String get accountOffline;

  /// Shown when the app's sign-in configuration is missing or rejected by Google or Supabase.
  ///
  /// In ko, this message translates to:
  /// **'이 앱의 로그인 설정에 문제가 있어 로그인할 수 없어요.'**
  String get accountMisconfigured;

  /// Shown when Google, Apple or Supabase refused the sign-in.
  ///
  /// In ko, this message translates to:
  /// **'로그인이 거부됐어요. 다시 시도해 주세요.'**
  String get accountRejected;

  /// Heading of the settings screen section that holds the account's email and sign-out.
  ///
  /// In ko, this message translates to:
  /// **'계정'**
  String get accountSection;

  /// Heading of the settings screen section that holds the theme.
  ///
  /// In ko, this message translates to:
  /// **'화면'**
  String get displaySection;

  /// The settings screen's theme row, with the current choice at its right, and the title of the sheet that chooses 시스템, 라이트 or 다크.
  ///
  /// In ko, this message translates to:
  /// **'테마'**
  String get themeTitle;

  /// Theme choice: follow the device light or dark setting.
  ///
  /// In ko, this message translates to:
  /// **'시스템'**
  String get themeSystem;

  /// Theme choice: always light.
  ///
  /// In ko, this message translates to:
  /// **'라이트'**
  String get themeLight;

  /// Theme choice: always dark.
  ///
  /// In ko, this message translates to:
  /// **'다크'**
  String get themeDark;

  /// How many cards a deck holds, under its name.
  ///
  /// In ko, this message translates to:
  /// **'카드 {count}장'**
  String cardCount(int count);

  /// At the right of a deck row's name and over its card list: how many of its cards wait to be reviewed today, the number drawn in the accent.
  ///
  /// In ko, this message translates to:
  /// **'볼 카드 {count}'**
  String todayCount(String count);

  /// Hint of the card list search field.
  ///
  /// In ko, this message translates to:
  /// **'카드 검색'**
  String get searchCards;

  /// A deck when no card holds the search.
  ///
  /// In ko, this message translates to:
  /// **'‘{search}’ 카드가 없어요'**
  String noCardMatches(String search);

  /// Editor button that saves the card and opens an empty editor for the next one.
  ///
  /// In ko, this message translates to:
  /// **'저장하고 다음 카드'**
  String get saveAndNext;

  /// Title of the card deletion confirmation.
  ///
  /// In ko, this message translates to:
  /// **'이 카드를 삭제할까요?'**
  String get deleteCardTitle;

  /// Body of the card deletion confirmation: the card review history goes with it.
  ///
  /// In ko, this message translates to:
  /// **'이 카드의 학습 기록도 함께 삭제돼요.'**
  String get deleteCardBody;

  /// Title of the sign-out confirmation shown when some changes could not reach the server: a question.
  ///
  /// In ko, this message translates to:
  /// **'동기화하지 않고 로그아웃할까요?'**
  String get unsyncedChangesTitle;

  /// Body of the sign-out warning: unsynced changes are lost when signing out.
  ///
  /// In ko, this message translates to:
  /// **'동기화되지 않은 변경은 이 기기에서 삭제되고, 다른 기기에서도 볼 수 없어요.'**
  String get unsyncedChangesBody;

  /// Sign-out warning action that signs out despite unsynced changes.
  ///
  /// In ko, this message translates to:
  /// **'그래도 로그아웃'**
  String get signOutAnyway;

  /// Shown when sign-out could not clear the device's data.
  ///
  /// In ko, this message translates to:
  /// **'이 기기의 데이터를 삭제하지 못했어요. 다른 계정으로 로그인하면 삭제돼요.'**
  String get dataNotCleared;

  /// The settings screen's last row, in red, which deletes the account.
  ///
  /// In ko, this message translates to:
  /// **'계정 삭제'**
  String get deleteAccount;

  /// Title of the account deletion confirmation.
  ///
  /// In ko, this message translates to:
  /// **'계정을 삭제할까요?'**
  String get deleteAccountTitle;

  /// Added to the account deletion confirmation while the plan is a store subscription: deleting does not cancel it.
  ///
  /// In ko, this message translates to:
  /// **'스토어 구독은 계정을 삭제해도 해지되지 않고, 스토어에서 해지하기 전까지 계속 결제돼요.'**
  String get deleteAccountStoreNote;

  /// Body of the account deletion confirmation: what is removed, and what stays.
  ///
  /// In ko, this message translates to:
  /// **'서버와 이 기기의 노트, 카드, 학습 기록이 모두 삭제되고, 다른 사람이 가져간 노트는 남아요. 로그인에 쓴 이메일이나 Google·Apple 계정에는 영향이 없어요.'**
  String get deleteAccountBody;

  /// Accessible label of the progress indicator while deleting the account.
  ///
  /// In ko, this message translates to:
  /// **'계정 삭제 중'**
  String get deletingAccount;

  /// Shown when the server refused to delete the account.
  ///
  /// In ko, this message translates to:
  /// **'계정을 삭제하지 못했어요. 다시 시도해 주세요.'**
  String get deleteAccountRejected;

  /// Account screen sync status while a sync runs.
  ///
  /// In ko, this message translates to:
  /// **'동기화 중'**
  String get syncSyncing;

  /// Account screen sync status after a sync finished.
  ///
  /// In ko, this message translates to:
  /// **'동기화됨'**
  String get syncSynced;

  /// Account screen sync status when the server could not be reached; sync retries by itself.
  ///
  /// In ko, this message translates to:
  /// **'오프라인 · 연결되면 동기화해요'**
  String get syncOffline;

  /// Account screen sync status when a sync failed.
  ///
  /// In ko, this message translates to:
  /// **'동기화하지 못했어요'**
  String get syncFailed;

  /// Account screen sync status when a sync finished but the server refused a change or a file, which stays on the device.
  ///
  /// In ko, this message translates to:
  /// **'일부 변경을 동기화하지 못했어요'**
  String get syncIncomplete;

  /// Button that runs sync again after a failure.
  ///
  /// In ko, this message translates to:
  /// **'다시 시도'**
  String get syncRetry;

  /// Title of the sheet on the photo review that chooses the deck the cards go into.
  ///
  /// In ko, this message translates to:
  /// **'추가할 노트'**
  String get photoTargetTitle;

  /// Row of the photo source sheet that opens the system camera.
  ///
  /// In ko, this message translates to:
  /// **'사진 찍기'**
  String get photoCamera;

  /// Row of the photo source sheet that opens the photo library.
  ///
  /// In ko, this message translates to:
  /// **'앨범에서 고르기'**
  String get photoAlbum;

  /// Shown when camera or photo library access is refused.
  ///
  /// In ko, this message translates to:
  /// **'카메라나 앨범 사용이 허용되지 않았어요. 설정에서 허용해 주세요.'**
  String get photoAccessDenied;

  /// Shown when the device has no camera to take the photo with.
  ///
  /// In ko, this message translates to:
  /// **'카메라를 열 수 없어요. 앨범에서 사진을 골라 주세요.'**
  String get cameraUnavailable;

  /// Button that opens this app's page in the system settings, where camera and photo access are allowed.
  ///
  /// In ko, this message translates to:
  /// **'설정 열기'**
  String get openSettings;

  /// Shown when this app's settings page could not be opened.
  ///
  /// In ko, this message translates to:
  /// **'설정을 열지 못했어요. 설정 앱에서 직접 허용해 주세요.'**
  String get settingsNotOpened;

  /// Semantic label of the photo thumbnail while cards are extracted.
  ///
  /// In ko, this message translates to:
  /// **'찍은 사진'**
  String get photoThumbnail;

  /// Title while the photo is sent for extraction.
  ///
  /// In ko, this message translates to:
  /// **'카드를 만들고 있어요'**
  String get extractingTitle;

  /// Privacy note shown while cards are extracted.
  ///
  /// In ko, this message translates to:
  /// **'사진은 카드를 만드는 데만 쓰고 서버에 남기지 않아요'**
  String get extractingNote;

  /// No description provided for @makingShowCards.
  ///
  /// In ko, this message translates to:
  /// **'카드 {count}장 먼저 보기'**
  String makingShowCards(int count);

  /// No description provided for @photoCardsShared.
  ///
  /// In ko, this message translates to:
  /// **'카드 {count}장, 겹친 {shared}장은 합쳤어요'**
  String photoCardsShared(int count, int shared);

  /// Heading while several photos are read, announced to screen readers: how many photos are read, as the bar under it shows, of how many.
  ///
  /// In ko, this message translates to:
  /// **'사진 {total}장 중 {read}장 읽음'**
  String readingTitle(int read, int total);

  /// Heading once every photo that could be read is read and some failed; each failed photo offers retry or remove.
  ///
  /// In ko, this message translates to:
  /// **'사진 {count}장을 읽지 못했어요'**
  String readingFailed(int count);

  /// Shown before reading when fewer photos are left in today's limit than were picked.
  ///
  /// In ko, this message translates to:
  /// **'오늘 {count}장 더 만들 수 있어요. 처음 {count}장만 읽어요.'**
  String photosLeftToday(int count);

  /// Shown before reading when fewer photos are left in this month's limit, on a plan counted by the calendar month, than were picked.
  ///
  /// In ko, this message translates to:
  /// **'이번 달 {count}장 더 만들 수 있어요. 처음 {count}장만 읽어요.'**
  String photosLeftThisMonth(int count);

  /// One photo of an import, by its place in the order picked.
  ///
  /// In ko, this message translates to:
  /// **'사진 {number}'**
  String photoNumber(int number);

  /// A photo waiting for its turn to be read.
  ///
  /// In ko, this message translates to:
  /// **'기다리는 중'**
  String get photoWaiting;

  /// A photo being read now.
  ///
  /// In ko, this message translates to:
  /// **'읽는 중'**
  String get photoReading;

  /// Leaves a photo that failed out of the import.
  ///
  /// In ko, this message translates to:
  /// **'빼기'**
  String get photoDrop;

  /// Adds more photos to the import, from the camera or the album.
  ///
  /// In ko, this message translates to:
  /// **'사진 더 추가'**
  String get addPhotos;

  /// Title of the confirmation before leaving or retaking a photo import list that holds cards.
  ///
  /// In ko, this message translates to:
  /// **'찾은 카드를 버릴까요?'**
  String get discardImportTitle;

  /// Body of the confirmation before leaving a photo import list: its cards are lost, and reading the photos again counts against the limit again. period is the plan's: day or month, any other value where it has no limit or is not known.
  ///
  /// In ko, this message translates to:
  /// **'찾은 카드 {count}장이 사라져요. 다시 읽으면 {period, select, day{오늘 } month{이번 달 } other{}}사진 한도가 다시 쓰여요.'**
  String discardImportBody(int count, String period);

  /// Confirms discarding the cards a photo import found.
  ///
  /// In ko, this message translates to:
  /// **'버리기'**
  String get discardImport;

  /// Leaves a screen for the one under it, keeping what the screen was doing.
  ///
  /// In ko, this message translates to:
  /// **'뒤로'**
  String get navigateBack;

  /// Says a new photo import cannot start while one is under way.
  ///
  /// In ko, this message translates to:
  /// **'읽고 있는 사진이 있어요. 끝난 뒤에 새로 가져올 수 있어요.'**
  String get photoImportBusy;

  /// The bar over the tab bar while a photo import reads: the photos read of all.
  ///
  /// In ko, this message translates to:
  /// **'사진 읽는 중 {read}/{total}'**
  String importBarReading(int read, int total);

  /// The bar over the tab bar once a photo import's list waits: how many cards it would add.
  ///
  /// In ko, this message translates to:
  /// **'카드 {count}장 확인하기'**
  String importBarReady(int count);

  /// The bar over the tab bar while a photo import restored from a closed app waits to resume.
  ///
  /// In ko, this message translates to:
  /// **'읽던 사진 {count}장 이어서 읽기'**
  String importBarPaused(int count);

  /// Title of the offer, on opening the app, to resume a photo import a closed app left.
  ///
  /// In ko, this message translates to:
  /// **'읽던 사진 {count}장을 이어서 읽을까요?'**
  String resumeImportTitle(int count);

  /// Body of the offer to resume a photo import: photos already read are not sent again.
  ///
  /// In ko, this message translates to:
  /// **'이미 읽은 사진은 다시 보내지 않아요.'**
  String get resumeImportBody;

  /// Resumes a photo import a closed app left.
  ///
  /// In ko, this message translates to:
  /// **'이어서 읽기'**
  String get resumeImport;

  /// Screen reader name of a photo import thumbnail, which opens the photo full screen.
  ///
  /// In ko, this message translates to:
  /// **'사진 {number} 크게 보기'**
  String photoView(int number);

  /// Heading of the full-screen photo viewer: the photo shown and how many the import holds.
  ///
  /// In ko, this message translates to:
  /// **'원본 사진 {current}/{total}'**
  String photoViewerTitle(int current, int total);

  /// Duplicate option: write nothing for this candidate.
  ///
  /// In ko, this message translates to:
  /// **'건너뛰기'**
  String get duplicateSkip;

  /// Duplicate option: append this back to the existing card's back.
  ///
  /// In ko, this message translates to:
  /// **'뒷면 합치기'**
  String get duplicateMergeBack;

  /// Duplicate option: add this candidate as a separate card.
  ///
  /// In ko, this message translates to:
  /// **'새 카드로 추가'**
  String get duplicateAddNew;

  /// Takes another photo from the album, on photo import's list and failure screens, when the photo came from the album.
  ///
  /// In ko, this message translates to:
  /// **'다른 사진 고르기'**
  String get pickAnother;

  /// Button that sends the same photo again.
  ///
  /// In ko, this message translates to:
  /// **'다시 시도'**
  String get retry;

  /// Photo import failure: the server could not be reached.
  ///
  /// In ko, this message translates to:
  /// **'인터넷에 연결되지 않았어요. 연결을 확인하고 다시 시도해 주세요.'**
  String get extractionOffline;

  /// Photo import failure: the photo was too large or of an unsupported type.
  ///
  /// In ko, this message translates to:
  /// **'이 사진은 보낼 수 없어요. 다시 찍거나 다른 사진을 골라 주세요.'**
  String get photoRefused;

  /// Photo import failure: the model found no card on the page.
  ///
  /// In ko, this message translates to:
  /// **'카드를 찾지 못했어요. 더 밝고 반듯하게 찍어 보세요.'**
  String get noCardsFound;

  /// Shown when a suspended account tries to sign in or make cards from a photo.
  ///
  /// In ko, this message translates to:
  /// **'이 계정은 이용이 정지됐어요. 문의는 sauce@garam.sh로 보내 주세요.'**
  String get accountSuspended;

  /// Photo import failure: the user's plan's daily extraction limit, which the server states, was reached.
  ///
  /// In ko, this message translates to:
  /// **'오늘 {limit}장을 다 썼어요.\n내일 다시 쓸 수 있어요.'**
  String dailyLimitReachedOf(int limit);

  /// Photo import failure: the user's plan's monthly extraction limit, which the server states, was reached; it resets on the 1st at 00:00 Korean time.
  ///
  /// In ko, this message translates to:
  /// **'이번 달 {limit}장을 다 썼어요.\n다음 달 1일에 다시 쓸 수 있어요.'**
  String monthlyLimitReachedOf(int limit);

  /// Photo import failure: the model failed.
  ///
  /// In ko, this message translates to:
  /// **'카드를 읽지 못했어요. 잠시 후 다시 시도해 주세요.'**
  String get modelFailed;

  /// Photo import failure: no session, or one the server refused.
  ///
  /// In ko, this message translates to:
  /// **'로그인이 필요해요. 설정에서 다시 로그인해 주세요.'**
  String get signInRequired;

  /// Photo import failure: no AI configuration can read photos now (503 unavailable); cards are still added by hand or from a spreadsheet.
  ///
  /// In ko, this message translates to:
  /// **'지금은 사진으로 카드를 만들 수 없어요. 직접 입력이나 엑셀·CSV로 추가해 주세요.'**
  String get extractionUnavailable;

  /// Photo import failure: the server answered unexpectedly.
  ///
  /// In ko, this message translates to:
  /// **'지금은 사진으로 카드를 만들 수 없어요. 잠시 후 다시 시도해 주세요.'**
  String get serviceFailed;

  /// Photo import failure: the file is not an image the app reads.
  ///
  /// In ko, this message translates to:
  /// **'이 사진을 읽을 수 없어요. 다른 사진을 골라 주세요.'**
  String get photoUnreadable;

  /// Photo import failure: the photo could not be written to the device or read back from it.
  ///
  /// In ko, this message translates to:
  /// **'이 사진을 기기에 보관하지 못했어요. 저장 공간을 확인하고 다시 골라 주세요.'**
  String get photoNotKept;

  /// Shown when cards are saved into a deck that was deleted meanwhile, such as on another device.
  ///
  /// In ko, this message translates to:
  /// **'이 노트는 삭제됐어요. 다른 노트를 골라 주세요.'**
  String get deckDeleted;

  /// Opens other users' public decks; also the title of that screen.
  ///
  /// In ko, this message translates to:
  /// **'공개 노트'**
  String get browse;

  /// Deck menu item that publishes the deck.
  ///
  /// In ko, this message translates to:
  /// **'노트 공개'**
  String get publish;

  /// Deck menu item that makes a public deck private.
  ///
  /// In ko, this message translates to:
  /// **'비공개로 전환'**
  String get unpublish;

  /// Why publishing is disabled: the device is offline.
  ///
  /// In ko, this message translates to:
  /// **'인터넷에 연결되면 바꿀 수 있어요'**
  String get publishNeedsNetwork;

  /// Chip beside a deck the user has published.
  ///
  /// In ko, this message translates to:
  /// **'공개'**
  String get publicChip;

  /// Hint of the search field on the browse screen.
  ///
  /// In ko, this message translates to:
  /// **'노트 이름이나 설명으로 검색'**
  String get searchPublicDecks;

  /// Browse sort: most recently published first.
  ///
  /// In ko, this message translates to:
  /// **'최신순'**
  String get sortNewest;

  /// Browse sort: the notes most people use first.
  ///
  /// In ko, this message translates to:
  /// **'많이 쓰는 순'**
  String get sortMostUsed;

  /// Title of the sheet that chooses how the public notes are sorted.
  ///
  /// In ko, this message translates to:
  /// **'정렬'**
  String get sortTitle;

  /// Title of the subjects a public note can have, on the publish sheet and on the sheets that choose one.
  ///
  /// In ko, this message translates to:
  /// **'과목'**
  String get deckSubject;

  /// A public note's subject.
  ///
  /// In ko, this message translates to:
  /// **'{subject, select, english{영어} otherLanguage{다른 언어} science{과학} historySociety{역사와 사회} korean{국어} other{그 밖}}'**
  String deckSubjectName(String subject);

  /// The public notes of every subject.
  ///
  /// In ko, this message translates to:
  /// **'모든 과목'**
  String get everySubject;

  /// Browse screen kept to a subject no public note has.
  ///
  /// In ko, this message translates to:
  /// **'이 과목의 노트가 아직 없어요'**
  String get noDeckOfSubject;

  /// Under noDeckOfSubject: shows the notes of every subject.
  ///
  /// In ko, this message translates to:
  /// **'모든 과목 보기'**
  String get showEverySubject;

  /// Error when publishing a note with no subject chosen.
  ///
  /// In ko, this message translates to:
  /// **'과목을 골라 주세요'**
  String get deckSubjectMissing;

  /// Deck menu item of a public note that chooses its subject.
  ///
  /// In ko, this message translates to:
  /// **'과목 바꾸기'**
  String get changeDeckSubject;

  /// After a public note's subject was changed.
  ///
  /// In ko, this message translates to:
  /// **'과목을 바꿨어요'**
  String get deckSubjectChanged;

  /// Who made a public note, by display name.
  ///
  /// In ko, this message translates to:
  /// **'{name} 님'**
  String publicDeckOwner(String name);

  /// Over the public notes while the service made every one.
  ///
  /// In ko, this message translates to:
  /// **'알아몰라가 만든 노트 {count}개'**
  String officialDecks(int count);

  /// How many people use a public note, over publicDeckInUse; 10 or more.
  ///
  /// In ko, this message translates to:
  /// **'{count}명'**
  String publicDeckUserCount(int count);

  /// Under publicDeckUserCount.
  ///
  /// In ko, this message translates to:
  /// **'사용 중'**
  String get publicDeckInUse;

  /// How many people use a public note, on one line; 10 or more.
  ///
  /// In ko, this message translates to:
  /// **'{count}명 사용 중'**
  String publicDeckUsers(int count);

  /// Browse screen with no public deck.
  ///
  /// In ko, this message translates to:
  /// **'아직 공개된 노트가 없어요'**
  String get noPublicDecks;

  /// Under noPublicDecks.
  ///
  /// In ko, this message translates to:
  /// **'내 노트를 공개해 처음으로 나눠 보세요'**
  String get noPublicDecksLine;

  /// Browse screen whose list could not be read, over why and a retry.
  ///
  /// In ko, this message translates to:
  /// **'공개 노트를 불러오지 못했어요'**
  String get browseFailed;

  /// Browse screen while offline.
  ///
  /// In ko, this message translates to:
  /// **'인터넷에 연결되지 않았어요'**
  String get browseOffline;

  /// Under browseOffline.
  ///
  /// In ko, this message translates to:
  /// **'연결되면 공개 노트를 볼 수 있어요'**
  String get browseOfflineLine;

  /// Label of a progress indicator.
  ///
  /// In ko, this message translates to:
  /// **'불러오는 중'**
  String get loading;

  /// Sharing failure: the server could not be reached.
  ///
  /// In ko, this message translates to:
  /// **'인터넷에 연결되지 않았어요. 연결을 확인하고 다시 시도해 주세요.'**
  String get sharingOffline;

  /// Sharing failure: the server refused the session or the request.
  ///
  /// In ko, this message translates to:
  /// **'요청이 거절됐어요. 설정에서 다시 로그인한 뒤 시도해 주세요.'**
  String get sharingRejected;

  /// Sharing failure: the server answered unexpectedly.
  ///
  /// In ko, this message translates to:
  /// **'지금은 처리할 수 없어요. 잠시 후 다시 시도해 주세요.'**
  String get sharingFailed;

  /// Copying a deck its owner made private, deleted, or that was hidden.
  ///
  /// In ko, this message translates to:
  /// **'이 노트는 더 이상 공개되어 있지 않아요.'**
  String get deckNoLongerPublic;

  /// Primary button of a public deck, and title of the sheet it opens.
  ///
  /// In ko, this message translates to:
  /// **'내 노트로 가져오기'**
  String get copyToMyDecks;

  /// Below a public deck's preview when it holds more cards than shown.
  ///
  /// In ko, this message translates to:
  /// **'카드 {total}장 중 처음 {shown}장'**
  String previewFirstCards(int shown, int total);

  /// Public deck menu item that opens the report sheet.
  ///
  /// In ko, this message translates to:
  /// **'노트 신고'**
  String get reportDeck;

  /// Menu item in the photo import list that reports one of the cards a model made.
  ///
  /// In ko, this message translates to:
  /// **'만든 카드 신고하기'**
  String get reportCardMenu;

  /// Title of the sheet that asks which made card is reported.
  ///
  /// In ko, this message translates to:
  /// **'신고할 카드'**
  String get reportCardPick;

  /// Button that moves from the picked card to the reason.
  ///
  /// In ko, this message translates to:
  /// **'다음'**
  String get reportCardNext;

  /// Title of the sheet that asks why a made card is reported.
  ///
  /// In ko, this message translates to:
  /// **'신고 이유'**
  String get reportCardReason;

  /// What a card report sends with the reason.
  ///
  /// In ko, this message translates to:
  /// **'고른 카드의 내용도 함께 보내요'**
  String get reportCardSent;

  /// The report sheet's final button, which sends the report.
  ///
  /// In ko, this message translates to:
  /// **'신고'**
  String get reportConfirm;

  /// Menu item that blocks a public deck's owner.
  ///
  /// In ko, this message translates to:
  /// **'이 사용자 차단'**
  String get blockUser;

  /// Title of the report dialog.
  ///
  /// In ko, this message translates to:
  /// **'신고 이유'**
  String get reportTitle;

  /// Report reason.
  ///
  /// In ko, this message translates to:
  /// **'부적절한 내용'**
  String get reportInappropriate;

  /// Report reason.
  ///
  /// In ko, this message translates to:
  /// **'스팸'**
  String get reportSpam;

  /// Report reason.
  ///
  /// In ko, this message translates to:
  /// **'저작권 침해'**
  String get reportCopyright;

  /// Report reason of a card a model made.
  ///
  /// In ko, this message translates to:
  /// **'틀린 내용'**
  String get reportWrong;

  /// Report reason.
  ///
  /// In ko, this message translates to:
  /// **'기타'**
  String get reportOther;

  /// Report reason.
  ///
  /// In ko, this message translates to:
  /// **'성적인 내용, 아동 안전'**
  String get reportSexual;

  /// After a report was filed.
  ///
  /// In ko, this message translates to:
  /// **'신고했어요. 검토할게요.'**
  String get reported;

  /// After a second report of the same deck.
  ///
  /// In ko, this message translates to:
  /// **'이미 신고한 노트예요.'**
  String get alreadyReported;

  /// On the owner's note screen: an AI hid the note after reports, and as what, by the category the server gives.
  ///
  /// In ko, this message translates to:
  /// **'{category, select, spam{신고가 들어와 AI가 이 노트를 스팸으로 보고 숨겼어요} ad{신고가 들어와 AI가 이 노트를 광고로 보고 숨겼어요} other{신고가 들어와 AI가 이 노트를 숨겼어요}}'**
  String aiHiddenWhy(String category);

  /// The owner's one appeal of an AI's hiding; sent once.
  ///
  /// In ko, this message translates to:
  /// **'사람에게 다시 확인 요청'**
  String get aiHiddenAppeal;

  /// After the owner appealed an AI's hiding, until a person decides.
  ///
  /// In ko, this message translates to:
  /// **'사람이 확인하고 있어요'**
  String get aiHiddenPending;

  /// A person decided to keep the note an AI hid hidden.
  ///
  /// In ko, this message translates to:
  /// **'사람이 확인했고 노트는 계속 숨겨져요'**
  String get aiHiddenUpheld;

  /// Title of the block confirmation.
  ///
  /// In ko, this message translates to:
  /// **'{name} 님을 차단할까요?'**
  String blockTitle(String name);

  /// Body of the block confirmation.
  ///
  /// In ko, this message translates to:
  /// **'이 사용자의 노트가 공개 노트에 더 이상 나오지 않아요.'**
  String get blockBody;

  /// Confirms blocking a user.
  ///
  /// In ko, this message translates to:
  /// **'차단'**
  String get block;

  /// After a user was blocked.
  ///
  /// In ko, this message translates to:
  /// **'{name} 님을 차단했어요.'**
  String blocked(String name);

  /// Copy option: into a new deck.
  ///
  /// In ko, this message translates to:
  /// **'새 노트로'**
  String get copyAsNewDeck;

  /// Copy option: into one of the user's decks.
  ///
  /// In ko, this message translates to:
  /// **'기존 노트에 추가'**
  String get copyIntoExistingDeck;

  /// What copying into a new deck does.
  ///
  /// In ko, this message translates to:
  /// **'\"{name}\" 노트를 새로 만들어 모든 카드를 가져와요.'**
  String copyNewDeckHint(String name);

  /// Label of the deck chooser when copying into a deck.
  ///
  /// In ko, this message translates to:
  /// **'노트'**
  String get copyTargetDeck;

  /// Heading of the duplicate options when copying into a deck.
  ///
  /// In ko, this message translates to:
  /// **'이미 있는 카드는'**
  String get copyDuplicates;

  /// Button that copies a public deck.
  ///
  /// In ko, this message translates to:
  /// **'가져오기'**
  String get copyConfirm;

  /// After copying a public deck: how many cards were added or merged, and into which deck.
  ///
  /// In ko, this message translates to:
  /// **'{count, plural, =0{\"{deck}\"에 새로 가져온 카드가 없어요} other{\"{deck}\"에 카드 {count}장을 가져왔어요}}'**
  String copiedCards(String deck, int count);

  /// Title of the publish sheet.
  ///
  /// In ko, this message translates to:
  /// **'\"{name}\" 공개'**
  String publishTitle(String name);

  /// Label of the display name field.
  ///
  /// In ko, this message translates to:
  /// **'공개 이름'**
  String get displayName;

  /// Help below the display name field.
  ///
  /// In ko, this message translates to:
  /// **'공개한 노트에 이 이름이 표시돼요. 이메일은 표시되지 않아요.'**
  String get displayNameHelp;

  /// Error for a display name of the wrong length.
  ///
  /// In ko, this message translates to:
  /// **'2~20자로 입력해 주세요'**
  String get displayNameLength;

  /// Error for a display name the service keeps for itself.
  ///
  /// In ko, this message translates to:
  /// **'이 이름은 쓸 수 없어요. 다른 이름을 적어 주세요.'**
  String get displayNameReserved;

  /// Label of the description field when publishing.
  ///
  /// In ko, this message translates to:
  /// **'설명 (선택)'**
  String get deckDescription;

  /// Error for a description that is too long.
  ///
  /// In ko, this message translates to:
  /// **'{max}자 이내로 입력해 주세요'**
  String deckDescriptionTooLong(int max);

  /// Agreement checkbox the publish button requires.
  ///
  /// In ko, this message translates to:
  /// **'부적절하거나 저작권을 침해하는 내용은 공개하지 않을게요'**
  String get publishAgreement;

  /// Button that publishes a deck.
  ///
  /// In ko, this message translates to:
  /// **'공개'**
  String get publishConfirm;

  /// After a deck was published.
  ///
  /// In ko, this message translates to:
  /// **'노트를 공개했어요'**
  String get published;

  /// After a deck was made private.
  ///
  /// In ko, this message translates to:
  /// **'노트를 비공개로 전환했어요'**
  String get unpublished;

  /// Chip beside a note the server is checking before it is public.
  ///
  /// In ko, this message translates to:
  /// **'확인 중'**
  String get publicationChecking;

  /// Chip beside a note held for an admin.
  ///
  /// In ko, this message translates to:
  /// **'검토 중'**
  String get publicationHeld;

  /// Chip beside a note the check refused.
  ///
  /// In ko, this message translates to:
  /// **'공개 못 함'**
  String get publicationRefused;

  /// The one sentence for a note being checked; also the publish sheet's waiting line.
  ///
  /// In ko, this message translates to:
  /// **'노트를 확인하고 있어요'**
  String get publicationCheckingWhy;

  /// The one sentence of why a held note is not public yet.
  ///
  /// In ko, this message translates to:
  /// **'관리자가 검토한 뒤에 공개돼요'**
  String get publicationHeldWhy;

  /// The one sentence of why a refused note is private.
  ///
  /// In ko, this message translates to:
  /// **'공개할 수 없는 내용이 있어 고친 뒤에 다시 공개할 수 있어요'**
  String get publicationRefusedWhy;

  /// Where in a note a finding is, by its stored key.
  ///
  /// In ko, this message translates to:
  /// **'{place, select, name{노트 이름} description{설명} front{앞면} back{뒷면} other{노트}}'**
  String findingPlace(String place);

  /// Why a passage was found, by the category the server gives.
  ///
  /// In ko, this message translates to:
  /// **'{category, select, resident_number{주민등록번호처럼 보여요} account{계좌번호처럼 보여요} phone{전화번호처럼 보여요} link{링크나 주소가 있어요} kakao_id{메신저 아이디가 있어요} contact{연락을 유도하는 말이 있어요} repeat{같은 홍보 문구가 반복돼요} term{공개할 수 없는 말이 있어요} other{공개할 수 없는 내용이에요}}'**
  String findingCategory(String category);

  /// A finding without its passage: where it is and why.
  ///
  /// In ko, this message translates to:
  /// **'{place}: {category}'**
  String findingLine(String category, String place);

  /// A finding with its passage: where it is, the passage and why.
  ///
  /// In ko, this message translates to:
  /// **'{place}: \"{passage}\", {category}'**
  String findingLinePassage(String category, String passage, String place);

  /// 오늘 tab heading while the user has decks but no card in any.
  ///
  /// In ko, this message translates to:
  /// **'첫 카드를 만들어 볼까요?'**
  String get noCardsTitle;

  /// Button on the 오늘 tab's no-cards state, with several decks, that shows the 노트 tab.
  ///
  /// In ko, this message translates to:
  /// **'노트에서 카드 추가'**
  String get addCardsInDecks;

  /// On the home screen and the 노트 tab before the user has any deck, over the button that makes one.
  ///
  /// In ko, this message translates to:
  /// **'첫 노트를 만들어 볼까요?'**
  String get emptyHomeTitle;

  /// The new-deck and add-card sheets' row that starts by typing: a deck named by hand, or a card in the editor.
  ///
  /// In ko, this message translates to:
  /// **'직접 입력'**
  String get createManually;

  /// Empty home screen button that opens the public decks.
  ///
  /// In ko, this message translates to:
  /// **'공개 노트 둘러보기'**
  String get browsePublicDecks;

  /// The entry that opens the new-deck sheet: the primary of the 노트 tab with no note and of the first-run home.
  ///
  /// In ko, this message translates to:
  /// **'새 노트 만들기'**
  String get newDeckTitle;

  /// Sign-in screen note under the buttons; terms and privacy are the links termsOfService and privacyPolicy.
  ///
  /// In ko, this message translates to:
  /// **'계속하면 {terms}과 {privacy}에 동의하는 것으로 봐요.'**
  String consentNotice(String terms, String privacy);

  /// Link to the terms of service.
  ///
  /// In ko, this message translates to:
  /// **'이용약관'**
  String get termsOfService;

  /// Link to the privacy policy.
  ///
  /// In ko, this message translates to:
  /// **'개인정보 처리방침'**
  String get privacyPolicy;

  /// Shown when the terms or privacy link could not be opened.
  ///
  /// In ko, this message translates to:
  /// **'링크를 열지 못했어요. 다시 시도해 주세요.'**
  String get linkNotOpened;

  /// The bottom bar's third tab: the study record.
  ///
  /// In ko, this message translates to:
  /// **'분석'**
  String get tabRecord;

  /// What a screen reader calls the bottom bar of tabs.
  ///
  /// In ko, this message translates to:
  /// **'탭'**
  String get tabsLabel;

  /// The hint in the decks tab's search field, which filters decks by name.
  ///
  /// In ko, this message translates to:
  /// **'노트 검색'**
  String get searchDecks;

  /// The decks tab when no deck name holds the search.
  ///
  /// In ko, this message translates to:
  /// **'‘{search}’ 노트가 없어요'**
  String noDeckMatches(String search);

  /// Under a search that found nothing.
  ///
  /// In ko, this message translates to:
  /// **'다른 낱말로 찾아 보세요'**
  String get searchOtherWords;

  /// The button under a search that found nothing, which empties the search field.
  ///
  /// In ko, this message translates to:
  /// **'검색 지우기'**
  String get clearSearch;

  /// Under a deck row's name: how many of its cards are mastered (interval of 21 days or more). The count is deckProgressCount, drawn in bold.
  ///
  /// In ko, this message translates to:
  /// **'{cards}장 중 {count} 익힘'**
  String deckMastered(int cards, String count);

  /// In place of deckMastered while no card of the deck is mastered and some have been studied: how many have. The count is deckProgressCount, drawn in bold.
  ///
  /// In ko, this message translates to:
  /// **'{cards}장 중 {count} 외우는 중'**
  String deckLearning(int cards, String count);

  /// The count in deckMastered and deckLearning, drawn in bold.
  ///
  /// In ko, this message translates to:
  /// **'{count}장'**
  String deckProgressCount(int count);

  /// Under a deck row's name on the 노트 tab while its progress is read, and for a deck with no card: how many cards the deck holds.
  ///
  /// In ko, this message translates to:
  /// **'{count}장'**
  String deckRowCards(int count);

  /// What a screen reader reads for a progress bar of mastered, learning and new cards.
  ///
  /// In ko, this message translates to:
  /// **'익힘 {mastered}장, 학습 중 {learning}장, 새 카드 {fresh}장'**
  String progressSemantics(int mastered, int learning, int fresh);

  /// The deck page's top bar button that opens the card search.
  ///
  /// In ko, this message translates to:
  /// **'카드 검색'**
  String get searchCardsAction;

  /// The button that closes the deck page's card search.
  ///
  /// In ko, this message translates to:
  /// **'검색 닫기'**
  String get closeSearch;

  /// What a screen reader reads for a card row of a note's card list: its front, then its back.
  ///
  /// In ko, this message translates to:
  /// **'{front}, 뒷면 {back}'**
  String cardBackShown(String front, String back);

  /// Under the first rows of a table a note's card list shows: how many rows the row leaves out.
  ///
  /// In ko, this message translates to:
  /// **'외 {count}행'**
  String moreRows(int count);

  /// 홈's streak: study days in a row whose goal was met.
  ///
  /// In ko, this message translates to:
  /// **'{days}일 연속'**
  String streakDays(int days);

  /// A day chart's label for today: the last seven days' and the catch-up's.
  ///
  /// In ko, this message translates to:
  /// **'오늘'**
  String get dayToday;

  /// One studied day of the heatmap as a screen reader reads it.
  ///
  /// In ko, this message translates to:
  /// **'{date} {count}장'**
  String studyDay(String date, int count);

  /// State while the one photo of an import is read, over a moving bar.
  ///
  /// In ko, this message translates to:
  /// **'사진을 읽는 중'**
  String get photoBeingRead;

  /// State of a photo that failed, as a screen reader hears it in the strip of an import's photos.
  ///
  /// In ko, this message translates to:
  /// **'읽지 못함'**
  String get photoFailed;

  /// Button over the cards made, and the heading of the photo it opens.
  ///
  /// In ko, this message translates to:
  /// **'원본 사진'**
  String get sourcePhotos;

  /// Title when no photo of an import could be read.
  ///
  /// In ko, this message translates to:
  /// **'카드를 만들지 못했어요'**
  String get makingFailedTitle;

  /// Title when the one photo of an import could not be read.
  ///
  /// In ko, this message translates to:
  /// **'이 사진을 읽지 못했어요'**
  String get photoUnread;

  /// Under photoUnread and makingFailedTitle, over photoNotCounted.
  ///
  /// In ko, this message translates to:
  /// **'잠시 뒤에 다시 해 주세요'**
  String get makingFailedBody;

  /// Title when the photos hold nothing to make cards of.
  ///
  /// In ko, this message translates to:
  /// **'배울 내용을 찾지 못했어요'**
  String get nothingToLearnTitle;

  /// Under nothingToLearnTitle, over photoNotCounted.
  ///
  /// In ko, this message translates to:
  /// **'글씨가 잘 보이는 사진으로 골라 주세요'**
  String get nothingToLearnBody;

  /// Title when the camera, the album or a photo could not be opened.
  ///
  /// In ko, this message translates to:
  /// **'사진을 가져오지 못했어요'**
  String get photoTakeFailedTitle;

  /// After a photo that gave no card: it does not count against the plan's photos.
  ///
  /// In ko, this message translates to:
  /// **'횟수는 쓰지 않았어요'**
  String get photoNotCounted;

  /// Panel over the cards of a photo that held more than were made.
  ///
  /// In ko, this message translates to:
  /// **'카드가 많아 일부만 만들었어요'**
  String get photoCut;

  /// Panel over the cards of a photo with places that could not be read.
  ///
  /// In ko, this message translates to:
  /// **'못 읽은 글씨가 {count}곳 있어요'**
  String unreadPlaces(int count);

  /// A photo gave no card though it holds writing that could not be read. A zero-width space before a space marks where the line breaks first.
  ///
  /// In ko, this message translates to:
  /// **'글씨가 또렷하게 보이게 다시 찍거나​ 카드를 직접 적어 보세요'**
  String get unreadNothing;

  /// unreadNothing for a page of a PDF.
  ///
  /// In ko, this message translates to:
  /// **'글씨가 또렷하게 보이는 쪽을 고르거나​ 카드를 직접 적어 보세요'**
  String get unreadNothingPdf;

  /// unreadNothing where nothing on the screen writes a card.
  ///
  /// In ko, this message translates to:
  /// **'글씨가 또렷하게 보이게 다시 찍어 보세요'**
  String get unreadRetake;

  /// unreadRetake for a page of a PDF.
  ///
  /// In ko, this message translates to:
  /// **'글씨가 또렷하게 보이는 쪽을 골라 보세요'**
  String get unreadRetakePdf;

  /// Line over the cards of several photos: which have writing not read.
  ///
  /// In ko, this message translates to:
  /// **'사진 {numbers}에 못 읽은 글씨가 있어요'**
  String unreadOnPhotos(String numbers);

  /// unreadOnPhotos where not every number has room.
  ///
  /// In ko, this message translates to:
  /// **'사진 {numbers} 외 {count}장에 못 읽은 글씨가 있어요'**
  String unreadOnPhotosMore(String numbers, int count);

  /// unreadOnPhotos for pages of a PDF.
  ///
  /// In ko, this message translates to:
  /// **'{numbers}쪽에 못 읽은 글씨가 있어요'**
  String unreadOnPages(String numbers);

  /// unreadOnPhotosMore for pages of a PDF.
  ///
  /// In ko, this message translates to:
  /// **'{numbers}쪽 외 {count}쪽에 못 읽은 글씨가 있어요'**
  String unreadOnPagesMore(String numbers, int count);

  /// Button that opens the sheet to write what an unread place says.
  ///
  /// In ko, this message translates to:
  /// **'직접 적기'**
  String get unreadWrite;

  /// Title of the sheet to write what an unread place says.
  ///
  /// In ko, this message translates to:
  /// **'못 읽은 글씨'**
  String get unreadTitle;

  /// Under unreadTitle.
  ///
  /// In ko, this message translates to:
  /// **'적은 내용으로 카드를 더 만들어요'**
  String get unreadBody;

  /// Screen reader name of the field for an unread place's words.
  ///
  /// In ko, this message translates to:
  /// **'사진에 적힌 내용'**
  String get unreadField;

  /// Final button of the unread place sheet.
  ///
  /// In ko, this message translates to:
  /// **'카드 만들기'**
  String get unreadMake;

  /// Action over the made cards: make them shorter.
  ///
  /// In ko, this message translates to:
  /// **'짧게'**
  String get refineShorter;

  /// Action over the made cards: split those holding more than one thing.
  ///
  /// In ko, this message translates to:
  /// **'나누기'**
  String get refineSplit;

  /// Action over the made cards: make more of the photo.
  ///
  /// In ko, this message translates to:
  /// **'더 만들기'**
  String get refineMore;

  /// Action over the made cards that opens a sheet to ask in words, and its title.
  ///
  /// In ko, this message translates to:
  /// **'직접 요청'**
  String get refineInWords;

  /// Under refineInWords in its sheet.
  ///
  /// In ko, this message translates to:
  /// **'카드에서 바꾸고 싶은 점을 적어 주세요'**
  String get refineAskBody;

  /// Screen reader name of the field to ask in words.
  ///
  /// In ko, this message translates to:
  /// **'바꾸고 싶은 점'**
  String get refineAskField;

  /// Hint of the field to ask in words.
  ///
  /// In ko, this message translates to:
  /// **'예: 영어 용어도 같이 써 줘'**
  String get refineAskHint;

  /// Final button of the sheet to ask in words.
  ///
  /// In ko, this message translates to:
  /// **'카드 바꾸기'**
  String get refineAskSend;

  /// Title of the sheet that chooses which photo to make more cards of.
  ///
  /// In ko, this message translates to:
  /// **'카드를 더 만들 사진'**
  String get refineMoreFrom;

  /// Title while cards are changed as asked in words.
  ///
  /// In ko, this message translates to:
  /// **'바꾸는 중이에요'**
  String get refining;

  /// Title while cards are made shorter.
  ///
  /// In ko, this message translates to:
  /// **'짧게 바꾸는 중이에요'**
  String get refiningShorter;

  /// Title while cards are split.
  ///
  /// In ko, this message translates to:
  /// **'나누는 중이에요'**
  String get refiningSplit;

  /// Title while more cards are made.
  ///
  /// In ko, this message translates to:
  /// **'더 만드는 중이에요'**
  String get refiningMore;

  /// Stops a refinement under way.
  ///
  /// In ko, this message translates to:
  /// **'그만하기'**
  String get refineStop;

  /// Title: what a refinement did, over undo.
  ///
  /// In ko, this message translates to:
  /// **'{count}장을 짧게 바꿨어요'**
  String refinedShorter(int count);

  /// Title: what a refinement did, over undo.
  ///
  /// In ko, this message translates to:
  /// **'{count}장을 나눴어요'**
  String refinedSplit(int count);

  /// Title: what a refinement did, over undo.
  ///
  /// In ko, this message translates to:
  /// **'{count}장을 더 만들었어요'**
  String refinedMore(int count);

  /// Title: what a refinement did, over undo.
  ///
  /// In ko, this message translates to:
  /// **'{count}장을 바꿨어요'**
  String refinedChanged(int count);

  /// Title: what a refinement did, over undo.
  ///
  /// In ko, this message translates to:
  /// **'{count}장을 뺐어요'**
  String refinedLeftOut(int count);

  /// What a refinement asked in words did when it changed, added and left out cards.
  ///
  /// In ko, this message translates to:
  /// **'요청대로 바꿨어요'**
  String get refinedAsAsked;

  /// Under the title that says what a refinement did: cards the user edited while it ran keep the edit.
  ///
  /// In ko, this message translates to:
  /// **'그동안 직접 편집한 {count}장은 그대로 뒀어요'**
  String refineOvertaken(int count);

  /// Under the title that says what a refinement did: cards that were to change and could not be.
  ///
  /// In ko, this message translates to:
  /// **'{count}장은 바꾸지 못했어요'**
  String refineNotDone(int count);

  /// A refinement that failed and can be asked again, beside retry.
  ///
  /// In ko, this message translates to:
  /// **'지금은 바꾸지 못했어요'**
  String get refineFailed;

  /// Under refineFailed or refineMoreFailed, when an earlier refinement is still under way.
  ///
  /// In ko, this message translates to:
  /// **'앞에서 하던 일이 아직 끝나지 않았어요. 1~2분 뒤에 다시 시도해 주세요'**
  String get refineBusy;

  /// Making more cards failed and can be asked again, beside retry.
  ///
  /// In ko, this message translates to:
  /// **'지금은 더 만들지 못했어요'**
  String get refineMoreFailed;

  /// A refinement found nothing to change.
  ///
  /// In ko, this message translates to:
  /// **'바꿀 카드가 없어요'**
  String get refineNothing;

  /// Making more cards found none.
  ///
  /// In ko, this message translates to:
  /// **'더 만들 내용을 찾지 못했어요'**
  String get refineNoMore;

  /// A refinement was refused as too long.
  ///
  /// In ko, this message translates to:
  /// **'카드가 너무 길어 바꾸지 못했어요'**
  String get refineTooLong;

  /// A refinement was refused since the cards were made too long ago.
  ///
  /// In ko, this message translates to:
  /// **'만든 지 오래된 카드라 바꿀 수 없어요'**
  String get refineSetExpired;

  /// A refinement was refused since the day's use is spent.
  ///
  /// In ko, this message translates to:
  /// **'오늘 바꿀 수 있는 만큼 다 썼어요'**
  String get refineRateLimited;

  /// A refinement was refused.
  ///
  /// In ko, this message translates to:
  /// **'지금은 카드를 바꿀 수 없어요'**
  String get refineUnavailable;

  /// In the actions' place once the plan's refinements are spent.
  ///
  /// In ko, this message translates to:
  /// **'이 카드들은 더 고칠 수 없어요'**
  String get refineUsedUp;

  /// Under refineUsedUp.
  ///
  /// In ko, this message translates to:
  /// **'카드를 누르면 직접 편집할 수 있어요'**
  String get refineUsedUpBody;

  /// The import list button at the largest text sizes, in importAdd's place.
  ///
  /// In ko, this message translates to:
  /// **'{count}장 추가'**
  String importAddShort(int count);

  /// Under a card left out of the import.
  ///
  /// In ko, this message translates to:
  /// **'추가하지 않아요'**
  String get importLeftOut;

  /// Button under a card left out, which includes it.
  ///
  /// In ko, this message translates to:
  /// **'넣기'**
  String get importPutBack;

  /// Screen reader words of a card the last refinement made or changed.
  ///
  /// In ko, this message translates to:
  /// **'방금 바뀐 카드'**
  String get importChanged;

  /// Screen reader hint of a made card.
  ///
  /// In ko, this message translates to:
  /// **'눌러서 편집해요'**
  String get importEditHint;

  /// Title of the photo import list while photos are still being read.
  ///
  /// In ko, this message translates to:
  /// **'지금까지 카드 {count}장'**
  String importTitleSoFar(int count);

  /// Title of the photo import list for a notes page: how many cards were made.
  ///
  /// In ko, this message translates to:
  /// **'카드 {count}장을 만들었어요'**
  String importTitleCards(int count);

  /// Line under the import list title naming the deck the cards go into; the name opens the deck chooser.
  ///
  /// In ko, this message translates to:
  /// **'{name} 노트에 추가돼요'**
  String importDeck(String name);

  /// Line under the import list title while no deck is chosen: the cards go into a deck made on saving; name is newDeck, and opens the deck chooser.
  ///
  /// In ko, this message translates to:
  /// **'{name}에 추가돼요'**
  String importNewDeck(String name);

  /// The import list button that saves the cards, counting each form.
  ///
  /// In ko, this message translates to:
  /// **'카드 {count}장 추가'**
  String importAdd(int count);

  /// Header of a section of the import list: its topic and row count.
  ///
  /// In ko, this message translates to:
  /// **'{topic} {count}'**
  String importSection(String topic, int count);

  /// Title of a section holding a topic's identify cards.
  ///
  /// In ko, this message translates to:
  /// **'판별 · {topic}'**
  String importIdentifySection(String topic);

  /// Vocabulary section form: the word on the front, its meaning on the back.
  ///
  /// In ko, this message translates to:
  /// **'앞면에 단어'**
  String get importForward;

  /// Vocabulary section form: the meaning on the front, the word on the back.
  ///
  /// In ko, this message translates to:
  /// **'앞면에 뜻'**
  String get importBackward;

  /// Vocabulary section menu item: a card with the word on the front and one with the meaning on the front.
  ///
  /// In ko, this message translates to:
  /// **'양쪽 방향 모두'**
  String get importBoth;

  /// Menu item: keep only the first meaning on each card.
  ///
  /// In ko, this message translates to:
  /// **'첫 뜻만'**
  String get importFirstSense;

  /// Menu item: show each meaning's labels.
  ///
  /// In ko, this message translates to:
  /// **'라벨 표시'**
  String get importShowPos;

  /// Menu item: show the pronunciation under the word.
  ///
  /// In ko, this message translates to:
  /// **'발음 표시'**
  String get importShowPronunciation;

  /// Menu item: show the extras, such as synonyms, after the meanings.
  ///
  /// In ko, this message translates to:
  /// **'유의어 등 표시'**
  String get importShowExtras;

  /// Note section menu item: swap the front and back of the section's cards.
  ///
  /// In ko, this message translates to:
  /// **'앞면과 뒷면 바꾸기'**
  String get importSwap;

  /// Menu item: leave out every card of the section.
  ///
  /// In ko, this message translates to:
  /// **'이 묶음 빼기'**
  String get importDropSection;

  /// Menu item: include every card of the section.
  ///
  /// In ko, this message translates to:
  /// **'이 묶음 넣기'**
  String get importKeepSection;

  /// Screen reader label of a row's check.
  ///
  /// In ko, this message translates to:
  /// **'{front} 넣기'**
  String importInclude(String front);

  /// Label under a row swiped left.
  ///
  /// In ko, this message translates to:
  /// **'빼기'**
  String get importRemove;

  /// Note under a row the deck already holds.
  ///
  /// In ko, this message translates to:
  /// **'이미 노트에 있어요'**
  String get importInDeck;

  /// Title of the sheet that edits one card.
  ///
  /// In ko, this message translates to:
  /// **'카드 편집'**
  String get editTitle;

  /// Field label: the front of a card.
  ///
  /// In ko, this message translates to:
  /// **'앞면'**
  String get editFront;

  /// Field label: the back of a note card.
  ///
  /// In ko, this message translates to:
  /// **'뒷면'**
  String get editBack;

  /// Label over the meanings of a vocabulary card in the edit sheet.
  ///
  /// In ko, this message translates to:
  /// **'뜻'**
  String get editSenses;

  /// Field label of one meaning in the edit sheet.
  ///
  /// In ko, this message translates to:
  /// **'{number}번째 뜻'**
  String editSense(int number);

  /// Screen reader label of a meaning's check in the edit sheet.
  ///
  /// In ko, this message translates to:
  /// **'{number}번째 뜻 넣기'**
  String editKeepSense(int number);

  /// Screen-reader name of a meaning's ⋯ menu in the edit sheet, which moves it up or down.
  ///
  /// In ko, this message translates to:
  /// **'{number}번째 뜻 메뉴'**
  String editMoveSense(int number);

  /// The edit sheet button that applies the edits.
  ///
  /// In ko, this message translates to:
  /// **'완료'**
  String get editDone;

  /// What a screen reader reads for the coach: its step of how many.
  ///
  /// In ko, this message translates to:
  /// **'사용 방법, {total}단계 중 {step}단계'**
  String coachStep(int step, int total);

  /// Button that moves the review screen's coach to its next step.
  ///
  /// In ko, this message translates to:
  /// **'다음'**
  String get coachNext;

  /// Button on the coach's last step, which ends it.
  ///
  /// In ko, this message translates to:
  /// **'시작하기'**
  String get coachStart;

  /// The settings screen's section label over the daily study minutes, the front sound's autoplay and the labels.
  ///
  /// In ko, this message translates to:
  /// **'학습'**
  String get settingsStudy;

  /// Title of the sheet asked before leaving the card editor with changes.
  ///
  /// In ko, this message translates to:
  /// **'작성 중인 카드를 버릴까요?'**
  String get discardCardTitle;

  /// Consequence on the sheet asked before leaving the card editor with changes.
  ///
  /// In ko, this message translates to:
  /// **'입력한 내용은 저장되지 않아요.'**
  String get discardCardBody;

  /// The sheet's destructive button: leave the card editor without saving.
  ///
  /// In ko, this message translates to:
  /// **'버리기'**
  String get discardCard;

  /// The sheet's cancel: stay in the card editor with what was typed.
  ///
  /// In ko, this message translates to:
  /// **'계속 쓰기'**
  String get keepWriting;

  /// The option that adds cards from a spreadsheet file.
  ///
  /// In ko, this message translates to:
  /// **'엑셀·CSV 파일'**
  String get spreadsheetPick;

  /// The title of the sheet that opens a spreadsheet file.
  ///
  /// In ko, this message translates to:
  /// **'파일에서 카드 추가'**
  String get spreadsheetStartTitle;

  /// The sheet's body, stating the limits before a file is chosen.
  ///
  /// In ko, this message translates to:
  /// **'엑셀(.xlsx)이나 CSV 파일의 한 행이 카드 한 장이 돼요. 파일은 5MB, 1,000행까지 읽어요.'**
  String get spreadsheetStartBody;

  /// The button that opens the device's file picker.
  ///
  /// In ko, this message translates to:
  /// **'파일 고르기'**
  String get spreadsheetChoose;

  /// What a screen reader reads while a file is read.
  ///
  /// In ko, this message translates to:
  /// **'읽는 중'**
  String get spreadsheetReading;

  /// The action that replaces the file read.
  ///
  /// In ko, this message translates to:
  /// **'다른 파일'**
  String get spreadsheetAnother;

  /// The title of the screen listing a file's cards.
  ///
  /// In ko, this message translates to:
  /// **'카드 확인'**
  String get spreadsheetReviewTitle;

  /// The heading over the sheet and column choices.
  ///
  /// In ko, this message translates to:
  /// **'열'**
  String get spreadsheetColumns;

  /// The row choosing a workbook's sheet.
  ///
  /// In ko, this message translates to:
  /// **'시트'**
  String get spreadsheetSheet;

  /// The row choosing the label column.
  ///
  /// In ko, this message translates to:
  /// **'라벨'**
  String get spreadsheetLabelColumn;

  /// The row choosing the example column.
  ///
  /// In ko, this message translates to:
  /// **'예문'**
  String get spreadsheetExampleColumn;

  /// An optional column left unchosen.
  ///
  /// In ko, this message translates to:
  /// **'없음'**
  String get spreadsheetNoColumn;

  /// The switch: the first row makes no card.
  ///
  /// In ko, this message translates to:
  /// **'첫 행은 머리글'**
  String get spreadsheetHeaderRow;

  /// Said when two fields read one column.
  ///
  /// In ko, this message translates to:
  /// **'항목마다 다른 열을 골라 주세요'**
  String get spreadsheetDistinct;

  /// Leaves every card out.
  ///
  /// In ko, this message translates to:
  /// **'모두 빼기'**
  String get spreadsheetExcludeAll;

  /// Selects every card.
  ///
  /// In ko, this message translates to:
  /// **'모두 선택'**
  String get spreadsheetSelectAll;

  /// A row's number in the sheet.
  ///
  /// In ko, this message translates to:
  /// **'{row}행'**
  String spreadsheetRow(int row);

  /// What a screen reader reads for a card's check.
  ///
  /// In ko, this message translates to:
  /// **'{row}행 {front}'**
  String spreadsheetRowCard(int row, String front);

  /// Rows that make no card.
  ///
  /// In ko, this message translates to:
  /// **'앞면이나 뒷면이 빈 행 {count}개는 건너뛰어요'**
  String spreadsheetSkipped(int count);

  /// Rows refused for a long cell.
  ///
  /// In ko, this message translates to:
  /// **'{rows}은 {limit}자가 넘는 칸이 있어 뺐어요'**
  String spreadsheetTooLong(String rows, int limit);

  /// The first five rows and how many more.
  ///
  /// In ko, this message translates to:
  /// **'{rows} 외 {count}개 행'**
  String spreadsheetRowsMore(String rows, int count);

  /// In the row of a card that repeats a stored card.
  ///
  /// In ko, this message translates to:
  /// **'이 노트에 이미 있는 카드예요'**
  String get spreadsheetDuplicateStored;

  /// In the row of a card whose front repeats an earlier row's.
  ///
  /// In ko, this message translates to:
  /// **'{earlier}행과 같아요'**
  String spreadsheetDuplicateRow(int earlier);

  /// Leaves the repeating row out.
  ///
  /// In ko, this message translates to:
  /// **'빼기'**
  String get spreadsheetLeaveOut;

  /// Saves with the repeating row.
  ///
  /// In ko, this message translates to:
  /// **'그래도 추가'**
  String get spreadsheetAddAnyway;

  /// The sheet asked on leaving with unsaved cards.
  ///
  /// In ko, this message translates to:
  /// **'읽은 카드를 버릴까요?'**
  String get spreadsheetDiscardTitle;

  /// The sheet's consequence.
  ///
  /// In ko, this message translates to:
  /// **'저장하지 않은 카드는 사라져요.'**
  String get spreadsheetDiscardBody;

  /// A file of another type.
  ///
  /// In ko, this message translates to:
  /// **'.xlsx나 .csv 파일을 골라 주세요'**
  String get spreadsheetWrongType;

  /// A file over the limit.
  ///
  /// In ko, this message translates to:
  /// **'파일이 5MB보다 커서 읽지 못했어요. 파일을 나눠 다시 골라 주세요.'**
  String get spreadsheetTooLarge;

  /// A CSV that is not UTF-8.
  ///
  /// In ko, this message translates to:
  /// **'CSV를 읽지 못했어요. UTF-8 CSV로 저장해 다시 골라 주세요.'**
  String get spreadsheetNotUtf8;

  /// A workbook that cannot be read.
  ///
  /// In ko, this message translates to:
  /// **'파일을 읽지 못했어요. 엑셀에서 다시 저장해 골라 주세요.'**
  String get spreadsheetUnreadable;

  /// A sheet over the row limit.
  ///
  /// In ko, this message translates to:
  /// **'행이 1,000개보다 많아 읽지 못했어요. 파일을 나눠 다시 골라 주세요.'**
  String get spreadsheetTooManyRows;

  /// A file the device could not hand over.
  ///
  /// In ko, this message translates to:
  /// **'파일을 읽지 못했어요. 다시 골라 주세요.'**
  String get spreadsheetNotRead;

  /// The middle tab: today's study.
  ///
  /// In ko, this message translates to:
  /// **'홈'**
  String get tabHome;

  /// A count of cards in 홈's sky under 오늘: large while they are left, the line under 다 했어요 once done.
  ///
  /// In ko, this message translates to:
  /// **'{count}장'**
  String homeCards(int count);

  /// The note screen's study button.
  ///
  /// In ko, this message translates to:
  /// **'이 노트 학습'**
  String get studyThisDeckPlain;

  /// The note screen's heading over its cards.
  ///
  /// In ko, this message translates to:
  /// **'카드 {count}'**
  String cardsHeading(int count);

  /// The note's mastered cards, beside the cards heading.
  ///
  /// In ko, this message translates to:
  /// **'{count}장 익힘'**
  String deckMasteredShort(int count);

  /// The 노트 tab's ⋯ menu, as a screen reader names it.
  ///
  /// In ko, this message translates to:
  /// **'노트 탭 메뉴'**
  String get notesActions;

  /// Accessibility label of the previous study card, the card answered just before the current one: its grade first, then its sides; changed is 'yes' when the answer differs from the one first given.
  ///
  /// In ko, this message translates to:
  /// **'방금 본 카드, {answer}. 앞면: {front}. 뒷면: {back}{changed, select, yes{. 수정됨} other{}}'**
  String previousCardLabel(
    String answer,
    String front,
    String back,
    String changed,
  );

  /// Button that moves the study coach back to its step before; disabled on the first step.
  ///
  /// In ko, this message translates to:
  /// **'이전'**
  String get coachPrevious;

  /// The notes tab, and its title over every note.
  ///
  /// In ko, this message translates to:
  /// **'노트'**
  String get tabNotes;

  /// What a screen reader reads for a day of 홈's streak whose goal was met.
  ///
  /// In ko, this message translates to:
  /// **'{day}, 채움'**
  String weekDayMet(String day);

  /// What a screen reader reads for a day of 홈's streak partly done: the cards finished of the day's goal.
  ///
  /// In ko, this message translates to:
  /// **'{day}, {goal}장 중 {finished}장'**
  String weekDayPartly(String day, int goal, int finished);

  /// What a screen reader reads for a day of 홈's streak that held no card.
  ///
  /// In ko, this message translates to:
  /// **'{day}, 볼 카드 없음'**
  String weekDayRest(String day);

  /// What a screen reader reads for a day of 홈's streak whose cards were not studied.
  ///
  /// In ko, this message translates to:
  /// **'{day}, 안 함'**
  String weekDayMissed(String day);

  /// 홈's mascot and the chat's name for a screen reader: opens the chat.
  ///
  /// In ko, this message translates to:
  /// **'말랑이와 대화하기'**
  String get assistantOpen;

  /// The first-run 홈's primary: opens the chat.
  ///
  /// In ko, this message translates to:
  /// **'말랑이와 첫 노트 만들기'**
  String get assistantFirstNote;

  /// The bubble over 홈's mascot while 말랑이 has new cards ready to add.
  ///
  /// In ko, this message translates to:
  /// **'카드 {count}장 만들어 뒀어요'**
  String assistantReady(int count);

  /// 홈's chat bubble once a day while cards are left to study.
  ///
  /// In ko, this message translates to:
  /// **'오늘 배운 거, 같이 카드로 만들까요?'**
  String get assistantInviteCards;

  /// 홈's chat bubble once a day when the day's cards are done.
  ///
  /// In ko, this message translates to:
  /// **'오늘도 수고 많았어요!'**
  String get assistantInviteDone;

  /// 홈's chat bubble once a day in any other state.
  ///
  /// In ko, this message translates to:
  /// **'말랑이와 대화해요'**
  String get assistantInvite;

  /// The chat's title, and the name above 말랑이's first bubble of a run.
  ///
  /// In ko, this message translates to:
  /// **'말랑이'**
  String get assistantName;

  /// 설정's row that opens the conversation kept from before the chat was put away, and that screen's title.
  ///
  /// In ko, this message translates to:
  /// **'지난 대화'**
  String get assistantPast;

  /// The empty chat's line.
  ///
  /// In ko, this message translates to:
  /// **'무엇을 외워 볼까요?'**
  String get assistantEmpty;

  /// The share of the day's tokens left, under the chat's title.
  ///
  /// In ko, this message translates to:
  /// **'오늘 {percent}% 남았어요'**
  String assistantShareLeft(int percent);

  /// Screen reader name of the chat's ⋯.
  ///
  /// In ko, this message translates to:
  /// **'대화 메뉴'**
  String get assistantMenu;

  /// The chat's ⋯ item that clears the conversation.
  ///
  /// In ko, this message translates to:
  /// **'대화 지우기'**
  String get assistantClear;

  /// Title of the confirm before the conversation is cleared.
  ///
  /// In ko, this message translates to:
  /// **'대화를 지울까요?'**
  String get assistantClearTitle;

  /// Consequence in the confirm before the conversation is cleared.
  ///
  /// In ko, this message translates to:
  /// **'지운 대화는 되돌릴 수 없어요.'**
  String get assistantClearBody;

  /// The confirm's final button.
  ///
  /// In ko, this message translates to:
  /// **'지우기'**
  String get assistantClearConfirm;

  /// The message field's hint.
  ///
  /// In ko, this message translates to:
  /// **'말랑이에게 부탁해 보세요'**
  String get assistantMessageHint;

  /// Sends the message.
  ///
  /// In ko, this message translates to:
  /// **'보내기'**
  String get assistantSend;

  /// Stops the reply streaming in.
  ///
  /// In ko, this message translates to:
  /// **'멈추기'**
  String get assistantStop;

  /// The name a screen reader gives the typing bubble while a reply is made.
  ///
  /// In ko, this message translates to:
  /// **'말랑이가 생각하는 중이에요'**
  String get assistantThinking;

  /// Screen reader prefix of the user's message.
  ///
  /// In ko, this message translates to:
  /// **'나'**
  String get assistantMe;

  /// Label of a reply's web sources.
  ///
  /// In ko, this message translates to:
  /// **'출처'**
  String get assistantSources;

  /// The head of a proposal that makes a new note.
  ///
  /// In ko, this message translates to:
  /// **'새 노트 · {name}'**
  String assistantNewNote(String name);

  /// Screen reader name of a group's check.
  ///
  /// In ko, this message translates to:
  /// **'{title} 모두 선택'**
  String assistantSelectAll(String title);

  /// A group's button that offers the other card forms.
  ///
  /// In ko, this message translates to:
  /// **'다른 형식으로'**
  String get assistantOtherForm;

  /// A card form's name.
  ///
  /// In ko, this message translates to:
  /// **'글'**
  String get assistantFormText;

  /// A card form's name.
  ///
  /// In ko, this message translates to:
  /// **'단어'**
  String get assistantFormSenses;

  /// A card form's name.
  ///
  /// In ko, this message translates to:
  /// **'빈칸 문장'**
  String get assistantFormCloze;

  /// A card form's name.
  ///
  /// In ko, this message translates to:
  /// **'표'**
  String get assistantFormTable;

  /// A card form's name.
  ///
  /// In ko, this message translates to:
  /// **'사진'**
  String get assistantFormImage;

  /// A card form's name.
  ///
  /// In ko, this message translates to:
  /// **'섞어서'**
  String get assistantFormMixed;

  /// A collapsed group's row.
  ///
  /// In ko, this message translates to:
  /// **'카드 {count}장 · {form}'**
  String assistantGroupCount(int count, String form);

  /// The message that asks 말랑이 to remake a group in another form.
  ///
  /// In ko, this message translates to:
  /// **'{title} 부분은 {form} 형식으로 다시 만들어 줘'**
  String assistantRemake(String title, String form);

  /// The sticky action that adds the checked cards.
  ///
  /// In ko, this message translates to:
  /// **'{count}장 추가'**
  String assistantAdd(int count);

  /// The sticky action of a proposal that changes cards.
  ///
  /// In ko, this message translates to:
  /// **'{count}장 바꾸기'**
  String assistantChange(int count);

  /// A note shortcut's line: the cards written.
  ///
  /// In ko, this message translates to:
  /// **'카드 {count}장'**
  String assistantNoteCards(int count);

  /// Beside the cards written: the cards the note held already.
  ///
  /// In ko, this message translates to:
  /// **'{count}장은 이미 노트에 있어요'**
  String assistantCardsSkipped(int count);

  /// Beside the cards written: the cards the write refused.
  ///
  /// In ko, this message translates to:
  /// **'{count}장은 추가하지 못했어요'**
  String assistantCardsRefused(int count);

  /// Under a reply the user stopped.
  ///
  /// In ko, this message translates to:
  /// **'멈췄어요.'**
  String get assistantStopped;

  /// Under a reply that failed.
  ///
  /// In ko, this message translates to:
  /// **'말랑이가 답하지 못했어요. 다시 시도해 주세요.'**
  String get assistantModelError;

  /// Under a reply cut at the output limit.
  ///
  /// In ko, this message translates to:
  /// **'답이 길어 중간에 멈췄어요. 이어서 해 달라고 해 보세요.'**
  String get assistantCut;

  /// Under a reply that stopped at the turn's depth or time limit with nothing to show.
  ///
  /// In ko, this message translates to:
  /// **'할 일이 많아 여기서 멈췄어요. 다시 시도해 주세요.'**
  String get assistantLimit;

  /// While a message refused as busy waits.
  ///
  /// In ko, this message translates to:
  /// **'앞의 메시지를 마무리하고 있어요. 잠시 후 다시 보낼게요.'**
  String get assistantWaiting;

  /// The day's tokens are used.
  ///
  /// In ko, this message translates to:
  /// **'오늘 말랑이와 이야기할 수 있는 만큼 다 썼어요. 내일 다시 이야기해요.'**
  String get assistantRateLimited;

  /// A message refused as busy, after its retries.
  ///
  /// In ko, this message translates to:
  /// **'앞의 메시지를 아직 마무리하고 있어요. 잠시 후 다시 시도해 주세요.'**
  String get assistantBusy;

  /// The session ended.
  ///
  /// In ko, this message translates to:
  /// **'로그인이 끝났어요. 다시 로그인해 주세요.'**
  String get assistantSignIn;

  /// The account is suspended.
  ///
  /// In ko, this message translates to:
  /// **'이 계정은 지금 말랑이와 이야기할 수 없어요.'**
  String get assistantSuspended;

  /// The request is over the size limit.
  ///
  /// In ko, this message translates to:
  /// **'대화가 너무 길어요. 대화를 지우고 다시 시작해 주세요.'**
  String get assistantTooLong;

  /// The function or the model is unavailable.
  ///
  /// In ko, this message translates to:
  /// **'말랑이가 지금 답할 수 없어요. 잠시 후 다시 시도해 주세요.'**
  String get assistantUnavailable;

  /// The message did not reach the function.
  ///
  /// In ko, this message translates to:
  /// **'연결하지 못했어요. 연결을 확인하고 다시 시도해 주세요.'**
  String get assistantUnreachable;

  /// The commit was refused.
  ///
  /// In ko, this message translates to:
  /// **'카드를 추가하지 못했어요.'**
  String get assistantCommitRefused;

  /// The commit found the session ended.
  ///
  /// In ko, this message translates to:
  /// **'로그인이 끝나 카드를 추가하지 못했어요. 다시 로그인해 주세요.'**
  String get assistantCommitSignIn;

  /// The commit failed.
  ///
  /// In ko, this message translates to:
  /// **'카드를 추가하지 못했어요. 잠시 후 다시 시도해 주세요.'**
  String get assistantCommitFailed;

  /// Shown when a note the chat added has not reached this device yet.
  ///
  /// In ko, this message translates to:
  /// **'노트를 아직 불러오지 못했어요. 잠시 후 다시 눌러 주세요.'**
  String get assistantNoteNotSynced;

  /// The thread's line naming the note the chat was opened from.
  ///
  /// In ko, this message translates to:
  /// **'{name} 노트에서'**
  String assistantFromNote(String name);

  /// The photo button beside the message field.
  ///
  /// In ko, this message translates to:
  /// **'사진 첨부'**
  String get assistantPhotoAttach;

  /// Screen reader name of a staged photo's remove button.
  ///
  /// In ko, this message translates to:
  /// **'사진 삭제'**
  String get assistantPhotoRemove;

  /// A message's attached photos, and the staged photos' label.
  ///
  /// In ko, this message translates to:
  /// **'사진 {count}장'**
  String assistantPhotos(int count);

  /// While a message's photos upload.
  ///
  /// In ko, this message translates to:
  /// **'사진을 올리는 중이에요'**
  String get assistantUploading;

  /// A photo did not upload; nothing was sent.
  ///
  /// In ko, this message translates to:
  /// **'사진을 올리지 못했어요. 다시 시도해 주세요.'**
  String get assistantUploadFailed;

  /// A photo could not be taken or picked.
  ///
  /// In ko, this message translates to:
  /// **'사진을 가져오지 못했어요. 다시 시도해 주세요.'**
  String get assistantPhotoPickFailed;

  /// A photo job's progress under 말랑이's reply.
  ///
  /// In ko, this message translates to:
  /// **'{done}/{total}장 읽는 중'**
  String assistantJobProgress(int done, int total);

  /// Cancels the running photo job.
  ///
  /// In ko, this message translates to:
  /// **'읽기 취소'**
  String get assistantJobCancel;

  /// A finished photo job.
  ///
  /// In ko, this message translates to:
  /// **'사진 {count}장을 다 읽었어요'**
  String assistantJobDone(int count);

  /// A cancelled photo job.
  ///
  /// In ko, this message translates to:
  /// **'사진 읽기를 취소했어요'**
  String get assistantJobCancelled;

  /// The cloze 칸's action that wraps the selected text in the next free cloze number.
  ///
  /// In ko, this message translates to:
  /// **'가리기'**
  String get clozeHide;

  /// The cloze 칸's action, offered where the cursor is in a cloze, that turns it back into its text.
  ///
  /// In ko, this message translates to:
  /// **'가리기 풀기'**
  String get clozeHideUndo;

  /// The hint in a cloze 칸's text field.
  ///
  /// In ko, this message translates to:
  /// **'가릴 부분을 고르고 가리기를 눌러요'**
  String get clozeMarkupHint;

  /// Screen reader name of the formatted text shown under a 칸's field.
  ///
  /// In ko, this message translates to:
  /// **'미리 보기'**
  String get markupPreview;

  /// A pasted image link whose picture could not be fetched.
  ///
  /// In ko, this message translates to:
  /// **'붙여넣은 사진을 가져오지 못했어요'**
  String get pasteImageFailed;

  /// Section heading of the settings screen's plan card.
  ///
  /// In ko, this message translates to:
  /// **'내 플랜'**
  String get planTitle;

  /// Display name of the free plan.
  ///
  /// In ko, this message translates to:
  /// **'무료'**
  String get planFree;

  /// Display name of the first paid plan, the one sold.
  ///
  /// In ko, this message translates to:
  /// **'플러스'**
  String get planPlus;

  /// Display name of the highest plan, not sold yet.
  ///
  /// In ko, this message translates to:
  /// **'프로'**
  String get planPro;

  /// Plan card: the photos read in the period and the plan's limit.
  ///
  /// In ko, this message translates to:
  /// **'사진 {used}/{limit}장 사용'**
  String planPhotosUsed(int used, int limit);

  /// Plan card: more photos were read in the period than the plan's limit, as after a plan with a larger one ended.
  ///
  /// In ko, this message translates to:
  /// **'사진 {limit}장을 다 썼어요'**
  String planPhotosGone(int limit);

  /// Plan card: the account's plan has no photo limit.
  ///
  /// In ko, this message translates to:
  /// **'제한 없음'**
  String get planNoLimit;

  /// Row and button that open the Plus page.
  ///
  /// In ko, this message translates to:
  /// **'플러스 알아보기'**
  String get planLearnPlus;

  /// Plan card row that opens the store's subscription page.
  ///
  /// In ko, this message translates to:
  /// **'구독 관리'**
  String get planManage;

  /// Plan card row that asks the store for earlier purchases.
  ///
  /// In ko, this message translates to:
  /// **'구매 복원'**
  String get planRestore;

  /// Accessible label of the progress shown while restoring.
  ///
  /// In ko, this message translates to:
  /// **'구매 복원 중'**
  String get planRestoring;

  /// Snack bar after a restore.
  ///
  /// In ko, this message translates to:
  /// **'구매를 복원했어요'**
  String get planRestored;

  /// Snack bar after a restore when the server's plan is not from a store.
  ///
  /// In ko, this message translates to:
  /// **'복원할 구매가 없어요'**
  String get planRestoreNone;

  /// Snack bar after a restore that failed.
  ///
  /// In ko, this message translates to:
  /// **'구매를 복원하지 못했어요. 다시 시도해 주세요.'**
  String get planRestoreFailed;

  /// Plan card row that opens the App Store's own refund sheet; shown only for a plan bought in the App Store, on an Apple device.
  ///
  /// In ko, this message translates to:
  /// **'환불 요청'**
  String get planRefund;

  /// Snack bar after the App Store took a refund request, which Apple has not decided yet.
  ///
  /// In ko, this message translates to:
  /// **'환불을 요청했어요'**
  String get planRefundRequested;

  /// Snack bar after a refund request that could not be made.
  ///
  /// In ko, this message translates to:
  /// **'환불을 요청하지 못했어요. 다시 시도해 주세요.'**
  String get planRefundFailed;

  /// Under the plan card on an Apple device, for a plan bought in the App Store. 구독 관리 is planManage; here is the row planRefund.
  ///
  /// In ko, this message translates to:
  /// **'해지는 구독 관리에서 해요. 환불은 여기에서 Apple에 요청할 수 있어요. 승인은 Apple이 정해요.'**
  String get planHelpAppStore;

  /// Under the plan card on Android, for a plan bought in Google Play. 구독 관리 is planManage; 환불 안내 is plusRefunds, on the Plus page.
  ///
  /// In ko, this message translates to:
  /// **'해지는 구독 관리에서 해요. 기간이 남아도 환불받을 수 있어요.\n환불은 sauce@garam.sh로 주문 번호를 보내 주세요. 기준은 환불 안내에 있어요.'**
  String get planHelpGooglePlay;

  /// Under the plan card for a plan bought in another store than the device's, or in one that is not known.
  ///
  /// In ko, this message translates to:
  /// **'해지와 환불은 구매한 스토어에서 할 수 있어요.'**
  String get planHelpElsewhere;

  /// Plan card row when the server's answer could not be had; the row itself retries when tapped.
  ///
  /// In ko, this message translates to:
  /// **'불러오지 못함'**
  String get planLoadFailed;

  /// Title of the Plus page.
  ///
  /// In ko, this message translates to:
  /// **'알아몰라 플러스'**
  String get plusTitle;

  /// Plus page, after a tick: how many photos a month Plus lets through.
  ///
  /// In ko, this message translates to:
  /// **'사진 월 {count}장'**
  String plusPhotos(int count);

  /// Plus page, in the place of plusPhotos while the number is not known.
  ///
  /// In ko, this message translates to:
  /// **'사진 더 많이'**
  String get plusMorePhotos;

  /// Plus page: the monthly price as a screen reader reads it.
  ///
  /// In ko, this message translates to:
  /// **'월 {price}'**
  String plusPricePerMonth(String price);

  /// Plus page: the yearly price as a screen reader reads it.
  ///
  /// In ko, this message translates to:
  /// **'연 {price}'**
  String plusPricePerYear(String price);

  /// Plus page: the subscription paid each month.
  ///
  /// In ko, this message translates to:
  /// **'월간'**
  String get plusMonthly;

  /// Plus page: the subscription paid each year.
  ///
  /// In ko, this message translates to:
  /// **'연간'**
  String get plusYearly;

  /// Plus page, under the yearly price: what it comes to per month, in won.
  ///
  /// In ko, this message translates to:
  /// **'한 달 약 ₩{amount}'**
  String plusWonPerMonth(int amount);

  /// Plus page, over the buy button, monthly chosen.
  ///
  /// In ko, this message translates to:
  /// **'매달 자동 갱신, 언제든 해지'**
  String get plusRenewsMonthly;

  /// Plus page, over the buy button, yearly chosen.
  ///
  /// In ko, this message translates to:
  /// **'해마다 자동 갱신, 언제든 해지'**
  String get plusRenewsYearly;

  /// Plus page on Android, under the renewal line: when a payment in Google Play is refunded in full.
  ///
  /// In ko, this message translates to:
  /// **'7일 안에 사진으로 카드를 만들지 않았으면 전액 환불'**
  String get plusRefundTerms;

  /// The Plus page's button that opens the store's payment.
  ///
  /// In ko, this message translates to:
  /// **'플러스 시작하기'**
  String get plusStart;

  /// Accessible label of the Plus page's button while the store's payment is under way.
  ///
  /// In ko, this message translates to:
  /// **'결제하는 중'**
  String get plusBuying;

  /// Plus page: link to how the terms of service say a purchase is refunded.
  ///
  /// In ko, this message translates to:
  /// **'환불 안내'**
  String get plusRefunds;

  /// Accessible label of the progress shown while the store's prices are read.
  ///
  /// In ko, this message translates to:
  /// **'가격을 불러오는 중'**
  String get plusLoading;

  /// Plus page of who bought Plus: names the row of the plan held.
  ///
  /// In ko, this message translates to:
  /// **'요금제'**
  String get plusPlan;

  /// Plus page: the plan held, paid each month.
  ///
  /// In ko, this message translates to:
  /// **'플러스 월간'**
  String get plusHeldMonthly;

  /// Plus page: the plan held, paid each year.
  ///
  /// In ko, this message translates to:
  /// **'플러스 연간'**
  String get plusHeldYearly;

  /// Plus page: names the row of the next payment's date.
  ///
  /// In ko, this message translates to:
  /// **'다음 결제일'**
  String get plusNextPayment;

  /// Plus page: the next payment's date.
  ///
  /// In ko, this message translates to:
  /// **'{date}'**
  String plusDate(DateTime date);

  /// Plus page: names the row of the date a subscription that will not renew ends, plusEnds.
  ///
  /// In ko, this message translates to:
  /// **'이용 기간'**
  String get plusAvailable;

  /// Plus page: the date a subscription that will not renew ends.
  ///
  /// In ko, this message translates to:
  /// **'{date}까지'**
  String plusEnds(DateTime date);

  /// Plus page: names the row of the month's photos.
  ///
  /// In ko, this message translates to:
  /// **'이번 달 사진'**
  String get plusPhotosThisMonth;

  /// Plus page: the photos read this month and the plan's limit.
  ///
  /// In ko, this message translates to:
  /// **'{used}/{limit}장 사용'**
  String plusPhotosUsed(int used, int limit);

  /// Plus page when the store offers no package.
  ///
  /// In ko, this message translates to:
  /// **'지금은 구매할 수 없어요.\n잠시 후 다시 시도해 주세요.'**
  String get plusUnavailable;

  /// Plus page after the store holds the payment for approval.
  ///
  /// In ko, this message translates to:
  /// **'결제 승인을 기다리고 있어요. 끝나면 플랜이 바뀌어요.'**
  String get plusPending;

  /// Plus page when the store account already holds the subscription, bought with another account of the app.
  ///
  /// In ko, this message translates to:
  /// **'이 스토어 계정에 이미 구독이 있어요. 구매 복원을 누르면 이 계정으로 옮겨지고, 쓰던 계정에서는 꺼져요.'**
  String get plusOwned;

  /// Plus page after a failed payment.
  ///
  /// In ko, this message translates to:
  /// **'결제하지 못했어요. 다시 시도해 주세요.'**
  String get plusFailed;

  /// Snack bar after a purchase the server already shows.
  ///
  /// In ko, this message translates to:
  /// **'플러스를 시작했어요'**
  String get plusStarted;

  /// Snack bar after a purchase the server does not show yet.
  ///
  /// In ko, this message translates to:
  /// **'결제가 끝났어요. 플랜에 반영되는 데 잠시 걸릴 수 있어요.'**
  String get plusStartedSlow;

  /// Heading of the settings group that says how to connect Claude and ChatGPT.
  ///
  /// In ko, this message translates to:
  /// **'AI 연결'**
  String get aiSection;

  /// The AI connection group's one row on the free plan; a tap opens the Plus page.
  ///
  /// In ko, this message translates to:
  /// **'플러스 전용'**
  String get aiLocked;

  /// What the connections' list is called while it is read.
  ///
  /// In ko, this message translates to:
  /// **'연결한 AI'**
  String get aiConnected;

  /// The connections could not be read; a tap reads them again.
  ///
  /// In ko, this message translates to:
  /// **'연결 목록을 불러오지 못했어요'**
  String get aiListFailed;

  /// Under Claude where an AI is chosen.
  ///
  /// In ko, this message translates to:
  /// **'Claude 무료 요금제로도 연결할 수 있어요'**
  String get aiPickClaudeNote;

  /// Under ChatGPT where an AI is chosen.
  ///
  /// In ko, this message translates to:
  /// **'컴퓨터에서 연결할 수 있어요'**
  String get aiPickChatGptNote;

  /// The card shown to a free account that chooses an AI.
  ///
  /// In ko, this message translates to:
  /// **'AI로 카드를 만들어 볼까요?'**
  String get aiPlusTitle;

  /// Under that title.
  ///
  /// In ko, this message translates to:
  /// **'플러스를 구독하면 쓸 수 있어요'**
  String get aiPlusLine;

  /// The button on that card that opens the Plus page.
  ///
  /// In ko, this message translates to:
  /// **'플러스 알아보기'**
  String get aiPlusAction;

  /// Title of one AI's page.
  ///
  /// In ko, this message translates to:
  /// **'{ai} 연결'**
  String aiConnectTitle(String ai);

  /// Over the things to press in Claude's window.
  ///
  /// In ko, this message translates to:
  /// **'누르면 Claude에서 확인 창이 열려요'**
  String get aiClaudeWindow;

  /// A step; what is between ** is Claude's button, in bold.
  ///
  /// In ko, this message translates to:
  /// **'주소를 확인하고 **계속**을 눌러요'**
  String get aiStepCheckAddress;

  /// Under the drawing of the filled-in window.
  ///
  /// In ko, this message translates to:
  /// **'링크로 채운 주소라는 확인 안내가 함께 나와요'**
  String get aiFilledNote;

  /// A step in Claude; ** marks bold.
  ///
  /// In ko, this message translates to:
  /// **'**확인 후 추가**를 눌러요'**
  String get aiStepConfirmAdd;

  /// A step in Claude; ** marks bold.
  ///
  /// In ko, this message translates to:
  /// **'**연결**을 누르고 알아몰라로 로그인해요'**
  String get aiStepSignIn;

  /// A step on knowno's consent screen; ** marks bold.
  ///
  /// In ko, this message translates to:
  /// **'알아몰라에서 **연결**을 한 번 더 눌러요'**
  String get aiStepOnceMore;

  /// After a check that found no connection.
  ///
  /// In ko, this message translates to:
  /// **'아직 연결되지 않았어요. 마지막 연결까지 눌렀는지 봐 주세요'**
  String get aiNotYet;

  /// Under aiNotYet: Claude refuses to add what it already holds.
  ///
  /// In ko, this message translates to:
  /// **'이미 추가했다면 Claude의 플러그인 화면에서 알아몰라의 **연결**을 눌러요'**
  String get aiAlreadyAdded;

  /// Reads the connections again.
  ///
  /// In ko, this message translates to:
  /// **'연결 확인'**
  String get aiCheck;

  /// Opens the filled-in window again.
  ///
  /// In ko, this message translates to:
  /// **'Claude 다시 열기'**
  String get aiReopenClaude;

  /// Link to the steps by hand.
  ///
  /// In ko, this message translates to:
  /// **'창이 안 열리면 직접 추가하기'**
  String get aiByHandLink;

  /// Title of the steps by hand.
  ///
  /// In ko, this message translates to:
  /// **'직접 추가하기'**
  String get aiByHandTitle;

  /// First step by hand.
  ///
  /// In ko, this message translates to:
  /// **'주소 복사하기'**
  String get aiCopyStep;

  /// Button that copies an address.
  ///
  /// In ko, this message translates to:
  /// **'주소 복사'**
  String get aiCopyAddress;

  /// Snack bar after an address was copied.
  ///
  /// In ko, this message translates to:
  /// **'주소를 복사했어요'**
  String get aiAddressCopied;

  /// Second step by hand.
  ///
  /// In ko, this message translates to:
  /// **'Claude에 추가하기'**
  String get aiAddStep;

  /// ** marks Claude's words, in bold.
  ///
  /// In ko, this message translates to:
  /// **'오른쪽 위 **추가**에서 **커스텀 커넥터 추가**를 골라요'**
  String get aiMenuPick;

  /// ** marks Claude's words, in bold.
  ///
  /// In ko, this message translates to:
  /// **'**서버 URL** 칸에 주소를 붙여 넣고 **계속**을 눌러요'**
  String get aiPaste;

  /// Under the drawing of the window opened by hand.
  ///
  /// In ko, this message translates to:
  /// **'직접 추가하는 커넥터에는 노란 확인 안내가 나와요'**
  String get aiWarningNote;

  /// Opens Claude's connectors.
  ///
  /// In ko, this message translates to:
  /// **'Claude 열기'**
  String get aiOpenClaude;

  /// Under that button on a phone.
  ///
  /// In ko, this message translates to:
  /// **'안 보이면 컴퓨터에서 추가해 주세요'**
  String get aiIfMissing;

  /// Third step by hand.
  ///
  /// In ko, this message translates to:
  /// **'알아몰라로 로그인하기'**
  String get aiLoginStep;

  /// ** marks bold.
  ///
  /// In ko, this message translates to:
  /// **'Claude에서 **연결**을 누르고 로그인해요'**
  String get aiLoginConnect;

  /// Claude's field label, in a drawing.
  ///
  /// In ko, this message translates to:
  /// **'서버 URL'**
  String get aiPictureServerUrl;

  /// Claude's button, in a drawing.
  ///
  /// In ko, this message translates to:
  /// **'계속'**
  String get aiPictureContinue;

  /// Claude's button, in a drawing.
  ///
  /// In ko, this message translates to:
  /// **'연결'**
  String get aiPictureConnect;

  /// Claude's words, in a drawing.
  ///
  /// In ko, this message translates to:
  /// **'연결되지 않음'**
  String get aiPictureNotConnected;

  /// Claude's button, in a drawing.
  ///
  /// In ko, this message translates to:
  /// **'추가'**
  String get aiPictureAdd;

  /// Claude's menu entry, in a drawing.
  ///
  /// In ko, this message translates to:
  /// **'플러그인 업로드'**
  String get aiPictureUpload;

  /// Claude's menu entry, in a drawing.
  ///
  /// In ko, this message translates to:
  /// **'커스텀 커넥터 추가'**
  String get aiPictureCustom;

  /// ChatGPT's page on a phone.
  ///
  /// In ko, this message translates to:
  /// **'컴퓨터에서 연결해 주세요'**
  String get aiComputerTitle;

  /// Under that title.
  ///
  /// In ko, this message translates to:
  /// **'아래 주소에 들어가 설정에서 AI 연결을 열어요'**
  String get aiComputerHow;

  /// Said once Claude's connection is found.
  ///
  /// In ko, this message translates to:
  /// **'Claude와 연결됐어요'**
  String get aiClaudeLinked;

  /// Under a connection's name.
  ///
  /// In ko, this message translates to:
  /// **'{date}에 연결했어요'**
  String aiConnectedOn(DateTime date);

  /// Button at the end of a connection.
  ///
  /// In ko, this message translates to:
  /// **'끊기'**
  String get aiCut;

  /// What a screen reader calls that button.
  ///
  /// In ko, this message translates to:
  /// **'{name} 연결 끊기'**
  String aiCutNamed(String name);

  /// Title of the sheet asking before a connection is cut.
  ///
  /// In ko, this message translates to:
  /// **'{name} 연결을 끊을까요?'**
  String aiCutTitle(String name);

  /// Body of that sheet.
  ///
  /// In ko, this message translates to:
  /// **'{name}의 커넥터에서도 알아몰라를 지워 주세요'**
  String aiCutWhere(String name);

  /// The sheet's destructive button.
  ///
  /// In ko, this message translates to:
  /// **'연결 끊기'**
  String get aiCutConfirm;

  /// Snack bar where cutting failed.
  ///
  /// In ko, this message translates to:
  /// **'연결을 끊지 못했어요. 다시 시도해 주세요.'**
  String get aiCutFailed;

  /// Over the things to say.
  ///
  /// In ko, this message translates to:
  /// **'{name}에서 이렇게 말해 보세요'**
  String aiSayHeader(String name);

  /// A thing to say to the AI.
  ///
  /// In ko, this message translates to:
  /// **'이 내용으로 카드 만들어 줘'**
  String get aiSayMake;

  /// A thing to say, with no notes yet.
  ///
  /// In ko, this message translates to:
  /// **'이 글에서 외울 것만 카드로 만들어 줘'**
  String get aiSayPick;

  /// A thing to say, about one of the user's notes.
  ///
  /// In ko, this message translates to:
  /// **'{note} 노트에 카드를 더해 줘'**
  String aiSayAdd(String note);

  /// A thing to say, about one of the user's notes.
  ///
  /// In ko, this message translates to:
  /// **'{note} 노트에서 틀린 곳을 고쳐 줘'**
  String aiSayFix(String note);

  /// What a screen reader says of the mark that copies.
  ///
  /// In ko, this message translates to:
  /// **'복사'**
  String get aiCopy;

  /// Snack bar after a thing to say was copied.
  ///
  /// In ko, this message translates to:
  /// **'복사했어요'**
  String get aiCopied;

  /// Over the AIs not connected yet.
  ///
  /// In ko, this message translates to:
  /// **'더 연결하기'**
  String get aiMore;

  /// The button that opens Claude's add-connector window.
  ///
  /// In ko, this message translates to:
  /// **'Claude에 연결하기'**
  String get aiClaudeConnect;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'{name}에서 가장 자주 틀렸어요'**
  String analysisSuggestStuck(String name);

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'{day}에 볼 카드가 가장 많아요'**
  String analysisSuggestBusy(String day);

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'아직 알아 가는 중이에요'**
  String get analysisLearningTitle;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'더 공부하면 자주 막히는 노트를 보여 드려요'**
  String get analysisLearningBody;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'자주 막히는 노트'**
  String get analysisStuckTitle;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'공부하기'**
  String get analysisStudy;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'맞힌 비율'**
  String get analysisKnownShare;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'{percent}%'**
  String analysisPercent(int percent);

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'자주 틀리는 카드'**
  String get analysisWrongTitle;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'{count}장 모두 보기'**
  String analysisSeeAll(int count);

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'번 틀림'**
  String get analysisWrongSuffix;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'지금 기억하는 카드'**
  String get analysisRememberedTitle;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'{count}장'**
  String analysisCards(int count);

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'배운 카드 {count}장 중'**
  String analysisOfReviewed(int count);

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'익힘'**
  String get analysisMasteredLabel;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'외우는 중'**
  String get analysisLearningLabel;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'새 카드'**
  String get analysisFreshLabel;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'곧 잊을 카드'**
  String get analysisFading;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'앞으로 볼 카드'**
  String get analysisUpcomingTitle;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'내일'**
  String get analysisTomorrow;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'앞으로 7일 동안 볼 카드가 없어요'**
  String get analysisUpcomingNone;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'공부한 날'**
  String get analysisStudiedTitle;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'달력 보기'**
  String get analysisCalendar;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'적게'**
  String get analysisLess;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'많이'**
  String get analysisMore;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'이어서 공부'**
  String get analysisStreakTitle;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'{count}일'**
  String analysisDays(int count);

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'가장 길게 {count}일'**
  String analysisBest(int count);

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'이번 주 공부'**
  String get analysisWeekTitle;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'{minutes}분'**
  String analysisMinutes(int minutes);

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'{hours}시간 {minutes}분'**
  String analysisHours(int hours, int minutes);

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'지난주보다 {time} 더'**
  String analysisMoreThanLast(String time);

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'지난주보다 {time} 덜'**
  String analysisLessThanLast(String time);

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'지난주와 같아요'**
  String get analysisSameAsLast;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'아직 공부한 기록이 없어요'**
  String get analysisEmpty;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'{date} {cards}장'**
  String analysisDayCards(String date, int cards);

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'최근 {weeks}주 동안 {count}일 공부했어요'**
  String analysisStudiedSemantics(int weeks, int count);

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'카드 {cards}장 · {time}'**
  String analysisDayDetail(int cards, String time);

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'이전 달'**
  String get analysisPreviousMonth;

  /// The analysis screen.
  ///
  /// In ko, this message translates to:
  /// **'다음 달'**
  String get analysisNextMonth;

  /// Title of the sheet that asks whether to take a photo or choose from the album.
  ///
  /// In ko, this message translates to:
  /// **'사진'**
  String get photosFrom;

  /// Title of the screen that gathers photos before cards are made of them.
  ///
  /// In ko, this message translates to:
  /// **'사진 {count}장'**
  String gatherTitle(int count);

  /// Under gatherTitle: the most photos one import takes in one pick.
  ///
  /// In ko, this message translates to:
  /// **'한 번에 {count}장까지'**
  String photosAtOnce(int count);

  /// Before photoTurnsLeftMonth or photoTurnsLeftToday, on a plan that takes one photo at a time with several left.
  ///
  /// In ko, this message translates to:
  /// **'한 번에 1장'**
  String get photoOneAtOnce;

  /// Under the add sheet's and gatherTitle's title, on a plan that makes cards of one photo at a time.
  ///
  /// In ko, this message translates to:
  /// **'이번 달 {count}번 남았어요'**
  String photoTurnsLeftMonth(int count);

  /// photoTurnsLeftMonth on a plan counted by the day.
  ///
  /// In ko, this message translates to:
  /// **'오늘 {count}번 남았어요'**
  String photoTurnsLeftToday(int count);

  /// Under the add sheet's title, and after photosAtOnce: the photos the plan still lets through.
  ///
  /// In ko, this message translates to:
  /// **'이번 달 {count}장 남았어요'**
  String photosLeftMonth(int count);

  /// photosLeftMonth on a plan counted by the day.
  ///
  /// In ko, this message translates to:
  /// **'오늘 {count}장 남았어요'**
  String photosLeftDay(int count);

  /// Turns the photo shown a quarter clockwise.
  ///
  /// In ko, this message translates to:
  /// **'돌리기'**
  String get photoTurn;

  /// Over the strip of gathered photos.
  ///
  /// In ko, this message translates to:
  /// **'끌어서 순서를 바꿀 수 있어요'**
  String get photoOrder;

  /// Button that moves the photo shown one place towards the first. The particle, reul or eul, follows the number as it is read.
  ///
  /// In ko, this message translates to:
  /// **'사진 {number}{particle, select, reul{를} other{을}} 앞으로 옮기기'**
  String photoMoveBefore(int number, String particle);

  /// Button that moves the photo shown one place towards the last.
  ///
  /// In ko, this message translates to:
  /// **'사진 {number}{particle, select, reul{를} other{을}} 뒤로 옮기기'**
  String photoMoveAfter(int number, String particle);

  /// Read aloud after a photo is moved in the order.
  ///
  /// In ko, this message translates to:
  /// **'{total}장 중 {place}번째로 옮겼어요'**
  String photoMoved(int place, int total);

  /// The + after the gathered photos, and the title of the sheet it opens.
  ///
  /// In ko, this message translates to:
  /// **'사진 더하기'**
  String get gatherAdd;

  /// Button that starts making cards of the gathered photo.
  ///
  /// In ko, this message translates to:
  /// **'카드 만들기'**
  String get makeCards;

  /// Button that starts making cards of the gathered photos.
  ///
  /// In ko, this message translates to:
  /// **'{count}장으로 카드 만들기'**
  String makeCardsOf(int count);

  /// Asked before leaving the screen of several gathered photos.
  ///
  /// In ko, this message translates to:
  /// **'고른 사진을 버릴까요?'**
  String get discardPhotosTitle;

  /// Under discardPhotosTitle.
  ///
  /// In ko, this message translates to:
  /// **'사진 {count}장을 다시 골라야 해요'**
  String discardPhotosBody(int count);

  /// Title of the card the mascot stands on, as photos or a PDF are pressed with none left.
  ///
  /// In ko, this message translates to:
  /// **'이번 달 사진을 다 썼어요'**
  String get photosUsedUpMonth;

  /// photosUsedUpMonth on a plan counted by the day.
  ///
  /// In ko, this message translates to:
  /// **'오늘 사진을 다 썼어요'**
  String get photosUsedUpDay;

  /// Under photosUsedUpMonth on the free plan, over planLearnPlus.
  ///
  /// In ko, this message translates to:
  /// **'플러스를 구독하면 더 많이 쓸 수 있어요'**
  String get photosMoreWithPlus;

  /// Title of the card the mascot stands on, as a second photo is added on the free plan.
  ///
  /// In ko, this message translates to:
  /// **'무료는 사진 한 장까지예요'**
  String get photosOneFree;

  /// Under photosOneFree, over planLearnPlus.
  ///
  /// In ko, this message translates to:
  /// **'플러스는 여러 장을 고를 수 있어요'**
  String get photosSeveralPlus;

  /// photosOneFree where no other plan is sold.
  ///
  /// In ko, this message translates to:
  /// **'사진 한 장까지 고를 수 있어요'**
  String get photosOneOnly;

  /// Title of the card the mascot stands on, as a second page of a PDF is pressed on the free plan.
  ///
  /// In ko, this message translates to:
  /// **'무료는 PDF 한 쪽까지예요'**
  String get pagesOneFree;

  /// Under pagesOneFree, over planLearnPlus.
  ///
  /// In ko, this message translates to:
  /// **'플러스는 여러 쪽을 고를 수 있어요'**
  String get pagesSeveralPlus;

  /// pagesOneFree where no other plan is sold.
  ///
  /// In ko, this message translates to:
  /// **'PDF 한 쪽까지 고를 수 있어요'**
  String get pagesOneOnly;

  /// In the add sheet, under its rows, after the PDF row is pressed and the plan could not be read.
  ///
  /// In ko, this message translates to:
  /// **'남은 장수를 확인하지 못했어요. 다시 시도해 주세요.'**
  String get allowanceUnread;

  /// Under photosUsedUpMonth: the first of the next month.
  ///
  /// In ko, this message translates to:
  /// **'{day}에 다시 쓸 수 있어요'**
  String photosBackOn(DateTime day);

  /// Under photosUsedUpDay.
  ///
  /// In ko, this message translates to:
  /// **'내일 다시 쓸 수 있어요'**
  String get photosBackTomorrow;

  /// Row of the add sheet that makes cards from pages of a PDF.
  ///
  /// In ko, this message translates to:
  /// **'PDF 파일'**
  String get pdfFrom;

  /// Title of the screen that shows a PDF's pages to choose from.
  ///
  /// In ko, this message translates to:
  /// **'쪽 고르기'**
  String get pagesTitle;

  /// Under pagesTitle: the PDF's name and how many pages it has.
  ///
  /// In ko, this message translates to:
  /// **'{name}, {count}쪽'**
  String pagesOf(String name, int count);

  /// Under pagesOf: the most pages one import takes.
  ///
  /// In ko, this message translates to:
  /// **'한 번에 {count}쪽까지'**
  String pagesAtOnce(int count);

  /// pagesAtOnce on a plan that makes cards of one page at a time.
  ///
  /// In ko, this message translates to:
  /// **'1쪽을 고를 수 있어요'**
  String get pagesOne;

  /// After pagesAtOnce: the pages the plan still lets through.
  ///
  /// In ko, this message translates to:
  /// **'이번 달 {count}쪽 남았어요'**
  String pagesLeftMonth(int count);

  /// pagesLeftMonth on a plan counted by the day.
  ///
  /// In ko, this message translates to:
  /// **'오늘 {count}쪽 남았어요'**
  String pagesLeftDay(int count);

  /// Button that starts making cards of the chosen pages.
  ///
  /// In ko, this message translates to:
  /// **'{count}쪽으로 카드 만들기'**
  String makeCardsOfPages(int count);

  /// Over the button while the chosen pages are turned into pictures.
  ///
  /// In ko, this message translates to:
  /// **'준비하는 중 {done}/{total}'**
  String pagesPreparing(int done, int total);

  /// Snack bar: the numbers of the chosen pages that could not be drawn, such as 3 or 3, 5.
  ///
  /// In ko, this message translates to:
  /// **'{pages}쪽은 열 수 없어요. 다른 쪽을 골라 주세요'**
  String pagesNotDrawn(String pages);

  /// Names a page of a PDF by its own number, as photoNumber names a photo.
  ///
  /// In ko, this message translates to:
  /// **'{page}쪽'**
  String pageNumber(int page);

  /// photoView for a page of a PDF.
  ///
  /// In ko, this message translates to:
  /// **'{page}쪽 크게 보기'**
  String pageView(int page);

  /// sourcePhotos for the pages chosen of a PDF.
  ///
  /// In ko, this message translates to:
  /// **'원본 PDF'**
  String get sourcePdf;

  /// photoViewerTitle for one of several pages of a PDF.
  ///
  /// In ko, this message translates to:
  /// **'원본 PDF {page}쪽'**
  String pageViewerTitle(int page);

  /// extractingNote for a PDF.
  ///
  /// In ko, this message translates to:
  /// **'파일은 카드를 만드는 데만 쓰고 서버에 남기지 않아요'**
  String get pdfNote;

  /// readingTitle for a PDF.
  ///
  /// In ko, this message translates to:
  /// **'{total}쪽 중 {read}쪽 읽음'**
  String pagesReadingTitle(int read, int total);

  /// photoBeingRead for a page of a PDF.
  ///
  /// In ko, this message translates to:
  /// **'{page}쪽을 읽는 중'**
  String pageBeingRead(int page);

  /// readingFailed for one page of a PDF.
  ///
  /// In ko, this message translates to:
  /// **'{page}쪽을 읽지 못했어요'**
  String pageFailed(int page);

  /// readingFailed for several pages of a PDF.
  ///
  /// In ko, this message translates to:
  /// **'쪽 {count}개를 읽지 못했어요'**
  String pagesFailed(int count);

  /// importBarReading for a PDF.
  ///
  /// In ko, this message translates to:
  /// **'PDF 읽는 중 {read}/{total}'**
  String importBarReadingPdf(int read, int total);

  /// importBarPaused for a PDF.
  ///
  /// In ko, this message translates to:
  /// **'읽던 PDF {count}쪽 이어서 읽기'**
  String importBarPausedPdf(int count);

  /// resumeImportTitle for a PDF.
  ///
  /// In ko, this message translates to:
  /// **'읽던 PDF {count}쪽을 이어서 읽을까요?'**
  String resumePdfTitle(int count);

  /// resumeImportBody for a PDF.
  ///
  /// In ko, this message translates to:
  /// **'이미 읽은 쪽은 다시 보내지 않아요.'**
  String get resumePdfBody;

  /// importActions for a PDF.
  ///
  /// In ko, this message translates to:
  /// **'PDF 작업'**
  String get pdfActions;

  /// pickAnother for a PDF: goes back to its pages.
  ///
  /// In ko, this message translates to:
  /// **'다른 쪽 고르기'**
  String get pickAnotherPage;

  /// Picks another PDF, in place of one that cannot be opened or is open no more.
  ///
  /// In ko, this message translates to:
  /// **'다른 파일 고르기'**
  String get pickAnotherFile;

  /// nothingToLearnBody for a PDF.
  ///
  /// In ko, this message translates to:
  /// **'글씨가 잘 보이는 쪽으로 골라 주세요'**
  String get nothingToLearnPdf;

  /// discardImportBody for a PDF.
  ///
  /// In ko, this message translates to:
  /// **'찾은 카드 {count}장이 사라져요. 다시 읽으면 한도가 다시 쓰여요.'**
  String discardPdfBody(int count);

  /// photosLeftToday for a PDF.
  ///
  /// In ko, this message translates to:
  /// **'오늘 {count}쪽 더 만들 수 있어요. 처음 {count}쪽만 읽어요.'**
  String pagesLeftToday(int count);

  /// photosLeftThisMonth for a PDF.
  ///
  /// In ko, this message translates to:
  /// **'이번 달 {count}쪽 더 만들 수 있어요. 처음 {count}쪽만 읽어요.'**
  String pagesLeftThisMonth(int count);

  /// photoRefused for a page of a PDF.
  ///
  /// In ko, this message translates to:
  /// **'이 쪽은 보낼 수 없어요. 다른 쪽을 골라 주세요.'**
  String get pageRefused;

  /// photoNotKept for a page of a PDF.
  ///
  /// In ko, this message translates to:
  /// **'이 쪽을 기기에 보관하지 못했어요. 저장 공간을 확인하고 다시 골라 주세요.'**
  String get pageNotKept;

  /// extractionUnavailable for a PDF.
  ///
  /// In ko, this message translates to:
  /// **'지금은 PDF로 카드를 만들 수 없어요. 직접 입력이나 엑셀·CSV로 추가해 주세요.'**
  String get pdfUnavailable;

  /// serviceFailed for a PDF.
  ///
  /// In ko, this message translates to:
  /// **'지금은 PDF로 카드를 만들 수 없어요. 잠시 후 다시 시도해 주세요.'**
  String get pdfServiceFailed;

  /// refineMoreFrom for a PDF.
  ///
  /// In ko, this message translates to:
  /// **'카드를 더 만들 쪽'**
  String get refineMoreFromPage;

  /// unreadField for a page of a PDF.
  ///
  /// In ko, this message translates to:
  /// **'PDF에 적힌 내용'**
  String get unreadFieldPdf;

  /// Title of the sheet for a PDF over the plan's size.
  ///
  /// In ko, this message translates to:
  /// **'파일이 너무 커요'**
  String get pdfTooLarge;

  /// Under pdfTooLarge, on the free plan.
  ///
  /// In ko, this message translates to:
  /// **'{size}MB예요.\n무료는 {limit}MB까지 열 수 있어요'**
  String pdfTooLargeFree(int size, int limit);

  /// Under pdfTooLarge, on any other plan.
  ///
  /// In ko, this message translates to:
  /// **'{size}MB예요.\n{limit}MB까지 열 수 있어요'**
  String pdfTooLargePlan(int size, int limit);

  /// Title of the sheet for a PDF that asks for a password.
  ///
  /// In ko, this message translates to:
  /// **'비밀번호가 걸린 PDF예요'**
  String get pdfPassword;

  /// Under pdfPassword.
  ///
  /// In ko, this message translates to:
  /// **'비밀번호를 푼 파일로 골라 주세요'**
  String get pdfPasswordBody;

  /// Title of the sheet for a PDF that cannot be opened.
  ///
  /// In ko, this message translates to:
  /// **'파일을 열 수 없어요'**
  String get pdfUnreadable;

  /// Under pdfUnreadable.
  ///
  /// In ko, this message translates to:
  /// **'파일이 손상됐을 수 있어요'**
  String get pdfUnreadableBody;

  /// Button that reads a photo again and makes its cards anew.
  ///
  /// In ko, this message translates to:
  /// **'다시 읽기'**
  String get reread;

  /// Over reread, under a photo full screen.
  ///
  /// In ko, this message translates to:
  /// **'글씨를 잘못 읽었다면 사진을\n다시 읽어 카드를 새로 만들어요'**
  String get rereadBody;

  /// rereadBody for a page of a PDF.
  ///
  /// In ko, this message translates to:
  /// **'글씨를 잘못 읽었다면 이 쪽을\n다시 읽어 카드를 새로 만들어요'**
  String get rereadBodyPdf;

  /// Title over the cards while a photo is read again.
  ///
  /// In ko, this message translates to:
  /// **'사진을 다시 읽는 중이에요'**
  String get rereading;

  /// rereading for a page of a PDF.
  ///
  /// In ko, this message translates to:
  /// **'PDF를 다시 읽는 중이에요'**
  String get rereadingPdf;

  /// Title once a photo was read again, over undo: how many cards it has now.
  ///
  /// In ko, this message translates to:
  /// **'카드 {count}장을 새로 만들었어요'**
  String rereadDone(int count);

  /// Reading a photo again failed and can be tried again, beside retry.
  ///
  /// In ko, this message translates to:
  /// **'지금은 다시 읽지 못했어요'**
  String get rereadFailed;

  /// Reading a photo again found no card; its cards stay as they were.
  ///
  /// In ko, this message translates to:
  /// **'다시 읽었지만 카드를 찾지 못했어요'**
  String get rereadNothing;

  /// Reading a photo again was refused for good.
  ///
  /// In ko, this message translates to:
  /// **'이 사진은 이제 다시 읽을 수 없어요'**
  String get rereadRefused;

  /// rereadRefused for a page of a PDF.
  ///
  /// In ko, this message translates to:
  /// **'이 쪽은 이제 다시 읽을 수 없어요'**
  String get rereadRefusedPdf;

  /// The month's photos to read again are used up.
  ///
  /// In ko, this message translates to:
  /// **'이번 달 다시 읽기를 다 썼어요'**
  String get rereadUsedUpMonth;

  /// The day's photos to read again are used up.
  ///
  /// In ko, this message translates to:
  /// **'오늘 다시 읽기를 다 썼어요'**
  String get rereadUsedUpDay;

  /// Over the cards of the other photos: which photos gave none, by their places.
  ///
  /// In ko, this message translates to:
  /// **'사진 {numbers}에서 카드를 만들지 못했어요'**
  String noCardsFromPhotos(String numbers);

  /// noCardsFromPhotos where more than three.
  ///
  /// In ko, this message translates to:
  /// **'사진 {numbers} 외 {count}장에서 카드를 만들지 못했어요'**
  String noCardsFromPhotosMore(String numbers, int count);

  /// noCardsFromPhotos for pages of a PDF.
  ///
  /// In ko, this message translates to:
  /// **'{numbers}쪽에서 카드를 만들지 못했어요'**
  String noCardsFromPages(String numbers);

  /// noCardsFromPhotosMore for pages of a PDF.
  ///
  /// In ko, this message translates to:
  /// **'{numbers}쪽 외 {count}쪽에서 카드를 만들지 못했어요'**
  String noCardsFromPagesMore(String numbers, int count);

  /// In the place of reread once a photo was read again.
  ///
  /// In ko, this message translates to:
  /// **'이 사진은 이미 다시 읽었어요'**
  String get rereadAlready;

  /// rereadAlready for a page of a PDF.
  ///
  /// In ko, this message translates to:
  /// **'이 쪽은 이미 다시 읽었어요'**
  String get rereadAlreadyPdf;

  /// extractionUnavailable where the screen offers no other way to add cards.
  ///
  /// In ko, this message translates to:
  /// **'지금은 사진으로 카드를 만들 수 없어요.'**
  String get extractionUnavailableUnwritten;

  /// extractionUnavailableUnwritten for a PDF.
  ///
  /// In ko, this message translates to:
  /// **'지금은 PDF로 카드를 만들 수 없어요.'**
  String get pdfUnavailableUnwritten;

  /// The moment card's button that goes on with the session.
  ///
  /// In ko, this message translates to:
  /// **'이어서 학습하기'**
  String get studyKeepGoing;

  /// Under it: closes the session.
  ///
  /// In ko, this message translates to:
  /// **'오늘은 여기까지'**
  String get studyStopToday;

  /// The moment card's title as the day's goal is reached.
  ///
  /// In ko, this message translates to:
  /// **'오늘 목표 달성!'**
  String get goalReachedTitle;

  /// Under the title of a moment the session can go on from.
  ///
  /// In ko, this message translates to:
  /// **'원하면 이어서 학습할 수 있어요'**
  String get studyMayGoOn;

  /// The moment card once a backlog's reviews are done.
  ///
  /// In ko, this message translates to:
  /// **'밀린 카드 다 봤어요!'**
  String get backlogDoneTitle;

  /// The moment card once no card is left to take.
  ///
  /// In ko, this message translates to:
  /// **'카드를 모두 봤어요!'**
  String get allSeenTitle;

  /// The moment card once one note's session has no card left while another note has.
  ///
  /// In ko, this message translates to:
  /// **'이 노트의 카드를\n모두 봤어요!'**
  String get allSeenNoteTitle;

  /// Under it, when the next review is tomorrow.
  ///
  /// In ko, this message translates to:
  /// **'다음 복습은 내일이에요'**
  String get allSeenTomorrow;

  /// Under it, when the next review is a later day.
  ///
  /// In ko, this message translates to:
  /// **'다음 복습은 {day}이에요'**
  String allSeenLater(DateTime day);

  /// The study screen's count towards the day's goal, then out of every card.
  ///
  /// In ko, this message translates to:
  /// **'{finished} / {goal}장'**
  String studyOfGoal(int finished, int goal);

  /// What a screen reader says for the study screen's count once the goal is reached.
  ///
  /// In ko, this message translates to:
  /// **'전체 {cards}장 중 오늘 {finished}장'**
  String studyOfCardsSpoken(int cards, int finished);

  /// Over 홈's count before the goal is reached.
  ///
  /// In ko, this message translates to:
  /// **'오늘의 목표'**
  String get homeGoal;

  /// Over 홈's count once the goal is reached.
  ///
  /// In ko, this message translates to:
  /// **'오늘 공부한 카드'**
  String get homeStudied;

  /// Under 홈's goal before the day's first answer.
  ///
  /// In ko, this message translates to:
  /// **'약 {minutes}분'**
  String homeAbout(int minutes);

  /// Under 홈's goal once some of it is done.
  ///
  /// In ko, this message translates to:
  /// **'{count}장 공부했어요'**
  String homeFinished(int count);

  /// Under 홈's count of cards studied, once the goal is reached.
  ///
  /// In ko, this message translates to:
  /// **'목표 {count}장'**
  String homeGoalWas(int count);

  /// 홈's button to the study time on a day with no goal to name.
  ///
  /// In ko, this message translates to:
  /// **'하루 {time}'**
  String homeDailyTime(String time);

  /// 홈 on a day with no card to study.
  ///
  /// In ko, this message translates to:
  /// **'오늘은 복습할\n카드가 없어요'**
  String get homeNoReviews;

  /// Under it.
  ///
  /// In ko, this message translates to:
  /// **'쉬어도 연속은 이어져요'**
  String get homeRest;

  /// 홈's button that studies every note.
  ///
  /// In ko, this message translates to:
  /// **'공부하기'**
  String get homeStudy;

  /// 계정's row with the email.
  ///
  /// In ko, this message translates to:
  /// **'이메일'**
  String get accountEmail;

  /// 계정's row on where sync stands.
  ///
  /// In ko, this message translates to:
  /// **'동기화'**
  String get syncTitle;

  /// 설정's row, and the title of the page, with the version, terms and privacy policy.
  ///
  /// In ko, this message translates to:
  /// **'앱 정보'**
  String get aboutTitle;

  /// 앱 정보's row with the app's version.
  ///
  /// In ko, this message translates to:
  /// **'버전'**
  String get aboutVersion;

  /// 내 플랜's row with the plan's name.
  ///
  /// In ko, this message translates to:
  /// **'플랜'**
  String get planRowPlan;

  /// 내 플랜's row with the photos read, where the limit counts by the month.
  ///
  /// In ko, this message translates to:
  /// **'이번 달 사진'**
  String get planPhotosMonth;

  /// 내 플랜's row with the photos read, where the limit counts by the day.
  ///
  /// In ko, this message translates to:
  /// **'오늘 사진'**
  String get planPhotosDay;

  /// The photos read in the period and the plan's limit.
  ///
  /// In ko, this message translates to:
  /// **'{used}/{limit}장'**
  String planPhotosCount(int used, int limit);

  /// 내 플랜's row with when the store subscription renews next.
  ///
  /// In ko, this message translates to:
  /// **'다음 갱신'**
  String get planRenewal;

  /// 내 플랜's row with when a store subscription that will not renew ends.
  ///
  /// In ko, this message translates to:
  /// **'이용 기간'**
  String get planPeriod;

  /// A date on 내 플랜.
  ///
  /// In ko, this message translates to:
  /// **'{date}'**
  String planDate(DateTime date);

  /// The date a store subscription that will not renew ends.
  ///
  /// In ko, this message translates to:
  /// **'{date}까지'**
  String planUntil(DateTime date);

  /// 학습's row that opens the conversation kept from before.
  ///
  /// In ko, this message translates to:
  /// **'말랑이와 지난 대화'**
  String get settingsPastConversation;

  /// The row, the menu item and the sheet of exam mode.
  ///
  /// In ko, this message translates to:
  /// **'시험 모드'**
  String get examMode;

  /// Under 시험 모드 while it is off.
  ///
  /// In ko, this message translates to:
  /// **'날짜에 맞춰 할 양을 정해요'**
  String get examRowOff;

  /// The study days left until the exam.
  ///
  /// In ko, this message translates to:
  /// **'시험까지 {days}일'**
  String examDaysLeft(int days);

  /// The exam's date and how many notes it covers.
  ///
  /// In ko, this message translates to:
  /// **'{date}, 노트 {count}개'**
  String examRowOn(String date, int count);

  /// In place of the days left on the exam's day.
  ///
  /// In ko, this message translates to:
  /// **'오늘이 시험 날이에요'**
  String get examToday;

  /// Heading of the exam sheet's date.
  ///
  /// In ko, this message translates to:
  /// **'시험 날짜'**
  String get examDate;

  /// Beside the chosen date.
  ///
  /// In ko, this message translates to:
  /// **'{days}일 남음'**
  String examRemaining(int days);

  /// Heading of the exam sheet's notes.
  ///
  /// In ko, this message translates to:
  /// **'시험에 나오는 노트'**
  String get examNotes;

  /// What an exam asks of a day.
  ///
  /// In ko, this message translates to:
  /// **'하루 평균 약 {cards}장, 약 {minutes}분'**
  String examPerDay(int cards, int minutes);

  /// Under examPerDay.
  ///
  /// In ko, this message translates to:
  /// **'시험 날 기억나도록 나눴어요'**
  String get examSpread;

  /// First line when there is not time for every card.
  ///
  /// In ko, this message translates to:
  /// **'하루 {cards}장씩 하면'**
  String examShortPerDay(int cards);

  /// Second line when there is not time for every card.
  ///
  /// In ko, this message translates to:
  /// **'{total}장 중 약 {covers}장을 볼 수 있어요'**
  String examShortCovers(int total, int covers);

  /// Third line when there is not time for every card.
  ///
  /// In ko, this message translates to:
  /// **'모두 보려면 하루 평균 약 {cards}장'**
  String examShortForAll(int cards);

  /// The exam sheet's button while off.
  ///
  /// In ko, this message translates to:
  /// **'시험 모드 켜기'**
  String get examTurnOn;

  /// Under 저장 while exam mode is on.
  ///
  /// In ko, this message translates to:
  /// **'시험 모드 끄기'**
  String get examTurnOff;

  /// Title of the popup for an account without 플러스.
  ///
  /// In ko, this message translates to:
  /// **'시험에 맞춰 공부해 볼까요?'**
  String get examPlusTitle;

  /// Line of that popup.
  ///
  /// In ko, this message translates to:
  /// **'플러스를 구독하면 쓸 수 있어요'**
  String get examPlusLine;

  /// The exam calendar's button.
  ///
  /// In ko, this message translates to:
  /// **'이전 달'**
  String get examPreviousMonth;

  /// The exam calendar's button.
  ///
  /// In ko, this message translates to:
  /// **'다음 달'**
  String get examNextMonth;

  /// The sheet and the 설정 row of the picked daily study time.
  ///
  /// In ko, this message translates to:
  /// **'하루 학습 시간'**
  String get studyTimeTitle;

  /// A study time's hours.
  ///
  /// In ko, this message translates to:
  /// **'{hours}시간'**
  String studyTimeHours(int hours);

  /// A study time's minutes.
  ///
  /// In ko, this message translates to:
  /// **'{minutes}분'**
  String studyTimeMinutes(int minutes);

  /// The unit after the hours' number.
  ///
  /// In ko, this message translates to:
  /// **'시간'**
  String get studyTimeHourUnit;

  /// The unit after the minutes' number.
  ///
  /// In ko, this message translates to:
  /// **'분'**
  String get studyTimeMinuteUnit;

  /// The button that shortens the study time.
  ///
  /// In ko, this message translates to:
  /// **'줄이기'**
  String get studyTimeLess;

  /// The button that lengthens the study time.
  ///
  /// In ko, this message translates to:
  /// **'늘리기'**
  String get studyTimeMore;

  /// Read for the large time, which a press turns into fields.
  ///
  /// In ko, this message translates to:
  /// **'{time}, 직접 쓰기'**
  String studyTimeType(String time);

  /// The cards the picked time holds.
  ///
  /// In ko, this message translates to:
  /// **'약 {count}장'**
  String studyTimeCards(int count);

  /// In place of the count once the time holds every card.
  ///
  /// In ko, this message translates to:
  /// **'오늘 볼 카드 {count}장 모두'**
  String studyTimeAllCards(int count);

  /// Where the day already holds an answer.
  ///
  /// In ko, this message translates to:
  /// **'바꾼 시간은 내일부터예요'**
  String get studyTimeTomorrow;

  /// The row that turns exam mode off for a time.
  ///
  /// In ko, this message translates to:
  /// **'시간으로 맞추기'**
  String get studyTimeByTime;

  /// Under the days left while an exam sets the day.
  ///
  /// In ko, this message translates to:
  /// **'하루 평균 약 {count}장'**
  String studyTimeExamCards(int count);

  /// The same line where time is short for every card.
  ///
  /// In ko, this message translates to:
  /// **'하루 {count}장씩'**
  String studyTimeExamShortCards(int count);

  /// The same line on the exam's day.
  ///
  /// In ko, this message translates to:
  /// **'약 {count}장'**
  String studyTimeExamDayCards(int count);

  /// Asks before a time takes exam mode's place.
  ///
  /// In ko, this message translates to:
  /// **'시험 모드를 끌까요?'**
  String get studyTimeEndExamTitle;

  /// What turning exam mode off leaves.
  ///
  /// In ko, this message translates to:
  /// **'하루 {time}으로 바뀌어요'**
  String studyTimeEndExamLine(String time);

  /// Turns exam mode off.
  ///
  /// In ko, this message translates to:
  /// **'끄기'**
  String get studyTimeEndExam;

  /// 홈's line under today's count before the first answer, for a picked study time.
  ///
  /// In ko, this message translates to:
  /// **'약 {time}'**
  String homeAboutTime(String time);

  /// The same line on a day the reviews make longer than the picked time.
  ///
  /// In ko, this message translates to:
  /// **'복습할 카드가 많아요,​ 약 {time}'**
  String homeStretched(String time);

  /// The title of the sheet asking once for a longer daily time.
  ///
  /// In ko, this message translates to:
  /// **'하루 {time}으로 늘려 볼까요?'**
  String studyTimeAskUp(String time);

  /// The title of the sheet asking once for a shorter daily time.
  ///
  /// In ko, this message translates to:
  /// **'하루 {time}으로 줄여 볼까요?'**
  String studyTimeAskDown(String time);

  /// What the asked time holds.
  ///
  /// In ko, this message translates to:
  /// **'하루 약 {count}장이에요'**
  String studyTimeAskLine(int count);

  /// The button taking the asked time.
  ///
  /// In ko, this message translates to:
  /// **'{time}으로 바꾸기'**
  String studyTimeChange(String time);

  /// The button keeping the time as it is.
  ///
  /// In ko, this message translates to:
  /// **'{time} 그대로'**
  String studyTimeKeep(String time);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ko'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ko':
      return AppLocalizationsKo();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
