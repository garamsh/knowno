/**
 * What the screen has just done, said for a moment over its foot: a white bar, a lighter blue in
 * the dark, with a thin edge and a soft shadow, so it reads neither as a button nor as the page.
 * [action], one thing to do about it, stands at its end, or under the words over the whole width
 * where the bar is narrow, as at a large text size. Where the bar sits and when it goes is the
 * caller's.
 */
export function Notice({
  said,
  action,
}: {
  said: string;
  action?: { label: string; press: () => void };
}) {
  return (
    <div
      className={`flex max-w-list flex-wrap items-center gap-1 rounded-button border border-notice-line bg-notice p-2 text-secondary text-ink shadow-raised min-[20rem]:flex-nowrap ${action ? "w-full" : ""}`}
    >
      <p role="status" className="min-w-0 grow px-2.5 py-1 break-keep wrap-anywhere">
        {said}
      </p>
      {action && (
        <button
          type="button"
          onClick={action.press}
          className="pressable min-h-tap-target w-full shrink-0 cursor-pointer rounded-field bg-notice-button px-4 font-semibold text-on-notice-button outline-offset-2 outline-ink focus-visible:outline-2 min-[20rem]:w-auto"
        >
          {action.label}
        </button>
      )}
    </div>
  );
}
