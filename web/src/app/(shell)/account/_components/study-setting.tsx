import { Section } from "@/design/section";
import { ReadFailure, readDeckList } from "@/features/decks";
import {
  calendarDate,
  DailyMinutes,
  type MinutesPlan,
  newCards,
  readDailyMinutesSetting,
  readToday,
} from "@/features/study";

type Failure = Parameters<typeof ReadFailure>[0]["failure"];

/**
 * The daily study minutes and what they mean for today's new cards, read on the server over every
 * deck, as the 오늘 page reads its day.
 */
export async function readStudySetting(): Promise<
  { minutes: number; plan: MinutesPlan } | { failure: Failure }
> {
  const [read, today, stored] = await Promise.all([
    readDeckList(),
    readToday(),
    readDailyMinutesSetting(),
  ]);
  if ("failure" in read) return read;
  if ("failure" in today) return today;
  if ("failure" in stored) return stored;
  const { cards } = read.library;
  const { day, timeZone, states, load, startedToday } = today.today;
  return {
    minutes: stored.minutes,
    plan: {
      today: calendarDate(day.start, timeZone),
      load,
      started: startedToday,
      unstarted: newCards(cards, states).length,
    },
  };
}

/**
 * "학습": the daily study minutes' row, in a group of its own, the one place they are changed, or
 * why they cannot be read.
 */
export function StudySetting({
  setting,
}: {
  setting: Awaited<ReturnType<typeof readStudySetting>>;
}) {
  return (
    <Section label="학습">
      {"failure" in setting ? (
        <ReadFailure failure={setting.failure} />
      ) : (
        <div className="flex flex-col rounded-group bg-surface">
          <DailyMinutes minutes={setting.minutes} plan={setting.plan} />
        </div>
      )}
    </Section>
  );
}
