/// The deck domain: decks, the cards inside them, and the duplicate rule.
library;

export 'src/appearance_sheet.dart' show showDeckAppearanceSheet;
export 'src/add_cards.dart'
    show
        CardsAdded,
        DuplicateChoice,
        FromFile,
        FromPhoto,
        FromCopy,
        IncomingCard,
        AddSource,
        AddToDeck,
        AddToNewDeck,
        AddTarget,
        mergeBack;
export 'src/audio_block.dart' show playAudio;
export 'src/card_editor_screen.dart' show CardEditorScreen;
export 'src/new_deck_screen.dart' show NewDeck, NewDeckScreen;
export 'src/card_frame.dart'
    show
        BlankCell,
        Cell,
        CellSide,
        FrameProblem,
        PlacedCell,
        TextCell,
        UnknownCell,
        WordAsk,
        WordCell,
        cellsFromSides,
        cellsOf,
        decodeCells,
        encodeCells,
        frameKey,
        frameProblem,
        sidesOf;
export 'src/card_key.dart' show CardKey;
export 'src/markup_span.dart'
    show answerText, clozeAnswers, markupPlain, markupSpan;
export 'src/markup.dart'
    show
        BlankRun,
        BoldRun,
        ClozeRun,
        CodeRun,
        ItalicRun,
        LineBreakRun,
        ListBlock,
        MarkupBlock,
        MarkupEngine,
        MarkupInline,
        MarkupItem,
        MarkupSubList,
        ParagraphBlock,
        TextRun,
        installMarkupEngine,
        markupEngine;
export 'src/card_list.dart'
    show CardBackRow, describeContent, spokenCells, spokenContent;
export 'src/card_template.dart' show isFramed;
export 'src/content.dart'
    show
        AudioContent,
        CardSense,
        ClozeContent,
        Content,
        ImageBox,
        ImageContent,
        OtherLabel,
        PartOfSpeech,
        PartOfSpeechLabel,
        SenseLabel,
        SensesContent,
        TableBlank,
        TableContent,
        TextContent,
        UnsupportedContent,
        audioOf,
        decodeContent,
        encodeContent,
        decodeSense,
        plainText;
export 'src/card_text.dart'
    show CardScroll, cardAlign, cardLines, cardSteps, steppedStyle;
export 'src/content_view.dart'
    show CardFit, ContentView, ShrinkFit, StepFit, contentSpan, sensesSpan;
export 'src/cover.dart'
    show
        Cover,
        autoCoverKey,
        chosenCoverKey,
        coverOf,
        coverOfCards,
        coverOfName;
export 'src/cover_tile.dart' show CoverTile;
export 'src/deck_repository.dart'
    show CardSaved, DeckRepository, DuplicateFront, SaveCardResult;
export 'src/deck_row.dart'
    show DeckLook, DeckRow, DeckTile, publicationLabel, publicationWhy;
export 'src/failure.dart'
    show DeckDeleted, DeckFailure, StorageFailure, UnreadableCard;
export 'src/failure_message.dart'
    show describeFailure, describeProviderError, reportingFailure;
export 'src/name_sheet.dart' show showNameSheet;
export 'src/label_presets.dart'
    show
        deckStorageKeys,
        deckStorageProvider,
        deleteLabelPresets,
        labelOwnerProvider,
        nameLabelPresets;
export 'src/label_presets_screen.dart' show PartOfSpeechPresetsRow;
export 'src/model.dart'
    show
        Card,
        CardId,
        CardSource,
        CheckingDeck,
        DatedCard,
        Deck,
        DeckColor,
        DeckIcon,
        DeckId,
        DeckPublication,
        DeckSelection,
        DeckVisibility,
        HeldDeck,
        PrivateDeck,
        PublicDeck,
        RefusedDeck;
export 'src/providers.dart'
    show
        cardCountsProvider,
        cardsProvider,
        deckProvider,
        deckRepositoryProvider,
        decksProvider;
export 'src/split_card.dart' show SideBuilder, SplitCard;
export 'src/spreadsheet.dart'
    show
        OpenedFile,
        RefusedFile,
        Spreadsheet,
        SpreadsheetRefusal,
        parseSpreadsheet;
export 'src/spreadsheet_import.dart' show importFromSpreadsheet;
export 'src/spreadsheet_pick.dart'
    show SpreadsheetPick, spreadsheetPickProvider;
export 'src/whole_card_view.dart'
    show
        SteppedWholeCardView,
        WholeCardView,
        blankEms,
        cellsToDraw,
        drawnCellsOf,
        faceLength,
        isDrawnWhole;
