// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get appTitle => '알아몰라';

  @override
  String get newDeck => '새 노트';

  @override
  String get deckActions => '노트 설정';

  @override
  String get importActions => '사진 작업';

  @override
  String get renameDeck => '노트 이름 바꾸기';

  @override
  String get deckAppearance => '노트 꾸미기';

  @override
  String get changeCover => '표지 바꾸기';

  @override
  String get coversPaintAsLearned => '외운 만큼 색이 칠해져요';

  @override
  String get coverReplacesPhoto => '표지를 고르면 지금 사진은 지워져요';

  @override
  String get makeDeck => '만들기';

  @override
  String coverName(String cover) {
    String _temp0 = intl.Intl.selectLogic(cover, {
      'teapot': '주전자',
      'daruma': '다루마',
      'lantern': '홍등',
      'wordCards': '낱말카드',
      'fan': '부채',
      'eraser': '지우개',
      'inkstone': '벼루',
      'combPot': '토기',
      'camel': '낙타',
      'lighthouse': '등대',
      'coinPurse': '동전지갑',
      'peas': '완두',
      'candle': '양초',
      'yoyo': '요요',
      'abacus': '주판',
      'mortar': '약절구',
      'stamp': '도장',
      'oldMonitor': '옛 모니터',
      'janggu': '장구',
      'bundle': '보따리',
      'answerSheet': '답안지',
      'acorn': '도토리',
      'mushroom': '버섯',
      'radish': '순무',
      'shell': '조개',
      'mitten': '벙어리장갑',
      'snail': '달팽이',
      'other': '표지',
    });
    return '$_temp0';
  }

  @override
  String get deleteDeck => '노트 삭제';

  @override
  String deleteDeckTitle(String name) {
    return '\"$name\" 노트를 삭제할까요?';
  }

  @override
  String deleteDeckBody(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '카드 $countString장도 함께 삭제돼요.',
      zero: '이 노트에는 카드가 없어요.',
    );
    return '$_temp0';
  }

  @override
  String get deckName => '노트 이름';

  @override
  String get deckNameRequired => '이름을 입력해 주세요';

  @override
  String get noCards => '아직 카드가 없어요';

  @override
  String get newCard => '카드 추가';

  @override
  String get newCardTitle => '새 카드';

  @override
  String get editCard => '카드 편집';

  @override
  String get deleteCard => '카드 삭제';

  @override
  String get cardFront => '앞면';

  @override
  String get cardBack => '뒷면';

  @override
  String get cardSideRequired => '내용을 적어 주세요';

  @override
  String get blank => '빈칸';

  @override
  String get wholeCard => '카드';

  @override
  String get clozeBlankEmpty => '빈칸에 내용을 넣어 주세요';

  @override
  String get clozeBlankRequired => '빈칸을 하나 이상 넣어 주세요';

  @override
  String get addBlock => '칸 추가';

  @override
  String get blockText => '글';

  @override
  String get blockTextDescription => '앞면과 뒷면에 글을 적어요';

  @override
  String get blockSenses => '단어';

  @override
  String get blockSensesDescription => '단어와 뜻을 함께 적어요';

  @override
  String get blockTable => '표';

  @override
  String get blockTableDescription => '가릴 부분을 골라요';

  @override
  String get blockCloze => '빈칸 문장';

  @override
  String get blockClozeDescription => '문장 속 단어를 가려요';

  @override
  String get blockImage => '사진';

  @override
  String get blockImageDescription => '사진 위에 가릴 곳을 그려요';

  @override
  String get imageFromAlbum => '앨범에서 고르기';

  @override
  String get imageFromCamera => '사진 찍기';

  @override
  String get imagePickAnother => '다른 사진 고르기';

  @override
  String get imageRetake => '다시 찍기';

  @override
  String get imageRemove => '사진 삭제';

  @override
  String get imageUnreadable => '사진을 불러오지 못했어요. 다시 시도해 주세요.';

  @override
  String get imageRequired => '사진을 골라 주세요';

  @override
  String get imageHint => '사진 위를 끌어서 빈칸을 그리거나 \'빈칸 추가\'를 눌러요';

  @override
  String imageBox(int number) {
    return '빈칸 $number';
  }

  @override
  String get imageAddBox => '빈칸 추가';

  @override
  String get imageBoxAnswer => '정답 (선택)';

  @override
  String get imageBoxLeft => '왼쪽으로 옮기기';

  @override
  String get imageBoxRight => '오른쪽으로 옮기기';

  @override
  String get imageBoxUp => '위로 옮기기';

  @override
  String get imageBoxDown => '아래로 옮기기';

  @override
  String get imageBoxWider => '가로 늘리기';

  @override
  String get imageBoxNarrower => '가로 줄이기';

  @override
  String get imageBoxTaller => '세로 늘리기';

  @override
  String get imageBoxShorter => '세로 줄이기';

  @override
  String get imageBoxDelete => '빈칸 삭제';

  @override
  String get blockAudio => '소리';

  @override
  String get blockAudioDescription => '녹음하거나 파일을 넣어요';

  @override
  String get playAudio => '소리 듣기';

  @override
  String get audioRecord => '녹음하기';

  @override
  String get audioPick => '파일에서 고르기';

  @override
  String get audioRecordAgain => '다시 녹음';

  @override
  String get audioPickAnother => '다른 파일 고르기';

  @override
  String get audioRemove => '소리 삭제';

  @override
  String get audioStopRecording => '녹음 끝내기';

  @override
  String audioRecording(String elapsed, String limit) {
    return '녹음 중 $elapsed / $limit';
  }

  @override
  String get audioUnreadable => '소리를 불러오지 못했어요. 다시 시도해 주세요.';

  @override
  String audioTooLarge(int seconds) {
    return '$seconds초, 5MB까지인 파일을 골라 주세요';
  }

  @override
  String get microphoneDenied => '마이크를 쓸 수 없어요. 설정에서 마이크 접근을 허용해 주세요.';

  @override
  String get audioRequired => '소리를 넣어 주세요';

  @override
  String get audioUnplayable => '소리를 재생하지 못했어요';

  @override
  String get autoplayAudio => '앞면 소리 자동 재생';

  @override
  String blockMenu(int number) {
    return '$number번째 칸 메뉴';
  }

  @override
  String get cardNothingBefore => '앞면에 보일 내용을 하나 이상 넣어 주세요';

  @override
  String get cardNothingAdded => '뒷면이나 빈칸을 하나 이상 넣어 주세요';

  @override
  String get wordTerm => '단어';

  @override
  String get wordAskFirst => '앞면에 보일 것';

  @override
  String get deleteBlock => '삭제';

  @override
  String get tableToolbar => '표 도구';

  @override
  String get tableBlankToggle => '빈칸';

  @override
  String get undo => '되돌리기';

  @override
  String get deletedBlock => '칸을 삭제했어요';

  @override
  String get deletedSense => '뜻을 삭제했어요';

  @override
  String get deletedBox => '빈칸을 삭제했어요';

  @override
  String get deletedImage => '사진을 삭제했어요';

  @override
  String get deletedAudio => '소리를 삭제했어요';

  @override
  String deletedRow(int row) {
    return '$row행을 삭제했어요';
  }

  @override
  String deletedColumn(int column) {
    return '$column열을 삭제했어요';
  }

  @override
  String get tableRemove => '삭제';

  @override
  String tableHeaderCell(int column) {
    return '$column열 머리글';
  }

  @override
  String tableCell(int row, int column) {
    return '$row행 $column열';
  }

  @override
  String get addRow => '행 추가';

  @override
  String get addColumn => '열 추가';

  @override
  String deleteRow(int row) {
    return '$row행 삭제';
  }

  @override
  String deleteColumn(int column) {
    return '$column열 삭제';
  }

  @override
  String get tableBlankRequired => '빈칸으로 할 칸을 하나 이상 골라 주세요';

  @override
  String get tableBlankEmpty => '빈칸으로 고른 칸에 내용을 적어 주세요';

  @override
  String get cardNeedsUpdate =>
      '새 버전의 앱에서 만든 카드라 이 버전에서는 편집할 수 없어요. 앱을 업데이트해 주세요.';

  @override
  String cardDeck(String deck) {
    return '$deck 노트';
  }

  @override
  String get previewCard => '미리보기';

  @override
  String get previewTapToFront => '다시 탭하면 앞면으로 돌아가요';

  @override
  String get previewTapToReveal => '카드를 탭하면 답이 보여요';

  @override
  String get previewTapToHide => '다시 탭하면 빈칸으로 돌아가요';

  @override
  String get senseLabelHint => '라벨';

  @override
  String senseLabelField(int number) {
    return '뜻 $number 라벨';
  }

  @override
  String get labelPresetsTitle => '라벨';

  @override
  String get labelPresetsBody => '카드를 만들 때 키보드 위에 이 순서로 나와요.';

  @override
  String get manageLabelPresets => '관리';

  @override
  String get addLabelPreset => '라벨 추가';

  @override
  String get moveUp => '위로';

  @override
  String get moveDown => '아래로';

  @override
  String editLabelPreset(String label, String name) {
    return '$label $name 편집';
  }

  @override
  String labelPresetMenu(String label) {
    return '$label 메뉴';
  }

  @override
  String get labelPresetLabel => '라벨';

  @override
  String get labelPresetName => '이름 (선택)';

  @override
  String get labelPresetDone => '완료';

  @override
  String get labelPresetRequired => '라벨을 적어 주세요';

  @override
  String senseHeading(int number) {
    return '뜻 $number';
  }

  @override
  String get senseMeaning => '뜻';

  @override
  String senseMenu(int number) {
    return '$number번째 뜻 메뉴';
  }

  @override
  String get senseExamples => '예문';

  @override
  String get senseExamplesHint => '한 줄에 하나씩, 없으면 비워 두세요';

  @override
  String get senseMeaningRequired => '뜻을 적어 주세요';

  @override
  String get addSense => '뜻 추가';

  @override
  String get duplicateTitle => '이 노트에 이미 있는 카드예요';

  @override
  String get duplicateBody => '대소문자와 띄어쓰기는 구분하지 않아요.';

  @override
  String get openExistingCard => '기존 카드 열기';

  @override
  String get addAnyway => '그래도 추가';

  @override
  String get saveAnyway => '그래도 저장';

  @override
  String unsupportedContent(String type) {
    return '[이 버전에서 표시할 수 없는 내용: $type]';
  }

  @override
  String get storageFailure => '기기 저장소를 읽거나 쓰지 못했어요. 다시 시도해 주세요.';

  @override
  String get unreadableCard => '이 노트에 읽을 수 없는 카드가 있어요.';

  @override
  String get cancel => '취소';

  @override
  String get save => '저장';

  @override
  String get create => '만들기';

  @override
  String get rename => '이름 바꾸기';

  @override
  String get delete => '삭제';

  @override
  String get know => '안다';

  @override
  String get dontKnow => '모른다';

  @override
  String get close => '닫기';

  @override
  String currentCardSemantics(String front) {
    return '앞면: $front';
  }

  @override
  String previousCardSemantics(
    String front,
    String back,
    String answer,
    String changed,
  ) {
    String _temp0 = intl.Intl.selectLogic(changed, {
      'yes': '. 수정됨',
      'other': '',
    });
    return '앞면: $front. 뒷면: $back. 응답: $answer$_temp0';
  }

  @override
  String get showWholeCard => '카드 전체 보기';

  @override
  String get changeToKnow => '안다로 바꾸기';

  @override
  String get changeToDontKnow => '모른다로 바꾸기';

  @override
  String get changingToKnow => '안다로 바꿔요';

  @override
  String get changingToDontKnow => '모른다로 바꿔요';

  @override
  String get previousPlaceholder => '응답한 카드가 여기에 쌓여요';

  @override
  String get earlierCard => '지난번 마지막 카드';

  @override
  String get studyCoachKnow => '알면 오른쪽으로 밀어요';

  @override
  String get studyCoachDontKnow => '모르면 왼쪽으로 밀어요';

  @override
  String get studyCoachRedecide => '응답한 카드는 위로 올라와요. 밀어서 응답을 바꿀 수 있어요';

  @override
  String get studyCoachReplay => '안내 다시 보기';

  @override
  String get studyCoachSampleFront => 'deadline';

  @override
  String get studyCoachSampleBack => '마감 기한';

  @override
  String get answerNotSaved => '응답을 기기에 저장하지 못했어요. 이 카드의 일정은 그대로예요.';

  @override
  String get studyDone => '완료';

  @override
  String get schedulingFailure => '이 카드의 다음 복습 일정을 계산하지 못했어요. 일정은 그대로예요.';

  @override
  String get accountTitle => '설정';

  @override
  String get welcomeBody => '밀어서 응답하고,\n잊을 때쯤 다시 만나는 암기 카드';

  @override
  String get signInWithGoogle => 'Google로 계속하기';

  @override
  String get signInWithEmail => '이메일로 계속하기';

  @override
  String get emailSignInBody => '이메일 주소로 6자리 코드를 보내 드려요. 처음이라면 계정이 만들어져요.';

  @override
  String get emailAddress => '이메일';

  @override
  String get emailAddressHint => 'name@example.com';

  @override
  String get emailAddressInvalid => '이메일 주소를 확인해 주세요.';

  @override
  String get sendEmailCode => '코드 받기';

  @override
  String get sendingEmailCode => '코드를 보내는 중';

  @override
  String emailCodeBody(String email) {
    return '$email로 보낸 6자리 코드를 입력해 주세요.';
  }

  @override
  String get emailCode => '6자리 코드';

  @override
  String get verifyEmailCode => '로그인';

  @override
  String get resendEmailCode => '코드 다시 받기';

  @override
  String resendEmailCodeIn(int seconds) {
    return '$seconds초 뒤에 코드를 다시 받을 수 있어요';
  }

  @override
  String get changeEmailAddress => '이메일 주소 바꾸기';

  @override
  String accountRateLimited(int seconds) {
    return '요청이 너무 많아요. $seconds초 뒤에 다시 시도해 주세요.';
  }

  @override
  String get accountRateLimitedLater => '요청이 너무 많아요. 잠시 뒤에 다시 시도해 주세요.';

  @override
  String get accountCodeRefused => '코드가 맞지 않거나 만료됐어요. 다시 확인하거나 새 코드를 받아 주세요.';

  @override
  String get accountAddressRefused => '이 주소로는 코드를 보낼 수 없어요. 이메일 주소를 확인해 주세요.';

  @override
  String get signingIn => '로그인 중';

  @override
  String get signedIn => '로그인했어요';

  @override
  String get signOut => '로그아웃';

  @override
  String get signingOut => '로그아웃 중';

  @override
  String get accountOffline => '서버에 연결하지 못했어요. 인터넷 연결을 확인해 주세요.';

  @override
  String get accountMisconfigured => '이 앱의 로그인 설정에 문제가 있어 로그인할 수 없어요.';

  @override
  String get accountRejected => '로그인이 거부됐어요. 다시 시도해 주세요.';

  @override
  String get accountSection => '계정';

  @override
  String get displaySection => '화면';

  @override
  String get themeTitle => '테마';

  @override
  String get themeSystem => '시스템';

  @override
  String get themeLight => '라이트';

  @override
  String get themeDark => '다크';

  @override
  String cardCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '카드 $countString장';
  }

  @override
  String todayCount(String count) {
    return '볼 카드 $count';
  }

  @override
  String get searchCards => '카드 검색';

  @override
  String noCardMatches(String search) {
    return '‘$search’ 카드가 없어요';
  }

  @override
  String get saveAndNext => '저장하고 다음 카드';

  @override
  String get deleteCardTitle => '이 카드를 삭제할까요?';

  @override
  String get deleteCardBody => '이 카드의 학습 기록도 함께 삭제돼요.';

  @override
  String get unsyncedChangesTitle => '동기화하지 않고 로그아웃할까요?';

  @override
  String get unsyncedChangesBody =>
      '동기화되지 않은 변경은 이 기기에서 삭제되고, 다른 기기에서도 볼 수 없어요.';

  @override
  String get signOutAnyway => '그래도 로그아웃';

  @override
  String get dataNotCleared => '이 기기의 데이터를 삭제하지 못했어요. 다른 계정으로 로그인하면 삭제돼요.';

  @override
  String get deleteAccount => '계정 삭제';

  @override
  String get deleteAccountTitle => '계정을 삭제할까요?';

  @override
  String get deleteAccountStoreNote =>
      '스토어 구독은 계정을 삭제해도 해지되지 않고, 스토어에서 해지하기 전까지 계속 결제돼요.';

  @override
  String get deleteAccountBody =>
      '서버와 이 기기의 노트, 카드, 학습 기록이 모두 삭제되고, 다른 사람이 가져간 노트는 남아요. 로그인에 쓴 이메일이나 Google·Apple 계정에는 영향이 없어요.';

  @override
  String get deletingAccount => '계정 삭제 중';

  @override
  String get deleteAccountRejected => '계정을 삭제하지 못했어요. 다시 시도해 주세요.';

  @override
  String get syncSyncing => '동기화 중';

  @override
  String get syncSynced => '동기화됨';

  @override
  String get syncOffline => '오프라인 · 연결되면 동기화해요';

  @override
  String get syncFailed => '동기화하지 못했어요';

  @override
  String get syncIncomplete => '일부 변경을 동기화하지 못했어요';

  @override
  String get syncRetry => '다시 시도';

  @override
  String get photoTargetTitle => '추가할 노트';

  @override
  String get photoCamera => '사진 찍기';

  @override
  String get photoAlbum => '앨범에서 고르기';

  @override
  String get photoAccessDenied => '카메라나 앨범 사용이 허용되지 않았어요. 설정에서 허용해 주세요.';

  @override
  String get cameraUnavailable => '카메라를 열 수 없어요. 앨범에서 사진을 골라 주세요.';

  @override
  String get openSettings => '설정 열기';

  @override
  String get settingsNotOpened => '설정을 열지 못했어요. 설정 앱에서 직접 허용해 주세요.';

  @override
  String get photoThumbnail => '찍은 사진';

  @override
  String get extractingTitle => '카드를 만들고 있어요';

  @override
  String get extractingNote => '사진은 카드를 만드는 데만 쓰고 서버에 남기지 않아요';

  @override
  String makingShowCards(int count) {
    return '카드 $count장 먼저 보기';
  }

  @override
  String photoCardsShared(int count, int shared) {
    return '카드 $count장, 겹친 $shared장은 합쳤어요';
  }

  @override
  String readingTitle(int read, int total) {
    return '사진 $total장 중 $read장 읽음';
  }

  @override
  String readingFailed(int count) {
    return '사진 $count장을 읽지 못했어요';
  }

  @override
  String photosLeftToday(int count) {
    return '오늘 $count장 더 만들 수 있어요. 처음 $count장만 읽어요.';
  }

  @override
  String photosLeftThisMonth(int count) {
    return '이번 달 $count장 더 만들 수 있어요. 처음 $count장만 읽어요.';
  }

  @override
  String photoNumber(int number) {
    return '사진 $number';
  }

  @override
  String get photoWaiting => '기다리는 중';

  @override
  String get photoReading => '읽는 중';

  @override
  String get photoDrop => '빼기';

  @override
  String get addPhotos => '사진 더 추가';

  @override
  String get discardImportTitle => '찾은 카드를 버릴까요?';

  @override
  String discardImportBody(int count, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': '오늘 ',
      'month': '이번 달 ',
      'other': '',
    });
    return '찾은 카드 $count장이 사라져요. 다시 읽으면 $_temp0사진 한도가 다시 쓰여요.';
  }

  @override
  String get discardImport => '버리기';

  @override
  String get navigateBack => '뒤로';

  @override
  String get photoImportBusy => '읽고 있는 사진이 있어요. 끝난 뒤에 새로 가져올 수 있어요.';

  @override
  String importBarReading(int read, int total) {
    return '사진 읽는 중 $read/$total';
  }

  @override
  String importBarReady(int count) {
    return '카드 $count장 확인하기';
  }

  @override
  String importBarPaused(int count) {
    return '읽던 사진 $count장 이어서 읽기';
  }

  @override
  String resumeImportTitle(int count) {
    return '읽던 사진 $count장을 이어서 읽을까요?';
  }

  @override
  String get resumeImportBody => '이미 읽은 사진은 다시 보내지 않아요.';

  @override
  String get resumeImport => '이어서 읽기';

  @override
  String photoView(int number) {
    return '사진 $number 크게 보기';
  }

  @override
  String photoViewerTitle(int current, int total) {
    return '원본 사진 $current/$total';
  }

  @override
  String get duplicateSkip => '건너뛰기';

  @override
  String get duplicateMergeBack => '뒷면 합치기';

  @override
  String get duplicateAddNew => '새 카드로 추가';

  @override
  String get pickAnother => '다른 사진 고르기';

  @override
  String get retry => '다시 시도';

  @override
  String get extractionOffline => '인터넷에 연결되지 않았어요. 연결을 확인하고 다시 시도해 주세요.';

  @override
  String get photoRefused => '이 사진은 보낼 수 없어요. 다시 찍거나 다른 사진을 골라 주세요.';

  @override
  String get noCardsFound => '카드를 찾지 못했어요. 더 밝고 반듯하게 찍어 보세요.';

  @override
  String get accountSuspended => '이 계정은 이용이 정지됐어요. 문의는 sauce@garam.sh로 보내 주세요.';

  @override
  String dailyLimitReachedOf(int limit) {
    return '오늘 $limit장을 다 썼어요.\n내일 다시 쓸 수 있어요.';
  }

  @override
  String monthlyLimitReachedOf(int limit) {
    return '이번 달 $limit장을 다 썼어요.\n다음 달 1일에 다시 쓸 수 있어요.';
  }

  @override
  String get modelFailed => '카드를 읽지 못했어요. 잠시 후 다시 시도해 주세요.';

  @override
  String get signInRequired => '로그인이 필요해요. 설정에서 다시 로그인해 주세요.';

  @override
  String get extractionUnavailable =>
      '지금은 사진으로 카드를 만들 수 없어요. 직접 입력이나 엑셀·CSV로 추가해 주세요.';

  @override
  String get serviceFailed => '지금은 사진으로 카드를 만들 수 없어요. 잠시 후 다시 시도해 주세요.';

  @override
  String get photoUnreadable => '이 사진을 읽을 수 없어요. 다른 사진을 골라 주세요.';

  @override
  String get photoNotKept => '이 사진을 기기에 보관하지 못했어요. 저장 공간을 확인하고 다시 골라 주세요.';

  @override
  String get deckDeleted => '이 노트는 삭제됐어요. 다른 노트를 골라 주세요.';

  @override
  String get browse => '공개 노트';

  @override
  String get publish => '노트 공개';

  @override
  String get unpublish => '비공개로 전환';

  @override
  String get publishNeedsNetwork => '인터넷에 연결되면 바꿀 수 있어요';

  @override
  String get publicChip => '공개';

  @override
  String get searchPublicDecks => '노트 이름이나 설명으로 검색';

  @override
  String get sortNewest => '최신순';

  @override
  String get sortMostUsed => '많이 쓰는 순';

  @override
  String get sortTitle => '정렬';

  @override
  String get deckSubject => '과목';

  @override
  String deckSubjectName(String subject) {
    String _temp0 = intl.Intl.selectLogic(subject, {
      'english': '영어',
      'otherLanguage': '다른 언어',
      'science': '과학',
      'historySociety': '역사와 사회',
      'korean': '국어',
      'other': '그 밖',
    });
    return '$_temp0';
  }

  @override
  String get everySubject => '모든 과목';

  @override
  String get noDeckOfSubject => '이 과목의 노트가 아직 없어요';

  @override
  String get showEverySubject => '모든 과목 보기';

  @override
  String get deckSubjectMissing => '과목을 골라 주세요';

  @override
  String get changeDeckSubject => '과목 바꾸기';

  @override
  String get deckSubjectChanged => '과목을 바꿨어요';

  @override
  String publicDeckOwner(String name) {
    return '$name 님';
  }

  @override
  String officialDecks(int count) {
    return '알아몰라가 만든 노트 $count개';
  }

  @override
  String publicDeckUserCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString명';
  }

  @override
  String get publicDeckInUse => '사용 중';

  @override
  String publicDeckUsers(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString명 사용 중';
  }

  @override
  String get noPublicDecks => '아직 공개된 노트가 없어요';

  @override
  String get noPublicDecksLine => '내 노트를 공개해 처음으로 나눠 보세요';

  @override
  String get browseFailed => '공개 노트를 불러오지 못했어요';

  @override
  String get browseOffline => '인터넷에 연결되지 않았어요';

  @override
  String get browseOfflineLine => '연결되면 공개 노트를 볼 수 있어요';

  @override
  String get loading => '불러오는 중';

  @override
  String get sharingOffline => '인터넷에 연결되지 않았어요. 연결을 확인하고 다시 시도해 주세요.';

  @override
  String get sharingRejected => '요청이 거절됐어요. 설정에서 다시 로그인한 뒤 시도해 주세요.';

  @override
  String get sharingFailed => '지금은 처리할 수 없어요. 잠시 후 다시 시도해 주세요.';

  @override
  String get deckNoLongerPublic => '이 노트는 더 이상 공개되어 있지 않아요.';

  @override
  String get copyToMyDecks => '내 노트로 가져오기';

  @override
  String previewFirstCards(int shown, int total) {
    return '카드 $total장 중 처음 $shown장';
  }

  @override
  String get reportDeck => '노트 신고';

  @override
  String get reportCardMenu => '만든 카드 신고하기';

  @override
  String get reportCardPick => '신고할 카드';

  @override
  String get reportCardNext => '다음';

  @override
  String get reportCardReason => '신고 이유';

  @override
  String get reportCardSent => '고른 카드의 내용도 함께 보내요';

  @override
  String get reportConfirm => '신고';

  @override
  String get blockUser => '이 사용자 차단';

  @override
  String get reportTitle => '신고 이유';

  @override
  String get reportInappropriate => '부적절한 내용';

  @override
  String get reportSpam => '스팸';

  @override
  String get reportCopyright => '저작권 침해';

  @override
  String get reportWrong => '틀린 내용';

  @override
  String get reportOther => '기타';

  @override
  String get reportSexual => '성적인 내용, 아동 안전';

  @override
  String get reported => '신고했어요. 검토할게요.';

  @override
  String get alreadyReported => '이미 신고한 노트예요.';

  @override
  String aiHiddenWhy(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'spam': '신고가 들어와 AI가 이 노트를 스팸으로 보고 숨겼어요',
      'ad': '신고가 들어와 AI가 이 노트를 광고로 보고 숨겼어요',
      'other': '신고가 들어와 AI가 이 노트를 숨겼어요',
    });
    return '$_temp0';
  }

  @override
  String get aiHiddenAppeal => '사람에게 다시 확인 요청';

  @override
  String get aiHiddenPending => '사람이 확인하고 있어요';

  @override
  String get aiHiddenUpheld => '사람이 확인했고 노트는 계속 숨겨져요';

  @override
  String blockTitle(String name) {
    return '$name 님을 차단할까요?';
  }

  @override
  String get blockBody => '이 사용자의 노트가 공개 노트에 더 이상 나오지 않아요.';

  @override
  String get block => '차단';

  @override
  String blocked(String name) {
    return '$name 님을 차단했어요.';
  }

  @override
  String get copyAsNewDeck => '새 노트로';

  @override
  String get copyIntoExistingDeck => '기존 노트에 추가';

  @override
  String copyNewDeckHint(String name) {
    return '\"$name\" 노트를 새로 만들어 모든 카드를 가져와요.';
  }

  @override
  String get copyTargetDeck => '노트';

  @override
  String get copyDuplicates => '이미 있는 카드는';

  @override
  String get copyConfirm => '가져오기';

  @override
  String copiedCards(String deck, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '\"$deck\"에 카드 $countString장을 가져왔어요',
      zero: '\"$deck\"에 새로 가져온 카드가 없어요',
    );
    return '$_temp0';
  }

  @override
  String publishTitle(String name) {
    return '\"$name\" 공개';
  }

  @override
  String get displayName => '공개 이름';

  @override
  String get displayNameHelp => '공개한 노트에 이 이름이 표시돼요. 이메일은 표시되지 않아요.';

  @override
  String get displayNameLength => '2~20자로 입력해 주세요';

  @override
  String get displayNameReserved => '이 이름은 쓸 수 없어요. 다른 이름을 적어 주세요.';

  @override
  String get deckDescription => '설명 (선택)';

  @override
  String deckDescriptionTooLong(int max) {
    return '$max자 이내로 입력해 주세요';
  }

  @override
  String get publishAgreement => '부적절하거나 저작권을 침해하는 내용은 공개하지 않을게요';

  @override
  String get publishConfirm => '공개';

  @override
  String get published => '노트를 공개했어요';

  @override
  String get unpublished => '노트를 비공개로 전환했어요';

  @override
  String get publicationChecking => '확인 중';

  @override
  String get publicationHeld => '검토 중';

  @override
  String get publicationRefused => '공개 못 함';

  @override
  String get publicationCheckingWhy => '노트를 확인하고 있어요';

  @override
  String get publicationHeldWhy => '관리자가 검토한 뒤에 공개돼요';

  @override
  String get publicationRefusedWhy => '공개할 수 없는 내용이 있어 고친 뒤에 다시 공개할 수 있어요';

  @override
  String findingPlace(String place) {
    String _temp0 = intl.Intl.selectLogic(place, {
      'name': '노트 이름',
      'description': '설명',
      'front': '앞면',
      'back': '뒷면',
      'other': '노트',
    });
    return '$_temp0';
  }

  @override
  String findingCategory(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'resident_number': '주민등록번호처럼 보여요',
      'account': '계좌번호처럼 보여요',
      'phone': '전화번호처럼 보여요',
      'link': '링크나 주소가 있어요',
      'kakao_id': '메신저 아이디가 있어요',
      'contact': '연락을 유도하는 말이 있어요',
      'repeat': '같은 홍보 문구가 반복돼요',
      'term': '공개할 수 없는 말이 있어요',
      'other': '공개할 수 없는 내용이에요',
    });
    return '$_temp0';
  }

  @override
  String findingLine(String category, String place) {
    return '$place: $category';
  }

  @override
  String findingLinePassage(String category, String passage, String place) {
    return '$place: \"$passage\", $category';
  }

  @override
  String get noCardsTitle => '첫 카드를 만들어 볼까요?';

  @override
  String get addCardsInDecks => '노트에서 카드 추가';

  @override
  String get emptyHomeTitle => '첫 노트를 만들어 볼까요?';

  @override
  String get createManually => '직접 입력';

  @override
  String get browsePublicDecks => '공개 노트 둘러보기';

  @override
  String get newDeckTitle => '새 노트 만들기';

  @override
  String consentNotice(String terms, String privacy) {
    return '계속하면 $terms과 $privacy에 동의하는 것으로 봐요.';
  }

  @override
  String get termsOfService => '이용약관';

  @override
  String get privacyPolicy => '개인정보 처리방침';

  @override
  String get linkNotOpened => '링크를 열지 못했어요. 다시 시도해 주세요.';

  @override
  String get tabRecord => '분석';

  @override
  String get tabsLabel => '탭';

  @override
  String get searchDecks => '노트 검색';

  @override
  String noDeckMatches(String search) {
    return '‘$search’ 노트가 없어요';
  }

  @override
  String get searchOtherWords => '다른 낱말로 찾아 보세요';

  @override
  String get clearSearch => '검색 지우기';

  @override
  String deckMastered(int cards, String count) {
    final intl.NumberFormat cardsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String cardsString = cardsNumberFormat.format(cards);

    return '$cardsString장 중 $count 익힘';
  }

  @override
  String deckLearning(int cards, String count) {
    final intl.NumberFormat cardsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String cardsString = cardsNumberFormat.format(cards);

    return '$cardsString장 중 $count 외우는 중';
  }

  @override
  String deckProgressCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString장';
  }

  @override
  String deckRowCards(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString장';
  }

  @override
  String progressSemantics(int mastered, int learning, int fresh) {
    return '익힘 $mastered장, 학습 중 $learning장, 새 카드 $fresh장';
  }

  @override
  String get searchCardsAction => '카드 검색';

  @override
  String get closeSearch => '검색 닫기';

  @override
  String cardBackShown(String front, String back) {
    return '$front, 뒷면 $back';
  }

  @override
  String moreRows(int count) {
    return '외 $count행';
  }

  @override
  String streakDays(int days) {
    return '$days일 연속';
  }

  @override
  String get dayToday => '오늘';

  @override
  String studyDay(String date, int count) {
    return '$date $count장';
  }

  @override
  String get photoBeingRead => '사진을 읽는 중';

  @override
  String get photoFailed => '읽지 못함';

  @override
  String get sourcePhotos => '원본 사진';

  @override
  String get makingFailedTitle => '카드를 만들지 못했어요';

  @override
  String get photoUnread => '이 사진을 읽지 못했어요';

  @override
  String get makingFailedBody => '잠시 뒤에 다시 해 주세요';

  @override
  String get nothingToLearnTitle => '배울 내용을 찾지 못했어요';

  @override
  String get nothingToLearnBody => '글씨가 잘 보이는 사진으로 골라 주세요';

  @override
  String get photoTakeFailedTitle => '사진을 가져오지 못했어요';

  @override
  String get photoNotCounted => '횟수는 쓰지 않았어요';

  @override
  String get photoCut => '카드가 많아 일부만 만들었어요';

  @override
  String unreadPlaces(int count) {
    return '못 읽은 글씨가 $count곳 있어요';
  }

  @override
  String get unreadNothing => '글씨가 또렷하게 보이게 다시 찍거나​ 카드를 직접 적어 보세요';

  @override
  String get unreadNothingPdf => '글씨가 또렷하게 보이는 쪽을 고르거나​ 카드를 직접 적어 보세요';

  @override
  String get unreadRetake => '글씨가 또렷하게 보이게 다시 찍어 보세요';

  @override
  String get unreadRetakePdf => '글씨가 또렷하게 보이는 쪽을 골라 보세요';

  @override
  String unreadOnPhotos(String numbers) {
    return '사진 $numbers에 못 읽은 글씨가 있어요';
  }

  @override
  String unreadOnPhotosMore(String numbers, int count) {
    return '사진 $numbers 외 $count장에 못 읽은 글씨가 있어요';
  }

  @override
  String unreadOnPages(String numbers) {
    return '$numbers쪽에 못 읽은 글씨가 있어요';
  }

  @override
  String unreadOnPagesMore(String numbers, int count) {
    return '$numbers쪽 외 $count쪽에 못 읽은 글씨가 있어요';
  }

  @override
  String get unreadWrite => '직접 적기';

  @override
  String get unreadTitle => '못 읽은 글씨';

  @override
  String get unreadBody => '적은 내용으로 카드를 더 만들어요';

  @override
  String get unreadField => '사진에 적힌 내용';

  @override
  String get unreadMake => '카드 만들기';

  @override
  String get refineShorter => '짧게';

  @override
  String get refineSplit => '나누기';

  @override
  String get refineMore => '더 만들기';

  @override
  String get refineInWords => '직접 요청';

  @override
  String get refineAskBody => '카드에서 바꾸고 싶은 점을 적어 주세요';

  @override
  String get refineAskField => '바꾸고 싶은 점';

  @override
  String get refineAskHint => '예: 영어 용어도 같이 써 줘';

  @override
  String get refineAskSend => '카드 바꾸기';

  @override
  String get refineMoreFrom => '카드를 더 만들 사진';

  @override
  String get refining => '바꾸는 중이에요';

  @override
  String get refiningShorter => '짧게 바꾸는 중이에요';

  @override
  String get refiningSplit => '나누는 중이에요';

  @override
  String get refiningMore => '더 만드는 중이에요';

  @override
  String get refineStop => '그만하기';

  @override
  String refinedShorter(int count) {
    return '$count장을 짧게 바꿨어요';
  }

  @override
  String refinedSplit(int count) {
    return '$count장을 나눴어요';
  }

  @override
  String refinedMore(int count) {
    return '$count장을 더 만들었어요';
  }

  @override
  String refinedChanged(int count) {
    return '$count장을 바꿨어요';
  }

  @override
  String refinedLeftOut(int count) {
    return '$count장을 뺐어요';
  }

  @override
  String get refinedAsAsked => '요청대로 바꿨어요';

  @override
  String refineOvertaken(int count) {
    return '그동안 직접 편집한 $count장은 그대로 뒀어요';
  }

  @override
  String refineNotDone(int count) {
    return '$count장은 바꾸지 못했어요';
  }

  @override
  String get refineFailed => '지금은 바꾸지 못했어요';

  @override
  String get refineBusy => '앞에서 하던 일이 아직 끝나지 않았어요. 1~2분 뒤에 다시 시도해 주세요';

  @override
  String get refineMoreFailed => '지금은 더 만들지 못했어요';

  @override
  String get refineNothing => '바꿀 카드가 없어요';

  @override
  String get refineNoMore => '더 만들 내용을 찾지 못했어요';

  @override
  String get refineTooLong => '카드가 너무 길어 바꾸지 못했어요';

  @override
  String get refineSetExpired => '만든 지 오래된 카드라 바꿀 수 없어요';

  @override
  String get refineRateLimited => '오늘 바꿀 수 있는 만큼 다 썼어요';

  @override
  String get refineUnavailable => '지금은 카드를 바꿀 수 없어요';

  @override
  String get refineUsedUp => '이 카드들은 더 고칠 수 없어요';

  @override
  String get refineUsedUpBody => '카드를 누르면 직접 편집할 수 있어요';

  @override
  String importAddShort(int count) {
    return '$count장 추가';
  }

  @override
  String get importLeftOut => '추가하지 않아요';

  @override
  String get importPutBack => '넣기';

  @override
  String get importChanged => '방금 바뀐 카드';

  @override
  String get importEditHint => '눌러서 편집해요';

  @override
  String importTitleSoFar(int count) {
    return '지금까지 카드 $count장';
  }

  @override
  String importTitleCards(int count) {
    return '카드 $count장을 만들었어요';
  }

  @override
  String importDeck(String name) {
    return '$name 노트에 추가돼요';
  }

  @override
  String importNewDeck(String name) {
    return '$name에 추가돼요';
  }

  @override
  String importAdd(int count) {
    return '카드 $count장 추가';
  }

  @override
  String importSection(String topic, int count) {
    return '$topic $count';
  }

  @override
  String importIdentifySection(String topic) {
    return '판별 · $topic';
  }

  @override
  String get importForward => '앞면에 단어';

  @override
  String get importBackward => '앞면에 뜻';

  @override
  String get importBoth => '양쪽 방향 모두';

  @override
  String get importFirstSense => '첫 뜻만';

  @override
  String get importShowPos => '라벨 표시';

  @override
  String get importShowPronunciation => '발음 표시';

  @override
  String get importShowExtras => '유의어 등 표시';

  @override
  String get importSwap => '앞면과 뒷면 바꾸기';

  @override
  String get importDropSection => '이 묶음 빼기';

  @override
  String get importKeepSection => '이 묶음 넣기';

  @override
  String importInclude(String front) {
    return '$front 넣기';
  }

  @override
  String get importRemove => '빼기';

  @override
  String get importInDeck => '이미 노트에 있어요';

  @override
  String get editTitle => '카드 편집';

  @override
  String get editFront => '앞면';

  @override
  String get editBack => '뒷면';

  @override
  String get editSenses => '뜻';

  @override
  String editSense(int number) {
    return '$number번째 뜻';
  }

  @override
  String editKeepSense(int number) {
    return '$number번째 뜻 넣기';
  }

  @override
  String editMoveSense(int number) {
    return '$number번째 뜻 메뉴';
  }

  @override
  String get editDone => '완료';

  @override
  String coachStep(int step, int total) {
    return '사용 방법, $total단계 중 $step단계';
  }

  @override
  String get coachNext => '다음';

  @override
  String get coachStart => '시작하기';

  @override
  String get settingsStudy => '학습';

  @override
  String get discardCardTitle => '작성 중인 카드를 버릴까요?';

  @override
  String get discardCardBody => '입력한 내용은 저장되지 않아요.';

  @override
  String get discardCard => '버리기';

  @override
  String get keepWriting => '계속 쓰기';

  @override
  String get spreadsheetPick => '엑셀·CSV 파일';

  @override
  String get spreadsheetStartTitle => '파일에서 카드 추가';

  @override
  String get spreadsheetStartBody =>
      '엑셀(.xlsx)이나 CSV 파일의 한 행이 카드 한 장이 돼요. 파일은 5MB, 1,000행까지 읽어요.';

  @override
  String get spreadsheetChoose => '파일 고르기';

  @override
  String get spreadsheetReading => '읽는 중';

  @override
  String get spreadsheetAnother => '다른 파일';

  @override
  String get spreadsheetReviewTitle => '카드 확인';

  @override
  String get spreadsheetColumns => '열';

  @override
  String get spreadsheetSheet => '시트';

  @override
  String get spreadsheetLabelColumn => '라벨';

  @override
  String get spreadsheetExampleColumn => '예문';

  @override
  String get spreadsheetNoColumn => '없음';

  @override
  String get spreadsheetHeaderRow => '첫 행은 머리글';

  @override
  String get spreadsheetDistinct => '항목마다 다른 열을 골라 주세요';

  @override
  String get spreadsheetExcludeAll => '모두 빼기';

  @override
  String get spreadsheetSelectAll => '모두 선택';

  @override
  String spreadsheetRow(int row) {
    return '$row행';
  }

  @override
  String spreadsheetRowCard(int row, String front) {
    return '$row행 $front';
  }

  @override
  String spreadsheetSkipped(int count) {
    return '앞면이나 뒷면이 빈 행 $count개는 건너뛰어요';
  }

  @override
  String spreadsheetTooLong(String rows, int limit) {
    return '$rows은 $limit자가 넘는 칸이 있어 뺐어요';
  }

  @override
  String spreadsheetRowsMore(String rows, int count) {
    return '$rows 외 $count개 행';
  }

  @override
  String get spreadsheetDuplicateStored => '이 노트에 이미 있는 카드예요';

  @override
  String spreadsheetDuplicateRow(int earlier) {
    return '$earlier행과 같아요';
  }

  @override
  String get spreadsheetLeaveOut => '빼기';

  @override
  String get spreadsheetAddAnyway => '그래도 추가';

  @override
  String get spreadsheetDiscardTitle => '읽은 카드를 버릴까요?';

  @override
  String get spreadsheetDiscardBody => '저장하지 않은 카드는 사라져요.';

  @override
  String get spreadsheetWrongType => '.xlsx나 .csv 파일을 골라 주세요';

  @override
  String get spreadsheetTooLarge => '파일이 5MB보다 커서 읽지 못했어요. 파일을 나눠 다시 골라 주세요.';

  @override
  String get spreadsheetNotUtf8 => 'CSV를 읽지 못했어요. UTF-8 CSV로 저장해 다시 골라 주세요.';

  @override
  String get spreadsheetUnreadable => '파일을 읽지 못했어요. 엑셀에서 다시 저장해 골라 주세요.';

  @override
  String get spreadsheetTooManyRows =>
      '행이 1,000개보다 많아 읽지 못했어요. 파일을 나눠 다시 골라 주세요.';

  @override
  String get spreadsheetNotRead => '파일을 읽지 못했어요. 다시 골라 주세요.';

  @override
  String get tabHome => '홈';

  @override
  String homeCards(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString장';
  }

  @override
  String get studyThisDeckPlain => '이 노트 학습';

  @override
  String cardsHeading(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '카드 $countString';
  }

  @override
  String deckMasteredShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString장 익힘';
  }

  @override
  String get notesActions => '노트 탭 메뉴';

  @override
  String previousCardLabel(
    String answer,
    String front,
    String back,
    String changed,
  ) {
    String _temp0 = intl.Intl.selectLogic(changed, {
      'yes': '. 수정됨',
      'other': '',
    });
    return '방금 본 카드, $answer. 앞면: $front. 뒷면: $back$_temp0';
  }

  @override
  String get coachPrevious => '이전';

  @override
  String get tabNotes => '노트';

  @override
  String weekDayMet(String day) {
    return '$day, 채움';
  }

  @override
  String weekDayPartly(String day, int goal, int finished) {
    return '$day, $goal장 중 $finished장';
  }

  @override
  String weekDayRest(String day) {
    return '$day, 볼 카드 없음';
  }

  @override
  String weekDayMissed(String day) {
    return '$day, 안 함';
  }

  @override
  String get assistantOpen => '말랑이와 대화하기';

  @override
  String get assistantFirstNote => '말랑이와 첫 노트 만들기';

  @override
  String assistantReady(int count) {
    return '카드 $count장 만들어 뒀어요';
  }

  @override
  String get assistantInviteCards => '오늘 배운 거, 같이 카드로 만들까요?';

  @override
  String get assistantInviteDone => '오늘도 수고 많았어요!';

  @override
  String get assistantInvite => '말랑이와 대화해요';

  @override
  String get assistantName => '말랑이';

  @override
  String get assistantPast => '지난 대화';

  @override
  String get assistantEmpty => '무엇을 외워 볼까요?';

  @override
  String assistantShareLeft(int percent) {
    return '오늘 $percent% 남았어요';
  }

  @override
  String get assistantMenu => '대화 메뉴';

  @override
  String get assistantClear => '대화 지우기';

  @override
  String get assistantClearTitle => '대화를 지울까요?';

  @override
  String get assistantClearBody => '지운 대화는 되돌릴 수 없어요.';

  @override
  String get assistantClearConfirm => '지우기';

  @override
  String get assistantMessageHint => '말랑이에게 부탁해 보세요';

  @override
  String get assistantSend => '보내기';

  @override
  String get assistantStop => '멈추기';

  @override
  String get assistantThinking => '말랑이가 생각하는 중이에요';

  @override
  String get assistantMe => '나';

  @override
  String get assistantSources => '출처';

  @override
  String assistantNewNote(String name) {
    return '새 노트 · $name';
  }

  @override
  String assistantSelectAll(String title) {
    return '$title 모두 선택';
  }

  @override
  String get assistantOtherForm => '다른 형식으로';

  @override
  String get assistantFormText => '글';

  @override
  String get assistantFormSenses => '단어';

  @override
  String get assistantFormCloze => '빈칸 문장';

  @override
  String get assistantFormTable => '표';

  @override
  String get assistantFormImage => '사진';

  @override
  String get assistantFormMixed => '섞어서';

  @override
  String assistantGroupCount(int count, String form) {
    return '카드 $count장 · $form';
  }

  @override
  String assistantRemake(String title, String form) {
    return '$title 부분은 $form 형식으로 다시 만들어 줘';
  }

  @override
  String assistantAdd(int count) {
    return '$count장 추가';
  }

  @override
  String assistantChange(int count) {
    return '$count장 바꾸기';
  }

  @override
  String assistantNoteCards(int count) {
    return '카드 $count장';
  }

  @override
  String assistantCardsSkipped(int count) {
    return '$count장은 이미 노트에 있어요';
  }

  @override
  String assistantCardsRefused(int count) {
    return '$count장은 추가하지 못했어요';
  }

  @override
  String get assistantStopped => '멈췄어요.';

  @override
  String get assistantModelError => '말랑이가 답하지 못했어요. 다시 시도해 주세요.';

  @override
  String get assistantCut => '답이 길어 중간에 멈췄어요. 이어서 해 달라고 해 보세요.';

  @override
  String get assistantLimit => '할 일이 많아 여기서 멈췄어요. 다시 시도해 주세요.';

  @override
  String get assistantWaiting => '앞의 메시지를 마무리하고 있어요. 잠시 후 다시 보낼게요.';

  @override
  String get assistantRateLimited => '오늘 말랑이와 이야기할 수 있는 만큼 다 썼어요. 내일 다시 이야기해요.';

  @override
  String get assistantBusy => '앞의 메시지를 아직 마무리하고 있어요. 잠시 후 다시 시도해 주세요.';

  @override
  String get assistantSignIn => '로그인이 끝났어요. 다시 로그인해 주세요.';

  @override
  String get assistantSuspended => '이 계정은 지금 말랑이와 이야기할 수 없어요.';

  @override
  String get assistantTooLong => '대화가 너무 길어요. 대화를 지우고 다시 시작해 주세요.';

  @override
  String get assistantUnavailable => '말랑이가 지금 답할 수 없어요. 잠시 후 다시 시도해 주세요.';

  @override
  String get assistantUnreachable => '연결하지 못했어요. 연결을 확인하고 다시 시도해 주세요.';

  @override
  String get assistantCommitRefused => '카드를 추가하지 못했어요.';

  @override
  String get assistantCommitSignIn => '로그인이 끝나 카드를 추가하지 못했어요. 다시 로그인해 주세요.';

  @override
  String get assistantCommitFailed => '카드를 추가하지 못했어요. 잠시 후 다시 시도해 주세요.';

  @override
  String get assistantNoteNotSynced => '노트를 아직 불러오지 못했어요. 잠시 후 다시 눌러 주세요.';

  @override
  String assistantFromNote(String name) {
    return '$name 노트에서';
  }

  @override
  String get assistantPhotoAttach => '사진 첨부';

  @override
  String get assistantPhotoRemove => '사진 삭제';

  @override
  String assistantPhotos(int count) {
    return '사진 $count장';
  }

  @override
  String get assistantUploading => '사진을 올리는 중이에요';

  @override
  String get assistantUploadFailed => '사진을 올리지 못했어요. 다시 시도해 주세요.';

  @override
  String get assistantPhotoPickFailed => '사진을 가져오지 못했어요. 다시 시도해 주세요.';

  @override
  String assistantJobProgress(int done, int total) {
    return '$done/$total장 읽는 중';
  }

  @override
  String get assistantJobCancel => '읽기 취소';

  @override
  String assistantJobDone(int count) {
    return '사진 $count장을 다 읽었어요';
  }

  @override
  String get assistantJobCancelled => '사진 읽기를 취소했어요';

  @override
  String get clozeHide => '가리기';

  @override
  String get clozeHideUndo => '가리기 풀기';

  @override
  String get clozeMarkupHint => '가릴 부분을 고르고 가리기를 눌러요';

  @override
  String get markupPreview => '미리 보기';

  @override
  String get pasteImageFailed => '붙여넣은 사진을 가져오지 못했어요';

  @override
  String get planTitle => '내 플랜';

  @override
  String get planFree => '무료';

  @override
  String get planPlus => '플러스';

  @override
  String get planPro => '프로';

  @override
  String planPhotosUsed(int used, int limit) {
    return '사진 $used/$limit장 사용';
  }

  @override
  String planPhotosGone(int limit) {
    return '사진 $limit장을 다 썼어요';
  }

  @override
  String get planNoLimit => '제한 없음';

  @override
  String get planLearnPlus => '플러스 알아보기';

  @override
  String get planManage => '구독 관리';

  @override
  String get planRestore => '구매 복원';

  @override
  String get planRestoring => '구매 복원 중';

  @override
  String get planRestored => '구매를 복원했어요';

  @override
  String get planRestoreNone => '복원할 구매가 없어요';

  @override
  String get planRestoreFailed => '구매를 복원하지 못했어요. 다시 시도해 주세요.';

  @override
  String get planRefund => '환불 요청';

  @override
  String get planRefundRequested => '환불을 요청했어요';

  @override
  String get planRefundFailed => '환불을 요청하지 못했어요. 다시 시도해 주세요.';

  @override
  String get planHelpAppStore =>
      '해지는 구독 관리에서 해요. 환불은 여기에서 Apple에 요청할 수 있어요. 승인은 Apple이 정해요.';

  @override
  String get planHelpGooglePlay =>
      '해지는 구독 관리에서 해요. 기간이 남아도 환불받을 수 있어요.\n환불은 sauce@garam.sh로 주문 번호를 보내 주세요. 기준은 환불 안내에 있어요.';

  @override
  String get planHelpElsewhere => '해지와 환불은 구매한 스토어에서 할 수 있어요.';

  @override
  String get planLoadFailed => '불러오지 못함';

  @override
  String get plusTitle => '알아몰라 플러스';

  @override
  String plusPhotos(int count) {
    return '사진 월 $count장';
  }

  @override
  String get plusMorePhotos => '사진 더 많이';

  @override
  String plusPricePerMonth(String price) {
    return '월 $price';
  }

  @override
  String plusPricePerYear(String price) {
    return '연 $price';
  }

  @override
  String get plusMonthly => '월간';

  @override
  String get plusYearly => '연간';

  @override
  String plusWonPerMonth(int amount) {
    final intl.NumberFormat amountNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String amountString = amountNumberFormat.format(amount);

    return '한 달 약 ₩$amountString';
  }

  @override
  String get plusRenewsMonthly => '매달 자동 갱신, 언제든 해지';

  @override
  String get plusRenewsYearly => '해마다 자동 갱신, 언제든 해지';

  @override
  String get plusRefundTerms => '7일 안에 사진으로 카드를 만들지 않았으면 전액 환불';

  @override
  String get plusStart => '플러스 시작하기';

  @override
  String get plusBuying => '결제하는 중';

  @override
  String get plusRefunds => '환불 안내';

  @override
  String get plusLoading => '가격을 불러오는 중';

  @override
  String get plusPlan => '요금제';

  @override
  String get plusHeldMonthly => '플러스 월간';

  @override
  String get plusHeldYearly => '플러스 연간';

  @override
  String get plusNextPayment => '다음 결제일';

  @override
  String plusDate(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateString';
  }

  @override
  String get plusAvailable => '이용 기간';

  @override
  String plusEnds(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateString까지';
  }

  @override
  String get plusPhotosThisMonth => '이번 달 사진';

  @override
  String plusPhotosUsed(int used, int limit) {
    return '$used/$limit장 사용';
  }

  @override
  String get plusUnavailable => '지금은 구매할 수 없어요.\n잠시 후 다시 시도해 주세요.';

  @override
  String get plusPending => '결제 승인을 기다리고 있어요. 끝나면 플랜이 바뀌어요.';

  @override
  String get plusOwned =>
      '이 스토어 계정에 이미 구독이 있어요. 구매 복원을 누르면 이 계정으로 옮겨지고, 쓰던 계정에서는 꺼져요.';

  @override
  String get plusFailed => '결제하지 못했어요. 다시 시도해 주세요.';

  @override
  String get plusStarted => '플러스를 시작했어요';

  @override
  String get plusStartedSlow => '결제가 끝났어요. 플랜에 반영되는 데 잠시 걸릴 수 있어요.';

  @override
  String get aiSection => 'AI 연결';

  @override
  String get aiLocked => '플러스 전용';

  @override
  String get aiConnected => '연결한 AI';

  @override
  String get aiListFailed => '연결 목록을 불러오지 못했어요';

  @override
  String get aiPickClaudeNote => 'Claude 무료 요금제로도 연결할 수 있어요';

  @override
  String get aiPickChatGptNote => '컴퓨터에서 연결할 수 있어요';

  @override
  String get aiPlusTitle => 'AI로 카드를 만들어 볼까요?';

  @override
  String get aiPlusLine => '플러스를 구독하면 쓸 수 있어요';

  @override
  String get aiPlusAction => '플러스 알아보기';

  @override
  String aiConnectTitle(String ai) {
    return '$ai 연결';
  }

  @override
  String get aiClaudeWindow => '누르면 Claude에서 확인 창이 열려요';

  @override
  String get aiStepCheckAddress => '주소를 확인하고 **계속**을 눌러요';

  @override
  String get aiFilledNote => '링크로 채운 주소라는 확인 안내가 함께 나와요';

  @override
  String get aiStepConfirmAdd => '**확인 후 추가**를 눌러요';

  @override
  String get aiStepSignIn => '**연결**을 누르고 알아몰라로 로그인해요';

  @override
  String get aiStepOnceMore => '알아몰라에서 **연결**을 한 번 더 눌러요';

  @override
  String get aiNotYet => '아직 연결되지 않았어요. 마지막 연결까지 눌렀는지 봐 주세요';

  @override
  String get aiAlreadyAdded => '이미 추가했다면 Claude의 플러그인 화면에서 알아몰라의 **연결**을 눌러요';

  @override
  String get aiCheck => '연결 확인';

  @override
  String get aiReopenClaude => 'Claude 다시 열기';

  @override
  String get aiByHandLink => '창이 안 열리면 직접 추가하기';

  @override
  String get aiByHandTitle => '직접 추가하기';

  @override
  String get aiCopyStep => '주소 복사하기';

  @override
  String get aiCopyAddress => '주소 복사';

  @override
  String get aiAddressCopied => '주소를 복사했어요';

  @override
  String get aiAddStep => 'Claude에 추가하기';

  @override
  String get aiMenuPick => '오른쪽 위 **추가**에서 **커스텀 커넥터 추가**를 골라요';

  @override
  String get aiPaste => '**서버 URL** 칸에 주소를 붙여 넣고 **계속**을 눌러요';

  @override
  String get aiWarningNote => '직접 추가하는 커넥터에는 노란 확인 안내가 나와요';

  @override
  String get aiOpenClaude => 'Claude 열기';

  @override
  String get aiIfMissing => '안 보이면 컴퓨터에서 추가해 주세요';

  @override
  String get aiLoginStep => '알아몰라로 로그인하기';

  @override
  String get aiLoginConnect => 'Claude에서 **연결**을 누르고 로그인해요';

  @override
  String get aiPictureServerUrl => '서버 URL';

  @override
  String get aiPictureContinue => '계속';

  @override
  String get aiPictureConnect => '연결';

  @override
  String get aiPictureNotConnected => '연결되지 않음';

  @override
  String get aiPictureAdd => '추가';

  @override
  String get aiPictureUpload => '플러그인 업로드';

  @override
  String get aiPictureCustom => '커스텀 커넥터 추가';

  @override
  String get aiComputerTitle => '컴퓨터에서 연결해 주세요';

  @override
  String get aiComputerHow => '아래 주소에 들어가 설정에서 AI 연결을 열어요';

  @override
  String get aiClaudeLinked => 'Claude와 연결됐어요';

  @override
  String aiConnectedOn(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.MMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateString에 연결했어요';
  }

  @override
  String get aiCut => '끊기';

  @override
  String aiCutNamed(String name) {
    return '$name 연결 끊기';
  }

  @override
  String aiCutTitle(String name) {
    return '$name 연결을 끊을까요?';
  }

  @override
  String aiCutWhere(String name) {
    return '$name의 커넥터에서도 알아몰라를 지워 주세요';
  }

  @override
  String get aiCutConfirm => '연결 끊기';

  @override
  String get aiCutFailed => '연결을 끊지 못했어요. 다시 시도해 주세요.';

  @override
  String aiSayHeader(String name) {
    return '$name에서 이렇게 말해 보세요';
  }

  @override
  String get aiSayMake => '이 내용으로 카드 만들어 줘';

  @override
  String get aiSayPick => '이 글에서 외울 것만 카드로 만들어 줘';

  @override
  String aiSayAdd(String note) {
    return '$note 노트에 카드를 더해 줘';
  }

  @override
  String aiSayFix(String note) {
    return '$note 노트에서 틀린 곳을 고쳐 줘';
  }

  @override
  String get aiCopy => '복사';

  @override
  String get aiCopied => '복사했어요';

  @override
  String get aiMore => '더 연결하기';

  @override
  String get aiClaudeConnect => 'Claude에 연결하기';

  @override
  String analysisSuggestStuck(String name) {
    return '$name에서 가장 자주 틀렸어요';
  }

  @override
  String analysisSuggestBusy(String day) {
    return '$day에 볼 카드가 가장 많아요';
  }

  @override
  String get analysisLearningTitle => '아직 알아 가는 중이에요';

  @override
  String get analysisLearningBody => '더 공부하면 자주 막히는 노트를 보여 드려요';

  @override
  String get analysisStuckTitle => '자주 막히는 노트';

  @override
  String get analysisStudy => '공부하기';

  @override
  String get analysisKnownShare => '맞힌 비율';

  @override
  String analysisPercent(int percent) {
    return '$percent%';
  }

  @override
  String get analysisWrongTitle => '자주 틀리는 카드';

  @override
  String analysisSeeAll(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString장 모두 보기';
  }

  @override
  String get analysisWrongSuffix => '번 틀림';

  @override
  String get analysisRememberedTitle => '지금 기억하는 카드';

  @override
  String analysisCards(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString장';
  }

  @override
  String analysisOfReviewed(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '배운 카드 $countString장 중';
  }

  @override
  String get analysisMasteredLabel => '익힘';

  @override
  String get analysisLearningLabel => '외우는 중';

  @override
  String get analysisFreshLabel => '새 카드';

  @override
  String get analysisFading => '곧 잊을 카드';

  @override
  String get analysisUpcomingTitle => '앞으로 볼 카드';

  @override
  String get analysisTomorrow => '내일';

  @override
  String get analysisUpcomingNone => '앞으로 7일 동안 볼 카드가 없어요';

  @override
  String get analysisStudiedTitle => '공부한 날';

  @override
  String get analysisCalendar => '달력 보기';

  @override
  String get analysisLess => '적게';

  @override
  String get analysisMore => '많이';

  @override
  String get analysisStreakTitle => '이어서 공부';

  @override
  String analysisDays(int count) {
    return '$count일';
  }

  @override
  String analysisBest(int count) {
    return '가장 길게 $count일';
  }

  @override
  String get analysisWeekTitle => '이번 주 공부';

  @override
  String analysisMinutes(int minutes) {
    return '$minutes분';
  }

  @override
  String analysisHours(int hours, int minutes) {
    return '$hours시간 $minutes분';
  }

  @override
  String analysisMoreThanLast(String time) {
    return '지난주보다 $time 더';
  }

  @override
  String analysisLessThanLast(String time) {
    return '지난주보다 $time 덜';
  }

  @override
  String get analysisSameAsLast => '지난주와 같아요';

  @override
  String get analysisEmpty => '아직 공부한 기록이 없어요';

  @override
  String analysisDayCards(String date, int cards) {
    return '$date $cards장';
  }

  @override
  String analysisStudiedSemantics(int weeks, int count) {
    return '최근 $weeks주 동안 $count일 공부했어요';
  }

  @override
  String analysisDayDetail(int cards, String time) {
    return '카드 $cards장 · $time';
  }

  @override
  String get analysisPreviousMonth => '이전 달';

  @override
  String get analysisNextMonth => '다음 달';

  @override
  String get photosFrom => '사진';

  @override
  String gatherTitle(int count) {
    return '사진 $count장';
  }

  @override
  String photosAtOnce(int count) {
    return '한 번에 $count장까지';
  }

  @override
  String get photoOneAtOnce => '한 번에 1장';

  @override
  String photoTurnsLeftMonth(int count) {
    return '이번 달 $count번 남았어요';
  }

  @override
  String photoTurnsLeftToday(int count) {
    return '오늘 $count번 남았어요';
  }

  @override
  String photosLeftMonth(int count) {
    return '이번 달 $count장 남았어요';
  }

  @override
  String photosLeftDay(int count) {
    return '오늘 $count장 남았어요';
  }

  @override
  String get photoTurn => '돌리기';

  @override
  String get photoOrder => '끌어서 순서를 바꿀 수 있어요';

  @override
  String photoMoveBefore(int number, String particle) {
    String _temp0 = intl.Intl.selectLogic(particle, {
      'reul': '를',
      'other': '을',
    });
    return '사진 $number$_temp0 앞으로 옮기기';
  }

  @override
  String photoMoveAfter(int number, String particle) {
    String _temp0 = intl.Intl.selectLogic(particle, {
      'reul': '를',
      'other': '을',
    });
    return '사진 $number$_temp0 뒤로 옮기기';
  }

  @override
  String photoMoved(int place, int total) {
    return '$total장 중 $place번째로 옮겼어요';
  }

  @override
  String get gatherAdd => '사진 더하기';

  @override
  String get makeCards => '카드 만들기';

  @override
  String makeCardsOf(int count) {
    return '$count장으로 카드 만들기';
  }

  @override
  String get discardPhotosTitle => '고른 사진을 버릴까요?';

  @override
  String discardPhotosBody(int count) {
    return '사진 $count장을 다시 골라야 해요';
  }

  @override
  String get photosUsedUpMonth => '이번 달 사진을 다 썼어요';

  @override
  String get photosUsedUpDay => '오늘 사진을 다 썼어요';

  @override
  String get photosMoreWithPlus => '플러스를 구독하면 더 많이 쓸 수 있어요';

  @override
  String get photosOneFree => '무료는 사진 한 장까지예요';

  @override
  String get photosSeveralPlus => '플러스는 여러 장을 고를 수 있어요';

  @override
  String get photosOneOnly => '사진 한 장까지 고를 수 있어요';

  @override
  String get pagesOneFree => '무료는 PDF 한 쪽까지예요';

  @override
  String get pagesSeveralPlus => '플러스는 여러 쪽을 고를 수 있어요';

  @override
  String get pagesOneOnly => 'PDF 한 쪽까지 고를 수 있어요';

  @override
  String get allowanceUnread => '남은 장수를 확인하지 못했어요. 다시 시도해 주세요.';

  @override
  String photosBackOn(DateTime day) {
    final intl.DateFormat dayDateFormat = intl.DateFormat.MMMMd(localeName);
    final String dayString = dayDateFormat.format(day);

    return '$dayString에 다시 쓸 수 있어요';
  }

  @override
  String get photosBackTomorrow => '내일 다시 쓸 수 있어요';

  @override
  String get pdfFrom => 'PDF 파일';

  @override
  String get pagesTitle => '쪽 고르기';

  @override
  String pagesOf(String name, int count) {
    return '$name, $count쪽';
  }

  @override
  String pagesAtOnce(int count) {
    return '한 번에 $count쪽까지';
  }

  @override
  String get pagesOne => '1쪽을 고를 수 있어요';

  @override
  String pagesLeftMonth(int count) {
    return '이번 달 $count쪽 남았어요';
  }

  @override
  String pagesLeftDay(int count) {
    return '오늘 $count쪽 남았어요';
  }

  @override
  String makeCardsOfPages(int count) {
    return '$count쪽으로 카드 만들기';
  }

  @override
  String pagesPreparing(int done, int total) {
    return '준비하는 중 $done/$total';
  }

  @override
  String pagesNotDrawn(String pages) {
    return '$pages쪽은 열 수 없어요. 다른 쪽을 골라 주세요';
  }

  @override
  String pageNumber(int page) {
    return '$page쪽';
  }

  @override
  String pageView(int page) {
    return '$page쪽 크게 보기';
  }

  @override
  String get sourcePdf => '원본 PDF';

  @override
  String pageViewerTitle(int page) {
    return '원본 PDF $page쪽';
  }

  @override
  String get pdfNote => '파일은 카드를 만드는 데만 쓰고 서버에 남기지 않아요';

  @override
  String pagesReadingTitle(int read, int total) {
    return '$total쪽 중 $read쪽 읽음';
  }

  @override
  String pageBeingRead(int page) {
    return '$page쪽을 읽는 중';
  }

  @override
  String pageFailed(int page) {
    return '$page쪽을 읽지 못했어요';
  }

  @override
  String pagesFailed(int count) {
    return '쪽 $count개를 읽지 못했어요';
  }

  @override
  String importBarReadingPdf(int read, int total) {
    return 'PDF 읽는 중 $read/$total';
  }

  @override
  String importBarPausedPdf(int count) {
    return '읽던 PDF $count쪽 이어서 읽기';
  }

  @override
  String resumePdfTitle(int count) {
    return '읽던 PDF $count쪽을 이어서 읽을까요?';
  }

  @override
  String get resumePdfBody => '이미 읽은 쪽은 다시 보내지 않아요.';

  @override
  String get pdfActions => 'PDF 작업';

  @override
  String get pickAnotherPage => '다른 쪽 고르기';

  @override
  String get pickAnotherFile => '다른 파일 고르기';

  @override
  String get nothingToLearnPdf => '글씨가 잘 보이는 쪽으로 골라 주세요';

  @override
  String discardPdfBody(int count) {
    return '찾은 카드 $count장이 사라져요. 다시 읽으면 한도가 다시 쓰여요.';
  }

  @override
  String pagesLeftToday(int count) {
    return '오늘 $count쪽 더 만들 수 있어요. 처음 $count쪽만 읽어요.';
  }

  @override
  String pagesLeftThisMonth(int count) {
    return '이번 달 $count쪽 더 만들 수 있어요. 처음 $count쪽만 읽어요.';
  }

  @override
  String get pageRefused => '이 쪽은 보낼 수 없어요. 다른 쪽을 골라 주세요.';

  @override
  String get pageNotKept => '이 쪽을 기기에 보관하지 못했어요. 저장 공간을 확인하고 다시 골라 주세요.';

  @override
  String get pdfUnavailable =>
      '지금은 PDF로 카드를 만들 수 없어요. 직접 입력이나 엑셀·CSV로 추가해 주세요.';

  @override
  String get pdfServiceFailed => '지금은 PDF로 카드를 만들 수 없어요. 잠시 후 다시 시도해 주세요.';

  @override
  String get refineMoreFromPage => '카드를 더 만들 쪽';

  @override
  String get unreadFieldPdf => 'PDF에 적힌 내용';

  @override
  String get pdfTooLarge => '파일이 너무 커요';

  @override
  String pdfTooLargeFree(int size, int limit) {
    return '${size}MB예요.\n무료는 ${limit}MB까지 열 수 있어요';
  }

  @override
  String pdfTooLargePlan(int size, int limit) {
    return '${size}MB예요.\n${limit}MB까지 열 수 있어요';
  }

  @override
  String get pdfPassword => '비밀번호가 걸린 PDF예요';

  @override
  String get pdfPasswordBody => '비밀번호를 푼 파일로 골라 주세요';

  @override
  String get pdfUnreadable => '파일을 열 수 없어요';

  @override
  String get pdfUnreadableBody => '파일이 손상됐을 수 있어요';

  @override
  String get reread => '다시 읽기';

  @override
  String get rereadBody => '글씨를 잘못 읽었다면 사진을\n다시 읽어 카드를 새로 만들어요';

  @override
  String get rereadBodyPdf => '글씨를 잘못 읽었다면 이 쪽을\n다시 읽어 카드를 새로 만들어요';

  @override
  String get rereading => '사진을 다시 읽는 중이에요';

  @override
  String get rereadingPdf => 'PDF를 다시 읽는 중이에요';

  @override
  String rereadDone(int count) {
    return '카드 $count장을 새로 만들었어요';
  }

  @override
  String get rereadFailed => '지금은 다시 읽지 못했어요';

  @override
  String get rereadNothing => '다시 읽었지만 카드를 찾지 못했어요';

  @override
  String get rereadRefused => '이 사진은 이제 다시 읽을 수 없어요';

  @override
  String get rereadRefusedPdf => '이 쪽은 이제 다시 읽을 수 없어요';

  @override
  String get rereadUsedUpMonth => '이번 달 다시 읽기를 다 썼어요';

  @override
  String get rereadUsedUpDay => '오늘 다시 읽기를 다 썼어요';

  @override
  String noCardsFromPhotos(String numbers) {
    return '사진 $numbers에서 카드를 만들지 못했어요';
  }

  @override
  String noCardsFromPhotosMore(String numbers, int count) {
    return '사진 $numbers 외 $count장에서 카드를 만들지 못했어요';
  }

  @override
  String noCardsFromPages(String numbers) {
    return '$numbers쪽에서 카드를 만들지 못했어요';
  }

  @override
  String noCardsFromPagesMore(String numbers, int count) {
    return '$numbers쪽 외 $count쪽에서 카드를 만들지 못했어요';
  }

  @override
  String get rereadAlready => '이 사진은 이미 다시 읽었어요';

  @override
  String get rereadAlreadyPdf => '이 쪽은 이미 다시 읽었어요';

  @override
  String get extractionUnavailableUnwritten => '지금은 사진으로 카드를 만들 수 없어요.';

  @override
  String get pdfUnavailableUnwritten => '지금은 PDF로 카드를 만들 수 없어요.';

  @override
  String get studyKeepGoing => '이어서 학습하기';

  @override
  String get studyStopToday => '오늘은 여기까지';

  @override
  String get goalReachedTitle => '오늘 목표 달성!';

  @override
  String get studyMayGoOn => '원하면 이어서 학습할 수 있어요';

  @override
  String get backlogDoneTitle => '밀린 카드 다 봤어요!';

  @override
  String get allSeenTitle => '카드를 모두 봤어요!';

  @override
  String get allSeenNoteTitle => '이 노트의 카드를\n모두 봤어요!';

  @override
  String get allSeenTomorrow => '다음 복습은 내일이에요';

  @override
  String allSeenLater(DateTime day) {
    final intl.DateFormat dayDateFormat = intl.DateFormat.MMMMd(localeName);
    final String dayString = dayDateFormat.format(day);

    return '다음 복습은 $dayString이에요';
  }

  @override
  String studyOfGoal(int finished, int goal) {
    final intl.NumberFormat finishedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String finishedString = finishedNumberFormat.format(finished);
    final intl.NumberFormat goalNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String goalString = goalNumberFormat.format(goal);

    return '$finishedString / $goalString장';
  }

  @override
  String studyOfCardsSpoken(int cards, int finished) {
    final intl.NumberFormat cardsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String cardsString = cardsNumberFormat.format(cards);
    final intl.NumberFormat finishedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String finishedString = finishedNumberFormat.format(finished);

    return '전체 $cardsString장 중 오늘 $finishedString장';
  }

  @override
  String get homeGoal => '오늘의 목표';

  @override
  String get homeStudied => '오늘 공부한 카드';

  @override
  String homeAbout(int minutes) {
    return '약 $minutes분';
  }

  @override
  String homeFinished(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString장 공부했어요';
  }

  @override
  String homeGoalWas(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '목표 $countString장';
  }

  @override
  String homeDailyTime(String time) {
    return '하루 $time';
  }

  @override
  String get homeNoReviews => '오늘은 복습할\n카드가 없어요';

  @override
  String get homeRest => '쉬어도 연속은 이어져요';

  @override
  String get homeStudy => '공부하기';

  @override
  String get accountEmail => '이메일';

  @override
  String get syncTitle => '동기화';

  @override
  String get aboutTitle => '앱 정보';

  @override
  String get aboutVersion => '버전';

  @override
  String get planRowPlan => '플랜';

  @override
  String get planPhotosMonth => '이번 달 사진';

  @override
  String get planPhotosDay => '오늘 사진';

  @override
  String planPhotosCount(int used, int limit) {
    return '$used/$limit장';
  }

  @override
  String get planRenewal => '다음 갱신';

  @override
  String get planPeriod => '이용 기간';

  @override
  String planDate(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateString';
  }

  @override
  String planUntil(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateString까지';
  }

  @override
  String get settingsPastConversation => '말랑이와 지난 대화';

  @override
  String get examMode => '시험 모드';

  @override
  String get examRowOff => '날짜에 맞춰 할 양을 정해요';

  @override
  String examDaysLeft(int days) {
    final intl.NumberFormat daysNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String daysString = daysNumberFormat.format(days);

    return '시험까지 $daysString일';
  }

  @override
  String examRowOn(String date, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$date, 노트 $countString개';
  }

  @override
  String get examToday => '오늘이 시험 날이에요';

  @override
  String get examDate => '시험 날짜';

  @override
  String examRemaining(int days) {
    final intl.NumberFormat daysNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String daysString = daysNumberFormat.format(days);

    return '$daysString일 남음';
  }

  @override
  String get examNotes => '시험에 나오는 노트';

  @override
  String examPerDay(int cards, int minutes) {
    final intl.NumberFormat cardsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String cardsString = cardsNumberFormat.format(cards);
    final intl.NumberFormat minutesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String minutesString = minutesNumberFormat.format(minutes);

    return '하루 평균 약 $cardsString장, 약 $minutesString분';
  }

  @override
  String get examSpread => '시험 날 기억나도록 나눴어요';

  @override
  String examShortPerDay(int cards) {
    final intl.NumberFormat cardsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String cardsString = cardsNumberFormat.format(cards);

    return '하루 $cardsString장씩 하면';
  }

  @override
  String examShortCovers(int total, int covers) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);
    final intl.NumberFormat coversNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String coversString = coversNumberFormat.format(covers);

    return '$totalString장 중 약 $coversString장을 볼 수 있어요';
  }

  @override
  String examShortForAll(int cards) {
    final intl.NumberFormat cardsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String cardsString = cardsNumberFormat.format(cards);

    return '모두 보려면 하루 평균 약 $cardsString장';
  }

  @override
  String get examTurnOn => '시험 모드 켜기';

  @override
  String get examTurnOff => '시험 모드 끄기';

  @override
  String get examPlusTitle => '시험에 맞춰 공부해 볼까요?';

  @override
  String get examPlusLine => '플러스를 구독하면 쓸 수 있어요';

  @override
  String get examPreviousMonth => '이전 달';

  @override
  String get examNextMonth => '다음 달';

  @override
  String get studyTimeTitle => '하루 학습 시간';

  @override
  String studyTimeHours(int hours) {
    return '$hours시간';
  }

  @override
  String studyTimeMinutes(int minutes) {
    return '$minutes분';
  }

  @override
  String get studyTimeHourUnit => '시간';

  @override
  String get studyTimeMinuteUnit => '분';

  @override
  String get studyTimeLess => '줄이기';

  @override
  String get studyTimeMore => '늘리기';

  @override
  String studyTimeType(String time) {
    return '$time, 직접 쓰기';
  }

  @override
  String studyTimeCards(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '약 $countString장';
  }

  @override
  String studyTimeAllCards(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '오늘 볼 카드 $countString장 모두';
  }

  @override
  String get studyTimeTomorrow => '바꾼 시간은 내일부터예요';

  @override
  String get studyTimeByTime => '시간으로 맞추기';

  @override
  String studyTimeExamCards(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '하루 평균 약 $countString장';
  }

  @override
  String studyTimeExamShortCards(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '하루 $countString장씩';
  }

  @override
  String studyTimeExamDayCards(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '약 $countString장';
  }

  @override
  String get studyTimeEndExamTitle => '시험 모드를 끌까요?';

  @override
  String studyTimeEndExamLine(String time) {
    return '하루 $time으로 바뀌어요';
  }

  @override
  String get studyTimeEndExam => '끄기';

  @override
  String homeAboutTime(String time) {
    return '약 $time';
  }

  @override
  String homeStretched(String time) {
    return '복습할 카드가 많아요,​ 약 $time';
  }

  @override
  String studyTimeAskUp(String time) {
    return '하루 $time으로 늘려 볼까요?';
  }

  @override
  String studyTimeAskDown(String time) {
    return '하루 $time으로 줄여 볼까요?';
  }

  @override
  String studyTimeAskLine(int count) {
    return '하루 약 $count장이에요';
  }

  @override
  String studyTimeChange(String time) {
    return '$time으로 바꾸기';
  }

  @override
  String studyTimeKeep(String time) {
    return '$time 그대로';
  }
}
