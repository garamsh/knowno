import { cleanup, render, screen } from "@testing-library/react";
import type { ReactElement } from "react";
import { describe, expect, it, vi } from "vitest";

import AdminsPage from "../admins/page";
import AssistantPage from "../assistant/page";
import DecksPage from "../decks/page";
import KeysPage from "../keys/page";
import LogPage from "../log/page";
import PlansPage from "../plans/page";
import ReportsPage from "../reports/page";

// The sections' content reads the server; only each page's own heading is under test here.
vi.mock("../_components/content", () => ({
  NotesContent: () => null,
  AssistantContent: () => null,
  PlansContent: () => null,
  KeysContent: () => null,
  AdminsContent: () => null,
  LogContent: () => null,
}));

const props = { params: Promise.resolve({}), searchParams: Promise.resolve({}) };

/** The level-one heading [page] draws. */
function headingOf(page: ReactElement): string | null {
  cleanup();
  render(page);
  return screen.getByRole("heading", { level: 1 }).textContent;
}

describe("the admin area's pages", () => {
  // 개요, 사용자 and 사진 읽기 head themselves from what they read; their headings are read there.
  it("are each headed by the name the menu gives it", () => {
    expect(headingOf(<ReportsPage {...props} />)).toBe("신고");
    expect(headingOf(<DecksPage {...props} />)).toBe("공개 노트");
    expect(headingOf(<AssistantPage {...props} />)).toBe("말랑이");
    expect(headingOf(<PlansPage {...props} />)).toBe("요금제");
    expect(headingOf(<KeysPage {...props} />)).toBe("키와 비밀값");
    expect(headingOf(<AdminsPage />)).toBe("관리자");
    expect(headingOf(<LogPage />)).toBe("작업 기록");
  });
});
