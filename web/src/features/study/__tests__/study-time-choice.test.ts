import { http, HttpResponse } from "msw";
import { beforeEach, describe, expect, it, vi } from "vitest";

import { supabaseUrl } from "@/testing/mocks/handlers";
import { server } from "@/testing/mocks/server";
import { setRequestCookies } from "@/testing/next-headers";
import { signedInCookies } from "@/testing/session";

import { readStudyTimeChoice } from "../read-study-time-choice";
import { saveStudyTimeChoice } from "../save-study-time-choice";

vi.mock("next/headers", () => import("@/testing/next-headers"));
vi.mock("next/cache", () => ({ refresh: vi.fn() }));

// The picked daily study time (ADR 0377).

const table = `${supabaseUrl}/rest/v1/study_time_choices`;
const save = `${supabaseUrl}/rest/v1/rpc/save_study_time_choice`;

beforeEach(async () => {
  setRequestCookies(await signedInCookies());
});

describe("the picked study time", () => {
  it("is the stored one, and none while nothing is stored or it cannot be read", async () => {
    server.use(http.get(table, () => HttpResponse.json([{ minutes: 30 }])));
    expect(await readStudyTimeChoice()).toBe(30);
    server.use(http.get(table, () => HttpResponse.json([])));
    expect(await readStudyTimeChoice()).toBeNull();
    server.use(http.get(table, () => HttpResponse.json({ message: "" }, { status: 500 })));
    expect(await readStudyTimeChoice()).toBeNull();
  });

  it("is saved through the function, as of now", async () => {
    let sent: unknown;
    server.use(
      http.post(save, async ({ request }) => {
        sent = await request.json();
        return HttpResponse.json(true);
      }),
    );
    expect(await saveStudyTimeChoice(30)).toEqual({ saved: true });
    expect(sent).toMatchObject({ minutes: 30 });
    expect(sent).toHaveProperty("updated_at");
  });

  it.each([5, 12, 1445, 30.5])("is not sent as %s", async (minutes) => {
    expect(await saveStudyTimeChoice(minutes)).toEqual({ saved: false, failure: "rejected" });
  });

  it("is not saved where the server refuses it", async () => {
    server.use(
      http.post(save, () => HttpResponse.json({ code: "42501", message: "" }, { status: 403 })),
    );
    expect(await saveStudyTimeChoice(30)).toMatchObject({ saved: false });
  });
});
