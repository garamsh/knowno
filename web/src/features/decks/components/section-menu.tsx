"use client";

import { useEffect, useId, useRef, useState, type KeyboardEvent } from "react";
import { AppIcon } from "@/design/app-icon";
import type { Direction, SectionForm } from "../section-form";

/** What a press of an item does, after which the menu closes unless it [stays] to show more. */
type Press = { pick: () => void; stays?: boolean };

/** One item of the menu: a choice of the direction, a setting turned on or off, or an action. */
type Item = { label: string } & Press &
  ({ role: "menuitemradio" | "menuitemcheckbox"; checked: boolean } | { role: "menuitem" });

/** When the privacy policy that covers a card report takes effect, from which one is offered. */
const cardReportsFrom = Date.parse("2027-01-04T00:00:00+09:00");

/** A section of the list as its menu shows it. */
export type MenuSection = {
  id: string;
  /** Its photo and its topic, where the list has more than one of them. */
  title: string;
  form: SectionForm;
  /** Whether any card has a pronunciation or an extra to show. */
  pronunciations: boolean;
  extras: boolean;
  /** Whether any card is not a table or cloze card, which a swap would leave as it is. */
  swappable: boolean;
  anyIncluded: boolean;
  change: (form: SectionForm) => void;
  toggle: () => void;
};

/**
 * The list's ⋯ menu: how the cards of its one section read, front and back, and, after the heavier
 * rule, "이 묶음 빼기" or "이 묶음 넣기"; with several [sections], each of them first, which shows
 * its own; and last the [retake] of the one photo and, from [cardReportsFrom], the [report] of a made
 * card.
 */
export function SectionMenu({
  noun,
  sections,
  retake,
  report,
  disabled,
}: {
  /** What the sections are of: photos, or pages of a PDF. */
  noun: "사진" | "PDF";
  sections: MenuSection[];
  retake?: { label: string; pick: () => void };
  report?: () => void;
  disabled: boolean;
}) {
  const [open, setOpen] = useState(false);
  const [chosen, setChosen] = useState<string | null>(null);
  // Read as the menu opens, so that a page left open past the day offers the report too.
  const [reportable, setReportable] = useState(false);
  const button = useRef<HTMLButtonElement>(null);
  const menu = useRef<HTMLDivElement>(null);
  const id = useId();
  const section =
    sections.length === 1 ? sections[0] : sections.find((section) => section.id === chosen);
  const groups = section
    ? formItems(section)
    : [
        sections.map((section): Item => ({
          role: "menuitem",
          label: section.title,
          stays: true,
          pick: () => {
            setChosen(section.id);
          },
        })),
      ];
  const last: Item[] = [
    ...(retake ? [{ role: "menuitem" as const, ...retake }] : []),
    ...(report && reportable
      ? [{ role: "menuitem" as const, label: "만든 카드 신고하기", pick: report }]
      : []),
  ];
  if (last.length && chosen === null) groups.push(last);

  function close(refocus: boolean) {
    setOpen(false);
    setChosen(null);
    if (refocus) button.current?.focus();
  }
  // The open menu takes focus on its first item, and closes on a press anywhere outside it.
  useEffect(() => {
    if (!open) return;
    menu.current?.querySelector<HTMLElement>("[role^=menuitem]")?.focus();
    function outside(event: PointerEvent) {
      const target = event.target;
      if (
        target instanceof Node &&
        !menu.current?.contains(target) &&
        !button.current?.contains(target)
      ) {
        setOpen(false);
        setChosen(null);
      }
    }
    document.addEventListener("pointerdown", outside);
    return () => {
      document.removeEventListener("pointerdown", outside);
    };
  }, [open, chosen]);
  function move(event: KeyboardEvent<HTMLDivElement>) {
    const items = Array.from(menu.current?.querySelectorAll<HTMLElement>("[role^=menuitem]") ?? []);
    const at = items.findIndex((item) => item === document.activeElement);
    const step =
      event.key === "ArrowDown"
        ? 1
        : event.key === "ArrowUp"
          ? -1
          : event.key === "Home"
            ? 0
            : null;
    if (event.key === "Escape") {
      // Escape closes the menu alone, never the sheet around it.
      event.preventDefault();
      event.stopPropagation();
      close(true);
    } else if (event.key === "Tab") close(false);
    else if (event.key === "End") {
      event.preventDefault();
      items.at(-1)?.focus();
    } else if (step !== null) {
      event.preventDefault();
      const next = step === 0 ? 0 : (at + step + items.length) % items.length;
      items[next]?.focus();
    }
  }

  return (
    <div className="relative shrink-0">
      <button
        ref={button}
        type="button"
        aria-haspopup="menu"
        aria-expanded={open}
        aria-controls={open ? id : undefined}
        aria-label={`${noun} 작업`}
        disabled={disabled}
        onClick={() => {
          setReportable(Date.now() >= cardReportsFrom);
          setOpen(!open);
          setChosen(null);
        }}
        className="pressable flex size-tap-target items-center justify-center rounded-chip text-ink outline-ink focus-visible:outline-2"
      >
        <AppIcon name="more" />
      </button>
      {open && (
        <div
          ref={menu}
          id={id}
          role="menu"
          aria-label={section && sections.length > 1 ? section.title : `${noun} 작업`}
          onKeyDown={move}
          className="absolute top-full right-0 z-10 mt-1 flex max-h-[70dvh] w-max max-w-[min(18rem,calc(100vw-2*var(--spacing-gutter)))] min-w-56 flex-col overflow-y-auto rounded-chip bg-raised py-1 shadow-raised"
        >
          {groups.map((items, at) => (
            <div key={at} role="group" className={at > 0 ? "border-t-4 border-hairline" : ""}>
              {items.map((item) => (
                <button
                  key={item.label}
                  type="button"
                  role={item.role}
                  aria-checked={item.role === "menuitem" ? undefined : item.checked}
                  tabIndex={-1}
                  onClick={() => {
                    item.pick();
                    if (!item.stays) close(true);
                  }}
                  className="pressable flex min-h-tap-target w-full items-center gap-3 px-4 text-left text-body text-ink focus-visible:bg-brand-tint focus-visible:outline-none"
                >
                  <span aria-hidden className="flex size-small-icon shrink-0 items-center">
                    {item.role !== "menuitem" && item.checked && (
                      <AppIcon name="check" className="size-small-icon" />
                    )}
                  </span>
                  {item.label}
                </button>
              ))}
            </div>
          ))}
        </div>
      )}
    </div>
  );
}

/** The choices and settings of a section's form, then the leaving out of its cards. */
function formItems({
  form,
  pronunciations,
  extras,
  swappable,
  anyIncluded,
  change,
  toggle,
}: MenuSection): Item[][] {
  const groups: Item[][] = [];
  if (form.kind === "vocabulary") {
    const directions: [Direction, string][] = [
      ["forward", "앞면에 단어"],
      ["backward", "앞면에 뜻"],
      ["both", "양쪽 방향 모두"],
    ];
    groups.push(
      directions.map(([direction, label]) => ({
        role: "menuitemradio",
        label,
        checked: form.direction === direction,
        pick: () => {
          change({ ...form, direction });
        },
      })),
    );
    const settings: Item[] = [
      {
        role: "menuitemcheckbox",
        label: "첫 뜻만",
        checked: form.firstSenseOnly,
        pick: () => {
          change({ ...form, firstSenseOnly: !form.firstSenseOnly });
        },
      },
      {
        role: "menuitemcheckbox",
        label: "라벨 표시",
        checked: form.showPos,
        pick: () => {
          change({ ...form, showPos: !form.showPos });
        },
      },
    ];
    if (pronunciations)
      settings.push({
        role: "menuitemcheckbox",
        label: "발음 표시",
        checked: form.showPronunciation,
        pick: () => {
          change({ ...form, showPronunciation: !form.showPronunciation });
        },
      });
    if (extras)
      settings.push({
        role: "menuitemcheckbox",
        label: "유의어 등 표시",
        checked: form.showExtras,
        pick: () => {
          change({ ...form, showExtras: !form.showExtras });
        },
      });
    groups.push(settings);
  } else if (swappable) {
    groups.push([
      {
        role: "menuitemcheckbox",
        label: "앞면과 뒷면 바꾸기",
        checked: form.swapped,
        pick: () => {
          change({ kind: "note", swapped: !form.swapped });
        },
      },
    ]);
  }
  groups.push([
    {
      role: "menuitem",
      label: anyIncluded ? "이 묶음 빼기" : "이 묶음 넣기",
      pick: toggle,
    },
  ]);
  return groups;
}
