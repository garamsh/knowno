/**
 * A button's role, as the phone's `AppButtonVariant` ranks the actions on a screen
 * (`design/components.md` §When each is used): the one primary fill, the primary on the hero, the
 * surface beside it, the tonal action beside a list's title or on a white surface, the surface and
 * the tint with no edge where the screen's one raised button is another (`flatTonal` inside a
 * panel), red text, the red fill as the last step of a destructive action, a quiet action in text,
 * one in the accent beside what it acts on (`accentText`), and the quiet way out under a stop card's
 * primary button (`aside`).
 */
export type ButtonVariant =
  | "primary"
  | "onHero"
  | "secondary"
  | "tonal"
  | "flat"
  | "flatTonal"
  | "destructive"
  | "destructiveFinal"
  | "text"
  | "accentText"
  | "aside";

/**
 * A button's size, as the phone's `AppButtonSize`: `cta` for the actions at the foot of a screen
 * or a sheet and `regular` elsewhere, in the `button` type, and `header`, a tap target high in the
 * `label` type, for the action beside a title or in a row. `flat` and `panel` are the flat
 * variants': the body's type on a screen, and `note` in a panel; `row` is `panel` close at the
 * sides, for several short ones in a line. `aside` is `regular`'s height in the body's type at
 * semibold, the phone's `AppButtonVariant.aside`.
 */
export type ButtonSize = "regular" | "cta" | "header" | "flat" | "panel" | "row" | "aside";

/** What takes the edge its fill and radius would give a button (`globals.css`), pressed too. */
const noEdge = "[--edge-colour:transparent] [--edge:0px]";

const fills: Record<ButtonVariant, string> = {
  primary:
    "bg-primary text-on-primary outline-ink disabled:bg-brand-tint disabled:text-muted disabled:opacity-100",
  onHero: "bg-hero-button text-on-hero-button outline-on-hero",
  secondary: "bg-surface text-ink outline-ink",
  tonal: "bg-brand-tint text-accent outline-ink",
  flat: `bg-surface text-ink outline-ink ${noEdge}`,
  flatTonal: `bg-brand-tint text-accent outline-ink ${noEdge}`,
  destructive: "text-dont-know-text outline-ink",
  destructiveFinal: "bg-dont-know-text text-on-dont-know-text outline-ink",
  text: "text-ink outline-ink",
  accentText: "text-accent outline-ink",
  aside: "text-ink-2 outline-ink",
};

/** A filled button's padding across; a text button keeps its words close to its tap target. */
const unfilled = new Set<ButtonVariant>(["destructive", "text", "accentText", "aside"]);

/** Jua sits high in its line: the padding down that leaves as much above a label as under it. */
const levelJua = "pt-3 pb-1.5";

const sizes: Record<ButtonSize, string> = {
  regular: `min-h-button text-button ${levelJua}`,
  cta: `min-h-cta text-button ${levelJua}`,
  header: "min-h-tap-target text-label whitespace-nowrap",
  flat: "min-h-flat-button text-body font-semibold",
  panel: "min-h-tap-target text-note font-semibold",
  row: "min-h-tap-target text-note font-semibold whitespace-nowrap",
  aside: "min-h-button text-body font-semibold",
};

/**
 * A button's height and type alone, for a button whose fill no role names: study's answers on
 * their 안다 and 모른다 tints, which the phone has no button for since it answers by a swipe,
 * drawn at the size the phone's `AppButton` gives a cta, `AppType.button`.
 */
export function buttonSize(size: ButtonSize): string {
  return sizes[size];
}

/**
 * The classes of the one button, for a `<button>`, a link or a label drawn as one: its role's fill
 * and text on the `button` radius, the `field` one in a `row`, its size, the press of `.pressable`,
 * a visible focus ring and the disabled dim. A caller adds only where the button sits — its width,
 * its flex share, its alignment or a margin — never a colour, a size or a padding of its own.
 */
export function buttonClass(variant: ButtonVariant, size: ButtonSize = "regular"): string {
  const shape = size === "row" ? "gap-1 rounded-field" : "gap-2 rounded-button";
  const padding = unfilled.has(variant)
    ? "px-1"
    : size === "row"
      ? "px-2 min-[26rem]:px-2.5"
      : size === "header" || size === "panel"
        ? "px-4"
        : "px-5";
  return `pressable flex items-center justify-center ${shape} text-center break-keep not-disabled:cursor-pointer outline-offset-2 focus-visible:outline-2 has-focus-visible:outline-2 disabled:opacity-50 ${padding} ${buttonSize(size)} ${fills[variant]}`;
}
