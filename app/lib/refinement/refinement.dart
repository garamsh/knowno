/// The refinement domain: cards sent with a wish, such as making them easier,
/// and what comes back changed, added and left out.
library;

export 'src/failure.dart'
    show
        NothingToRefine,
        RefineBusy,
        RefineFailure,
        RefineLimitReached,
        RefineModelFailed,
        RefineMonthLimitReached,
        RefineNeedsPlan,
        RefineNotOpen,
        RefineOffline,
        RefinePart,
        RefineRateLimited,
        RefineServiceFailed,
        RefineSetExpired,
        RefineSignInRequired,
        RefineSuspended,
        RefineTimedOut,
        RefineTooLarge,
        RefineUnavailable;
export 'src/refine_client.dart'
    show HttpRefineClient, RefineClient, maxRefineSets, refineUrl;
export 'src/refinement.dart'
    show
        AddedCard,
        InWords,
        MakeEasier,
        MakeMore,
        MakeShorter,
        RefineMaterial,
        PhotoMaterial,
        RefineAllowance,
        RefineAsk,
        RefineUse,
        Refinement,
        SplitUp,
        TextMaterial,
        maxAskChars,
        maxMaterialChars,
        refineBatches;
