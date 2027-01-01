/**
 * 홈's one screen, shared by the page and its skeleton, as the phone draws it: the sky over the
 * ground, in a box at least the height of the screen above the tab bar, less a photo import's bar.
 * The ground takes what is left of that height below 58% of the screen, or its content where that
 * is taller, and the sky the rest, down to its own content; only where the two contents need more
 * than the screen does the box grow past it, which then scrolls, rather than cut either. Under
 * `viewport-fit=cover` the sky runs up behind the status bar, its words in the safe area, and the
 * ground keeps clear of a side's inset. From 1024 px the same screen is the content column's.
 */
export const homeFrame =
  "-mt-6 flex min-h-[calc(100dvh-6rem-var(--photo-import-bar,0px)-env(safe-area-inset-bottom))] flex-col lg:mt-0 lg:min-h-[calc(100dvh-5rem-var(--photo-import-bar,0px))]";

/**
 * The sky: the hero's colour, edge to edge below 1024 px, its words clear of the insets, over the
 * scene behind them; on a small phone (`low`, ADR 0379) 4 px closer to the top.
 */
export const homeSky =
  "relative isolate -mx-gutter flex grow flex-col bg-hero pt-[calc(max(0px,env(safe-area-inset-top)-var(--photo-import-bar,0px))+0.5rem)] pr-[max(var(--spacing-gutter),env(safe-area-inset-right))] pl-[max(var(--spacing-gutter),env(safe-area-inset-left))] text-on-hero max-lg:low:pt-[calc(max(0px,env(safe-area-inset-top)-var(--photo-import-bar,0px))+0.25rem)] lg:mx-0 lg:rounded-t-card lg:px-8 lg:pt-6";

/**
 * The sky's words, centred in what the top bar and the mascot leave; on a small phone (`low`,
 * ADR 0379) 18 px clear of what is above them, with no gap between their lines.
 */
export const homeWords =
  "flex flex-1 flex-col items-center justify-center gap-1 text-center low:gap-0 low:pt-4.5";

/**
 * The mascot's room at the sky's foot: `mascot-hero` and the hill's 32 px, less the 8 its feet
 * stand below the crest, so the mascot ends 24 px over the sky's foot; on the web what it says
 * stands over its head in the room, which grows by it, so the sky gives way rather than cover.
 * On a small phone the mascot, and its room with it, is 68 px (ADR 0379).
 */
export const homeMascotRoom =
  "relative flex min-h-[calc(var(--spacing-mascot-hero)+6*var(--spacing))] shrink-0 flex-col items-center justify-end pb-6 low:min-h-23";

/** The mascot on the crest, centred; nothing else is drawn at its upper right (#721). */
export const homeMascot = "size-mascot-hero low:size-17";

/** Where `HomeGrass` is: on 홈, behind the ground and the tab bar, to the screen's edges below 1024 px. */
export const homeGrass =
  "-inset-x-gutter bottom-[calc(-6rem-env(safe-area-inset-bottom))] lg:inset-x-0 lg:bottom-0";

/** What holds the ground and its grass, which is drawn over the sky's foot. */
export const homeGroundRoom = "relative isolate";

/**
 * The ground: what it shows centred over the actions, clear of a side's inset, at least the
 * frame's height less 58% of the screen; from 1024 px no wider than a phone, centred. On a small
 * phone its gaps are 8 px (ADR 0379).
 */
export const homeGround =
  "flex min-h-[calc(42dvh-6rem-var(--photo-import-bar,0px)-env(safe-area-inset-bottom))] flex-col gap-3 pr-[max(0px,calc(env(safe-area-inset-right)-var(--spacing-gutter)))] pb-4 pl-[max(0px,calc(env(safe-area-inset-left)-var(--spacing-gutter)))] low:gap-2 low:pb-2 lg:mx-auto lg:min-h-[calc(42dvh-5rem-var(--photo-import-bar,0px))] lg:w-full lg:max-w-sm";
