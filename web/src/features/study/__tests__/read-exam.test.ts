import { http, HttpResponse } from "msw";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

import { supabaseUrl } from "@/testing/mocks/handlers";
import { myPlan, planRow } from "@/testing/mocks/my-plan";
import { server } from "@/testing/mocks/server";
import { setRequestCookies } from "@/testing/next-headers";
import { signedInCookies } from "@/testing/session";

import { readExam, readExamOpen } from "../read-exam";

vi.mock("next/headers", () => import("@/testing/next-headers"));

// Which exam is on (ADR 0372): one saved, not yet passed, with a live note, of a paying user to
// whom the mode is open.

const note = "00000000-0000-4000-8000-0000000000a1";
const deleted = "00000000-0000-4000-8000-0000000000a2";
// 12:00 on 2026-01-20 in Korea, the zone read without a cookie: a time before the test token ends.
const noon = Date.parse("2026-01-20T12:00:00+09:00");

type Served = {
  open?: boolean;
  plan?: ReturnType<typeof planRow>;
  date?: null | string;
  live?: string[];
};

function serve({
  open = true,
  plan = planRow("plus-store"),
  date = "2026-01-20",
  live = [note],
}: Served = {}) {
  server.use(
    http.post(`${supabaseUrl}/rest/v1/rpc/exam_mode_open`, () => HttpResponse.json(open)),
    myPlan(plan),
    http.get(`${supabaseUrl}/rest/v1/exams`, () =>
      HttpResponse.json([
        {
          exam_date: date,
          deck_ids: date ? [note, deleted] : [],
          updated_at: "2026-01-10T12:00:00+00:00",
        },
      ]),
    ),
    http.get(`${supabaseUrl}/rest/v1/decks`, () => HttpResponse.json(live.map((id) => ({ id })))),
  );
}

beforeEach(async () => {
  // Signed in before the clock is moved, so the session's token is not read as expired.
  setRequestCookies(await signedInCookies());
  vi.useFakeTimers({ toFake: ["Date"] });
  vi.setSystemTime(noon);
});
afterEach(() => {
  vi.useRealTimers();
});

describe("the exam that is on", () => {
  it("is the saved one, with its notes that are not deleted, to its day", async () => {
    serve();
    expect(await readExam()).toEqual({ date: "2026-01-20", deckIds: [note] });
  });

  it.each([
    ["it was turned off", { date: null }],
    ["its day has passed", { date: "2026-01-19" }],
    ["every note of it is deleted", { live: [] }],
    ["the user's plan is Free", { plan: planRow("free") }],
    ["the mode is not open to the user", { open: false }],
  ])("is none once %s", async (_, change) => {
    serve(change);
    expect(await readExam()).toBeNull();
  });

  it("stays through the night after its day, until 04:00", async () => {
    serve({ date: "2026-01-19" });
    vi.setSystemTime(Date.parse("2026-01-20T03:00:00+09:00"));
    expect(await readExam()).not.toBeNull();
  });
});

describe("whether exam mode is open", () => {
  it("is what the server answers, and closed where it cannot be asked", async () => {
    serve();
    expect(await readExamOpen()).toBe(true);
    server.use(http.post(`${supabaseUrl}/rest/v1/rpc/exam_mode_open`, () => HttpResponse.error()));
    expect(await readExamOpen()).toBe(false);
  });
});
