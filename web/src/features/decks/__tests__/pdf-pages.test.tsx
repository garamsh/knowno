import { act, cleanup, fireEvent, screen, waitFor, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { http, HttpResponse } from "msw";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { type OpenPdf, openPdf, type PdfRefusal } from "@/design/open-pdf";
import { field } from "@/supabase/row";
import { addByHand } from "@/testing/add-by-hand";
import { deckRow, uuidOf } from "@/testing/library";
import { otherUser, supabaseUrl } from "@/testing/mocks/handlers";
import { myPlan, planRow } from "@/testing/mocks/my-plan";
import { FakePostgrest } from "@/testing/mocks/postgrest";
import { server } from "@/testing/mocks/server";
import { setRequestCookies } from "@/testing/next-headers";
import { servePhotoCards } from "@/testing/photos";
import { render } from "@/testing/render";
import { testRouter } from "@/testing/router";
import { signedInCookies } from "@/testing/session";
import { AuthoringButton } from "../components/authoring-button";
import { parseDeckId } from "../library";

vi.mock("next/headers", () => import("@/testing/next-headers"));
vi.mock("next/cache", () => ({ refresh: vi.fn() }));
// jsdom draws no canvas and runs no worker, so the opening of a file is substituted.
vi.mock("@/design/open-pdf", () => ({ openPdf: vi.fn() }));

const id = parseDeckId(uuidOf("deck"));
if (!id) throw new Error("fixture deck id");
const deck = { id, name: "단어장", publication: "private" as const };
const plus = { photo_limit: 100, used: 4, pick_pdf_pages: 3, pdf_max_mb: 20, pdf_open: true };
const free = { photo_limit: 1, used: 0, pick_pdf_pages: 1, pdf_max_mb: 10, pdf_open: true };

/** The pages the test's screen is near, as its IntersectionObserver tells them. */
let see: (pages: number[]) => void;
/** Each page drawn, and how long its long side was. */
let drawn: [number, number][];
/** The pages the function was sent, by the number each was drawn with. */
let sent: number[];
let closed: number;

function allow(row: Record<string, unknown>, plan: "free" | "plus-store" = "plus-store") {
  server.use(
    http.post(`${supabaseUrl}/rest/v1/rpc/extraction_allowance`, () =>
      HttpResponse.json([{ period: "month", pick_photos: 10, ...row }]),
    ),
    myPlan(planRow(plan)),
  );
}
/** A PDF of [pages], of which [undrawable] cannot be drawn; each page's JPEG ends in its number. */
function pdfOf(pages: number, undrawable: number[] = []): OpenPdf {
  return {
    pages,
    draw: (number, longSide) => {
      drawn.push([number, longSide]);
      return Promise.resolve(
        undrawable.includes(number)
          ? null
          : new File([new Uint8Array([0xff, 0xd8, 0xff, number])], "photo.jpg", {
              type: "image/jpeg",
            }),
      );
    },
    close: () => {
      closed += 1;
    },
  };
}
const opens = (...results: (OpenPdf | PdfRefusal)[]) => {
  for (const result of results) vi.mocked(openPdf).mockResolvedValueOnce(result);
};
/** A PDF file of [megabytes]. */
function pdfFile(megabytes = 1, name = "생명과학 3단원.pdf") {
  const file = new File(["%PDF"], name, { type: "application/pdf" });
  Object.defineProperty(file, "size", { value: megabytes * 1024 * 1024 });
  return file;
}

beforeEach(async () => {
  const db = new FakePostgrest();
  db.seed("decks", deckRow("deck", "단어장"));
  server.use(...db.handlers);
  for (const none of ["refinement_allowance", "reread_allowance"])
    server.use(http.post(`${supabaseUrl}/rest/v1/rpc/${none}`, () => HttpResponse.json([])));
  setRequestCookies(await signedInCookies());
  [drawn, sent, closed] = [[], [], 0];
  vi.mocked(openPdf).mockReset();
  vi.stubGlobal(
    "IntersectionObserver",
    class {
      items = new Map<number, Element>();
      constructor(told: (entries: { target: Element; isIntersecting: boolean }[]) => void) {
        see = (pages) => {
          act(() => {
            told(
              Array.from(this.items, ([page, target]) => ({
                target,
                isIntersecting: pages.includes(page),
              })),
            );
          });
        };
      }
      observe(item: HTMLElement) {
        this.items.set(Number(item.dataset.page), item);
      }
      unobserve(item: HTMLElement) {
        this.items.delete(Number(item.dataset.page));
      }
      disconnect() {
        this.items.clear();
      }
    },
  );
  servePhotoCards();
  server.use(
    http.post(`${supabaseUrl}/functions/v1/extract-cards`, async ({ request }) => {
      const page = Buffer.from(String(field(await request.json(), "image")), "base64")[3] ?? 0;
      sent.push(page);
      const front = `${String(page)}쪽의 질문`;
      return HttpResponse.json({
        cards: [{ kind: "note", type: "concept", front, answer: "답", topic: "정리" }],
      });
    }),
  );
  vi.spyOn(console, "info").mockImplementation(() => undefined);
  URL.createObjectURL = () => "blob:page";
  URL.revokeObjectURL = () => undefined;
});
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  vi.restoreAllMocks();
  localStorage.clear();
});

async function openSheet() {
  await render(() => <AuthoringButton deck={deck} />, {});
  await addByHand();
}
/** Picks [file] by the picker named [label]. */
async function pick(file: File, label = "PDF 파일") {
  fireEvent.change(await screen.findByLabelText(label), { target: { files: [file] } });
}
const page = (number: number, role: "checkbox" | "radio" = "checkbox") =>
  screen.findByRole(role, { name: `${String(number)}쪽` });
const button = (name: string) => screen.getByRole("button", { name });
const heading = (name: string) => screen.findByRole("heading", { name });

describe("PDF 파일", () => {
  it("keeps its place in the rows until the service has said whether it is offered", async () => {
    const { promise, resolve } = Promise.withResolvers<null>();
    allow(plus);
    server.use(
      // Once it lets go, the request goes on to the answer above.
      http.post(`${supabaseUrl}/rest/v1/rpc/extraction_allowance`, async () => {
        await promise;
      }),
    );
    await openSheet();
    const rows = () => button("직접 입력").parentElement?.children.length;
    expect(rows(), "before the answer").toBe(3);
    resolve(null);
    await screen.findByLabelText("PDF 파일");
    expect(rows()).toBe(3);
  });
  it.each([
    ["is closed", { ...plus, pdf_open: false }],
    ["says nothing of PDFs", { photo_limit: 100, used: 4 }],
    ["gives no size", { ...plus, pdf_max_mb: null }],
  ])("is not offered while the service %s", async (_, row) => {
    allow(row);
    await openSheet();
    await screen.findByText("한 번에 10장까지, 이번 달 96장 남았어요");
    expect(screen.queryByLabelText("PDF 파일")).not.toBeInTheDocument();
  });
  it("is not offered with none left", async () => {
    allow({ ...plus, used: 100 });
    await openSheet();
    await screen.findByText("이번 달 100장을 다 썼어요");
    expect(screen.queryByLabelText("PDF 파일")).not.toBeInTheDocument();
  });
});

describe("쪽 고르기", () => {
  it("makes cards of the pages picked, in their order, as photos of their own", async () => {
    allow(plus);
    opens(pdfOf(24));
    await openSheet();
    await pick(pdfFile());
    await heading("쪽 고르기");
    expect(await screen.findByText("생명과학 3단원.pdf, 24쪽")).toBeInTheDocument();
    expect(screen.getByText("한 번에 3쪽까지, 이번 달 96쪽 남았어요")).toBeInTheDocument();
    expect(screen.queryByText(/플러스/)).not.toBeInTheDocument();
    expect(button("카드 만들기")).toBeDisabled();
    await userEvent.click(await page(5));
    await userEvent.click(await page(2));
    await userEvent.click(await page(4));
    expect(await page(1), "no more than can be picked").toBeDisabled();
    await userEvent.click(await page(4));
    expect(await page(1)).toBeEnabled();
    expect(drawn, "nothing drawn that is not on the screen").toEqual([]);
    await userEvent.click(button("2쪽으로 카드 만들기"));
    await heading("카드 2장을 만들었어요");
    expect(drawn).toEqual([
      [2, 2048],
      [5, 2048],
    ]);
    expect(sent.toSorted()).toEqual([2, 5]);
    expect(closed, "the file let go").toBe(1);
    const second = screen.getByRole("region", { name: "5쪽" });
    expect(within(second).getByText("5쪽의 질문")).toBeInTheDocument();
    expect(screen.queryByText(/사진/)).not.toBeInTheDocument();
  });
  it("reads as many pages as the service lets be picked, past what it lets of photos", async () => {
    allow({ ...plus, pick_photos: 1 });
    opens(pdfOf(3));
    await openSheet();
    await pick(pdfFile());
    for (const number of [1, 2, 3]) await userEvent.click(await page(number));
    await userEvent.click(button("3쪽으로 카드 만들기"));
    await heading("카드 3장을 만들었어요");
    expect(sent).toHaveLength(3);
  });
  it("draws small the pages near the screen alone, each once", async () => {
    allow(plus);
    opens(pdfOf(200));
    await openSheet();
    await pick(pdfFile());
    await page(1);
    await waitFor(() => {
      // Told again until the page is watched, which is a moment after it is drawn.
      see([2, 1]);
      expect(drawn.map(([number]) => number)).toEqual([1, 2]);
    });
    see([2, 3]);
    await waitFor(() => {
      expect(drawn.map(([number]) => number)).toEqual([1, 2, 3]);
    });
    expect(Math.max(...drawn.map(([, side]) => side))).toBeLessThan(1000);
  });
  it("leaves out a page scrolled past before its turn", async () => {
    allow(plus);
    const { promise, resolve } = Promise.withResolvers<null>();
    const pdf = pdfOf(200);
    opens({
      ...pdf,
      draw: (number, side) =>
        number === 1 ? (drawn.push([1, side]), promise) : pdf.draw(number, side),
    });
    await openSheet();
    await pick(pdfFile());
    await page(1);
    await waitFor(() => {
      // Told again until the page is watched, which is a moment after it is drawn.
      see([1, 2, 3]);
      expect(drawn.map(([number]) => number)).toEqual([1]);
    });
    see([50]);
    resolve(null);
    await waitFor(() => {
      expect(drawn.map(([number]) => number)).toEqual([1, 50]);
    });
  });
  it("moves the one page 무료 can pick, and tells of 플러스", async () => {
    allow(free, "free");
    opens(pdfOf(24));
    await openSheet();
    await pick(pdfFile());
    await screen.findByText("1쪽을 고를 수 있어요, 이번 달 1번 남았어요");
    await userEvent.click(await page(2, "radio"));
    await userEvent.click(await page(5, "radio"));
    expect(await page(2, "radio")).not.toBeChecked();
    expect(screen.getByRole("link", { name: "플러스 알아보기" })).toBeInTheDocument();
    await userEvent.click(button("카드 만들기"));
    await heading("카드 1장을 만들었어요");
    expect(sent).toEqual([5]);
  });
  it("names every page that cannot be drawn and picks them no more, sending none", async () => {
    allow(plus);
    opens(pdfOf(4, [2, 3]));
    await openSheet();
    await pick(pdfFile());
    for (const number of [1, 2, 3]) await userEvent.click(await page(number));
    await userEvent.click(button("3쪽으로 카드 만들기"));
    expect(
      await screen.findByText("2, 3쪽은 열 수 없어요. 다른 쪽을 골라 주세요"),
    ).toBeInTheDocument();
    expect(sent).toEqual([]);
    expect(await page(1)).toBeChecked();
    expect(await page(2)).not.toBeChecked();
    expect(await page(4), "another can be picked in their place").toBeEnabled();
    await userEvent.click(button("1쪽으로 카드 만들기"));
    await heading("카드 1장을 만들었어요");
  });
  it("is one group by its name, which says once every page that can be is picked", async () => {
    allow({ ...plus, pick_pdf_pages: 2 });
    opens(pdfOf(3));
    await openSheet();
    await pick(pdfFile());
    await userEvent.click(await page(1));
    const pages = screen.getByRole("group", { name: "카드를 만들 쪽" });
    expect(within(pages).getAllByRole("checkbox")).toHaveLength(3);
    expect(screen.queryByText("2쪽을 모두 골랐어요")).not.toBeInTheDocument();
    await userEvent.click(await page(3));
    expect(screen.getByText("2쪽을 모두 골랐어요")).toBeInTheDocument();
  });
  it("closes as 플러스 알아보기 opens 내 플랜", async () => {
    allow(free, "free");
    opens(pdfOf(2));
    await openSheet();
    await pick(pdfFile());
    await userEvent.click(await screen.findByRole("link", { name: "플러스 알아보기" }));
    await waitFor(() => {
      expect(testRouter.push.mock.calls).toEqual([["/account"]]);
    });
    expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    expect(closed).toBe(1);
  });
  it("sends nothing once PDFs were closed as the pages were picked, saying so", async () => {
    allow(plus);
    opens(pdfOf(3));
    await openSheet();
    await pick(pdfFile());
    await userEvent.click(await page(1));
    allow({ ...plus, pdf_open: false });
    await userEvent.click(button("1쪽으로 카드 만들기"));
    expect(
      await screen.findByText(
        "지금은 PDF로 카드를 만들 수 없어요. 직접 입력이나 엑셀·CSV로 추가해 주세요.",
      ),
    ).toBeInTheDocument();
    expect(sent).toEqual([]);
  });
  it("counts in 쪽 what is read of more pages than are left", async () => {
    allow(plus);
    opens(pdfOf(3));
    await openSheet();
    await pick(pdfFile());
    for (const number of [1, 2, 3]) await userEvent.click(await page(number));
    allow({ ...plus, used: 98 });
    server.use(
      http.post(
        `${supabaseUrl}/functions/v1/extract-cards`,
        () => new Promise<never>(() => undefined),
      ),
    );
    await userEvent.click(button("3쪽으로 카드 만들기"));
    expect(
      await screen.findByText("이번 달 2쪽 더 만들 수 있어요. 처음 2쪽만 읽어요."),
    ).toBeInTheDocument();
  });
  it("is read naming the one page picked", async () => {
    allow(plus);
    opens(pdfOf(3));
    server.use(
      http.post(
        `${supabaseUrl}/functions/v1/extract-cards`,
        () => new Promise<never>(() => undefined),
      ),
    );
    await openSheet();
    await pick(pdfFile());
    await userEvent.click(await page(2));
    await userEvent.click(button("1쪽으로 카드 만들기"));
    expect(await screen.findByText("2쪽을 읽는 중")).toBeInTheDocument();
  });
  it("tells of a page the service refuses as a page", async () => {
    allow(plus);
    opens(pdfOf(3));
    server.use(
      http.post(`${supabaseUrl}/functions/v1/extract-cards`, () =>
        HttpResponse.json({}, { status: 413 }),
      ),
    );
    await openSheet();
    await pick(pdfFile());
    await userEvent.click(await page(1));
    await userEvent.click(button("1쪽으로 카드 만들기"));
    expect(
      await screen.findByText("이 쪽은 보낼 수 없어요. 다른 쪽을 골라 주세요."),
    ).toBeInTheDocument();
  });
  it("is gone back to from the list of one page's cards, asking before they go", async () => {
    allow(plus);
    opens(pdfOf(3), pdfOf(3));
    await openSheet();
    await pick(pdfFile());
    await userEvent.click(await page(1));
    await userEvent.click(button("1쪽으로 카드 만들기"));
    await heading("카드 1장을 만들었어요");
    await userEvent.click(button("PDF 작업"));
    await userEvent.click(screen.getByRole("menuitem", { name: "다른 쪽 고르기" }));
    expect(
      await screen.findByText("찾은 카드 1장이 사라져요. 다시 읽으면 한도가 다시 쓰여요."),
    ).toBeInTheDocument();
    await userEvent.click(button("버리기"));
    await userEvent.click(await page(3));
    await userEvent.click(button("1쪽으로 카드 만들기"));
    await heading("카드 1장을 만들었어요");
    expect(sent).toEqual([1, 3]);
  });
  it("is gone back to where a page held nothing to learn", async () => {
    allow(plus);
    opens(pdfOf(3), pdfOf(3));
    server.use(
      http.post(
        `${supabaseUrl}/functions/v1/extract-cards`,
        () => HttpResponse.json({ error: "no_cards" }, { status: 422 }),
        { once: true },
      ),
    );
    await openSheet();
    await pick(pdfFile());
    await userEvent.click(await page(1));
    await userEvent.click(button("1쪽으로 카드 만들기"));
    expect(await screen.findByText(/글씨가 잘 보이는 쪽으로 골라 주세요/)).toBeInTheDocument();
    await userEvent.click(button("다른 쪽 고르기"));
    await userEvent.click(await page(3));
    await userEvent.click(button("1쪽으로 카드 만들기"));
    await heading("카드 1장을 만들었어요");
    expect(sent).toEqual([3]);
  });
  it("closes for another user signed in since, sending no page", async () => {
    allow(plus);
    opens(pdfOf(3));
    await openSheet();
    await pick(pdfFile());
    await userEvent.click(await page(1));
    await new Promise((resolve) => setTimeout(resolve, 150));
    setRequestCookies(await signedInCookies(otherUser));
    document.dispatchEvent(new Event("visibilitychange"));
    await waitFor(() => {
      expect(screen.queryByRole("checkbox", { name: "1쪽" })).not.toBeInTheDocument();
      expect(closed, "the file let go").toBe(1);
    });
    expect(sent).toEqual([]);
  });
  it("lets go of the file as it closes", async () => {
    allow(plus);
    opens(pdfOf(3));
    await openSheet();
    await pick(pdfFile());
    await page(1);
    await userEvent.click(button("닫기"));
    expect(closed).toBe(1);
    expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
  });
});

describe("a PDF that is not opened", () => {
  it("asks for the page to be loaded again once its reader is served no more", async () => {
    allow(plus);
    opens("outdated");
    await openSheet();
    await pick(pdfFile());
    await heading("파일을 열 수 없어요");
    expect(screen.getByText("페이지를 새로 고친 뒤 다시 골라 주세요")).toBeInTheDocument();
    expect(button("새로 고침")).toBeEnabled();
    expect(screen.queryByLabelText("다른 파일 고르기")).not.toBeInTheDocument();
  });
  it.each([
    ["무료", free, "free", 18, "18MB예요. 무료는 10MB까지 열 수 있어요", true],
    ["플러스", plus, "plus-store", 32, "32MB예요. 20MB까지 열 수 있어요", false],
  ] as const)(
    "is told its size and what %s opens, unread",
    async (_, row, plan, size, body, offered) => {
      allow(row, plan);
      await openSheet();
      await pick(pdfFile(size));
      await heading("파일이 너무 커요");
      expect(screen.getByText(body)).toBeInTheDocument();
      expect(screen.queryByRole("link", { name: "플러스 알아보기" }) !== null).toBe(offered);
      expect(openPdf).not.toHaveBeenCalled();
    },
  );
  it.each([
    ["locked", "비밀번호가 걸린 PDF예요", "비밀번호를 푼 파일로 골라 주세요"],
    ["broken", "파일을 열 수 없어요", "파일이 손상됐을 수 있어요"],
    ["unavailable", "파일을 열 수 없어요", "잠시 뒤에 다시 시도해 주세요"],
  ] as const)(
    "is told why when %s, and another is picked in its place",
    async (why, title, body) => {
      allow(plus);
      opens(why, pdfOf(2));
      await openSheet();
      await pick(pdfFile());
      await heading(title);
      expect(screen.getByText(body)).toBeInTheDocument();
      await pick(pdfFile(1, "둘째.pdf"), "다른 파일 고르기");
      expect(await screen.findByText("둘째.pdf, 2쪽")).toBeInTheDocument();
    },
  );
});
