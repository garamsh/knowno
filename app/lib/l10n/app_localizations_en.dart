// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'knowno';

  @override
  String get newDeck => 'New note';

  @override
  String get deckActions => 'Note settings';

  @override
  String get importActions => 'Photo actions';

  @override
  String get renameDeck => 'Rename note';

  @override
  String get deckAppearance => 'Customize note';

  @override
  String get changeCover => 'Change cover';

  @override
  String get coversPaintAsLearned => 'It fills with colour as you learn';

  @override
  String get coverReplacesPhoto => 'Choosing a cover deletes the photo';

  @override
  String get makeDeck => 'Create';

  @override
  String coverName(String cover) {
    String _temp0 = intl.Intl.selectLogic(cover, {
      'teapot': 'Teapot',
      'daruma': 'Daruma',
      'lantern': 'Lantern',
      'wordCards': 'Word cards',
      'fan': 'Fan',
      'eraser': 'Eraser',
      'inkstone': 'Inkstone',
      'combPot': 'Clay pot',
      'camel': 'Camel',
      'lighthouse': 'Lighthouse',
      'coinPurse': 'Coin purse',
      'peas': 'Peas',
      'candle': 'Candle',
      'yoyo': 'Yo-yo',
      'abacus': 'Abacus',
      'mortar': 'Mortar',
      'stamp': 'Stamp',
      'oldMonitor': 'Old monitor',
      'janggu': 'Janggu drum',
      'bundle': 'Cloth bundle',
      'answerSheet': 'Answer sheet',
      'acorn': 'Acorn',
      'mushroom': 'Mushroom',
      'radish': 'Radish',
      'shell': 'Shell',
      'mitten': 'Mitten',
      'snail': 'Snail',
      'other': 'Cover',
    });
    return '$_temp0';
  }

  @override
  String get deleteDeck => 'Delete note';

  @override
  String deleteDeckTitle(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String deleteDeckBody(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Its $countString cards will be deleted too.',
      one: 'Its 1 card will be deleted too.',
      zero: 'This note has no cards.',
    );
    return '$_temp0';
  }

  @override
  String get deckName => 'Note name';

  @override
  String get deckNameRequired => 'Enter a name';

  @override
  String get noCards => 'No cards yet';

  @override
  String get newCard => 'Add card';

  @override
  String get newCardTitle => 'New card';

  @override
  String get editCard => 'Edit card';

  @override
  String get deleteCard => 'Delete card';

  @override
  String get cardFront => 'Front';

  @override
  String get cardBack => 'Back';

  @override
  String get cardSideRequired => 'Write something';

  @override
  String get blank => 'blank';

  @override
  String get wholeCard => 'Card';

  @override
  String get clozeBlankEmpty => 'Fill in the blank';

  @override
  String get clozeBlankRequired => 'Insert at least one blank';

  @override
  String get addBlock => 'Add block';

  @override
  String get blockText => 'Text';

  @override
  String get blockTextDescription => 'Write a front and a back';

  @override
  String get blockSenses => 'Word';

  @override
  String get blockSensesDescription => 'A word and its meanings';

  @override
  String get blockTable => 'Table';

  @override
  String get blockTableDescription => 'Choose cells to hide';

  @override
  String get blockCloze => 'Cloze sentence';

  @override
  String get blockClozeDescription => 'Hide words in a sentence';

  @override
  String get blockImage => 'Photo';

  @override
  String get blockImageDescription => 'Draw what to hide over a photo';

  @override
  String get imageFromAlbum => 'Choose from album';

  @override
  String get imageFromCamera => 'Take a photo';

  @override
  String get imagePickAnother => 'Choose another photo';

  @override
  String get imageRetake => 'Take again';

  @override
  String get imageRemove => 'Delete photo';

  @override
  String get imageUnreadable => 'Couldn\'t load the photo. Try again.';

  @override
  String get imageRequired => 'Choose a photo';

  @override
  String get imageHint =>
      'Drag over the photo to draw a blank, or tap Add blank';

  @override
  String imageBox(int number) {
    return 'Blank $number';
  }

  @override
  String get imageAddBox => 'Add blank';

  @override
  String get imageBoxAnswer => 'Answer (optional)';

  @override
  String get imageBoxLeft => 'Move left';

  @override
  String get imageBoxRight => 'Move right';

  @override
  String get imageBoxUp => 'Move up';

  @override
  String get imageBoxDown => 'Move down';

  @override
  String get imageBoxWider => 'Wider';

  @override
  String get imageBoxNarrower => 'Narrower';

  @override
  String get imageBoxTaller => 'Taller';

  @override
  String get imageBoxShorter => 'Shorter';

  @override
  String get imageBoxDelete => 'Delete blank';

  @override
  String get blockAudio => 'Sound';

  @override
  String get blockAudioDescription => 'Record or add a file';

  @override
  String get playAudio => 'Play sound';

  @override
  String get audioRecord => 'Record';

  @override
  String get audioPick => 'Choose a file';

  @override
  String get audioRecordAgain => 'Record again';

  @override
  String get audioPickAnother => 'Choose another file';

  @override
  String get audioRemove => 'Delete sound';

  @override
  String get audioStopRecording => 'Stop recording';

  @override
  String audioRecording(String elapsed, String limit) {
    return 'Recording $elapsed / $limit';
  }

  @override
  String get audioUnreadable => 'Couldn\'t load the sound. Try again.';

  @override
  String audioTooLarge(int seconds) {
    return 'Choose a file of up to $seconds seconds and 5 MB';
  }

  @override
  String get microphoneDenied =>
      'Can\'t use the microphone. Allow microphone access in Settings.';

  @override
  String get audioRequired => 'Add a sound';

  @override
  String get audioUnplayable => 'Couldn\'t play the sound';

  @override
  String get autoplayAudio => 'Play front sound automatically';

  @override
  String blockMenu(int number) {
    return 'Block $number menu';
  }

  @override
  String get cardNothingBefore => 'Add something to show on the front';

  @override
  String get cardNothingAdded => 'Add a back or a blank';

  @override
  String get wordTerm => 'Word';

  @override
  String get wordAskFirst => 'Shown on the front';

  @override
  String get deleteBlock => 'Delete';

  @override
  String get tableToolbar => 'Table tools';

  @override
  String get tableBlankToggle => 'Blank';

  @override
  String get undo => 'Undo';

  @override
  String get deletedBlock => 'Block deleted';

  @override
  String get deletedSense => 'Meaning deleted';

  @override
  String get deletedBox => 'Blank deleted';

  @override
  String get deletedImage => 'Photo deleted';

  @override
  String get deletedAudio => 'Sound deleted';

  @override
  String deletedRow(int row) {
    return 'Row $row deleted';
  }

  @override
  String deletedColumn(int column) {
    return 'Column $column deleted';
  }

  @override
  String get tableRemove => 'Delete';

  @override
  String tableHeaderCell(int column) {
    return 'Column $column heading';
  }

  @override
  String tableCell(int row, int column) {
    return 'Row $row, column $column';
  }

  @override
  String get addRow => 'Add row';

  @override
  String get addColumn => 'Add column';

  @override
  String deleteRow(int row) {
    return 'Delete row $row';
  }

  @override
  String deleteColumn(int column) {
    return 'Delete column $column';
  }

  @override
  String get tableBlankRequired => 'Choose at least one cell as a blank';

  @override
  String get tableBlankEmpty => 'Fill in each cell chosen as a blank';

  @override
  String get cardNeedsUpdate =>
      'This card was made in a newer version of the app, so this version can\'t edit it. Update the app.';

  @override
  String cardDeck(String deck) {
    return 'Note $deck';
  }

  @override
  String get previewCard => 'Preview';

  @override
  String get previewTapToFront => 'Tap again to go back to the front';

  @override
  String get previewTapToReveal => 'Tap the card to see the answer';

  @override
  String get previewTapToHide => 'Tap again to empty its blanks';

  @override
  String get senseLabelHint => 'Label';

  @override
  String senseLabelField(int number) {
    return 'Meaning $number label';
  }

  @override
  String get labelPresetsTitle => 'Labels';

  @override
  String get labelPresetsBody =>
      'They appear above the keyboard in this order as you write a card.';

  @override
  String get manageLabelPresets => 'Manage';

  @override
  String get addLabelPreset => 'Add label';

  @override
  String get moveUp => 'Move up';

  @override
  String get moveDown => 'Move down';

  @override
  String editLabelPreset(String label, String name) {
    return 'Edit $label $name';
  }

  @override
  String labelPresetMenu(String label) {
    return '$label menu';
  }

  @override
  String get labelPresetLabel => 'Label';

  @override
  String get labelPresetName => 'Name (optional)';

  @override
  String get labelPresetDone => 'Done';

  @override
  String get labelPresetRequired => 'Write a label';

  @override
  String senseHeading(int number) {
    return 'Meaning $number';
  }

  @override
  String get senseMeaning => 'Meaning';

  @override
  String senseMenu(int number) {
    return 'Meaning $number menu';
  }

  @override
  String get senseExamples => 'Examples';

  @override
  String get senseExamplesHint => 'One per line, or leave it empty';

  @override
  String get senseMeaningRequired => 'Enter the meaning';

  @override
  String get addSense => 'Add meaning';

  @override
  String get duplicateTitle => 'This note already has this card';

  @override
  String get duplicateBody => 'Case and spacing are ignored when comparing.';

  @override
  String get openExistingCard => 'Open existing card';

  @override
  String get addAnyway => 'Add anyway';

  @override
  String get saveAnyway => 'Save anyway';

  @override
  String unsupportedContent(String type) {
    return '[Content this version cannot show: $type]';
  }

  @override
  String get storageFailure =>
      'Couldn\'t read or write the device\'s storage. Please try again.';

  @override
  String get unreadableCard => 'A card in this note can\'t be read.';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get create => 'Create';

  @override
  String get rename => 'Rename';

  @override
  String get delete => 'Delete';

  @override
  String get know => 'Know';

  @override
  String get dontKnow => 'Don\'t know';

  @override
  String get close => 'Close';

  @override
  String currentCardSemantics(String front) {
    return 'Front: $front';
  }

  @override
  String previousCardSemantics(
    String front,
    String back,
    String answer,
    String changed,
  ) {
    String _temp0 = intl.Intl.selectLogic(changed, {
      'yes': '. Changed',
      'other': '',
    });
    return 'Front: $front. Back: $back. Response: $answer$_temp0';
  }

  @override
  String get showWholeCard => 'show the whole card';

  @override
  String get changeToKnow => 'Change to Know';

  @override
  String get changeToDontKnow => 'Change to Don\'t know';

  @override
  String get changingToKnow => 'Change to Know';

  @override
  String get changingToDontKnow => 'Change to Don\'t know';

  @override
  String get previousPlaceholder => 'Cards you responded to stack up here';

  @override
  String get earlierCard => 'Last card last time';

  @override
  String get studyCoachKnow => 'Swipe right if you know it';

  @override
  String get studyCoachDontKnow => 'Swipe left if you don\'t';

  @override
  String get studyCoachRedecide =>
      'Cards you responded to come up here. Swipe one to change its response';

  @override
  String get studyCoachReplay => 'Show the guide again';

  @override
  String get studyCoachSampleFront => 'deadline';

  @override
  String get studyCoachSampleBack => 'the date by which it is due';

  @override
  String get answerNotSaved =>
      'Couldn\'t save your response on this device. This card\'s schedule did not change.';

  @override
  String get studyDone => 'Done';

  @override
  String get schedulingFailure =>
      'Couldn\'t work out this card\'s next review. Its schedule did not change.';

  @override
  String get accountTitle => 'Settings';

  @override
  String get welcomeBody =>
      'Swipe to respond,\nand meet each card again just before you forget';

  @override
  String get signInWithGoogle => 'Continue with Google';

  @override
  String get signInWithEmail => 'Continue with email';

  @override
  String get emailSignInBody =>
      'We email you a 6-digit code. A first sign-in creates your account.';

  @override
  String get emailAddress => 'Email';

  @override
  String get emailAddressHint => 'name@example.com';

  @override
  String get emailAddressInvalid => 'Check the email address.';

  @override
  String get sendEmailCode => 'Send code';

  @override
  String get sendingEmailCode => 'Sending the code';

  @override
  String emailCodeBody(String email) {
    return 'Enter the 6-digit code sent to $email.';
  }

  @override
  String get emailCode => '6-digit code';

  @override
  String get verifyEmailCode => 'Sign in';

  @override
  String get resendEmailCode => 'Send a new code';

  @override
  String resendEmailCodeIn(int seconds) {
    return 'You can ask for a new code in $seconds s';
  }

  @override
  String get changeEmailAddress => 'Change email address';

  @override
  String accountRateLimited(int seconds) {
    return 'Too many requests. Try again in $seconds s.';
  }

  @override
  String get accountRateLimitedLater =>
      'Too many requests. Try again in a moment.';

  @override
  String get accountCodeRefused =>
      'The code is wrong or has expired. Check it or ask for a new one.';

  @override
  String get accountAddressRefused =>
      'We cannot send a code to this address. Check the email address.';

  @override
  String get signingIn => 'Signing in';

  @override
  String get signedIn => 'Signed in';

  @override
  String get signOut => 'Sign out';

  @override
  String get signingOut => 'Signing out';

  @override
  String get accountOffline =>
      'Couldn\'t reach the server. Check your internet connection.';

  @override
  String get accountMisconfigured =>
      'Sign-in isn\'t set up correctly in this app, so you can\'t sign in.';

  @override
  String get accountRejected => 'Sign-in was refused. Please try again.';

  @override
  String get accountSection => 'Account';

  @override
  String get displaySection => 'Display';

  @override
  String get themeTitle => 'Theme';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String cardCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString cards',
      one: '1 card',
    );
    return '$_temp0';
  }

  @override
  String todayCount(String count) {
    return 'To review $count';
  }

  @override
  String get searchCards => 'Search cards';

  @override
  String noCardMatches(String search) {
    return 'No card matches ‘$search’';
  }

  @override
  String get saveAndNext => 'Save and next card';

  @override
  String get deleteCardTitle => 'Delete this card?';

  @override
  String get deleteCardBody => 'Its study history is deleted with it.';

  @override
  String get unsyncedChangesTitle => 'Sign out without syncing?';

  @override
  String get unsyncedChangesBody =>
      'Changes that aren\'t synced are deleted from this device, and your other devices won\'t have them either.';

  @override
  String get signOutAnyway => 'Sign out anyway';

  @override
  String get dataNotCleared =>
      'Couldn\'t delete this device\'s data. It\'s deleted when another account signs in.';

  @override
  String get deleteAccount => 'Delete account';

  @override
  String get deleteAccountTitle => 'Delete your account?';

  @override
  String get deleteAccountStoreNote =>
      'Deleting your account does not cancel your store subscription. The store keeps billing you until you cancel it there.';

  @override
  String get deleteAccountBody =>
      'Your notes, cards and study history are deleted from the server and this device, while notes others copied stay. The email, Google or Apple account you sign in with isn\'t affected.';

  @override
  String get deletingAccount => 'Deleting account';

  @override
  String get deleteAccountRejected =>
      'Couldn\'t delete your account. Try again.';

  @override
  String get syncSyncing => 'Syncing';

  @override
  String get syncSynced => 'Synced';

  @override
  String get syncOffline => 'Offline · syncs when connected';

  @override
  String get syncFailed => 'Couldn\'t sync';

  @override
  String get syncIncomplete => 'Couldn\'t sync some changes';

  @override
  String get syncRetry => 'Try again';

  @override
  String get photoTargetTitle => 'Add to';

  @override
  String get photoCamera => 'Take photo';

  @override
  String get photoAlbum => 'Choose from album';

  @override
  String get photoAccessDenied =>
      'The app isn\'t allowed to use the camera or your photos. Allow it in Settings.';

  @override
  String get cameraUnavailable =>
      'Couldn\'t open the camera. Choose a photo from your album.';

  @override
  String get openSettings => 'Open Settings';

  @override
  String get settingsNotOpened =>
      'Couldn\'t open Settings. Allow it in the Settings app.';

  @override
  String get photoThumbnail => 'Your photo';

  @override
  String get extractingTitle => 'Making your cards';

  @override
  String get extractingNote =>
      'Your photo is used only to make cards and isn\'t kept on the server';

  @override
  String makingShowCards(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'See $count cards now',
      one: 'See 1 card now',
    );
    return '$_temp0';
  }

  @override
  String photoCardsShared(int count, int shared) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards',
      one: '1 card',
    );
    return '$_temp0, $shared merged with another photo\'s';
  }

  @override
  String readingTitle(int read, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'Read $read of $total photos',
      one: 'Read $read of 1 photo',
    );
    return '$_temp0';
  }

  @override
  String readingFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Couldn\'t read $count photos',
      one: 'Couldn\'t read 1 photo',
    );
    return '$_temp0';
  }

  @override
  String photosLeftToday(int count) {
    return 'You can read $count more today, so only the first $count will be read.';
  }

  @override
  String photosLeftThisMonth(int count) {
    return 'You can read $count more this month, so only the first $count will be read.';
  }

  @override
  String photoNumber(int number) {
    return 'Photo $number';
  }

  @override
  String get photoWaiting => 'Waiting';

  @override
  String get photoReading => 'Reading';

  @override
  String get photoDrop => 'Remove';

  @override
  String get addPhotos => 'Add more photos';

  @override
  String get discardImportTitle => 'Discard the cards found?';

  @override
  String discardImportBody(int count, String period) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The $count cards found will be lost.',
      one: 'The 1 card found will be lost.',
    );
    String _temp1 = intl.Intl.selectLogic(period, {
      'day': 'today\'s',
      'month': 'this month\'s',
      'other': 'your',
    });
    return '$_temp0 Reading the photos again uses $_temp1 photo limit again.';
  }

  @override
  String get discardImport => 'Discard';

  @override
  String get navigateBack => 'Back';

  @override
  String get photoImportBusy =>
      'Photos are still being read. You can start a new import once they\'re done.';

  @override
  String importBarReading(int read, int total) {
    return 'Reading photos $read/$total';
  }

  @override
  String importBarReady(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Review $count cards',
      one: 'Review 1 card',
    );
    return '$_temp0';
  }

  @override
  String importBarPaused(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Resume reading $count photos',
      one: 'Resume reading 1 photo',
    );
    return '$_temp0';
  }

  @override
  String resumeImportTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Resume reading $count photos?',
      one: 'Resume reading 1 photo?',
    );
    return '$_temp0';
  }

  @override
  String get resumeImportBody => 'Photos already read aren\'t sent again.';

  @override
  String get resumeImport => 'Resume';

  @override
  String photoView(int number) {
    return 'View photo $number';
  }

  @override
  String photoViewerTitle(int current, int total) {
    return 'Original photo $current of $total';
  }

  @override
  String get duplicateSkip => 'Skip';

  @override
  String get duplicateMergeBack => 'Merge back';

  @override
  String get duplicateAddNew => 'Add as new';

  @override
  String get pickAnother => 'Choose another photo';

  @override
  String get retry => 'Try again';

  @override
  String get extractionOffline =>
      'You\'re offline. Check your connection and try again.';

  @override
  String get photoRefused =>
      'This photo can\'t be sent. Retake it or choose another.';

  @override
  String get noCardsFound =>
      'No cards found. Try a brighter, straighter photo.';

  @override
  String get accountSuspended =>
      'This account is suspended. Write to sauce@garam.sh with any questions.';

  @override
  String dailyLimitReachedOf(int limit) {
    String _temp0 = intl.Intl.pluralLogic(
      limit,
      locale: localeName,
      other: '$limit pages',
      one: '1 page',
    );
    return 'You\'ve used all $_temp0 for today.\nYou can use more tomorrow.';
  }

  @override
  String monthlyLimitReachedOf(int limit) {
    String _temp0 = intl.Intl.pluralLogic(
      limit,
      locale: localeName,
      other: '$limit pages',
      one: '1 page',
    );
    return 'You\'ve used all $_temp0 for this month.\nYou can use more on the 1st of next month.';
  }

  @override
  String get modelFailed =>
      'Couldn\'t read the cards. Please try again in a moment.';

  @override
  String get signInRequired =>
      'You need to sign in. Sign in again from Settings.';

  @override
  String get extractionUnavailable =>
      'Can\'t make cards from photos right now. Add them by hand or from an Excel or CSV file.';

  @override
  String get serviceFailed =>
      'Can\'t make cards from photos right now. Please try again in a moment.';

  @override
  String get photoUnreadable =>
      'Couldn\'t read this photo. Choose another one.';

  @override
  String get photoNotKept =>
      'Couldn\'t keep this photo on the device. Check the free space and choose it again.';

  @override
  String get deckDeleted => 'This note was deleted. Choose another note.';

  @override
  String get browse => 'Public notes';

  @override
  String get publish => 'Publish';

  @override
  String get unpublish => 'Make private';

  @override
  String get publishNeedsNetwork => 'Available when you\'re online';

  @override
  String get publicChip => 'Public';

  @override
  String get searchPublicDecks => 'Search names and descriptions';

  @override
  String get sortNewest => 'Newest';

  @override
  String get sortMostUsed => 'Most used';

  @override
  String get sortTitle => 'Sort';

  @override
  String get deckSubject => 'Subject';

  @override
  String deckSubjectName(String subject) {
    String _temp0 = intl.Intl.selectLogic(subject, {
      'english': 'English',
      'otherLanguage': 'Other languages',
      'science': 'Science',
      'historySociety': 'History and society',
      'korean': 'Korean',
      'other': 'Other',
    });
    return '$_temp0';
  }

  @override
  String get everySubject => 'All subjects';

  @override
  String get noDeckOfSubject => 'No notes on this subject yet';

  @override
  String get showEverySubject => 'Show all subjects';

  @override
  String get deckSubjectMissing => 'Choose a subject';

  @override
  String get changeDeckSubject => 'Change subject';

  @override
  String get deckSubjectChanged => 'Subject changed';

  @override
  String publicDeckOwner(String name) {
    return '$name';
  }

  @override
  String officialDecks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes by knowno',
      one: '1 note by knowno',
    );
    return '$_temp0';
  }

  @override
  String publicDeckUserCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString';
  }

  @override
  String get publicDeckInUse => 'using it';

  @override
  String publicDeckUsers(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString using it';
  }

  @override
  String get noPublicDecks => 'No public notes yet';

  @override
  String get noPublicDecksLine => 'Publish one of yours to be the first';

  @override
  String get browseFailed => 'Couldn\'t load public notes';

  @override
  String get browseOffline => 'You\'re offline';

  @override
  String get browseOfflineLine => 'Public notes appear once you\'re connected';

  @override
  String get loading => 'Loading';

  @override
  String get sharingOffline =>
      'You\'re offline. Check your connection and try again.';

  @override
  String get sharingRejected =>
      'The request was refused. Sign in again from Settings and try again.';

  @override
  String get sharingFailed =>
      'Can\'t do that right now. Please try again in a moment.';

  @override
  String get deckNoLongerPublic => 'This note is no longer public.';

  @override
  String get copyToMyDecks => 'Add to my notes';

  @override
  String previewFirstCards(int shown, int total) {
    return 'First $shown of $total cards';
  }

  @override
  String get reportDeck => 'Report note';

  @override
  String get reportCardMenu => 'Report a card';

  @override
  String get reportCardPick => 'Which card?';

  @override
  String get reportCardNext => 'Next';

  @override
  String get reportCardReason => 'Why are you reporting this card?';

  @override
  String get reportCardSent =>
      'What the chosen card says is sent with your report.';

  @override
  String get reportConfirm => 'Report';

  @override
  String get blockUser => 'Block this user';

  @override
  String get reportTitle => 'Why are you reporting this note?';

  @override
  String get reportInappropriate => 'Inappropriate content';

  @override
  String get reportSpam => 'Spam';

  @override
  String get reportCopyright => 'Copyright infringement';

  @override
  String get reportWrong => 'Wrong content';

  @override
  String get reportOther => 'Other';

  @override
  String get reportSexual => 'Sexual content or child safety';

  @override
  String get reported => 'Reported. We\'ll review it.';

  @override
  String get alreadyReported => 'You\'ve already reported this note.';

  @override
  String aiHiddenWhy(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'spam': 'After reports, an AI hid this note as spam.',
      'ad': 'After reports, an AI hid this note as an ad.',
      'other': 'After reports, an AI hid this note.',
    });
    return '$_temp0';
  }

  @override
  String get aiHiddenAppeal => 'Ask a person to review';

  @override
  String get aiHiddenPending => 'A person is reviewing your appeal.';

  @override
  String get aiHiddenUpheld => 'A person reviewed it and kept the note hidden.';

  @override
  String blockTitle(String name) {
    return 'Block $name?';
  }

  @override
  String get blockBody => 'Their notes will no longer appear in public notes.';

  @override
  String get block => 'Block';

  @override
  String blocked(String name) {
    return 'Blocked $name.';
  }

  @override
  String get copyAsNewDeck => 'As a new note';

  @override
  String get copyIntoExistingDeck => 'Into a note';

  @override
  String copyNewDeckHint(String name) {
    return 'Creates the note \"$name\" with every card.';
  }

  @override
  String get copyTargetDeck => 'Note';

  @override
  String get copyDuplicates => 'Cards already in the note';

  @override
  String get copyConfirm => 'Add';

  @override
  String copiedCards(String deck, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Added $countString cards to \"$deck\"',
      one: 'Added 1 card to \"$deck\"',
      zero: 'No new cards for \"$deck\"',
    );
    return '$_temp0';
  }

  @override
  String publishTitle(String name) {
    return 'Publish \"$name\"';
  }

  @override
  String get displayName => 'Public name';

  @override
  String get displayNameHelp =>
      'Shown with your public notes. Your email is never shown.';

  @override
  String get displayNameLength => 'Use 2 to 20 characters';

  @override
  String get displayNameReserved =>
      'You can\'t use this name. Enter another one.';

  @override
  String get deckDescription => 'Description (optional)';

  @override
  String deckDescriptionTooLong(int max) {
    return 'Use at most $max characters';
  }

  @override
  String get publishAgreement =>
      'I won\'t publish inappropriate or copyrighted content';

  @override
  String get publishConfirm => 'Publish';

  @override
  String get published => 'Note published';

  @override
  String get unpublished => 'Note is private again';

  @override
  String get publicationChecking => 'Checking';

  @override
  String get publicationHeld => 'In review';

  @override
  String get publicationRefused => 'Not published';

  @override
  String get publicationCheckingWhy => 'We\'re checking this note';

  @override
  String get publicationHeldWhy =>
      'An admin reviews this note before it goes public';

  @override
  String get publicationRefusedWhy =>
      'This note has content that can\'t be public, so fix it and publish again';

  @override
  String findingPlace(String place) {
    String _temp0 = intl.Intl.selectLogic(place, {
      'name': 'Note name',
      'description': 'Description',
      'front': 'Front',
      'back': 'Back',
      'other': 'Note',
    });
    return '$_temp0';
  }

  @override
  String findingCategory(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'resident_number': 'Looks like a resident registration number',
      'account': 'Looks like an account number',
      'phone': 'Looks like a phone number',
      'link': 'Has a link or an address',
      'kakao_id': 'Has a messenger ID',
      'contact': 'Asks people to get in touch',
      'repeat': 'Repeats the same promotion',
      'term': 'Has a word that can\'t be public',
      'other': 'Can\'t be public',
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
  String get noCardsTitle => 'Make your first card?';

  @override
  String get addCardsInDecks => 'Add cards in a note';

  @override
  String get emptyHomeTitle => 'Shall we make your first note?';

  @override
  String get createManually => 'Enter by hand';

  @override
  String get browsePublicDecks => 'Browse public notes';

  @override
  String get newDeckTitle => 'Create a note';

  @override
  String consentNotice(String terms, String privacy) {
    return 'By continuing, you agree to the $terms and the $privacy.';
  }

  @override
  String get termsOfService => 'Terms of Service';

  @override
  String get privacyPolicy => 'Privacy Policy';

  @override
  String get linkNotOpened => 'Couldn\'t open the link. Please try again.';

  @override
  String get tabRecord => 'Analysis';

  @override
  String get tabsLabel => 'Tabs';

  @override
  String get searchDecks => 'Search notes';

  @override
  String noDeckMatches(String search) {
    return 'No note matches ‘$search’';
  }

  @override
  String get searchOtherWords => 'Try other words';

  @override
  String get clearSearch => 'Clear search';

  @override
  String deckMastered(int cards, String count) {
    final intl.NumberFormat cardsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String cardsString = cardsNumberFormat.format(cards);

    return '$count of $cardsString mastered';
  }

  @override
  String deckLearning(int cards, String count) {
    final intl.NumberFormat cardsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String cardsString = cardsNumberFormat.format(cards);

    return '$count of $cardsString in progress';
  }

  @override
  String deckProgressCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString';
  }

  @override
  String deckRowCards(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString cards',
      one: '1 card',
    );
    return '$_temp0';
  }

  @override
  String progressSemantics(int mastered, int learning, int fresh) {
    return '$mastered mastered, $learning learning, $fresh new';
  }

  @override
  String get searchCardsAction => 'Search cards';

  @override
  String get closeSearch => 'Close search';

  @override
  String cardBackShown(String front, String back) {
    return '$front, back $back';
  }

  @override
  String moreRows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'rows',
      one: 'row',
    );
    return '$count more $_temp0';
  }

  @override
  String streakDays(int days) {
    return '$days-day streak';
  }

  @override
  String get dayToday => 'Today';

  @override
  String studyDay(String date, int count) {
    return '$date $count';
  }

  @override
  String get photoBeingRead => 'Reading the photo';

  @override
  String get photoFailed => 'Not read';

  @override
  String get sourcePhotos => 'Original photo';

  @override
  String get makingFailedTitle => 'Couldn\'t make cards';

  @override
  String get photoUnread => 'Couldn\'t read this photo';

  @override
  String get makingFailedBody => 'Please try again in a moment';

  @override
  String get nothingToLearnTitle => 'Found nothing to learn';

  @override
  String get nothingToLearnBody => 'Choose a photo with clear writing';

  @override
  String get photoTakeFailedTitle => 'Couldn\'t get a photo';

  @override
  String get photoNotCounted => 'It didn\'t use up a photo';

  @override
  String get photoCut => 'There was a lot here, so only some cards were made';

  @override
  String unreadPlaces(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'There are $count spots we couldn\'t read',
      one: 'There is 1 spot we couldn\'t read',
    );
    return '$_temp0';
  }

  @override
  String get unreadNothing =>
      'Retake it so the writing is clear,​ or write the cards yourself';

  @override
  String get unreadNothingPdf =>
      'Choose a page with clearer writing,​ or write the cards yourself';

  @override
  String get unreadRetake => 'Retake it so the writing is clear';

  @override
  String get unreadRetakePdf => 'Choose a page with clearer writing';

  @override
  String unreadOnPhotos(String numbers) {
    return 'Unread writing in photos: $numbers';
  }

  @override
  String unreadOnPhotosMore(String numbers, int count) {
    return 'Unread writing in photos: $numbers and $count more';
  }

  @override
  String unreadOnPages(String numbers) {
    return 'Unread writing on pages: $numbers';
  }

  @override
  String unreadOnPagesMore(String numbers, int count) {
    return 'Unread writing on pages: $numbers and $count more';
  }

  @override
  String get unreadWrite => 'Type it in';

  @override
  String get unreadTitle => 'Unread spot';

  @override
  String get unreadBody => 'Makes more cards from what you type';

  @override
  String get unreadField => 'What the photo says';

  @override
  String get unreadMake => 'Make cards';

  @override
  String get refineShorter => 'Shorter';

  @override
  String get refineSplit => 'Split';

  @override
  String get refineMore => 'More';

  @override
  String get refineInWords => 'Ask';

  @override
  String get refineAskBody => 'Say what you want changed';

  @override
  String get refineAskField => 'What to change';

  @override
  String get refineAskHint => 'e.g. Add the English terms too';

  @override
  String get refineAskSend => 'Change cards';

  @override
  String get refineMoreFrom => 'Make more from';

  @override
  String get refining => 'Changing cards';

  @override
  String get refiningShorter => 'Making cards shorter';

  @override
  String get refiningSplit => 'Splitting cards';

  @override
  String get refiningMore => 'Making more cards';

  @override
  String get refineStop => 'Stop';

  @override
  String refinedShorter(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Made $count cards shorter',
      one: 'Made 1 card shorter',
    );
    return '$_temp0';
  }

  @override
  String refinedSplit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Split $count cards',
      one: 'Split 1 card',
    );
    return '$_temp0';
  }

  @override
  String refinedMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Made $count more cards',
      one: 'Made 1 more card',
    );
    return '$_temp0';
  }

  @override
  String refinedChanged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Changed $count cards',
      one: 'Changed 1 card',
    );
    return '$_temp0';
  }

  @override
  String refinedLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Left out $count cards',
      one: 'Left out 1 card',
    );
    return '$_temp0';
  }

  @override
  String get refinedAsAsked => 'Changed as you asked';

  @override
  String refineOvertaken(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Kept $count cards you edited meanwhile',
      one: 'Kept 1 card you edited meanwhile',
    );
    return '$_temp0';
  }

  @override
  String refineNotDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Couldn\'t change $count cards',
      one: 'Couldn\'t change 1 card',
    );
    return '$_temp0';
  }

  @override
  String get refineFailed => 'Couldn\'t change them just now';

  @override
  String get refineBusy =>
      'The last request hasn\'t finished yet. Try again in a minute or two';

  @override
  String get refineMoreFailed => 'Couldn\'t make more just now';

  @override
  String get refineNothing => 'Nothing to change';

  @override
  String get refineNoMore => 'Found nothing more to make';

  @override
  String get refineTooLong => 'The cards are too long to change';

  @override
  String get refineSetExpired => 'These cards are too old to change';

  @override
  String get refineRateLimited => 'You have used up today\'s changes';

  @override
  String get refineUnavailable => 'Cards can\'t be changed right now';

  @override
  String get refineUsedUp => 'These cards can\'t be refined any more';

  @override
  String get refineUsedUpBody => 'Tap a card to edit it yourself';

  @override
  String importAddShort(int count) {
    return 'Add $count';
  }

  @override
  String get importLeftOut => 'Not added';

  @override
  String get importPutBack => 'Include';

  @override
  String get importChanged => 'Just changed';

  @override
  String get importEditHint => 'Tap to edit';

  @override
  String importTitleSoFar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards so far',
      one: '1 card so far',
    );
    return '$_temp0';
  }

  @override
  String importTitleCards(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Made $count cards',
      one: 'Made 1 card',
    );
    return '$_temp0';
  }

  @override
  String importDeck(String name) {
    return 'Adds to the note $name';
  }

  @override
  String importNewDeck(String name) {
    return 'Adds to $name';
  }

  @override
  String importAdd(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count cards',
      one: 'Add 1 card',
    );
    return '$_temp0';
  }

  @override
  String importSection(String topic, int count) {
    return '$topic $count';
  }

  @override
  String importIdentifySection(String topic) {
    return 'Identify · $topic';
  }

  @override
  String get importForward => 'Word on the front';

  @override
  String get importBackward => 'Meaning on the front';

  @override
  String get importBoth => 'Both ways';

  @override
  String get importFirstSense => 'First meaning only';

  @override
  String get importShowPos => 'Show labels';

  @override
  String get importShowPronunciation => 'Show pronunciation';

  @override
  String get importShowExtras => 'Show synonyms and more';

  @override
  String get importSwap => 'Swap front and back';

  @override
  String get importDropSection => 'Leave out this group';

  @override
  String get importKeepSection => 'Include this group';

  @override
  String importInclude(String front) {
    return 'Include $front';
  }

  @override
  String get importRemove => 'Remove';

  @override
  String get importInDeck => 'Already in the note';

  @override
  String get editTitle => 'Edit card';

  @override
  String get editFront => 'Front';

  @override
  String get editBack => 'Back';

  @override
  String get editSenses => 'Meanings';

  @override
  String editSense(int number) {
    return 'Meaning $number';
  }

  @override
  String editKeepSense(int number) {
    return 'Include meaning $number';
  }

  @override
  String editMoveSense(int number) {
    return 'Meaning $number menu';
  }

  @override
  String get editDone => 'Done';

  @override
  String coachStep(int step, int total) {
    return 'How to use, step $step of $total';
  }

  @override
  String get coachNext => 'Next';

  @override
  String get coachStart => 'Start';

  @override
  String get settingsStudy => 'Study';

  @override
  String get discardCardTitle => 'Discard this card?';

  @override
  String get discardCardBody => 'What you typed won\'t be saved.';

  @override
  String get discardCard => 'Discard';

  @override
  String get keepWriting => 'Keep writing';

  @override
  String get spreadsheetPick => 'Excel or CSV file';

  @override
  String get spreadsheetStartTitle => 'Add cards from a file';

  @override
  String get spreadsheetStartBody =>
      'Each row of an Excel (.xlsx) or CSV file becomes a card. Files up to 5 MB and 1,000 rows are read.';

  @override
  String get spreadsheetChoose => 'Choose file';

  @override
  String get spreadsheetReading => 'Reading';

  @override
  String get spreadsheetAnother => 'Another file';

  @override
  String get spreadsheetReviewTitle => 'Review cards';

  @override
  String get spreadsheetColumns => 'Columns';

  @override
  String get spreadsheetSheet => 'Sheet';

  @override
  String get spreadsheetLabelColumn => 'Label';

  @override
  String get spreadsheetExampleColumn => 'Example';

  @override
  String get spreadsheetNoColumn => 'None';

  @override
  String get spreadsheetHeaderRow => 'First row is a header';

  @override
  String get spreadsheetDistinct => 'Choose a different column for each field';

  @override
  String get spreadsheetExcludeAll => 'Leave all out';

  @override
  String get spreadsheetSelectAll => 'Select all';

  @override
  String spreadsheetRow(int row) {
    return 'Row $row';
  }

  @override
  String spreadsheetRowCard(int row, String front) {
    return 'Row $row $front';
  }

  @override
  String spreadsheetSkipped(int count) {
    return '$count rows with an empty front or back are skipped';
  }

  @override
  String spreadsheetTooLong(String rows, int limit) {
    return '$rows left out: a cell is over $limit characters';
  }

  @override
  String spreadsheetRowsMore(String rows, int count) {
    return '$rows and $count more';
  }

  @override
  String get spreadsheetDuplicateStored => 'Already in this note';

  @override
  String spreadsheetDuplicateRow(int earlier) {
    return 'Same front as row $earlier';
  }

  @override
  String get spreadsheetLeaveOut => 'Leave out';

  @override
  String get spreadsheetAddAnyway => 'Add anyway';

  @override
  String get spreadsheetDiscardTitle => 'Discard the cards read?';

  @override
  String get spreadsheetDiscardBody => 'Unsaved cards will be lost.';

  @override
  String get spreadsheetWrongType => 'Choose an .xlsx or .csv file';

  @override
  String get spreadsheetTooLarge =>
      'The file is over 5 MB. Split it and choose it again.';

  @override
  String get spreadsheetNotUtf8 =>
      'The CSV could not be read. Save it as UTF-8 CSV and choose it again.';

  @override
  String get spreadsheetUnreadable =>
      'The file could not be read. Save it again in Excel and choose it.';

  @override
  String get spreadsheetTooManyRows =>
      'The file has over 1,000 rows. Split it and choose it again.';

  @override
  String get spreadsheetNotRead =>
      'The file could not be read. Choose it again.';

  @override
  String get tabHome => 'Home';

  @override
  String homeCards(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString cards',
      one: '1 card',
    );
    return '$_temp0';
  }

  @override
  String get studyThisDeckPlain => 'Study this note';

  @override
  String cardsHeading(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Cards $countString';
  }

  @override
  String deckMasteredShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString learned';
  }

  @override
  String get notesActions => 'Notes menu';

  @override
  String previousCardLabel(
    String answer,
    String front,
    String back,
    String changed,
  ) {
    String _temp0 = intl.Intl.selectLogic(changed, {
      'yes': '. Changed',
      'other': '',
    });
    return 'Card just seen, $answer. Front: $front. Back: $back$_temp0';
  }

  @override
  String get coachPrevious => 'Back';

  @override
  String get tabNotes => 'Notes';

  @override
  String weekDayMet(String day) {
    return '$day: goal met';
  }

  @override
  String weekDayPartly(String day, int goal, int finished) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$goal cards',
      one: '1 card',
    );
    return '$day: $finished of $_temp0';
  }

  @override
  String weekDayRest(String day) {
    return '$day: no cards to study';
  }

  @override
  String weekDayMissed(String day) {
    return '$day: not studied';
  }

  @override
  String get assistantOpen => 'Chat with Malangi';

  @override
  String get assistantFirstNote => 'Make your first note with Malangi';

  @override
  String assistantReady(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards ready',
      one: '1 card ready',
    );
    return '$_temp0';
  }

  @override
  String get assistantInviteCards =>
      'Want to turn what you learned today into cards?';

  @override
  String get assistantInviteDone => 'Great work today.';

  @override
  String get assistantInvite => 'Let\'s talk with Malangi';

  @override
  String get assistantName => 'Malangi';

  @override
  String get assistantPast => 'Past chat';

  @override
  String get assistantEmpty => 'What shall we memorise?';

  @override
  String assistantShareLeft(int percent) {
    return '$percent% left today';
  }

  @override
  String get assistantMenu => 'Chat menu';

  @override
  String get assistantClear => 'Clear chat';

  @override
  String get assistantClearTitle => 'Clear the chat?';

  @override
  String get assistantClearBody => 'A cleared chat cannot be brought back.';

  @override
  String get assistantClearConfirm => 'Clear';

  @override
  String get assistantMessageHint => 'Ask Malangi';

  @override
  String get assistantSend => 'Send';

  @override
  String get assistantStop => 'Stop';

  @override
  String get assistantThinking => 'Malangi is thinking';

  @override
  String get assistantMe => 'Me';

  @override
  String get assistantSources => 'Sources';

  @override
  String assistantNewNote(String name) {
    return 'New note · $name';
  }

  @override
  String assistantSelectAll(String title) {
    return 'Select all of $title';
  }

  @override
  String get assistantOtherForm => 'In another form';

  @override
  String get assistantFormText => 'Text';

  @override
  String get assistantFormSenses => 'Word';

  @override
  String get assistantFormCloze => 'Fill in the blank';

  @override
  String get assistantFormTable => 'Table';

  @override
  String get assistantFormImage => 'Photo';

  @override
  String get assistantFormMixed => 'Mixed';

  @override
  String assistantGroupCount(int count, String form) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards',
      one: '1 card',
    );
    return '$_temp0 · $form';
  }

  @override
  String assistantRemake(String title, String form) {
    return 'Make $title again as $form';
  }

  @override
  String assistantAdd(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count cards',
      one: 'Add 1 card',
    );
    return '$_temp0';
  }

  @override
  String assistantChange(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Change $count cards',
      one: 'Change 1 card',
    );
    return '$_temp0';
  }

  @override
  String assistantNoteCards(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards',
      one: '1 card',
    );
    return '$_temp0';
  }

  @override
  String assistantCardsSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards are in the note already',
      one: '1 card is in the note already',
    );
    return '$_temp0';
  }

  @override
  String assistantCardsRefused(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards could not be added',
      one: '1 card could not be added',
    );
    return '$_temp0';
  }

  @override
  String get assistantStopped => 'Stopped.';

  @override
  String get assistantModelError => 'Malangi could not answer. Try again.';

  @override
  String get assistantCut =>
      'The reply was long and stopped midway. Ask Malangi to go on.';

  @override
  String get assistantLimit =>
      'There was a lot to do, so Malangi stopped here. Try again.';

  @override
  String get assistantWaiting =>
      'Still finishing the last message. Sending again in a moment.';

  @override
  String get assistantRateLimited =>
      'You have used today\'s share with Malangi. Talk again tomorrow.';

  @override
  String get assistantBusy =>
      'Still finishing the last message. Try again in a moment.';

  @override
  String get assistantSignIn => 'You were signed out. Sign in again.';

  @override
  String get assistantSuspended =>
      'This account cannot talk with Malangi right now.';

  @override
  String get assistantTooLong =>
      'The chat is too long. Clear it and start again.';

  @override
  String get assistantUnavailable =>
      'Malangi cannot answer now. Try again in a moment.';

  @override
  String get assistantUnreachable =>
      'Could not connect. Check the connection and try again.';

  @override
  String get assistantCommitRefused => 'Could not add the cards.';

  @override
  String get assistantCommitSignIn =>
      'You were signed out, so the cards were not added. Sign in again.';

  @override
  String get assistantCommitFailed =>
      'Could not add the cards. Try again in a moment.';

  @override
  String get assistantNoteNotSynced =>
      'The note has not loaded yet. Try again in a moment.';

  @override
  String assistantFromNote(String name) {
    return 'From the note $name';
  }

  @override
  String get assistantPhotoAttach => 'Attach photos';

  @override
  String get assistantPhotoRemove => 'Remove photo';

  @override
  String assistantPhotos(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos',
      one: '1 photo',
    );
    return '$_temp0';
  }

  @override
  String get assistantUploading => 'Uploading the photos';

  @override
  String get assistantUploadFailed => 'Could not upload the photos. Try again.';

  @override
  String get assistantPhotoPickFailed => 'Could not get the photos. Try again.';

  @override
  String assistantJobProgress(int done, int total) {
    return 'Reading $done of $total photos';
  }

  @override
  String get assistantJobCancel => 'Cancel reading';

  @override
  String assistantJobDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Read all $count photos',
      one: 'Read 1 photo',
    );
    return '$_temp0';
  }

  @override
  String get assistantJobCancelled => 'Cancelled reading the photos';

  @override
  String get clozeHide => 'Hide';

  @override
  String get clozeHideUndo => 'Show again';

  @override
  String get clozeMarkupHint => 'Select a part and tap Hide';

  @override
  String get markupPreview => 'Preview';

  @override
  String get pasteImageFailed => 'Could not get the pasted photo';

  @override
  String get planTitle => 'My plan';

  @override
  String get planFree => 'Free';

  @override
  String get planPlus => 'Plus';

  @override
  String get planPro => 'Pro';

  @override
  String planPhotosUsed(int used, int limit) {
    return '$used/$limit photos used';
  }

  @override
  String planPhotosGone(int limit) {
    String _temp0 = intl.Intl.pluralLogic(
      limit,
      locale: localeName,
      other: '$limit photos',
      one: '1 photo',
    );
    return 'All $_temp0 used';
  }

  @override
  String get planNoLimit => 'No limit';

  @override
  String get planLearnPlus => 'Learn about Plus';

  @override
  String get planManage => 'Manage subscription';

  @override
  String get planRestore => 'Restore purchases';

  @override
  String get planRestoring => 'Restoring purchases';

  @override
  String get planRestored => 'Purchases restored';

  @override
  String get planRestoreNone => 'No purchases to restore';

  @override
  String get planRestoreFailed =>
      'Couldn\'t restore purchases. Please try again.';

  @override
  String get planRefund => 'Ask for a refund';

  @override
  String get planRefundRequested => 'Refund requested';

  @override
  String get planRefundFailed =>
      'Couldn\'t ask for a refund. Please try again.';

  @override
  String get planHelpAppStore =>
      'Cancel in Manage subscription. You can ask Apple for a refund here; Apple decides.';

  @override
  String get planHelpGooglePlay =>
      'Cancel in Manage subscription. You may be refunded even with time left.\nFor a refund, send your order number to sauce@garam.sh. Refunds says when you can get one.';

  @override
  String get planHelpElsewhere =>
      'Cancel or ask for a refund in the store you bought it in.';

  @override
  String get planLoadFailed => 'Could not load';

  @override
  String get plusTitle => '알아몰라 Plus';

  @override
  String plusPhotos(int count) {
    return '$count photos a month';
  }

  @override
  String get plusMorePhotos => 'More photos';

  @override
  String plusPricePerMonth(String price) {
    return '$price per month';
  }

  @override
  String plusPricePerYear(String price) {
    return '$price per year';
  }

  @override
  String get plusMonthly => 'Monthly';

  @override
  String get plusYearly => 'Yearly';

  @override
  String plusWonPerMonth(int amount) {
    final intl.NumberFormat amountNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String amountString = amountNumberFormat.format(amount);

    return 'about ₩$amountString a month';
  }

  @override
  String get plusRenewsMonthly => 'Renews every month, cancel any time';

  @override
  String get plusRenewsYearly => 'Renews every year, cancel any time';

  @override
  String get plusRefundTerms =>
      'Full refund within 7 days if you made no cards from photos';

  @override
  String get plusStart => 'Start Plus';

  @override
  String get plusBuying => 'Paying';

  @override
  String get plusRefunds => 'Refunds';

  @override
  String get plusLoading => 'Loading prices';

  @override
  String get plusPlan => 'Plan';

  @override
  String get plusHeldMonthly => 'Plus monthly';

  @override
  String get plusHeldYearly => 'Plus yearly';

  @override
  String get plusNextPayment => 'Next payment';

  @override
  String plusDate(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateString';
  }

  @override
  String get plusAvailable => 'Available';

  @override
  String plusEnds(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Until $dateString';
  }

  @override
  String get plusPhotosThisMonth => 'Photos this month';

  @override
  String plusPhotosUsed(int used, int limit) {
    return '$used/$limit used';
  }

  @override
  String get plusUnavailable =>
      'You can\'t buy right now.\nPlease try again in a moment.';

  @override
  String get plusPending =>
      'Waiting for the payment to be approved. Your plan changes when it is.';

  @override
  String get plusOwned =>
      'This store account already has a subscription. Restore purchases moves it to this account and turns it off on the account that had it.';

  @override
  String get plusFailed => 'Couldn\'t complete the payment. Please try again.';

  @override
  String get plusStarted => 'Plus started';

  @override
  String get plusStartedSlow =>
      'Payment complete. Your plan may take a moment to update.';

  @override
  String get aiSection => 'AI connection';

  @override
  String get aiLocked => 'Plus only';

  @override
  String get aiConnected => 'Connected AI';

  @override
  String get aiListFailed => 'Couldn\'t load your connections';

  @override
  String get aiPickClaudeNote => 'Works on Claude\'s free plan too';

  @override
  String get aiPickChatGptNote => 'Connect from a computer';

  @override
  String get aiPlusTitle => 'Make cards with AI?';

  @override
  String get aiPlusLine => 'Available with Plus';

  @override
  String get aiPlusAction => 'See Plus';

  @override
  String aiConnectTitle(String ai) {
    return 'Connect $ai';
  }

  @override
  String get aiClaudeWindow => 'Claude opens a window to confirm';

  @override
  String get aiStepCheckAddress => 'Check the address and press **Continue**';

  @override
  String get aiFilledNote =>
      'Claude notes that the address was filled in by a link';

  @override
  String get aiStepConfirmAdd => 'Press **Confirm and add**';

  @override
  String get aiStepSignIn => 'Press **Connect** and sign in to knowno';

  @override
  String get aiStepOnceMore => 'In knowno, press **Connect** once more';

  @override
  String get aiNotYet =>
      'Not connected yet. Check that you pressed the last Connect';

  @override
  String get aiAlreadyAdded =>
      'If you added it already, press **Connect** for 알아몰라 on Claude\'s plugins screen';

  @override
  String get aiCheck => 'Check connection';

  @override
  String get aiReopenClaude => 'Open Claude again';

  @override
  String get aiByHandLink => 'Window didn\'t open? Add it yourself';

  @override
  String get aiByHandTitle => 'Add it yourself';

  @override
  String get aiCopyStep => 'Copy the address';

  @override
  String get aiCopyAddress => 'Copy address';

  @override
  String get aiAddressCopied => 'Address copied';

  @override
  String get aiAddStep => 'Add it to Claude';

  @override
  String get aiMenuPick =>
      'Under **Add** at the top right, choose **Add custom connector**';

  @override
  String get aiPaste =>
      'Paste the address into **Server URL** and press **Continue**';

  @override
  String get aiWarningNote =>
      'A connector you add yourself shows a yellow notice';

  @override
  String get aiOpenClaude => 'Open Claude';

  @override
  String get aiIfMissing => 'If you don\'t see it, add it on a computer';

  @override
  String get aiLoginStep => 'Sign in to knowno';

  @override
  String get aiLoginConnect => 'In Claude, press **Connect** and sign in';

  @override
  String get aiPictureServerUrl => 'Server URL';

  @override
  String get aiPictureContinue => 'Continue';

  @override
  String get aiPictureConnect => 'Connect';

  @override
  String get aiPictureNotConnected => 'Not connected';

  @override
  String get aiPictureAdd => 'Add';

  @override
  String get aiPictureUpload => 'Upload plugin';

  @override
  String get aiPictureCustom => 'Add custom connector';

  @override
  String get aiComputerTitle => 'Connect from a computer';

  @override
  String get aiComputerHow =>
      'Go to this address and open AI connection in Settings';

  @override
  String get aiClaudeLinked => 'Claude is connected';

  @override
  String aiConnectedOn(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.MMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Connected on $dateString';
  }

  @override
  String get aiCut => 'Disconnect';

  @override
  String aiCutNamed(String name) {
    return 'Disconnect $name';
  }

  @override
  String aiCutTitle(String name) {
    return 'Disconnect $name?';
  }

  @override
  String aiCutWhere(String name) {
    return 'Remove knowno from $name\'s connectors too';
  }

  @override
  String get aiCutConfirm => 'Disconnect';

  @override
  String get aiCutFailed => 'Couldn\'t disconnect. Please try again.';

  @override
  String aiSayHeader(String name) {
    return 'Try saying this in $name';
  }

  @override
  String get aiSayMake => 'Make cards from this';

  @override
  String get aiSayPick => 'Make cards only for what I need to memorize here';

  @override
  String aiSayAdd(String note) {
    return 'Add cards to my $note note';
  }

  @override
  String aiSayFix(String note) {
    return 'Fix the mistakes in my $note note';
  }

  @override
  String get aiCopy => 'Copy';

  @override
  String get aiCopied => 'Copied';

  @override
  String get aiMore => 'Connect more';

  @override
  String get aiClaudeConnect => 'Connect to Claude';

  @override
  String analysisSuggestStuck(String name) {
    return 'You miss $name most often';
  }

  @override
  String analysisSuggestBusy(String day) {
    return 'Most cards are due on $day';
  }

  @override
  String get analysisLearningTitle => 'Still getting to know you';

  @override
  String get analysisLearningBody =>
      'Study more to see the notes you get stuck on';

  @override
  String get analysisStuckTitle => 'Notes you get stuck on';

  @override
  String get analysisStudy => 'Study';

  @override
  String get analysisKnownShare => 'Correct';

  @override
  String analysisPercent(int percent) {
    return '$percent%';
  }

  @override
  String get analysisWrongTitle => 'Cards you often miss';

  @override
  String analysisSeeAll(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'See all $countString';
  }

  @override
  String get analysisWrongSuffix => '× missed';

  @override
  String get analysisRememberedTitle => 'Cards you remember now';

  @override
  String analysisCards(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString';
  }

  @override
  String analysisOfReviewed(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'of $countString learned';
  }

  @override
  String get analysisMasteredLabel => 'Mastered';

  @override
  String get analysisLearningLabel => 'Learning';

  @override
  String get analysisFreshLabel => 'New';

  @override
  String get analysisFading => 'About to be forgotten';

  @override
  String get analysisUpcomingTitle => 'Coming up';

  @override
  String get analysisTomorrow => 'Tmrw';

  @override
  String get analysisUpcomingNone => 'No cards due in the next 7 days';

  @override
  String get analysisStudiedTitle => 'Study days';

  @override
  String get analysisCalendar => 'Calendar';

  @override
  String get analysisLess => 'Less';

  @override
  String get analysisMore => 'More';

  @override
  String get analysisStreakTitle => 'In a row';

  @override
  String analysisDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String analysisBest(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return 'Longest $_temp0';
  }

  @override
  String get analysisWeekTitle => 'This week';

  @override
  String analysisMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String analysisHours(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String analysisMoreThanLast(String time) {
    return '$time more than last week';
  }

  @override
  String analysisLessThanLast(String time) {
    return '$time less than last week';
  }

  @override
  String get analysisSameAsLast => 'Same as last week';

  @override
  String get analysisEmpty => 'Nothing studied yet';

  @override
  String analysisDayCards(String date, int cards) {
    return '$date: $cards';
  }

  @override
  String analysisStudiedSemantics(int weeks, int count) {
    return 'Studied on $count days in the last $weeks weeks';
  }

  @override
  String analysisDayDetail(int cards, String time) {
    return '$cards cards · $time';
  }

  @override
  String get analysisPreviousMonth => 'Previous month';

  @override
  String get analysisNextMonth => 'Next month';

  @override
  String get photosFrom => 'Photos';

  @override
  String gatherTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos',
      one: '1 photo',
    );
    return '$_temp0';
  }

  @override
  String photosAtOnce(int count) {
    return 'Up to $count at a time';
  }

  @override
  String get photoOneAtOnce => '1 at a time';

  @override
  String photoTurnsLeftMonth(int count) {
    return '$count left this month';
  }

  @override
  String photoTurnsLeftToday(int count) {
    return '$count left today';
  }

  @override
  String photosLeftMonth(int count) {
    return '$count left this month';
  }

  @override
  String photosLeftDay(int count) {
    return '$count left today';
  }

  @override
  String get photoTurn => 'Rotate';

  @override
  String get photoOrder => 'Drag to reorder';

  @override
  String photoMoveBefore(int number, String particle) {
    return 'Move photo $number earlier';
  }

  @override
  String photoMoveAfter(int number, String particle) {
    return 'Move photo $number later';
  }

  @override
  String photoMoved(int place, int total) {
    return 'Moved to $place of $total';
  }

  @override
  String get gatherAdd => 'Add photos';

  @override
  String get makeCards => 'Make cards';

  @override
  String makeCardsOf(int count) {
    return 'Make cards from $count photos';
  }

  @override
  String get discardPhotosTitle => 'Discard these photos?';

  @override
  String discardPhotosBody(int count) {
    return 'You\'ll have to choose $count photos again.';
  }

  @override
  String get photosUsedUpMonth => 'You\'ve used this month\'s photos';

  @override
  String get photosUsedUpDay => 'You\'ve used today\'s photos';

  @override
  String get photosMoreWithPlus => 'Subscribe to Plus to use more';

  @override
  String get photosOneFree => 'The free plan takes one photo';

  @override
  String get photosSeveralPlus => 'Plus lets you choose several';

  @override
  String get photosOneOnly => 'You can choose one photo';

  @override
  String get pagesOneFree => 'The free plan takes one PDF page';

  @override
  String get pagesSeveralPlus => 'Plus lets you choose several pages';

  @override
  String get pagesOneOnly => 'You can choose one PDF page';

  @override
  String get allowanceUnread =>
      'Couldn\'t check how many you have left. Try again.';

  @override
  String photosBackOn(DateTime day) {
    final intl.DateFormat dayDateFormat = intl.DateFormat.MMMMd(localeName);
    final String dayString = dayDateFormat.format(day);

    return 'Available again on $dayString';
  }

  @override
  String get photosBackTomorrow => 'Available again tomorrow';

  @override
  String get pdfFrom => 'PDF file';

  @override
  String get pagesTitle => 'Choose pages';

  @override
  String pagesOf(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return '$name, $_temp0';
  }

  @override
  String pagesAtOnce(int count) {
    return 'Up to $count pages at a time';
  }

  @override
  String get pagesOne => 'You can choose 1 page';

  @override
  String pagesLeftMonth(int count) {
    return '$count pages left this month';
  }

  @override
  String pagesLeftDay(int count) {
    return '$count pages left today';
  }

  @override
  String makeCardsOfPages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return 'Make cards from $_temp0';
  }

  @override
  String pagesPreparing(int done, int total) {
    return 'Preparing $done/$total';
  }

  @override
  String pagesNotDrawn(String pages) {
    return 'Couldn\'t open page $pages. Choose another page.';
  }

  @override
  String pageNumber(int page) {
    return 'Page $page';
  }

  @override
  String pageView(int page) {
    return 'View page $page full screen';
  }

  @override
  String get sourcePdf => 'Original PDF';

  @override
  String pageViewerTitle(int page) {
    return 'Original PDF, page $page';
  }

  @override
  String get pdfNote =>
      'Your file is only used to make cards and isn\'t kept on the server';

  @override
  String pagesReadingTitle(int read, int total) {
    return '$read of $total pages read';
  }

  @override
  String pageBeingRead(int page) {
    return 'Reading page $page';
  }

  @override
  String pageFailed(int page) {
    return 'Couldn\'t read page $page';
  }

  @override
  String pagesFailed(int count) {
    return 'Couldn\'t read $count pages';
  }

  @override
  String importBarReadingPdf(int read, int total) {
    return 'Reading PDF $read/$total';
  }

  @override
  String importBarPausedPdf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count PDF pages',
      one: '1 PDF page',
    );
    return 'Resume reading $_temp0';
  }

  @override
  String resumePdfTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count PDF pages',
      one: '1 PDF page',
    );
    return 'Resume reading $_temp0?';
  }

  @override
  String get resumePdfBody => 'Pages already read won\'t be sent again.';

  @override
  String get pdfActions => 'PDF actions';

  @override
  String get pickAnotherPage => 'Choose another page';

  @override
  String get pickAnotherFile => 'Choose another file';

  @override
  String get nothingToLearnPdf => 'Choose a page with clear text';

  @override
  String discardPdfBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The $count cards found will',
      one: 'The card found will',
    );
    return '$_temp0 be lost. Reading again counts against your limit again.';
  }

  @override
  String pagesLeftToday(int count) {
    return 'You can read $count more today, so only the first $count will be read.';
  }

  @override
  String pagesLeftThisMonth(int count) {
    return 'You can read $count more this month, so only the first $count will be read.';
  }

  @override
  String get pageRefused => 'This page can\'t be sent. Choose another page.';

  @override
  String get pageNotKept =>
      'Couldn\'t keep this page on your device. Check its storage and choose it again.';

  @override
  String get pdfUnavailable =>
      'Can\'t make cards from a PDF right now. Add them yourself or from Excel or CSV.';

  @override
  String get pdfServiceFailed =>
      'Can\'t make cards from a PDF right now. Try again later.';

  @override
  String get refineMoreFromPage => 'Page to make more cards from';

  @override
  String get unreadFieldPdf => 'What the PDF says';

  @override
  String get pdfTooLarge => 'This file is too large';

  @override
  String pdfTooLargeFree(int size, int limit) {
    return 'It\'s $size MB.\nThe free plan opens up to $limit MB';
  }

  @override
  String pdfTooLargePlan(int size, int limit) {
    return 'It\'s $size MB.\nYou can open up to $limit MB';
  }

  @override
  String get pdfPassword => 'This PDF has a password';

  @override
  String get pdfPasswordBody => 'Choose a file without the password';

  @override
  String get pdfUnreadable => 'Couldn\'t open the file';

  @override
  String get pdfUnreadableBody => 'The file may be damaged';

  @override
  String get reread => 'Read again';

  @override
  String get rereadBody =>
      'If the writing was misread, the photo\nis read again and its cards made anew';

  @override
  String get rereadBodyPdf =>
      'If the writing was misread, this page\nis read again and its cards made anew';

  @override
  String get rereading => 'Reading the photo again';

  @override
  String get rereadingPdf => 'Reading the page again';

  @override
  String rereadDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Made $count cards anew',
      one: 'Made 1 card anew',
    );
    return '$_temp0';
  }

  @override
  String get rereadFailed => 'Couldn\'t read it again just now';

  @override
  String get rereadNothing => 'Read it again but found no cards';

  @override
  String get rereadRefused => 'This photo can\'t be read again anymore';

  @override
  String get rereadRefusedPdf => 'This page can\'t be read again anymore';

  @override
  String get rereadUsedUpMonth => 'You have used up this month\'s rereads';

  @override
  String get rereadUsedUpDay => 'You have used up today\'s rereads';

  @override
  String noCardsFromPhotos(String numbers) {
    return 'No cards from photos: $numbers';
  }

  @override
  String noCardsFromPhotosMore(String numbers, int count) {
    return 'No cards from photos: $numbers and $count more';
  }

  @override
  String noCardsFromPages(String numbers) {
    return 'No cards from pages: $numbers';
  }

  @override
  String noCardsFromPagesMore(String numbers, int count) {
    return 'No cards from pages: $numbers and $count more';
  }

  @override
  String get rereadAlready => 'This photo was already read again';

  @override
  String get rereadAlreadyPdf => 'This page was already read again';

  @override
  String get extractionUnavailableUnwritten =>
      'Can\'t make cards from photos right now.';

  @override
  String get pdfUnavailableUnwritten =>
      'Can\'t make cards from a PDF right now.';

  @override
  String get studyKeepGoing => 'Keep studying';

  @override
  String get studyStopToday => 'That\'s all for today';

  @override
  String get goalReachedTitle => 'Today\'s goal met';

  @override
  String get studyMayGoOn => 'You can keep studying if you like';

  @override
  String get backlogDoneTitle => 'Overdue cards done';

  @override
  String get allSeenTitle => 'You\'ve seen every card';

  @override
  String get allSeenNoteTitle => 'You\'ve seen every card\nin this note';

  @override
  String get allSeenTomorrow => 'Your next review is tomorrow';

  @override
  String allSeenLater(DateTime day) {
    final intl.DateFormat dayDateFormat = intl.DateFormat.MMMMd(localeName);
    final String dayString = dayDateFormat.format(day);

    return 'Your next review is $dayString';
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

    return '$finishedString / $goalString';
  }

  @override
  String studyOfCardsSpoken(int cards, int finished) {
    final intl.NumberFormat cardsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String cardsString = cardsNumberFormat.format(cards);
    final intl.NumberFormat finishedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String finishedString = finishedNumberFormat.format(finished);

    return '$finishedString today of $cardsString';
  }

  @override
  String get homeGoal => 'Today\'s goal';

  @override
  String get homeStudied => 'Studied today';

  @override
  String homeAbout(int minutes) {
    return 'About $minutes min';
  }

  @override
  String homeFinished(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString studied';
  }

  @override
  String homeGoalWas(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Goal $countString';
  }

  @override
  String homeDailyTime(String time) {
    return '$time a day';
  }

  @override
  String get homeNoReviews => 'No cards to\nreview today';

  @override
  String get homeRest => 'Resting keeps your streak';

  @override
  String get homeStudy => 'Study';

  @override
  String get accountEmail => 'Email';

  @override
  String get syncTitle => 'Sync';

  @override
  String get aboutTitle => 'About';

  @override
  String get aboutVersion => 'Version';

  @override
  String get planRowPlan => 'Plan';

  @override
  String get planPhotosMonth => 'Photos this month';

  @override
  String get planPhotosDay => 'Photos today';

  @override
  String planPhotosCount(int used, int limit) {
    return '$used/$limit';
  }

  @override
  String get planRenewal => 'Next renewal';

  @override
  String get planPeriod => 'Available';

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

    return 'Until $dateString';
  }

  @override
  String get settingsPastConversation => 'Past chat with Mallang';

  @override
  String get examMode => 'Exam mode';

  @override
  String get examRowOff => 'Set your daily amount by a date';

  @override
  String examDaysLeft(int days) {
    final intl.NumberFormat daysNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String daysString = daysNumberFormat.format(days);

    return '$daysString days until the exam';
  }

  @override
  String examRowOn(String date, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$date, $countString notes';
  }

  @override
  String get examToday => 'Today is the exam';

  @override
  String get examDate => 'Exam date';

  @override
  String examRemaining(int days) {
    final intl.NumberFormat daysNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String daysString = daysNumberFormat.format(days);

    return '$daysString days left';
  }

  @override
  String get examNotes => 'Notes on the exam';

  @override
  String examPerDay(int cards, int minutes) {
    final intl.NumberFormat cardsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String cardsString = cardsNumberFormat.format(cards);
    final intl.NumberFormat minutesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String minutesString = minutesNumberFormat.format(minutes);

    return 'About $cardsString cards and $minutesString min a day';
  }

  @override
  String get examSpread => 'Spread so you remember on the day';

  @override
  String examShortPerDay(int cards) {
    final intl.NumberFormat cardsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String cardsString = cardsNumberFormat.format(cards);

    return 'At $cardsString cards a day';
  }

  @override
  String examShortCovers(int total, int covers) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);
    final intl.NumberFormat coversNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String coversString = coversNumberFormat.format(covers);

    return 'you can see about $coversString of $totalString cards';
  }

  @override
  String examShortForAll(int cards) {
    final intl.NumberFormat cardsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String cardsString = cardsNumberFormat.format(cards);

    return 'All of them takes about $cardsString a day';
  }

  @override
  String get examTurnOn => 'Turn on exam mode';

  @override
  String get examTurnOff => 'Turn off exam mode';

  @override
  String get examPlusTitle => 'Study toward your exam?';

  @override
  String get examPlusLine => 'Available with a 플러스 subscription';

  @override
  String get examPreviousMonth => 'Previous month';

  @override
  String get examNextMonth => 'Next month';

  @override
  String get studyTimeTitle => 'Daily study time';

  @override
  String studyTimeHours(int hours) {
    return '$hours h';
  }

  @override
  String studyTimeMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get studyTimeHourUnit => 'h';

  @override
  String get studyTimeMinuteUnit => 'min';

  @override
  String get studyTimeLess => 'Less';

  @override
  String get studyTimeMore => 'More';

  @override
  String studyTimeType(String time) {
    return '$time, type it';
  }

  @override
  String studyTimeCards(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'About $countString cards';
  }

  @override
  String studyTimeAllCards(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'All $countString cards for today';
  }

  @override
  String get studyTimeTomorrow => 'A new time counts from tomorrow';

  @override
  String get studyTimeByTime => 'Set by time';

  @override
  String studyTimeExamCards(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'About $countString cards a day on average';
  }

  @override
  String studyTimeExamShortCards(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString cards a day';
  }

  @override
  String studyTimeExamDayCards(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'About $countString cards';
  }

  @override
  String get studyTimeEndExamTitle => 'Turn exam mode off?';

  @override
  String studyTimeEndExamLine(String time) {
    return 'Your day becomes $time';
  }

  @override
  String get studyTimeEndExam => 'Turn off';

  @override
  String homeAboutTime(String time) {
    return 'About $time';
  }

  @override
  String homeStretched(String time) {
    return 'Lots to review,​ about $time';
  }

  @override
  String studyTimeAskUp(String time) {
    return 'Study $time a day instead?';
  }

  @override
  String studyTimeAskDown(String time) {
    return 'Ease down to $time a day?';
  }

  @override
  String studyTimeAskLine(int count) {
    return 'About $count cards a day';
  }

  @override
  String studyTimeChange(String time) {
    return 'Change to $time';
  }

  @override
  String studyTimeKeep(String time) {
    return 'Keep $time';
  }
}
