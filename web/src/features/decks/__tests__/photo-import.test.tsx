import {
  cleanup,
  fireEvent,
  render as renderTree,
  screen,
  waitFor,
  within,
} from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { http, HttpResponse } from "msw";
import { PathnameContext } from "next/dist/shared/lib/hooks-client-context.shared-runtime";
import { afterEach, beforeEach, describe, expect, it, vi, onTestFinished } from "vitest";
import { addByHand } from "@/testing/add-by-hand";
import { cardRow, deckRow, uuidOf } from "@/testing/library";
import { otherUser, supabaseUrl } from "@/testing/mocks/handlers";
import { myPlan, planRow } from "@/testing/mocks/my-plan";
import { FakePostgrest } from "@/testing/mocks/postgrest";
import { server } from "@/testing/mocks/server";
import { setRequestCookies } from "@/testing/next-headers";
import { photoNumber, servePhotoCards, stubBrowserImages } from "@/testing/photos";
import { render } from "@/testing/render";
import { testRouter } from "@/testing/router";
import { signedInCookies } from "@/testing/session";
import { field } from "@/supabase/row";
import { AuthoringButton } from "../components/authoring-button";
import { NoteSettings } from "../components/note-settings";
import { PhotoImports } from "../components/photo-imports";
import { parseDeckId } from "../library";
import * as candidates from "../photo-candidates";
import { describeFailure } from "../photo-failure";

vi.mock("next/headers", () => import("@/testing/next-headers"));
vi.mock("next/cache", () => ({ refresh: vi.fn() }));
vi.mock("../photo-candidates", { spy: true });

const extraction = `${supabaseUrl}/functions/v1/extract-cards`;
const card = { kind: "note", type: "concept", front: "수도", answer: "서울", topic: "도시" };
const river = { ...card, front: "강", answer: "한강" };
const failed502 = { status: 502, body: { error: "model_error" } };
const read = { status: 200, body: { cards: [card] } };
const deckId = parseDeckId(uuidOf("deck"));
if (!deckId) throw new Error("fixture deck id");
const deck = { id: deckId, name: "단어장", publication: "private" as const };

/** When a card report is first offered. */
const reportsFrom = Date.parse("2027-01-04T00:00:00+09:00");

let db: FakePostgrest;
let requests: ReturnType<typeof servePhotoCards>;
/** Gives the user [used] of [limit] photos. */
function allow(
  limit: number | null,
  used: number,
  period = "month",
  more: Record<string, unknown> = {},
) {
  server.use(
    http.post(`${supabaseUrl}/rest/v1/rpc/extraction_allowance`, () =>
      HttpResponse.json([{ photo_limit: limit, used, period, ...more }]),
    ),
  );
}
beforeEach(async () => {
  db = new FakePostgrest();
  db.seed("decks", deckRow("deck", "단어장"));
  server.use(...db.handlers);
  allow(10, 2);
  server.use(myPlan(planRow("plus-store")));
  for (const closed of ["refinement_allowance", "reread_allowance"])
    server.use(http.post(`${supabaseUrl}/rest/v1/rpc/${closed}`, () => HttpResponse.json([])));
  setRequestCookies(await signedInCookies());
  stubBrowserImages();
  requests = servePhotoCards();
  vi.spyOn(console, "info").mockImplementation(() => undefined);
  URL.createObjectURL = () => "blob:photo";
  URL.revokeObjectURL = () => undefined;
});
afterEach(() => {
  vi.unstubAllGlobals();
  vi.restoreAllMocks();
  localStorage.clear();
});

/** The note's page. */
function open(deck: Parameters<typeof NoteSettings>[0]["deck"]) {
  return render(
    () => (
      <>
        <AuthoringButton deck={deck} />
        <NoteSettings deck={deck} cardCount={0} displayName={{ name: null }} />
      </>
    ),
    {},
  );
}
/** Gathers [count] photos of the album on the deck's 카드 추가 sheet. */
describe("making more of a photo not read whole", () => {
  const set = "6c1f7e0a-0000-4000-8000-000000000001";
  const unread = [{ line: "2줄", kind: "handwriting", box: { x: 0.5, y: 0.1, w: 0.2, h: 0.1 } }];
  const more = () => screen.queryByRole("button", { name: "더 만들기" });

  /** Makes cards of two photos, the second holding what [second] says beside its card. */
  async function two(second: Record<string, unknown> = {}) {
    allowRefining({});
    const photos = answerByPhoto();
    await choose(2);
    await waitFor(() => {
      expect(photos.sent).toHaveLength(2);
    });
    photos.release(1, { body: { cards: [card], set_id: set } });
    photos.release(2, {
      body: { cards: [river], set_id: set.replace(/1$/u, "2"), ...second },
    });
    await heading("카드 2장을 만들었어요");
    await screen.findByRole("button", { name: "짧게" });
  }

  it("is offered where every photo was read whole", async () => {
    await two();
    expect(more()).toBeInTheDocument();
  });
  it("is not offered where one photo of several holds a place not read", async () => {
    await two({ unread });
    expect(more()).not.toBeInTheDocument();
  });
  it.each([
    ["a photo was read again", []],
    ["reading again left no place unread", unread],
  ])("is not offered once %s, the way back taken too", async (_, before) => {
    allowRefining({});
    server.use(
      http.post(`${supabaseUrl}/rest/v1/rpc/reread_allowance`, () =>
        HttpResponse.json([{ open: true, left_month: null, done: [], available: [set] }]),
      ),
      http.post(extraction, async ({ request }) => {
        const body = (await request.json()) as Record<string, unknown>;
        return HttpResponse.json(
          "reread" in body
            ? { cards: [river], set_id: set, unread: [] }
            : { cards: [card], set_id: set, unread: before },
        );
      }),
    );
    await choose(1);
    await heading("카드 1장을 만들었어요");
    await screen.findByRole("button", { name: "짧게" });
    if (before.length === 0) {
      expect(more()).toBeInTheDocument();
      await userEvent.click(button("원본 사진"));
    }
    // The list offers it beside a place not read; else the whole photo does, drawn last.
    const [reread] = (await screen.findAllByRole("button", { name: "다시 읽기" })).slice(-1);
    await userEvent.click(reread ?? document.body);
    await screen.findByRole("button", { name: "되돌리기" });
    expect(more()).not.toBeInTheDocument();
    await userEvent.click(button("되돌리기"));
    expect(more()).not.toBeInTheDocument();
  });
});

const readSet = "6c1f7e0a-0000-4000-8000-000000000009";

describe("a photo with writing not read", () => {
  const unread = [{ line: "2줄", kind: "handwriting", box: { x: 0.5, y: 0.1, w: 0.2, h: 0.1 } }];
  const nothing = "글씨가 또렷하게 보이게 다시 찍거나 카드를 직접 적어 보세요";
  const none: Answer = { status: 422, body: { error: "no_cards", unread } };
  const line = () => screen.queryByRole("button", { name: /에 못 읽은 글씨가 있어요$/u });

  /** Makes cards of two photos, the second answered as [second] says. */
  async function two(second: Answer) {
    const photos = answerByPhoto();
    await choose(2);
    await waitFor(() => {
      expect(photos.sent).toHaveLength(2);
    });
    photos.release(1, { body: { cards: [card] } });
    photos.release(2, second);
    await heading(/카드 \d장을 만들었어요/u);
  }

  it("says of one photo with no card that it was not read, and what to do", async () => {
    answer(none);
    await choose(1);
    await heading("이 사진을 읽지 못했어요");
    expect(screen.getByRole("alert")).toHaveTextContent(nothing);
    expect(document.body).not.toHaveTextContent("배울 내용을 찾지 못했어요");
    // The line breaks between the two clauses before it breaks inside either.
    expect(screen.getByText("카드를 직접 적어 보세요")).toHaveClass("inline-block");
    // The way that stands raised comes last, at the foot, as the phone's.
    expect(button("직접 입력").compareDocumentPosition(screen.getByText("다른 사진 고르기"))).toBe(
      Node.DOCUMENT_POSITION_FOLLOWING,
    );
  });

  it("says so in the notice of one photo of several with no card", async () => {
    await two(none);
    // Nothing on the notice writes a card, so it asks for none.
    expect(screen.getByText("글씨가 또렷하게 보이게 다시 찍어 보세요")).toBeInTheDocument();
    expect(document.body).not.toHaveTextContent("직접 적어 보세요");
    expect(line()).not.toBeInTheDocument();
  });

  it("has its panel and no line over it for a single photo", async () => {
    answer({ body: { cards: [card], unread } });
    await choose(1);
    await heading("카드 1장을 만들었어요");
    expect(screen.getByText("못 읽은 글씨가 1곳 있어요")).toBeInTheDocument();
    expect(line()).not.toBeInTheDocument();
  });

  it("names the photo in one line over several, which opens its group and goes to it", async () => {
    const scrolled = watchScrolling();
    await two({ body: { cards: [river], unread } });
    const group = screen.getByRole("button", { name: /^사진 2, 카드/u });
    await userEvent.click(group);
    expect(group).toHaveAttribute("aria-expanded", "false");
    await userEvent.click(button("사진 2에 못 읽은 글씨가 있어요"));
    expect(group).toHaveAttribute("aria-expanded", "true");
    // Its heading, not its panel, which would leave the heading above the list.
    expect(scrolled.mock.contexts).toEqual([screen.getByRole("region", { name: "사진 2" })]);
  });

  it("counts the photos the line has no room to name", async () => {
    // Room for this many characters, the layout jsdom does not have.
    const wide = vi.spyOn(Element.prototype, "scrollWidth", "get").mockImplementation(function (
      this: Element,
    ) {
      return this.textContent.length;
    });
    const room = vi.spyOn(Element.prototype, "clientWidth", "get").mockReturnValue(10);
    answer({ body: { cards: [card], unread } });
    await choose(3);
    await heading(/카드 \d장을 만들었어요/u);
    expect(button("사진 1, 2, 3에 못 읽은 글씨가 있어요")).toHaveTextContent(
      "사진 1 외 2장에 못 읽은 글씨가 있어요",
    );
    wide.mockRestore();
    room.mockRestore();
  });

  it.each([
    ["says when there are more in its panel", [], true],
    ["says nothing in its panel of one read again already", [readSet], false],
  ])("with the month's rereads used up, %s", async (_, done, says) => {
    server.use(
      http.post(`${supabaseUrl}/rest/v1/rpc/reread_allowance`, () =>
        HttpResponse.json([{ open: true, left_month: 0, done, available: [] }]),
      ),
    );
    allowRefining({});
    answer({ body: { cards: [card], set_id: readSet, unread } });
    await choose(1);
    await screen.findByRole("button", { name: "직접 적기" });
    await new Promise((resolve) => setTimeout(resolve, 150));
    expect(screen.queryByText(/^이번 달 다시 읽기를 다 썼어요/u) !== null).toBe(says);
    expect(screen.queryByRole("button", { name: "다시 읽기" })).not.toBeInTheDocument();
  });
});

async function gather(count: number) {
  const view = await open(deck);
  await addByHand();
  await pickPhotos(Array.from({ length: count }, (_, at) => new File([], `${String(at)}.jpg`)));
  return view;
}
/** Makes cards of [count] photos of the album. */
async function choose(count: number) {
  const view = await gather(count);
  await makeCards();
  return view;
}
/** Picks [files] from the album on the 카드 추가 sheet, which gathers them. */
async function pickPhotos(files: File[]) {
  await userEvent.click(button("사진"));
  fireEvent.change(screen.getByLabelText("앨범에서 고르기", { selector: "input" }), {
    target: { files },
  });
}
/** Presses "카드 만들기" once the photos gathered can be sent. */
async function makeCards() {
  const make = screen.getByRole("button", { name: /카드 만들기$/u });
  await waitFor(() => {
    expect(make).toBeEnabled();
  });
  await userEvent.click(make);
}
type Answer = { status?: number; body: Record<string, unknown> };
/** The function's answers in turn, the last for every later request, counting the photos sent. */
function answer(...answers: Answer[]) {
  const sent = { count: 0 };
  server.use(
    http.post(extraction, () => {
      const next = answers[Math.min(sent.count, answers.length - 1)];
      sent.count += 1;
      return HttpResponse.json(next?.body, { status: next?.status ?? 200 });
    }),
  );
  return sent;
}
/** The function answering each photo, by its number, once the test [release]s it with an answer. */
function answerByPhoto() {
  const arrived: number[] = [];
  const held = new Map<number, (answer: Answer) => void>();
  server.use(
    http.post(extraction, async ({ request }) => {
      const number = photoNumber(field(await request.json(), "image")) ?? 0;
      const { promise, resolve } = Promise.withResolvers<Answer>();
      held.set(number, resolve);
      arrived.push(number);
      const { status = 200, body } = await promise;
      return HttpResponse.json(body, { status });
    }),
  );
  return {
    /** The photos sent, in the order of their numbers, one for each time. */
    get sent() {
      return arrived.toSorted();
    },
    release: (number: number, answer: Answer) => {
      const resolve = held.get(number);
      if (!resolve) throw new Error(`photo ${String(number)} is not being read`);
      held.delete(number);
      resolve(answer);
    },
  };
}
/** A photo's answer of one card asking [front]. */
const cardOf = (front: string): Answer => ({ body: { cards: [{ ...card, front }] } });
const heading = (name: string | RegExp) => screen.findByRole("heading", { name });
const button = (name: string | RegExp) => screen.getByRole("button", { name });
/** Stands in for the scrolling jsdom does not have, until the test ends however it ends. */
function watchScrolling() {
  const scrolled = vi.fn();
  Element.prototype.scrollIntoView = scrolled;
  onTestFinished(() => {
    Reflect.deleteProperty(Element.prototype, "scrollIntoView");
  });
  return scrolled;
}
/** The button that edits the card asking [front]. */
const cardButton = (front: string) =>
  screen.getByRole("button", { name: new RegExp(`^${front}, .*편집$`, "su") });

describe("the photos before cards are made of them", () => {
  /** The order of the photos in the strip, each by the URL it is drawn from. */
  const order = () =>
    Array.from(document.querySelectorAll<HTMLElement>("[data-place] button")).map(
      ({ style }) => /blob:\d+/u.exec(style.backgroundImage)?.[0],
    );
  /** The photo shown large. */
  const large = () => screen.getAllByRole("button", { name: /크게 보기$/u })[0];
  let made = 0;
  beforeEach(() => {
    made = 0;
    URL.createObjectURL = () => `blob:${String((made += 1))}`;
  });

  it("are sent only once 카드 만들기 is pressed, and not at all once closed", async () => {
    const sent = answer(read);
    await gather(2);
    await heading("사진 2장");
    await screen.findByText("한 번에 10장까지, 이번 달 8장 남았어요");
    await userEvent.click(button("닫기"));
    expect(await screen.findByRole("heading", { name: "고른 사진을 버릴까요?" })).toBeVisible();
    expect(screen.getByText("사진 2장을 다시 골라야 해요")).toBeInTheDocument();
    await userEvent.click(button("취소"));
    expect(screen.getByRole("heading", { name: "사진 2장" })).toBeInTheDocument();
    await userEvent.click(button("닫기"));
    await userEvent.click(button("버리기"));
    expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    expect(sent.count).toBe(0);
    await addByHand();
    await pickPhotos([new File([], "photo.jpg")]);
    await makeCards();
    await heading("카드 1장을 만들었어요");
    expect(sent.count).toBe(1);
  });
  it("are put in order, taken out and added to, and read in that order", async () => {
    const photos = answerByPhoto();
    await gather(3);
    await heading("사진 3장");
    expect(order()).toEqual(["blob:1", "blob:2", "blob:3"]);
    const first = button("사진 1을 앞으로 옮기기");
    expect(first).toHaveAttribute("aria-disabled", "true");
    await userEvent.click(first);
    expect(order(), "nothing moves before the first").toEqual(["blob:1", "blob:2", "blob:3"]);
    await userEvent.click(button("사진 1을 뒤로 옮기기"));
    expect(order()).toEqual(["blob:2", "blob:1", "blob:3"]);
    await userEvent.click(button("사진 2를 뒤로 옮기기"));
    expect(button("사진 3을 뒤로 옮기기")).toHaveFocus();
    expect(button("사진 3을 뒤로 옮기기")).toHaveAttribute("aria-disabled", "true");
    expect(screen.getByText("3번째로 옮겼어요")).toHaveAttribute("role", "status");
    await userEvent.click(button("사진 3을 앞으로 옮기기"));
    expect(large(), "the photo moved stays the one shown").toHaveAccessibleName("사진 2 크게 보기");
    await userEvent.click(button("빼기"));
    expect(order()).toEqual(["blob:2", "blob:3"]);
    await userEvent.click(button("사진 더하기"));
    fireEvent.change(screen.getByLabelText("사진 찍기", { selector: "input" }), {
      target: { files: [new File([], "camera.jpg")] },
    });
    await heading("사진 3장");
    expect(order()).toEqual(["blob:2", "blob:3", "blob:4"]);
    await userEvent.click(button("3장으로 카드 만들기"));
    await waitFor(() => {
      expect(photos.sent).toHaveLength(3);
    });
  });
  it("are turned from the file as chosen, and sent as they are shown", async () => {
    const { drawn } = stubBrowserImages({ width: 1200, height: 900 });
    const sent = answer(read);
    await gather(1);
    await heading("사진 1장");
    await userEvent.click(button("돌리기"));
    await waitFor(() => {
      expect(drawn).toEqual([{ width: 900, height: 1200 }]);
    });
    await userEvent.click(button("돌리기"));
    await waitFor(() => {
      expect(drawn.at(-1)).toEqual({ width: 1200, height: 900 });
    });
    await waitFor(() => {
      expect(large()?.style.backgroundImage).toContain("blob:3");
    });
    await makeCards();
    await heading("카드 1장을 만들었어요");
    expect(sent.count).toBe(1);
    expect(drawn, "sent without being prepared again").toHaveLength(2);
  });
  it("say why one that cannot be read is not turned, and keep it", async () => {
    stubBrowserImages({ decodes: false });
    await gather(1);
    await userEvent.click(button("돌리기"));
    expect(await screen.findByText(describeFailure({ kind: "unreadable" }))).toBeInTheDocument();
    expect(button("돌리기")).toBeEnabled();
  });
  it("hold a file picked twice once", async () => {
    const file = (name: string) => new File(["x"], name, { lastModified: 1 });
    await open(deck);
    await addByHand();
    await pickPhotos([file("a.jpg"), file("a.jpg"), file("b.jpg")]);
    await heading("사진 2장");
    await userEvent.click(button("사진 더하기"));
    fireEvent.change(screen.getByLabelText("앨범에서 고르기", { selector: "input" }), {
      target: { files: [file("b.jpg"), file("c.jpg")] },
    });
    await heading("사진 3장");
  });
  it("leave out those the browser cannot show at once, saying so, but the only one", async () => {
    const unreadable = describeFailure({ kind: "unreadable" });
    vi.stubGlobal(
      "Image",
      class {
        onload?: () => void;
        onerror?: () => void;
        set src(url: string) {
          setTimeout(() => (url === "blob:2" ? this.onerror?.() : this.onload?.()));
        }
      },
    );
    await gather(3);
    await heading("사진 2장");
    expect(screen.getByText(unreadable)).toBeInTheDocument();
    expect(order()).toEqual(["blob:1", "blob:3"]);
    cleanup();

    made = 1;
    await gather(1);
    expect(await screen.findByText(unreadable)).toBeInTheDocument();
    expect(screen.getByRole("heading", { name: "사진 1장" })).toBeInTheDocument();
  });
  it.each([
    ["before", 0, 100],
    ["after", 100, 0],
  ])(
    "give the place of one the browser cannot show to the next picked, told %s how many can be",
    async (_, showing, telling) => {
      vi.stubGlobal(
        "Image",
        class {
          onload?: () => void;
          onerror?: () => void;
          set src(url: string) {
            setTimeout(() => (url === "blob:1" ? this.onerror?.() : this.onload?.()), showing);
          }
        },
      );
      server.use(
        http.post(`${supabaseUrl}/rest/v1/rpc/extraction_allowance`, async () => {
          await new Promise((resolve) => setTimeout(resolve, telling));
          return HttpResponse.json([{ photo_limit: 1, used: 0, period: "month", pick_photos: 1 }]);
        }),
      );
      await gather(2);
      await screen.findByText("이번 달 1번 남았어요");
      await new Promise((resolve) => setTimeout(resolve, 150));
      expect(screen.getByRole("heading", { name: "사진 1장" })).toBeInTheDocument();
      expect(screen.getByText(describeFailure({ kind: "unreadable" }))).toBeInTheDocument();
      expect(large()?.outerHTML).toContain("blob:2");
    },
  );
  it("close as 플러스 알아보기 opens 내 플랜", async () => {
    server.use(myPlan(planRow("free")));
    allow(1, 0, "month", { pick_photos: 1 });
    await gather(1);
    await userEvent.click(await screen.findByRole("link", { name: "플러스 알아보기" }));
    await waitFor(() => {
      expect(testRouter.push.mock.calls).toEqual([["/account/plan"]]);
    });
    expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
  });
  it("close once the last is taken out", async () => {
    await gather(1);
    await userEvent.click(button("빼기"));
    expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    await addByHand();
    await pickPhotos([new File([], "photo.jpg")]);
    await heading("사진 1장");
  });
  it("are as many as the plan takes at once, with no way to add past it", async () => {
    allow(100, 4, "month", { pick_photos: 2 });
    await gather(3);
    await heading("사진 2장");
    expect(screen.getByText("처음 2장만 담았어요")).toBeInTheDocument();
    expect(screen.getByText("한 번에 2장까지, 이번 달 96장 남았어요")).toBeInTheDocument();
    expect(screen.queryByRole("button", { name: "사진 더하기" })).not.toBeInTheDocument();
    expect(screen.queryByText(/플러스/)).not.toBeInTheDocument();
    await userEvent.click(button("빼기"));
    expect(screen.queryByText("처음 2장만 담았어요")).not.toBeInTheDocument();
    await userEvent.click(button("사진 더하기"));
    fireEvent.change(screen.getByLabelText("앨범에서 고르기", { selector: "input" }), {
      target: { files: [new File([], "a.jpg"), new File([], "b.jpg")] },
    });
    await heading("사진 2장");
    expect(screen.getByText("처음 2장만 담았어요")).toBeInTheDocument();
  });
  it.each([
    ["the plan takes one at once", 9, 1, "한 번에 1장만 담을 수 있어요", "처음 1장만 담았어요"],
    ["one is left", 1, 10, "처음 1장만 담았어요", "한 번에 1장만 담을 수 있어요"],
  ])("are cut to one as %s, which is said", async (_, left, pick, said, other) => {
    allow(10, 10 - left, "month", { pick_photos: pick });
    await gather(3);
    await heading("사진 1장");
    expect(screen.getByText(said)).toBeInTheDocument();
    expect(screen.queryByText(other)).not.toBeInTheDocument();
  });
  it("are one on 무료, which is told of 플러스", async () => {
    allow(1, 0, "month", { pick_photos: 1 });
    server.use(myPlan(planRow("free")));
    await gather(1);
    expect(await screen.findByText("이번 달 1번 남았어요")).toBeInTheDocument();
    expect(screen.getByRole("link", { name: "플러스 알아보기" })).toHaveAttribute(
      "href",
      "/account/plan",
    );
    expect(screen.queryByRole("button", { name: "사진 더하기" })).not.toBeInTheDocument();
    expect(screen.queryByText("끌어서 순서를 바꿀 수 있어요")).not.toBeInTheDocument();
    expect(button("카드 만들기")).toBeEnabled();
  });
  it.each([
    ["free", 1, "이번 달 무료를 다 썼어요", true],
    ["plus-store", 100, "이번 달 100장을 다 썼어요", false],
  ] as const)(
    "are not asked for once %s has none left, which 카드 추가 says",
    async (plan, limit, title, offered) => {
      allow(limit, limit);
      server.use(myPlan(planRow(plan)));
      await open(deck);
      await addByHand();
      expect(await screen.findByText(title)).toBeInTheDocument();
      expect(screen.queryByRole("button", { name: "사진" })).not.toBeInTheDocument();
      expect(screen.queryByRole("link", { name: "플러스 알아보기" }) !== null).toBe(offered);
      expect(button("직접 입력")).toBeInTheDocument();
      expect(button("엑셀·CSV 파일")).toBeInTheDocument();
    },
  );
});

describe("the making of cards from photos", () => {
  it("says no card could be made of a photo's 502, at no cost, and its retry sends that photo again into the list", async () => {
    const sent = answer(failed502, read);
    await choose(1);
    await heading("카드를 만들지 못했어요");
    await waitFor(() => {
      expect(screen.getByRole("alert")).toHaveTextContent(
        /^잠시 뒤에 다시 해 주세요\s횟수는 쓰지 않았어요$/u,
      );
    });
    expect(button("사진 1 크게 보기")).toBeInTheDocument();
    expect(screen.getByLabelText("다른 사진 고르기", { selector: "input" })).toBeInTheDocument();
    expect(sent.count).toBe(1);
    await userEvent.click(button("다시 시도"));
    await heading("카드 1장을 만들었어요");
    expect(sent.count).toBe(2);
    await userEvent.click(button("카드 1장 추가"));
    await waitFor(() => {
      expect(db.rows.cards).toHaveLength(1);
    });
  });
  it.each([
    ["was counted", 10, 3],
    ["is on no limit", null, 2],
  ])("says nothing of the count where a photo that failed %s", async (_, limit, after) => {
    allow(limit, 2);
    const photos = answerByPhoto();
    await choose(1);
    await waitFor(() => {
      expect(photos.sent).toEqual([1]);
    });
    allow(limit, after);
    photos.release(1, failed502);
    await heading("카드를 만들지 못했어요");
    await new Promise((resolve) => setTimeout(resolve, 150));
    expect(document.body).not.toHaveTextContent("횟수는 쓰지 않았어요");
  });
  // Leaving a failed import closes it at once: nothing is lost and nothing is left to read (#690).
  it.each([
    ["model", failed502],
    ["unavailable", { status: 503, body: { error: "unavailable" } }],
    ["limit", { status: 429, body: { error: "photo_limit", photo_limit: 10, period: "month" } }],
    ["no cards", { status: 422, body: { error: "no_cards" } }],
  ])(
    "closes failed photos (%s) on 닫기 at once, and the next import starts afresh",
    async (_, failure) => {
      answer(failure);
      await choose(2);
      await screen.findByRole("alert");
      await userEvent.click(button("닫기"));
      await waitFor(() => {
        expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
      });
      expect(screen.queryByRole("button", { name: /읽지 못했어요/ })).not.toBeInTheDocument();
      answer(read);
      await addByHand();
      await pickPhotos([new File([], "again.jpg")]);
      await makeCards();
      await heading("카드 1장을 만들었어요");
    },
  );
  it("shows one photo large over the still mascot, saying what it is used for, with no strip", async () => {
    answerByPhoto();
    await choose(1);
    await heading("카드를 만들고 있어요");
    expect(
      screen.getByText("사진은 카드를 만드는 데만 쓰고 서버에 남기지 않아요"),
    ).toBeInTheDocument();
    expect(screen.getByText("사진을 읽는 중")).toHaveAttribute("aria-live", "polite");
    expect(document.querySelector('img[src*="knowno-thinking"]')).not.toBeNull();
    expect(screen.getByRole("progressbar")).not.toHaveAttribute("aria-valuenow");
    expect(screen.queryByRole("button", { name: /^사진 1,/ })).not.toBeInTheDocument();
    await userEvent.click(button("사진 1 크게 보기"));
    expect(screen.getByRole("dialog", { name: "원본 사진" })).toBeInTheDocument();
  });
  it("reads three photos at once, the next as one is done, marking each and counting them", async () => {
    const photos = answerByPhoto();
    await choose(5);
    await waitFor(() => {
      expect(photos.sent).toEqual([1, 2, 3]);
    });
    expect(button("사진 1, 읽는 중")).toBeInTheDocument();
    expect(button("사진 4, 기다리는 중")).toBeInTheDocument();
    expect(screen.getByText("사진 5장 중 0장 읽음")).toBeInTheDocument();
    photos.release(2, cardOf("둘"));
    await waitFor(() => {
      expect(photos.sent).toEqual([1, 2, 3, 4]);
    });
    expect(button("사진 2, 카드 1장")).toBeInTheDocument();
    photos.release(3, failed502);
    await waitFor(() => {
      expect(photos.sent).toEqual([1, 2, 3, 4, 5]);
    });
    expect(button("사진 3, 읽지 못함")).toBeInTheDocument();
    expect(screen.getByText("사진 5장 중 1장 읽음")).toBeInTheDocument();
    expect(screen.getByRole("progressbar")).toHaveAttribute("aria-valuenow", "1");
  });
  it("shows the cards there are while others are read, which join them, and adds none until all are", async () => {
    const photos = answerByPhoto();
    await choose(2);
    await waitFor(() => {
      expect(photos.sent).toHaveLength(2);
    });
    photos.release(2, cardOf("둘"));
    await userEvent.click(await screen.findByRole("button", { name: "카드 1장 먼저 보기" }));
    await heading("지금까지 카드 1장");
    expect(button("카드 1장 추가")).toBeDisabled();
    expect(screen.getByText("사진 2장 중 1장 읽음")).toHaveAttribute("role", "status");
    expect(
      screen.queryByRole("button", { name: "그만하기" }),
      "every photo is sent, so there is nothing left to stop",
    ).not.toBeInTheDocument();
    photos.release(1, cardOf("하나"));
    await heading("카드 2장을 만들었어요");
    expect(button("카드 2장 추가")).toBeEnabled();
    expect(screen.getAllByRole("button", { name: /편집$/ }).map((row) => row.textContent)).toEqual([
      "하나서울",
      "둘서울",
    ]);
  });
  it.each([
    ["그만하기 over the list", "그만하기"],
    ["취소 while the photos are shown", "취소"],
  ])(
    "sends no more photos after %s, keeping the cards made and those of the photos already sent",
    async (_, stop) => {
      const photos = answerByPhoto();
      await choose(6);
      await waitFor(() => {
        expect(photos.sent).toEqual([1, 2, 3]);
      });
      photos.release(1, cardOf("하나"));
      await waitFor(() => {
        expect(photos.sent).toEqual([1, 2, 3, 4]);
      });
      if (stop === "그만하기")
        await userEvent.click(await screen.findByRole("button", { name: "카드 1장 먼저 보기" }));
      await userEvent.click(button(stop));
      await heading("지금까지 카드 1장");
      expect(cardButton("하나")).toBeInTheDocument();
      expect(screen.queryByRole("button", { name: "그만하기" })).not.toBeInTheDocument();
      // The three sent already were counted: each is read to its end and joins the list.
      photos.release(3, cardOf("셋"));
      await heading("지금까지 카드 2장");
      photos.release(2, cardOf("둘"));
      photos.release(4, cardOf("넷"));
      await heading("카드 4장을 만들었어요");
      for (const front of ["하나", "둘", "셋", "넷"]) expect(cardButton(front)).toBeInTheDocument();
      expect(photos.sent, "the fifth and the sixth are never sent").toEqual([1, 2, 3, 4]);
      expect(button("카드 4장 추가")).toBeEnabled();
    },
  );
  it("ends at once on 취소 while no photo is read, sending no other", async () => {
    const photos = answerByPhoto();
    await choose(4);
    await waitFor(() => {
      expect(photos.sent).toHaveLength(3);
    });
    await userEvent.click(button("취소"));
    await waitFor(() => {
      expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    });
    photos.release(1, read);
    await new Promise((resolve) => setTimeout(resolve, 200));
    expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    expect(screen.queryByRole("button", { name: /사진 읽는 중|확인하기/ })).not.toBeInTheDocument();
    expect(photos.sent).toHaveLength(3);
  });
  it("shows the cards of a page read in part on 취소, sending no more", async () => {
    let asked = 0;
    server.use(
      http.post(extraction, () => {
        asked += 1;
        return asked === 1
          ? HttpResponse.json({ cards: [card], partial: true, cursor: "next" })
          : new Promise<never>(() => undefined);
      }),
    );
    await choose(1);
    await waitFor(() => {
      expect(asked).toBe(2);
    });
    await userEvent.click(button("취소"));
    await heading("카드 1장을 만들었어요");
    expect(cardButton("수도")).toBeInTheDocument();
  });
  it("reads on after 닫기, counting in the bar at the page's top, which opens the list once every photo is read", async () => {
    const photos = answerByPhoto();
    const height = () => document.documentElement.style.getPropertyValue("--photo-import-bar");
    await choose(2);
    await waitFor(() => {
      expect(photos.sent).toHaveLength(2);
    });
    expect(height(), "control: no bar while the import is shown").toBe("");
    await userEvent.click(button("닫기"));
    await waitFor(() => {
      expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    });
    const bar = button("사진 읽는 중 0/2");
    // Announced as it changes, and first in the page, so it covers nothing.
    expect(within(bar).getByText("사진 읽는 중 0/2")).toHaveAttribute("aria-live", "polite");
    expect(document.body.firstElementChild).toContainElement(bar);
    // jsdom lays nothing out, so the bar measures 0.
    expect(height()).toBe("0px");
    photos.release(1, read);
    await screen.findByRole("button", { name: "사진 읽는 중 1/2" });
    photos.release(2, cardOf("강"));
    await userEvent.click(await screen.findByRole("button", { name: "카드 2장 확인하기" }));
    await heading("카드 2장을 만들었어요");
    expect(height(), "cleared as the bar goes").toBe("");
  });
  it("opens the import under way from 사진, choosing no photo, while one reads", async () => {
    answerByPhoto();
    await choose(2);
    await heading("카드를 만들고 있어요");
    await userEvent.click(button("닫기"));
    await addByHand();
    expect(
      screen.queryByLabelText("앨범에서 고르기", { selector: "input" }),
      "no picker while one reads",
    ).not.toBeInTheDocument();
    await userEvent.click(button("사진"));
    await heading("카드를 만들고 있어요");
  });
  it("reads on once the page that started it is left, its bar heading the next page", async () => {
    const photos = answerByPhoto();
    const view = await choose(1);
    await waitFor(() => {
      expect(photos.sent).toHaveLength(1);
    });
    await userEvent.click(button("닫기"));
    // Another page in the same root layout: the note's ⋯ is gone.
    view.rerender(
      <PhotoImports>
        <p>다른 페이지</p>
      </PhotoImports>,
    );
    expect(screen.queryByRole("button", { name: "노트 설정" })).not.toBeInTheDocument();
    expect(button("사진 읽는 중 0/1")).toBeInTheDocument();
    photos.release(1, read);
    await userEvent.click(await screen.findByRole("button", { name: "카드 1장 확인하기" }));
    await heading("카드 1장을 만들었어요");
  });
  it("opens the note's 카드 추가 for another way to add, once the page that started an unavailable import is left", async () => {
    testRouter.push.mockClear();
    answer({ status: 503, body: { error: "unavailable" } });
    await choose(1);
    // Control: on the note's page, 직접 입력 opens 새 카드 there.
    await userEvent.click(await screen.findByRole("button", { name: "직접 입력" }));
    expect(await screen.findByRole("dialog", { name: "새 카드" })).toBeInTheDocument();
    expect(testRouter.push).not.toHaveBeenCalled();
    cleanup();

    const away = await choose(1);
    await screen.findByRole("button", { name: "직접 입력" });
    // The note's page left with the import still open over it.
    away.rerender(
      <PhotoImports>
        <p>다른 페이지</p>
      </PhotoImports>,
    );
    await userEvent.click(button("직접 입력"));
    expect(testRouter.push).toHaveBeenCalledWith(`/decks/${deck.id}#adding`);
  });
  it("offers another photo and 직접 입력, and no retry, where a photo held nothing to learn", async () => {
    answer({ status: 422, body: { error: "no_cards" } });
    await choose(1);
    await heading("배울 내용을 찾지 못했어요");
    await waitFor(() => {
      expect(screen.getByRole("alert")).toHaveTextContent(
        /^글씨가 잘 보이는 사진으로 골라 주세요\s횟수는 쓰지 않았어요$/u,
      );
    });
    expect(screen.getByLabelText("다른 사진 고르기", { selector: "input" })).toBeInTheDocument();
    expect(screen.queryByRole("button", { name: "다시 시도" })).not.toBeInTheDocument();
    await userEvent.click(button("직접 입력"));
    expect(await screen.findByRole("dialog", { name: "새 카드" })).toBeInTheDocument();
  });
  it("offers 직접 입력 and 엑셀·CSV 파일 where photos cannot be read, each its own way, and neither for a passing failure", async () => {
    answer({ status: 503, body: { error: "not_configured" } });
    await choose(1);
    await heading("카드를 만들지 못했어요");
    expect(screen.queryByRole("button", { name: "직접 입력" })).not.toBeInTheDocument();
    cleanup();

    answer({ status: 503, body: { error: "unavailable" } });
    await choose(2);
    await screen.findByText(describeFailure({ kind: "unavailable" }));
    expect(screen.queryByRole("button", { name: "다시 시도" })).not.toBeInTheDocument();
    expect(screen.queryByText("다른 사진 고르기")).not.toBeInTheDocument();
    expect(button("직접 입력")).toBeInTheDocument();
    await userEvent.click(button("엑셀·CSV 파일"));
    expect(await screen.findByRole("dialog", { name: "파일에서 카드 추가" })).toBeInTheDocument();
  });
  it("tells of the photos not read over the cards of the rest, and sends only those again", async () => {
    const photos = answerByPhoto();
    await choose(3);
    await waitFor(() => {
      expect(photos.sent).toHaveLength(3);
    });
    // The one read is counted, and neither that fails.
    allow(10, 3);
    photos.release(1, failed502);
    photos.release(2, cardOf("둘"));
    photos.release(3, failed502);
    await heading("카드 1장을 만들었어요");
    expect(screen.getByText("사진 1, 3에서 카드를 만들지 못했어요")).toBeInTheDocument();
    expect(await screen.findByText("횟수는 쓰지 않았어요")).toBeInTheDocument();
    expect(button("카드 1장 추가"), "the cards made wait for nothing").toBeEnabled();
    await userEvent.click(button("다시 시도"));
    await waitFor(() => {
      expect(photos.sent).toEqual([1, 1, 2, 3, 3]);
    });
    expect(screen.getByText("사진 2장 중 0장 읽음")).toBeInTheDocument();
    photos.release(1, cardOf("하나"));
    photos.release(3, failed502);
    await heading("카드 2장을 만들었어요");
    // By its place among the photos picked, not among those read.
    expect(screen.getByText("사진 3에서 카드를 만들지 못했어요")).toBeInTheDocument();
    await userEvent.click(button("빼기"));
    expect(screen.queryByText(/만들지 못했어요/)).not.toBeInTheDocument();
    expect(button("카드 2장 추가")).toBeEnabled();
    expect(photos.sent).toHaveLength(5);
  });
  it("tells of what holds for every photo over what one of them failed of", async () => {
    answer(
      { status: 422, body: { error: "no_cards" } },
      { status: 403, body: { error: "suspended" } },
    );
    await choose(2);
    expect(await screen.findByText(describeFailure({ kind: "suspended" }))).toBeInTheDocument();
    expect(screen.queryByRole("button", { name: "다시 시도" })).not.toBeInTheDocument();
  });
  it("offers no retry for photos that sending again cannot help, saying why", async () => {
    answer({ status: 422, body: { error: "no_cards" } }, read);
    await choose(2);
    await heading("카드 1장을 만들었어요");
    expect(screen.getByText(describeFailure({ kind: "noCards" }))).toBeInTheDocument();
    expect(screen.queryByRole("button", { name: "다시 시도" })).not.toBeInTheDocument();
    expect(button("빼기")).toBeInTheDocument();
  });
  it("reads only the photos the period leaves by the time they are sent, and says so", async () => {
    allow(10, 7, "day");
    const photos = answerByPhoto();
    await gather(3);
    await heading("사진 3장");
    await screen.findByText("한 번에 10장까지, 오늘 3장 남았어요");
    allow(10, 9, "day");
    await makeCards();
    expect(
      await screen.findByText("오늘 1장 더 만들 수 있어요. 처음 1장만 읽어요."),
    ).toBeInTheDocument();
    await waitFor(() => {
      expect(photos.sent).toEqual([1]);
    });
    expect(screen.queryByRole("button", { name: /^사진 2/ })).not.toBeInTheDocument();
  });
  it("reads every photo, with no note, when no limit applies", async () => {
    allow(null, 40);
    const photos = answerByPhoto();
    await choose(3);
    await waitFor(() => {
      expect(photos.sent).toHaveLength(3);
    });
    expect(screen.queryByText(/더 만들 수 있어요/)).not.toBeInTheDocument();
  });
  it("shows the period's limit before sending any photo when none is left", async () => {
    const sent = answer(read);
    await open(deck);
    await addByHand();
    allow(10, 10);
    await pickPhotos([new File([], "photo.jpg")]);
    expect(
      await screen.findByText(describeFailure({ kind: "limit", limit: 10, period: "month" })),
    ).toBeInTheDocument();
    expect(sent.count).toBe(0);
    expect(screen.queryByRole("button", { name: "다시 시도" })).not.toBeInTheDocument();
    expect(button("직접 입력")).toBeInTheDocument();
  });
  it("adds more photos to the list, reading those alone", async () => {
    const photos = answerByPhoto();
    await choose(1);
    await waitFor(() => {
      expect(photos.sent).toEqual([1]);
    });
    photos.release(1, read);
    await heading("카드 1장을 만들었어요");
    fireEvent.change(screen.getByLabelText("사진 더 추가", { selector: "input" }), {
      target: { files: [new File([], "more.jpg")] },
    });
    await waitFor(() => {
      expect(photos.sent).toEqual([1, 2]);
    });
    photos.release(2, cardOf("강"));
    await heading("카드 2장을 만들었어요");
    expect(button("사진 1, 카드 1장")).toBeInTheDocument();
    expect(button("사진 2, 카드 1장")).toBeInTheDocument();
  });
});

describe("what goes on while the import is left or fails", () => {
  const settle = () => new Promise((resolve) => setTimeout(resolve, 150));
  /** Holds every request to the service's tables from now on until it is called. */
  function holdTables() {
    const { promise: held, resolve } = Promise.withResolvers<void>();
    server.use(
      http.all(`${supabaseUrl}/rest/v1/*`, async () => {
        await held;
        return undefined;
      }),
    );
    return resolve;
  }
  /** The canvas failing as one out of memory does. */
  function breakCanvas() {
    vi.spyOn(HTMLCanvasElement.prototype, "toDataURL").mockImplementation(() => {
      throw new DOMException("memory", "InvalidStateError");
    });
  }

  it("leaves the next import alone once the allowance of one ended before it is known", async () => {
    const { promise: held, resolve: release } = Promise.withResolvers<void>();
    let asked = 0;
    const sent = answer(read);
    await gather(1);
    await screen.findByText(/남았어요/u);
    server.use(
      http.post(`${supabaseUrl}/rest/v1/rpc/extraction_allowance`, async () => {
        asked += 1;
        if (asked === 1) await held;
        return HttpResponse.json([{ photo_limit: 10, used: 2, period: "month" }]);
      }),
    );
    await makeCards();
    await waitFor(() => {
      expect(asked).toBe(1);
    });
    await userEvent.click(button("취소"));
    expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    await addByHand();
    await pickPhotos([new File([], "next.jpg")]);
    await makeCards();
    await heading("카드 1장을 만들었어요");
    release();
    await settle();
    expect(screen.getByRole("heading", { name: "카드 1장을 만들었어요" })).toBeInTheDocument();
    expect(sent.count, "the one ended sends nothing").toBe(1);
  });
  it("cannot be left while its cards are saved, and then opens their note", async () => {
    answer(read);
    await choose(1);
    await heading("카드 1장을 만들었어요");
    const release = holdTables();
    await userEvent.click(button("카드 1장 추가"));
    await screen.findByRole("button", { name: "저장 중" });
    expect(button("닫기")).toBeDisabled();
    expect(cardButton("수도").closest("[inert]"), "no card changes meanwhile").not.toBeNull();
    expect(button("사진 작업")).toBeDisabled();
    expect(button("단어장 노트에 추가돼요")).toBeDisabled();
    window.history.back();
    await settle();
    expect(screen.getAllByRole("dialog"), "nothing asks").toHaveLength(1);
    expect(testRouter.push).not.toHaveBeenCalled();
    release();
    await waitFor(() => {
      expect(testRouter.push.mock.calls).toEqual([[`/decks/${deck.id}`]]);
    });
    expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    expect(db.rows.cards).toHaveLength(1);
  });
  it("opens no page once a save's import went meanwhile", async () => {
    answer(read);
    const view = await choose(1);
    await heading("카드 1장을 만들었어요");
    const release = holdTables();
    await userEvent.click(button("카드 1장 추가"));
    await screen.findByRole("button", { name: "저장 중" });
    view.unmount();
    release();
    await settle();
    expect(testRouter.push).not.toHaveBeenCalled();
  });
  it("says a photo the browser cannot draw is not read, leaving none as being read", async () => {
    breakCanvas();
    await gather(1);
    await userEvent.click(button("돌리기"));
    expect(await screen.findByText(describeFailure({ kind: "unreadable" }))).toBeInTheDocument();
    expect(button("돌리기")).toBeEnabled();
    await makeCards();
    await heading("사진을 가져오지 못했어요");
  });
  it("ends the reading on an error nobody foresaw, which can be tried again", async () => {
    answer(read);
    vi.spyOn(candidates, "parseCandidates").mockImplementationOnce(() => {
      throw new Error("unforeseen");
    });
    await choose(1);
    await heading("카드를 만들지 못했어요");
    await userEvent.click(button("다시 시도"));
    await heading("카드 1장을 만들었어요");
  });
});

describe("the list of cards made", () => {
  const noun = { kind: "part_of_speech", category: "noun", text: "명" };
  const apple = {
    kind: "vocabulary",
    type: "concept",
    front: "apple",
    answer: "사과",
    topic: "과일",
    senses: [
      { labels: [noun], meaning: "사과", examples: [] },
      { labels: [], meaning: "사과나무", examples: [] },
    ],
    pronunciation: "ˈæpəl",
    extras: [{ label: "유의어", text: "pome" }],
  };
  const identify = { ...card, type: "identify", front: "수도는?", answer: "서울" };
  const words = { status: 200, body: { cards: [apple] } };
  /** The ⋯ menu of the list, opened at [at], a day on which a report is offered where not said. */
  async function openMenu(at = reportsFrom + 86_400_000) {
    const clock = vi.spyOn(Date, "now").mockReturnValue(at);
    await userEvent.click(screen.getByRole("button", { name: "사진 작업" }));
    clock.mockRestore();
    return screen.getByRole("menu", { name: "사진 작업" });
  }
  /** The type and payload of a stored card's first 칸. */
  function firstBlock(side: unknown) {
    const first: unknown = Array.isArray(side) ? side[0] : undefined;
    return { type: field(first, "type"), payload: field(first, "payload") };
  }
  /** A menu's items of every role, in their order. */
  function items(menu: HTMLElement) {
    return Array.from(menu.querySelectorAll("[role^=menuitem]"));
  }
  it("turns a vocabulary section's cards from its menu, and saves both directions as two cards", async () => {
    answer(words);
    await choose(1);
    expect(
      await screen.findByRole("heading", { name: "카드 1장을 만들었어요" }),
    ).toBeInTheDocument();
    expect(
      screen.queryByRole("heading", { name: /과일/ }),
      "one topic alone has no heading",
    ).not.toBeInTheDocument();
    const menu = await openMenu();
    expect(
      items(menu).map((item) => [item.textContent, item.getAttribute("aria-checked")]),
    ).toEqual([
      ["앞면에 단어", "true"],
      ["앞면에 뜻", "false"],
      ["양쪽 방향 모두", "false"],
      ["첫 뜻만", "false"],
      ["라벨 표시", "true"],
      ["발음 표시", "false"],
      ["유의어 등 표시", "false"],
      ["이 묶음 빼기", null],
      ["다른 사진 고르기", null],
      ["만든 카드 신고하기", null],
    ]);
    await userEvent.click(within(menu).getByRole("menuitemradio", { name: "앞면에 뜻" }));
    expect(screen.queryByRole("menu")).not.toBeInTheDocument();
    // The row's edit button is named by its front, which now is the meaning.
    expect(
      screen.getByRole("button", { name: /^\[명\] 사과\n사과나무, apple, 편집$/u }),
    ).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "카드 1장 추가" })).toBeInTheDocument();
    await userEvent.click(
      within(await openMenu()).getByRole("menuitemradio", {
        name: "양쪽 방향 모두",
      }),
    );
    await userEvent.click(screen.getByRole("button", { name: "카드 2장 추가" }));
    await waitFor(() => {
      expect(db.rows.cards).toHaveLength(2);
    });
    // One card word to meaning, the other meaning to word.
    expect(
      db.rows.cards.map((row) => [row.card_key, firstBlock(row.front).type, row.back]).sort(),
    ).toEqual([
      ["[명] 사과 사과나무", "senses", []],
      ["apple", "senses", []],
    ]);
    expect(db.rows.cards.map((row) => field(firstBlock(row.front).payload, "ask")).sort()).toEqual([
      "meaning",
      "term",
    ]);
  });
  it("moves a meaning up and down through its ⋯, its field, its labels and the focus going with it", async () => {
    answer(words);
    await choose(1);
    await screen.findByRole("heading", { name: "카드 1장을 만들었어요" });
    await userEvent.click(screen.getByRole("button", { name: /^apple, .*편집$/su }));
    const sheet = screen.getByRole("dialog", { name: "카드 편집" });
    expect(within(sheet).getByRole("textbox", { name: "1번째 뜻 · [명]" })).toHaveValue("사과");
    expect(within(sheet).getByRole("textbox", { name: "2번째 뜻" })).toHaveValue("사과나무");

    await userEvent.click(within(sheet).getByRole("button", { name: "2번째 뜻 메뉴" }));
    const menu = within(sheet).getByRole("menu", { name: "2번째 뜻 메뉴" });
    expect(
      within(menu)
        .getAllByRole("menuitem")
        .map((item) => item.textContent),
    ).toEqual(["위로", "아래로"]);
    await userEvent.click(within(menu).getByRole("menuitem", { name: "위로" }));
    expect(within(sheet).getByRole("textbox", { name: "1번째 뜻" })).toHaveValue("사과나무");
    expect(within(sheet).getByRole("textbox", { name: "2번째 뜻 · [명]" })).toHaveValue("사과");
    expect(
      within(sheet).getByRole("button", { name: "1번째 뜻 메뉴" }),
      "the focus moved up with the meaning",
    ).toHaveFocus();

    await userEvent.click(within(sheet).getByRole("button", { name: "1번째 뜻 메뉴" }));
    await userEvent.click(within(sheet).getByRole("menuitem", { name: "아래로" }));
    expect(within(sheet).getByRole("textbox", { name: "2번째 뜻" })).toHaveValue("사과나무");
    expect(
      within(sheet).getByRole("button", { name: "2번째 뜻 메뉴" }),
      "the focus moved down with the meaning",
    ).toHaveFocus();
  });
  it("keeps or leaves out each meaning by its round check, 완료 disabled while every one is out, and applies the edits", async () => {
    answer(words);
    await choose(1);
    await screen.findByRole("heading", { name: "카드 1장을 만들었어요" });
    await userEvent.click(screen.getByRole("button", { name: /^apple, .*편집$/su }));
    const sheet = screen.getByRole("dialog", { name: "카드 편집" });
    const first = within(sheet).getByRole("checkbox", { name: "1번째 뜻 넣기" });
    const second = within(sheet).getByRole("checkbox", { name: "2번째 뜻 넣기" });
    expect(first).toBeChecked();
    await userEvent.click(first);
    await userEvent.click(second);
    expect(within(sheet).getByRole("button", { name: "완료" })).toBeDisabled();
    await userEvent.click(second);
    expect(
      within(sheet).getByRole("button", { name: "완료" }),
      "control: one meaning kept",
    ).toBeEnabled();

    await userEvent.clear(within(sheet).getByRole("textbox", { name: "2번째 뜻" }));
    await userEvent.clear(within(sheet).getByRole("textbox", { name: "앞면" }));
    await userEvent.type(within(sheet).getByRole("textbox", { name: "앞면" }), "Apple");
    await userEvent.click(within(sheet).getByRole("button", { name: "완료" }));

    expect(screen.queryByRole("dialog", { name: "카드 편집" })).not.toBeInTheDocument();
    const row = screen.getByRole("button", { name: /^Apple, .*편집$/su });
    expect(row, "the meaning left empty keeps its text").toHaveTextContent("사과나무");
    expect(row, "the meaning left out is not shown").not.toHaveTextContent("[명]");

    // Reopened, the meaning left out is there, unchecked, as on the phone.
    await userEvent.click(row);
    const again = screen.getByRole("dialog", { name: "카드 편집" });
    expect(within(again).getByRole("checkbox", { name: "1번째 뜻 넣기" })).not.toBeChecked();
    expect(within(again).getByRole("textbox", { name: "1번째 뜻 · [명]" })).toHaveValue("사과");
    expect(within(again).getByRole("checkbox", { name: "2번째 뜻 넣기" })).toBeChecked();
    await userEvent.click(within(again).getByRole("button", { name: "완료" }));

    await userEvent.click(screen.getByRole("button", { name: "카드 1장 추가" }));
    await waitFor(() => {
      expect(db.rows.cards).toHaveLength(1);
    });
    const stored = field(firstBlock(db.rows.cards[0]?.front).payload, "senses");
    expect(
      Array.isArray(stored) ? stored.map((sense) => field(sense, "meaning")) : stored,
      "only the kept meaning is saved",
    ).toEqual(["사과나무"]);
  });
  it("edits a note's 앞면 and 뒷면, and names nothing 블록", async () => {
    answer(read);
    await choose(1);
    await screen.findByRole("heading", { name: "카드 1장을 만들었어요" });
    await userEvent.click(screen.getByRole("button", { name: /^수도, .*편집$/su }));
    const sheet = screen.getByRole("dialog", { name: "카드 편집" });
    expect(within(sheet).queryByRole("checkbox"), "a note has no meanings").not.toBeInTheDocument();
    const named = [sheet, ...sheet.querySelectorAll("*")].map(
      (element) => `${element.textContent} ${element.getAttribute("aria-label") ?? ""}`,
    );
    expect(named.filter((text) => text.includes("블록"))).toEqual([]);
    await userEvent.clear(within(sheet).getByRole("textbox", { name: "뒷면" }));
    await userEvent.type(within(sheet).getByRole("textbox", { name: "뒷면" }), "대한민국의 수도");
    await userEvent.click(within(sheet).getByRole("button", { name: "완료" }));
    expect(screen.getByRole("button", { name: /^수도, .*편집$/su })).toHaveTextContent(
      "대한민국의 수도",
    );
  });
  it("shows the first sense alone without its part of speech, with the pronunciation and extras, as the menu sets", async () => {
    answer(words);
    await choose(1);
    await screen.findByRole("heading", { name: "카드 1장을 만들었어요" });
    for (const setting of ["첫 뜻만", "라벨 표시", "발음 표시", "유의어 등 표시"])
      await userEvent.click(
        within(await openMenu()).getByRole("menuitemcheckbox", {
          name: setting,
        }),
      );
    const row = cardButton("apple");
    expect(row).toHaveTextContent("ˈæpəl");
    expect(row).not.toHaveTextContent("사과나무");
    expect(row).not.toHaveTextContent("[명]");
    expect(row).toHaveTextContent("유의어 pome");
    await userEvent.click(screen.getByRole("button", { name: "카드 1장 추가" }));
    await waitFor(() => {
      expect(db.rows.cards).toHaveLength(1);
    });
    expect(db.rows.cards[0]).toMatchObject({ template_version: 2, back: [] });
    expect(db.rows.cards[0]?.front).toEqual([
      expect.objectContaining({
        type: "senses",
        payload: {
          term: "apple",
          ask: "term",
          senses: [{ labels: [], meaning: "사과", examples: [] }],
        },
      }),
      expect.objectContaining({
        type: "text",
        payload: { front: "", back: "ˈæpəl\n유의어 pome" },
      }),
    ]);
  });
  it("swaps a note section's sides, and leaves a section out and puts it back from its menu", async () => {
    answer({ status: 200, body: { cards: [card, { ...card, front: "인구", answer: "많음" }] } });
    await choose(1);
    await screen.findByRole("heading", { name: "카드 2장을 만들었어요" });
    const menu = await openMenu();
    expect(items(menu).map((item) => item.textContent)).toEqual([
      "앞면과 뒷면 바꾸기",
      "이 묶음 빼기",
      "다른 사진 고르기",
      "만든 카드 신고하기",
    ]);
    await userEvent.click(
      within(menu).getByRole("menuitemcheckbox", { name: "앞면과 뒷면 바꾸기" }),
    );
    expect(screen.getByRole("button", { name: "서울, 수도, 편집" })).toBeInTheDocument();
    await userEvent.click(within(await openMenu()).getByRole("menuitem", { name: "이 묶음 빼기" }));
    expect(screen.getAllByText("추가하지 않아요")).toHaveLength(2);
    expect(screen.getByRole("button", { name: "카드 0장 추가" })).toBeDisabled();
    await userEvent.click(within(await openMenu()).getByRole("menuitem", { name: "이 묶음 넣기" }));
    expect(screen.queryByText("추가하지 않아요")).not.toBeInTheDocument();
    await userEvent.click(screen.getByRole("button", { name: "카드 2장 추가" }));
    await waitFor(() => {
      expect(db.rows.cards).toHaveLength(2);
    });
    expect(
      db.rows.cards.map((row) => field(firstBlock(row.front).payload, "front")).sort(),
    ).toEqual(["많음", "서울"]);
  });
  it("closes the menu on Escape alone, returning focus to its button, and keeps the sheet open", async () => {
    answer(words);
    await choose(1);
    await screen.findByRole("heading", { name: "카드 1장을 만들었어요" });
    const menu = await openMenu();
    expect(within(menu).getByRole("menuitemradio", { name: "앞면에 단어" })).toHaveFocus();
    await userEvent.keyboard("{ArrowDown}");
    expect(within(menu).getByRole("menuitemradio", { name: "앞면에 뜻" })).toHaveFocus();
    await userEvent.keyboard("{Escape}");
    expect(screen.queryByRole("menu")).not.toBeInTheDocument();
    expect(screen.getByRole("button", { name: "사진 작업" })).toHaveFocus();
    expect(screen.getByRole("heading", { name: "카드 1장을 만들었어요" })).toBeInTheDocument();
  });
  it("marks a card the deck holds 이미 노트에 있어요 and leaves it out, beside a new one included", async () => {
    db.seed("cards", cardRow("held", "deck", "수도"));
    answer({ status: 200, body: { cards: [card, { ...card, front: "인구", answer: "많음" }] } });
    await choose(1);
    await screen.findByRole("heading", { name: "카드 2장을 만들었어요" });
    expect(await screen.findByText("이미 노트에 있어요")).toBeInTheDocument();
    expect(cardButton("수도")).toHaveAccessibleName("수도, 서울, 이미 노트에 있어요, 편집");
    expect(cardButton("인구")).toHaveAccessibleName("인구, 많음, 편집");
    expect(button("카드 1장 추가")).toBeEnabled();
    await userEvent.click(button("수도 넣기"));
    expect(button("카드 2장 추가")).toBeEnabled();
  });
  it("merges a card the deck holds, once put back in, into it on saving, as the phone does, beside a new one inserted", async () => {
    db.seed("cards", cardRow("held", "deck", "수도"));
    answer({ status: 200, body: { cards: [card, { ...card, front: "인구", answer: "많음" }] } });
    await choose(1);
    await screen.findByRole("heading", { name: "카드 2장을 만들었어요" });
    await userEvent.click(await screen.findByRole("button", { name: "수도 넣기" }));
    await userEvent.click(screen.getByRole("button", { name: "카드 2장 추가" }));
    await waitFor(() => {
      expect(db.rows.cards).toHaveLength(2);
    });
    await waitFor(() => {
      expect(db.rows.cards[0]?.front).toEqual([
        expect.objectContaining({
          type: "text",
          v: 3,
          payload: { front: "수도", back: "수도 back" },
        }),
        expect.objectContaining({ type: "text", v: 3, payload: { front: "", back: "서울" } }),
      ]);
      expect(db.rows.cards[0]?.back).toEqual([]);
    });
    expect(db.rows.cards[0]?.id).toBe(uuidOf("held"));
    // The rows are written before the action answers; the screen closes once it has.
    await waitFor(() => {
      expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    });
  });
  it("heads each topic where a photo has several, and names them in the menu, each with its own form", async () => {
    answer({ body: { cards: [card, identify] } });
    await choose(1);
    await heading("카드 2장을 만들었어요");
    expect(screen.getByRole("heading", { name: "도시 1" })).toBeInTheDocument();
    expect(screen.getByRole("heading", { name: "판별 · 도시 1" })).toBeInTheDocument();
    expect(cardButton("수도는\\?"), "an identify card waits to be chosen").toHaveAccessibleName(
      "수도는?, 서울, 추가하지 않아요, 편집",
    );
    expect(button("카드 1장 추가")).toBeInTheDocument();
    const menu = await openMenu();
    expect(items(menu).map((item) => item.textContent)).toEqual([
      "도시",
      "판별 · 도시",
      "다른 사진 고르기",
      "만든 카드 신고하기",
    ]);
    await userEvent.click(within(menu).getByRole("menuitem", { name: "판별 · 도시" }));
    const own = screen.getByRole("menu", { name: "판별 · 도시" });
    expect(items(own).map((item) => item.textContent)).toEqual([
      "앞면과 뒷면 바꾸기",
      "이 묶음 넣기",
    ]);
    expect(within(own).getByRole("menuitemcheckbox")).toHaveFocus();
    await userEvent.click(within(own).getByRole("menuitem", { name: "이 묶음 넣기" }));
    expect(screen.queryByRole("menu")).not.toBeInTheDocument();
    expect(button("카드 2장 추가")).toBeInTheDocument();
    expect(items(await openMenu()), "the menu opens on every section again").toHaveLength(4);
  });
  it("heads the photos where there are several and names them in the menu, with no topic line or form under them", async () => {
    const photos = answerByPhoto();
    await choose(2);
    await waitFor(() => {
      expect(photos.sent).toHaveLength(2);
    });
    photos.release(1, read);
    photos.release(2, { body: { cards: [card, river] } });
    await heading("카드 2장을 만들었어요");
    // The card both hold stands under the photo read first, and is theirs both.
    expect(button("사진 1, 카드 1장")).toBeInTheDocument();
    expect(button("사진 2, 카드 1장, 겹친 1장은 합쳤어요")).toBeInTheDocument();
    expect(screen.queryByRole("heading", { name: /도시/ })).not.toBeInTheDocument();
    const menu = await openMenu();
    expect(items(menu).map((item) => item.textContent)).toEqual([
      "사진 1",
      "사진 2",
      "만든 카드 신고하기",
    ]);
    await userEvent.click(within(menu).getByRole("menuitem", { name: "사진 2" }));
    await userEvent.click(screen.getByRole("menuitemcheckbox", { name: "앞면과 뒷면 바꾸기" }));
    expect(cardButton("한강")).toBeInTheDocument();
    expect(cardButton("수도")).toBeInTheDocument();
  });
  it("collapses and expands each photo's group from its header, its cards still saved", async () => {
    const photos = answerByPhoto();
    await choose(2);
    await waitFor(() => {
      expect(photos.sent).toHaveLength(2);
    });
    photos.release(1, cardOf("하나"));
    photos.release(2, cardOf("둘"));
    await heading("카드 2장을 만들었어요");
    const first = button("사진 1, 카드 1장");
    expect(first).toHaveAttribute("aria-expanded", "true");
    await userEvent.click(first);
    expect(first).toHaveAttribute("aria-expanded", "false");
    expect(screen.queryByRole("button", { name: /^하나/ })).not.toBeInTheDocument();
    expect(cardButton("둘")).toBeInTheDocument();
    expect(button("카드 2장 추가")).toBeInTheDocument();
    await userEvent.click(first);
    expect(cardButton("하나")).toBeInTheDocument();
  });
  it("counts two photos' cards of one front and different answers apart, and saves one card", async () => {
    const photos = answerByPhoto();
    await choose(2);
    await waitFor(() => {
      expect(photos.sent).toHaveLength(2);
    });
    photos.release(1, read);
    photos.release(2, { body: { cards: [{ ...card, answer: "서울특별시" }] } });
    await heading("카드 2장을 만들었어요");
    await userEvent.click(button("카드 1장 추가"));
    await waitFor(() => {
      expect(db.rows.cards).toHaveLength(1);
    });
  });
  it("leaves a card out from its editing and puts it back in", async () => {
    answer({ body: { cards: [card, river] } });
    await choose(1);
    await heading("카드 2장을 만들었어요");
    await userEvent.click(cardButton("강"));
    await userEvent.click(button("빼기"));
    expect(screen.queryByRole("dialog", { name: "카드 편집" })).not.toBeInTheDocument();
    expect(screen.getByText("추가하지 않아요")).toBeInTheDocument();
    expect(button("카드 1장 추가")).toBeInTheDocument();
    await userEvent.click(cardButton("강"));
    expect(
      screen.queryByRole("button", { name: "빼기" }),
      "one left out already is not left out again",
    ).not.toBeInTheDocument();
    await userEvent.click(
      within(screen.getByRole("dialog", { name: "카드 편집" })).getByRole("button", {
        name: "닫기",
      }),
    );
    await userEvent.click(button("강 넣기"));
    expect(button("카드 2장 추가")).toBeInTheDocument();
  });
  it("draws every card of two sides alike, however long, its answer whole beside the front", async () => {
    const long = "이산화 탄소와 물이 빛을 받아 포도당과 산소로 바뀌는 과정을 모두 부르는 말";
    answer({ body: { cards: [card, { ...river, answer: long }] } });
    await choose(1);
    await heading("카드 2장을 만들었어요");
    const shape = (front: string) =>
      Array.from(cardButton(front).querySelectorAll("span"))
        .slice(0, 1)
        .map((span) => span.className);
    expect(shape("강")).toEqual(shape("수도"));
    expect(cardButton("강")).toHaveTextContent(long);
    for (const element of [cardButton("강"), ...cardButton("강").querySelectorAll("*")])
      expect(element.className).not.toMatch(/truncate|line-clamp/u);
  });
  it("edits a cloze card as its 칸, with no way to add a file, and saves the edit", async () => {
    answer({
      body: { cards: [{ ...card, type: "cloze", front: "{{c1::서울}}은 수도다", answer: null }] },
    });
    await choose(1);
    await heading("카드 1장을 만들었어요");
    await userEvent.click(screen.getByRole("button", { name: /편집$/u }));
    const editor = screen.getByRole("dialog", { name: "카드 편집" });
    expect(within(editor).queryByRole("button", { name: "+ 칸 추가" })).not.toBeInTheDocument();
    const field = within(editor).getAllByRole("textbox")[0];
    if (!field) throw new Error("no field");
    await userEvent.type(field, "!", { initialSelectionStart: 999 });
    await userEvent.click(within(editor).getByRole("button", { name: "완료" }));
    expect(screen.queryByRole("dialog", { name: "카드 편집" })).not.toBeInTheDocument();
    await userEvent.click(button("카드 1장 추가"));
    await waitFor(() => {
      expect(db.rows.cards).toHaveLength(1);
    });
    expect(JSON.stringify(db.rows.cards[0]?.front)).toContain("!");
  });
  it("merges a photo's cards of one front into one row, joining their backs and senses", async () => {
    const pear = { ...apple, senses: [{ labels: [], meaning: "배나무", examples: [] }] };
    answer({
      status: 200,
      body: {
        cards: [
          card,
          { ...card, answer: "서울특별시" },
          { ...card, answer: "서울" },
          apple,
          { ...apple, front: "Apple", senses: [...apple.senses, ...pear.senses] },
        ],
      },
    });
    await choose(1);
    expect(
      await screen.findByRole("heading", { name: "카드 2장을 만들었어요" }),
    ).toBeInTheDocument();
    // Each line of the joined back is a block of its own, so the lines run together as text.
    expect(cardButton("수도")).toHaveTextContent("수도서울서울특별시");
    expect(cardButton("apple")).toHaveTextContent("apple[명]사과사과나무배나무");
  });
  it("remembers each section's form for the deck it saved into, and takes it when that deck is chosen", async () => {
    answer(words);
    await choose(1);
    await screen.findByRole("heading", { name: "카드 1장을 만들었어요" });
    await userEvent.click(
      within(await openMenu()).getByRole("menuitemradio", {
        name: "앞면에 뜻",
      }),
    );
    await userEvent.click(screen.getByRole("button", { name: "카드 1장 추가" }));
    await waitFor(() => {
      expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    });
    cleanup();
    answer(words);
    await choose(1);
    await screen.findByRole("heading", { name: "카드 1장을 만들었어요" });
    // The deck the import opens on takes its remembered form.
    const asksMeaning = () => screen.queryAllByRole("button", { name: /^\[명\]/u }).length > 0;
    expect(asksMeaning()).toBe(true);
    // A new deck has no remembered form and keeps the one set; choosing the deck again takes its own.
    await userEvent.click(screen.getByRole("button", { name: "단어장 노트에 추가돼요" }));
    await userEvent.click(screen.getByRole("radio", { name: "새 노트" }));
    await userEvent.click(
      within(await openMenu()).getByRole("menuitemradio", {
        name: "앞면에 단어",
      }),
    );
    expect(asksMeaning()).toBe(false);
    await userEvent.click(screen.getByRole("button", { name: "새 노트에 추가돼요" }));
    await userEvent.click(screen.getByRole("radio", { name: "단어장" }));
    expect(asksMeaning()).toBe(true);
  });
  it("appends a page's later parts without repeats while it shows the photo, counting it once", async () => {
    const bodies: unknown[] = [];
    const { promise: held, resolve: release } = Promise.withResolvers<void>();
    const answers = [
      { cards: [card], partial: true, cursor: "first" },
      { cards: [{ ...card, front: " 수도" }, river], partial: true, cursor: "second" },
      { cards: [], partial: false },
    ];
    server.use(
      http.post(extraction, async ({ request }) => {
        bodies.push(await request.json());
        if (bodies.length === 2) await held;
        return HttpResponse.json(answers[bodies.length - 1]);
      }),
    );
    await choose(1);
    await waitFor(() => {
      expect(bodies).toHaveLength(2);
    });
    expect(screen.getByRole("heading", { name: "카드를 만들고 있어요" })).toBeInTheDocument();
    release();
    await heading("카드 2장을 만들었어요");
    expect(bodies.map((body) => field(body, "cursor"))).toEqual([undefined, "first", "second"]);
    expect(new Set(bodies.map((body) => field(body, "image"))).size).toBe(1);
  });
  it.each([
    ["model fails", { status: 502, body: { error: "model_error" } }],
    ["cursor is too old", { status: 410, body: { error: "cursor_expired" } }],
    ["limit is reached", { status: 429, body: { photo_limit: 1, period: "month" } }],
  ])(
    "keeps the cards of a page read in part once the %s, as a page that held more",
    async (_, next) => {
      const sent = answer({ body: { cards: [card], partial: true, cursor: "next" } }, next);
      await choose(1);
      await heading("카드 1장을 만들었어요");
      expect(screen.getByText("카드가 많아 일부만 만들었어요")).toBeInTheDocument();
      expect(document.body).not.toHaveTextContent("횟수는 쓰지 않았어요");
      expect(screen.queryByRole("button", { name: "다시 시도" })).not.toBeInTheDocument();
      expect(sent.count).toBe(2);
      await userEvent.click(button("카드 1장 추가"));
      await waitFor(() => {
        expect(db.rows.cards).toHaveLength(1);
      });
    },
  );
  it("offers the report from the day it is taken, with no line or rule for it before, on a page left open too", async () => {
    answer(read, { body: { cards: [river] } });
    await choose(2);
    await heading("카드 2장을 만들었어요");
    for (const [at, last] of [
      [reportsFrom - 1, []],
      [reportsFrom, [["만든 카드 신고하기"]]],
      [reportsFrom + 1, [["만든 카드 신고하기"]]],
    ] as const) {
      const menu = await openMenu(at);
      expect(
        within(menu)
          .getAllByRole("group")
          .map((group) => items(group).map((item) => item.textContent)),
      ).toEqual([["사진 1", "사진 2"], ...last]);
      await userEvent.keyboard("{Escape}");
    }
  });
  it("reports the one card made from the ⋯, its 칸 and the reason sent, and says so", async () => {
    answer(read);
    const reports: unknown[] = [];
    server.use(
      http.post(`${supabaseUrl}/rest/v1/card_reports`, async ({ request }) => {
        reports.push(await request.json());
        return new HttpResponse(null, { status: 201 });
      }),
    );
    await choose(1);
    await heading("카드 1장을 만들었어요");
    await openMenu();
    await userEvent.click(screen.getByRole("menuitem", { name: "만든 카드 신고하기" }));
    const dialog = screen.getByRole("dialog", { name: "신고 이유" });
    expect(dialog).toHaveAccessibleDescription("고른 카드의 내용도 함께 보내요");
    const send = within(dialog).getByRole("button", { name: "신고" });
    expect(send, "waits for a reason").toBeDisabled();
    const radios = within(dialog).getAllByRole("radio");
    expect(radios.map((radio) => radio.textContent)).toEqual([
      "부적절한 내용",
      "성적인 내용, 아동 안전",
      "틀린 내용",
      "저작권 침해",
      "기타",
    ]);
    expect(
      radios.filter((radio) => radio.getAttribute("aria-checked") === "true"),
      "nothing is chosen for the user",
    ).toEqual([]);
    await userEvent.click(within(dialog).getByRole("radio", { name: "틀린 내용" }));
    await userEvent.click(send);
    await screen.findByText("신고했어요. 검토할게요.");
    expect(reports).toMatchObject([{ reason: "wrong", back: [] }]);
    expect(firstBlock(field(reports[0], "front"))).toMatchObject({ payload: { front: "수도" } });
  });
  it("asks which of several cards is reported, one left out too, and says when it could not be sent", async () => {
    answer({ status: 200, body: { cards: [card, { ...river, type: "identify" }] } });
    server.use(
      http.post(`${supabaseUrl}/rest/v1/card_reports`, () =>
        HttpResponse.json({ code: "55000", message: "not taken yet" }, { status: 500 }),
      ),
    );
    await choose(1);
    await heading("카드 2장을 만들었어요");
    await openMenu();
    await userEvent.click(screen.getByRole("menuitem", { name: "만든 카드 신고하기" }));
    const pick = screen.getByRole("dialog", { name: "신고할 카드" });
    expect(within(pick).getByRole("button", { name: "다음" })).toBeDisabled();
    await userEvent.click(within(pick).getByRole("radio", { name: /강/u }));
    await userEvent.click(within(pick).getByRole("button", { name: "다음" }));
    const dialog = screen.getByRole("dialog", { name: "신고 이유" });
    await userEvent.click(within(dialog).getByRole("radio", { name: "기타" }));
    await userEvent.click(within(dialog).getByRole("button", { name: "신고" }));
    await screen.findByText("지금은 처리할 수 없어요. 잠시 후 다시 시도해 주세요.");
    expect(screen.queryByRole("dialog", { name: "신고 이유" })).not.toBeInTheDocument();
  });
  it("holds the retake of the one photo in the ⋯, asking before its cards go, and reads it in their place", async () => {
    const sent = answer(read);
    await choose(1);
    await heading("카드 1장을 만들었어요");
    await openMenu();
    const input = document.querySelector<HTMLInputElement>('input[type="file"][tabindex="-1"]');
    if (!input) throw new Error("the retake's picker is not drawn");
    const opened = vi.spyOn(input, "click").mockImplementation(() => undefined);
    await userEvent.click(screen.getByRole("menuitem", { name: "다른 사진 고르기" }));
    expect(opened, "the found card is asked about first").not.toHaveBeenCalled();
    await userEvent.click(button("버리기"));
    expect(opened).toHaveBeenCalledOnce();
    expect(
      screen.getByRole("heading", { name: "카드 1장을 만들었어요" }),
      "a cancelled picker keeps the list",
    ).toBeInTheDocument();
    fireEvent.change(input, { target: { files: [new File([], "retaken.jpg")] } });
    expect(screen.getByRole("dialog", { name: "카드를 만들고 있어요" })).toBeInTheDocument();
    await heading("카드 1장을 만들었어요");
    expect(sent.count, "the retaken photo is sent").toBe(2);
  });
  it.each([
    ["of a day", 10, "day", "오늘 사진 "],
    ["of a month", 10, "month", "이번 달 사진 "],
    ["without a limit", null, "month", "사진 "],
  ])(
    "says of discarding, on a plan %s, which limit is used again",
    async (_, limit, period, of) => {
      allow(limit, 2, period);
      answer(read);
      await choose(1);
      await heading("카드 1장을 만들었어요");
      await userEvent.click(button("닫기"));
      expect(
        await screen.findByText(`찾은 카드 1장이 사라져요. 다시 읽으면 ${of}한도가 다시 쓰여요.`),
      ).toBeInTheDocument();
    },
  );
  it("states the deck the cards go into, chooses a new deck from its name, and names it on saving", async () => {
    answer(read);
    await choose(1);
    await screen.findByRole("heading", { name: "카드 1장을 만들었어요" });
    expect(screen.getByText(/에 추가돼요$/u)).toHaveTextContent(/^단어장 노트에 추가돼요$/u);
    await userEvent.click(screen.getByRole("button", { name: "단어장 노트에 추가돼요" }));
    const chooser = screen.getByRole("radiogroup", { name: "추가할 노트" });
    expect(within(chooser).getByRole("radio", { name: "단어장" })).toBeChecked();
    await userEvent.click(within(chooser).getByRole("radio", { name: "새 노트" }));
    expect(screen.queryByRole("radiogroup")).not.toBeInTheDocument();
    expect(screen.getByText(/에 추가돼요$/u)).toHaveTextContent(/^새 노트에 추가돼요$/u);
    await userEvent.click(screen.getByRole("button", { name: "카드 1장 추가" }));
    expect(screen.getByRole("heading", { name: "새 노트" })).toBeInTheDocument();
    expect(db.rows.decks).toHaveLength(1);
    await userEvent.type(screen.getByRole("textbox", { name: "이름" }), "도시들");
    await userEvent.click(screen.getByRole("button", { name: "만들기" }));
    await waitFor(() => {
      expect(db.rows.cards).toHaveLength(1);
    });
    const made = db.rows.decks.find((row) => row.name === "도시들");
    expect(made).toBeDefined();
    expect(db.rows.cards[0]?.deck_id).toBe(made?.id);
  });
});

/** What the user may refine, as `refinement_allowance` answers. */
function allowRefining(row: Record<string, unknown> | null) {
  server.use(
    http.post(`${supabaseUrl}/rest/v1/rpc/refinement_allowance`, () =>
      HttpResponse.json(row ? [{ open: true, notes: false, set_limit: 10, used: 0, ...row }] : []),
    ),
  );
}
/** A card as a refinement was sent it, or answers it. */
type Sent = { id: string; blocks: { payload: Record<string, unknown> }[] };
/** The function refining with [reply] to the cards of each request, whose bodies it returns. */
function refineWith(
  reply: (cards: Sent[], count: number) => { status?: number; body: Record<string, unknown> },
) {
  const bodies: Record<string, unknown>[] = [];
  server.use(
    http.post(`${supabaseUrl}/functions/v1/assistant/refine`, async ({ request }) => {
      const body = (await request.json()) as Record<string, unknown>;
      bodies.push(body);
      const { status = 200, body: answered } = reply(body.cards as Sent[], bodies.length);
      return HttpResponse.json(
        status === 200
          ? { changed: [], added: [], removed: [], not_done: [], refines: null, ...answered }
          : answered,
        { status },
      );
    }),
  );
  return bodies;
}
/** [cards]' first card with [back] as its answer. */
function rewritten([first]: Sent[], back: string) {
  if (!first) throw new Error("no card was sent");
  const [cell, ...rest] = first.blocks;
  return {
    ...first,
    blocks: [{ ...cell, payload: { ...cell?.payload, back } }, ...rest],
  };
}

describe("photos the function is too busy to take", () => {
  /** What the function is sent, and when: each photo's number, and the cursor beside it. */
  type Sent = { photo: number | undefined; cursor: unknown; at: number };
  /** The function answering each request as [answerTo] says; for null it is too busy for 1 s. */
  function busyWhere(answerTo: (sent: Sent, count: number) => Answer | null | Promise<Answer>) {
    const requests: Sent[] = [];
    server.use(
      http.post(extraction, async ({ request }) => {
        const body: unknown = await request.json();
        const sent = {
          photo: photoNumber(field(body, "image")),
          cursor: field(body, "cursor"),
          at: Date.now(),
        };
        requests.push(sent);
        const answered = await answerTo(sent, requests.length);
        return answered
          ? HttpResponse.json(answered.body, { status: answered.status ?? 200 })
          : HttpResponse.json({ error: "busy" }, { status: 503, headers: { "Retry-After": "1" } });
      }),
    );
    return requests;
  }
  /** [answer], after those refused at once have been. */
  const later = async (answer: Answer) => {
    await new Promise((resolve) => setTimeout(resolve, 200));
    return answer;
  };
  const sentPhotos = (requests: Sent[]) => requests.map(({ photo }) => photo);
  const rested = (from: Sent | undefined, to: Sent | undefined) => (to?.at ?? 0) - (from?.at ?? 0);
  const soon = { timeout: 4000 };
  beforeEach(() => {
    vi.spyOn(Math, "random").mockReturnValue(0.1);
  });

  it("rest, the photos after them too, and are sent again first, with nothing said", async () => {
    const { promise: held, resolve: release } = Promise.withResolvers<Answer>();
    let refused = false;
    const requests = busyWhere(({ photo }) => {
      if (photo === 1 && !refused) {
        refused = true;
        return null;
      }
      return photo === 3 ? held : later(cardOf(String(photo)));
    });
    await choose(5);
    await waitFor(() => {
      expect(requests).toHaveLength(3);
    });
    // The second is read meanwhile, and the fourth does not take its place yet.
    expect(await screen.findByText("사진 5장 중 1장 읽음")).toBeInTheDocument();
    await new Promise((resolve) => setTimeout(resolve, 600));
    expect(sentPhotos(requests).sort()).toEqual([1, 2, 3]);
    expect(screen.getByRole("heading", { name: "카드를 만들고 있어요" })).toBeInTheDocument();
    release(cardOf("3"));
    await screen.findByRole("heading", { name: "카드 5장을 만들었어요" }, soon);
    const [first, again] = requests.filter(({ photo }) => photo === 1);
    expect(requests[3], "before the fourth and fifth").toBe(again);
    expect(rested(first, again), "a second and a tenth of three more").toBeGreaterThan(1250);
    expect(requests).toHaveLength(6);
  });
  it("are sent twice more and then failed, to be tried again", async () => {
    const requests = busyWhere(() => null);
    await choose(1);
    await screen.findByRole("heading", { name: "카드를 만들지 못했어요" }, soon);
    expect(requests).toHaveLength(3);
    // The function rests still, whoever asks.
    await userEvent.click(button("다시 시도"));
    await waitFor(() => {
      expect(requests).toHaveLength(4);
    }, soon);
    expect(rested(requests[2], requests[3])).toBeGreaterThan(950);
  });
  it("are read on from where their page was left, so none is counted twice", async () => {
    const requests = busyWhere((_, count) =>
      count === 1
        ? { body: { cards: [card], partial: true, cursor: "next" } }
        : count === 2
          ? null
          : { body: { cards: [river], partial: false } },
    );
    await choose(1);
    await screen.findByRole("heading", { name: "카드 2장을 만들었어요" }, soon);
    expect(requests.map(({ cursor }) => cursor)).toEqual([undefined, "next", "next"]);
  });
  it("are left out by 그만하기 while they rest, never sent again", async () => {
    const requests = busyWhere(({ photo }) => (photo === 2 ? later(cardOf("둘")) : null));
    await choose(4);
    await userEvent.click(await screen.findByRole("button", { name: "카드 1장 먼저 보기" }));
    await userEvent.click(button("그만하기"));
    await heading("카드 1장을 만들었어요");
    await new Promise((resolve) => setTimeout(resolve, 1600));
    expect(sentPhotos(requests).sort()).toEqual([1, 2, 3]);
  });
  it("keep the cards of a page read in part that 그만하기 stops", async () => {
    const requests = busyWhere(({ photo, cursor }) =>
      photo === 2
        ? later(cardOf("둘"))
        : cursor === undefined
          ? { body: { cards: [card], partial: true, cursor: "next" } }
          : null,
    );
    await choose(2);
    await userEvent.click(await screen.findByRole("button", { name: "카드 1장 먼저 보기" }));
    await waitFor(() => {
      expect(requests).toHaveLength(3);
    });
    await userEvent.click(await screen.findByRole("button", { name: "그만하기" }));
    await heading("카드 2장을 만들었어요");
    expect(cardButton("수도")).toBeInTheDocument();
  });
  it("are not sent again once their screen is closed for good", async () => {
    const requests = busyWhere(() => null);
    const view = await choose(1);
    await waitFor(() => {
      expect(requests).toHaveLength(1);
    });
    view.unmount();
    await new Promise((resolve) => setTimeout(resolve, 1600));
    expect(requests).toHaveLength(1);
  });
});

describe("the refining of cards made", () => {
  const set = "6c1f7e0a-0000-4000-8000-000000000001";
  const unread = [{ line: "2줄", kind: "handwriting", box: { x: 0.5, y: 0.1, w: 0.2, h: 0.1 } }];
  const found = (more: Record<string, unknown> = {}): Answer => ({
    body: { cards: [card, river], set_id: set, ...more },
  });
  const bar = () => screen.queryByRole("group", { name: "카드 고치기" });

  it.each([
    ["the user has none of it", null],
    ["it is closed", { open: false }],
  ])("shows nothing of refining while %s, not even beside a place not read", async (_, row) => {
    allowRefining(row);
    answer(found({ unread }));
    await choose(1);
    await heading("카드 2장을 만들었어요");
    expect(await screen.findByText("못 읽은 글씨가 1곳 있어요")).toBeInTheDocument();
    await new Promise((resolve) => setTimeout(resolve, 100));
    expect(bar()).not.toBeInTheDocument();
    expect(screen.queryByRole("button", { name: "직접 적기" })).not.toBeInTheDocument();
    expect(button("카드 2장 추가")).toBeEnabled();
  });
  it("shows nothing of refining for cards the service keeps no set of", async () => {
    allowRefining({});
    answer(read);
    await choose(1);
    await heading("카드 1장을 만들었어요");
    await new Promise((resolve) => setTimeout(resolve, 100));
    expect(bar()).not.toBeInTheDocument();
  });
  it("takes nothing back while the cards are saved", async () => {
    allowRefining({});
    answer(found());
    refineWith((cards) => ({ body: { changed: [rewritten(cards, "대한민국의 서울")] } }));
    await choose(1);
    await userEvent.click(await screen.findByRole("button", { name: "짧게" }));
    await heading("1장을 짧게 바꿨어요");
    expect(button("되돌리기")).toBeEnabled();
    const { promise, resolve } = Promise.withResolvers<null>();
    server.use(
      http.all(`${supabaseUrl}/rest/v1/*`, async () => {
        await promise;
      }),
    );
    await userEvent.click(button("카드 2장 추가"));
    await screen.findByRole("button", { name: "저장 중" });
    expect(button("되돌리기")).toBeDisabled();
    resolve(null);
    await waitFor(() => {
      expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    });
    expect(JSON.stringify(db.rows.cards)).toContain("대한민국의 서울");
  });
  it("refines the cards to be added, marks what changed, and takes it back", async () => {
    allowRefining({});
    answer(found());
    const bodies = refineWith((cards) => ({
      body: { changed: [rewritten(cards, "대한민국의 서울")] },
    }));
    await choose(1);
    await heading("카드 2장을 만들었어요");
    await userEvent.click(cardButton("강"));
    await userEvent.click(button("빼기"));
    await userEvent.click(await screen.findByRole("button", { name: "짧게" }));
    await heading("1장을 짧게 바꿨어요");
    expect(bodies).toHaveLength(1);
    expect(bodies[0]).toMatchObject({ set_ids: [set], ask: { kind: "shorter" } });
    expect(bodies[0]?.cards, "the card left out is not sent").toHaveLength(1);
    expect(cardButton("수도")).toHaveAccessibleName("수도, 대한민국의 서울, 방금 바뀐 카드, 편집");
    await userEvent.click(button("되돌리기"));
    expect(cardButton("수도")).toHaveAccessibleName("수도, 서울, 편집");
    expect(screen.queryByText("1장을 짧게 바꿨어요")).not.toBeInTheDocument();
  });
  it("tells of it in the title over the list, read out as it changes, until the next one does", async () => {
    allowRefining({});
    answer(found());
    refineWith((cards, count) =>
      count === 2
        ? { status: 502, body: { error: "model_error" } }
        : { body: { changed: [rewritten(cards, `답 ${String(count)}`)] } },
    );
    await choose(1);
    const title = await screen.findByRole("heading", { name: "카드 2장을 만들었어요" });
    expect(title.closest("[aria-live=polite]")).toHaveAttribute("aria-atomic", "true");
    const row = await screen.findByRole("group", { name: "카드 고치기" });
    expect(
      row.compareDocumentPosition(cardButton("수도")) & Node.DOCUMENT_POSITION_FOLLOWING,
      "the actions stand over the list",
    ).toBeTruthy();
    await userEvent.click(button("짧게"));
    await heading("1장을 짧게 바꿨어요");
    await userEvent.click(button("짧게"));
    await heading("지금은 바꾸지 못했어요");
    expect(screen.queryByRole("button", { name: "되돌리기" })).not.toBeInTheDocument();
    expect(cardButton("수도"), "a failure leaves the cards").toHaveAccessibleName(
      "수도, 답 1, 방금 바뀐 카드, 편집",
    );
    await userEvent.click(button("다시 시도"));
    await heading("1장을 짧게 바꿨어요");
    server.use(
      http.post(
        `${supabaseUrl}/functions/v1/assistant/refine`,
        () => new Promise<never>(() => undefined),
      ),
    );
    await userEvent.click(button("나누기"));
    await userEvent.click(await screen.findByRole("button", { name: "그만하기" }));
    await heading("1장을 짧게 바꿨어요");
    await userEvent.click(button("되돌리기"));
    await heading("카드 2장을 만들었어요");
    expect(cardButton("수도")).toHaveAccessibleName("수도, 답 1, 편집");
    expect(screen.queryByRole("button", { name: "되돌리기" })).not.toBeInTheDocument();
  });
  it("is there whichever photo ends last, one that failed too", async () => {
    allowRefining({});
    const photos = answerByPhoto();
    await choose(2);
    await waitFor(() => {
      expect(photos.sent).toHaveLength(2);
    });
    photos.release(1, found({ unread }));
    await screen.findByRole("button", { name: "카드 2장 먼저 보기" });
    photos.release(2, failed502);
    await screen.findByText("사진 2에서 카드를 만들지 못했어요");
    expect(await screen.findByRole("button", { name: "짧게" })).toBeEnabled();
    expect(button("직접 적기")).toBeEnabled();
    await userEvent.click(button("빼기"));
    expect(button("짧게")).toBeEnabled();
  });
  it("saves a refined card, edited as its 칸, as it then reads", async () => {
    allowRefining({});
    answer(found());
    refineWith((cards) => ({ body: { changed: [rewritten(cards, "대한민국의 서울")] } }));
    await choose(1);
    await heading("카드 2장을 만들었어요");
    await userEvent.click(await screen.findByRole("button", { name: "짧게" }));
    await screen.findByText("1장을 짧게 바꿨어요");
    await userEvent.click(cardButton("수도"));
    const editor = screen.getByRole("dialog", { name: "카드 편집" });
    const back = within(editor).getByRole("textbox", { name: "뒷면" });
    expect(back).toHaveValue("대한민국의 서울");
    await userEvent.type(back, "!");
    await userEvent.click(within(editor).getByRole("button", { name: "완료" }));
    await userEvent.click(button("카드 2장 추가"));
    await waitFor(() => {
      expect(db.rows.cards).toHaveLength(2);
    });
    expect(JSON.stringify(db.rows.cards.map((row) => row.front))).toContain("대한민국의 서울!");
  });
  it("sends a wish in the user's words, which a failure keeps for the next try", async () => {
    allowRefining({});
    answer(found());
    const bodies = refineWith((cards, count) =>
      count === 1
        ? { status: 502, body: { error: "model_error" } }
        : { body: { changed: [rewritten(cards, "Seoul")] } },
    );
    await choose(1);
    await heading("카드 2장을 만들었어요");
    await userEvent.click(await screen.findByRole("button", { name: "직접 요청" }));
    const sheet = () => screen.getByRole("dialog", { name: "직접 요청" });
    expect(within(sheet()).getByRole("button", { name: "카드 바꾸기" })).toBeDisabled();
    await userEvent.type(
      within(sheet()).getByRole("textbox", { name: "바꾸고 싶은 점" }),
      "영어로",
    );
    await userEvent.click(within(sheet()).getByRole("button", { name: "카드 바꾸기" }));
    expect(await screen.findByText("지금은 바꾸지 못했어요")).toBeInTheDocument();
    expect(button("카드 2장 추가"), "the cards stay as they are").toBeEnabled();
    await userEvent.click(button("직접 요청"));
    expect(within(sheet()).getByRole("textbox")).toHaveValue("영어로");
    await userEvent.click(within(sheet()).getByRole("button", { name: "닫기" }));
    await userEvent.click(button("다시 시도"));
    expect(await screen.findByText("1장을 바꿨어요")).toBeInTheDocument();
    expect(bodies.map(({ ask }) => ask)).toEqual([
      { kind: "text", text: "영어로" },
      { kind: "text", text: "영어로" },
    ]);
  });
  it("adds none while a refinement is under way, which 그만하기 stops, changing nothing", async () => {
    allowRefining({});
    answer(found());
    server.use(
      http.post(
        `${supabaseUrl}/functions/v1/assistant/refine`,
        () => new Promise<never>(() => undefined),
      ),
    );
    await choose(1);
    await heading("카드 2장을 만들었어요");
    await userEvent.click(await screen.findByRole("button", { name: "나누기" }));
    await heading("카드를 나누는 중이에요");
    expect(button("카드 2장 추가")).toBeDisabled();
    expect(button("나누기"), "the one pressed keeps the focus").toHaveFocus();
    expect(button("나누기")).toHaveAttribute("aria-disabled", "true");
    expect(button("나누기"), "which a disabled button loses").toBeEnabled();
    for (const other of ["짧게", "더 만들기", "직접 요청"]) expect(button(other)).toBeDisabled();
    expect(cardButton("수도").closest("[inert]"), "nor can a card be pressed").not.toBeNull();
    await userEvent.click(button("그만하기"));
    await heading("카드 2장을 만들었어요");
    expect(cardButton("수도").closest("[inert]")).toBeNull();
    expect(button("짧게")).toBeEnabled();
    expect(button("카드 2장 추가")).toBeEnabled();
    expect(bar()).toBeInTheDocument();
    expect(cardButton("수도")).toHaveAccessibleName("수도, 서울, 편집");
  });
  it("says when to try again while the function still ends the one 그만하기 stopped, sending nothing unasked", async () => {
    allowRefining({});
    answer(found());
    const sent: number[] = [];
    server.use(
      http.post(`${supabaseUrl}/functions/v1/assistant/refine`, () => {
        sent.push(sent.length + 1);
        return sent.length === 1
          ? new Promise<never>(() => undefined)
          : HttpResponse.json({ error: "busy" }, { status: 429 });
      }),
    );
    const wait = "앞에서 하던 일이 아직 끝나지 않았어요. 1~2분 뒤에 다시 시도해 주세요";
    await choose(1);
    await heading("카드 2장을 만들었어요");
    await userEvent.click(await screen.findByRole("button", { name: "나누기" }));
    await waitFor(() => {
      expect(sent).toHaveLength(1);
    });
    await userEvent.click(button("그만하기"));
    expect(screen.queryByText(wait)).not.toBeInTheDocument();
    await userEvent.click(button("나누기"));
    await heading("지금은 바꾸지 못했어요");
    expect(screen.getByText(wait)).toBeInTheDocument();
    expect(sent).toHaveLength(2);
    await userEvent.click(button("다시 시도"));
    await waitFor(() => {
      expect(sent).toHaveLength(3);
    });
    expect(await screen.findByText(wait)).toBeInTheDocument();
    await userEvent.click(button("더 만들기"));
    await heading("지금은 더 만들지 못했어요");
    expect(screen.getByText(wait)).toBeInTheDocument();
    expect(button("카드 2장 추가"), "the cards stay as they are").toBeEnabled();
  });
  it("makes more cards of the photo chosen, sending the bytes it was read from", async () => {
    allowRefining({});
    const photos = answerByPhoto();
    const bodies = refineWith(() => ({
      body: {
        added: [
          {
            id: "0191f0aa-0000-7000-8000-000000000001",
            from: null,
            blocks: [
              {
                type: "text",
                v: 3,
                id: "0191f0aa-0000-7000-8000-000000000002",
                payload: { front: "더", back: "답" },
              },
            ],
          },
        ],
      },
    }));
    await choose(2);
    await waitFor(() => {
      expect(photos.sent).toHaveLength(2);
    });
    photos.release(1, { body: { cards: [card], set_id: set } });
    photos.release(2, { body: { cards: [river], set_id: set.replace(/1$/u, "2") } });
    await heading("카드 2장을 만들었어요");
    await userEvent.click(await screen.findByRole("button", { name: "더 만들기" }));
    const chooser = screen.getByRole("dialog", { name: "카드를 더 만들 사진" });
    await userEvent.click(within(chooser).getByRole("button", { name: "사진 2" }));
    expect(await screen.findByText("1장을 더 만들었어요")).toBeInTheDocument();
    const material = bodies[0]?.material;
    expect(field(material, "kind")).toBe("photo");
    expect(photoNumber(field(material, "image"))).toBe(2);
    expect(button("사진 2, 카드 2장")).toBeInTheDocument();
    expect(cardButton("더")).toHaveAccessibleName("더, 답, 방금 바뀐 카드, 편집");
  });
  it("makes cards of what the user writes of a place not read, which the undo leaves unread again", async () => {
    allowRefining({});
    answer(found({ unread }));
    const bodies = refineWith(() => ({
      body: {
        added: [
          {
            id: "0191f0aa-0000-7000-8000-000000000001",
            from: null,
            blocks: [
              {
                type: "text",
                v: 3,
                id: "0191f0aa-0000-7000-8000-000000000002",
                payload: { front: "손글씨", back: "답" },
              },
            ],
          },
        ],
      },
    }));
    await choose(1);
    await userEvent.click(await screen.findByRole("button", { name: "직접 적기" }));
    const sheet = screen.getByRole("dialog", { name: "못 읽은 글씨" });
    await userEvent.type(
      within(sheet).getByRole("textbox", { name: "사진에 적힌 내용" }),
      "손글씨",
    );
    await userEvent.click(within(sheet).getByRole("button", { name: "카드 만들기" }));
    await screen.findByText("1장을 더 만들었어요");
    expect(bodies[0]).toMatchObject({
      ask: { kind: "more" },
      material: { kind: "text", text: "손글씨" },
    });
    expect(screen.queryByText(/못 읽은 글씨/)).not.toBeInTheDocument();
    await userEvent.click(button("되돌리기"));
    expect(screen.getByText("못 읽은 글씨가 1곳 있어요")).toBeInTheDocument();
    expect(screen.queryByRole("button", { name: /^손글씨/ })).not.toBeInTheDocument();
  });
  it("says so in the actions' place once the cards can be refined no more, still editable by hand", async () => {
    allowRefining({ set_limit: 1 });
    answer(found({ unread }));
    refineWith((cards) => ({
      body: { changed: [rewritten(cards, "대한민국의 서울")], refines: { limit: 1, used: 1 } },
    }));
    await choose(1);
    await heading("카드 2장을 만들었어요");
    await userEvent.click(await screen.findByRole("button", { name: "짧게" }));
    expect(await screen.findByText("이 카드들은 더 고칠 수 없어요")).toBeInTheDocument();
    expect(screen.getByText("카드를 누르면 직접 편집할 수 있어요")).toBeInTheDocument();
    expect(bar()).not.toBeInTheDocument();
    expect(screen.queryByRole("button", { name: "직접 적기" })).not.toBeInTheDocument();
    expect(button("되돌리기"), "what the last one did can still be taken back").toBeInTheDocument();
  });
  it("says a photo held more cards than were made, against one read whole", async () => {
    answer(found({ stopped: true }));
    await choose(1);
    expect(await screen.findByText("카드가 많아 일부만 만들었어요")).toBeInTheDocument();
    cleanup();
    answer(found());
    await choose(1);
    await heading("카드 2장을 만들었어요");
    expect(screen.queryByText("카드가 많아 일부만 만들었어요")).not.toBeInTheDocument();
  });
});

describe("a photo read again", () => {
  const set = "6c1f7e0a-0000-4000-8000-000000000001";
  const unread = [{ line: "2줄", kind: "handwriting", box: { x: 0.5, y: 0.1, w: 0.2, h: 0.1 } }];
  /** Which sets `reread_allowance` answers can be read again; closed for null. */
  function allowRereading(row: Record<string, unknown> | null) {
    server.use(
      http.post(`${supabaseUrl}/rest/v1/rpc/reread_allowance`, () =>
        HttpResponse.json([
          { open: row !== null, left_month: null, done: [], available: [set], ...row },
        ]),
      ),
    );
  }
  /** The function's first answer to a photo, and [again] to its reading again, which it returns. */
  function rereadWith(first: Record<string, unknown>, again: Answer) {
    const bodies: Record<string, unknown>[] = [];
    server.use(
      http.post(extraction, async ({ request }) => {
        const body = (await request.json()) as Record<string, unknown>;
        bodies.push(body);
        return "reread" in body
          ? HttpResponse.json(again.body, { status: again.status ?? 200 })
          : HttpResponse.json({ cards: [card, river], set_id: set, ...first });
      }),
    );
    return bodies;
  }
  const again = () => screen.queryByRole("button", { name: "다시 읽기" });
  const settle = () => new Promise((resolve) => setTimeout(resolve, 100));

  it.each([
    ["it is closed", null],
    ["the photo is not among those that can be", { available: [] }],
  ])("is offered nowhere while %s", async (_, row) => {
    allowRereading(row);
    rereadWith({ unread }, read);
    await choose(1);
    await heading("카드 2장을 만들었어요");
    await settle();
    expect(again()).not.toBeInTheDocument();
    await userEvent.click(button("원본 사진"));
    expect(again()).not.toBeInTheDocument();
  });
  it("gives new cards in place of all of its own, edited ones too, from the same bytes, and takes them back", async () => {
    allowRereading({});
    const bodies = rereadWith(
      { unread },
      {
        body: { cards: [{ ...card, front: "새 물음" }], set_id: set, partial: false, unread: [] },
      },
    );
    await choose(1);
    await heading("카드 2장을 만들었어요");
    await userEvent.click(cardButton("강"));
    await userEvent.clear(screen.getByRole("textbox", { name: "앞면" }));
    await userEvent.type(screen.getByRole("textbox", { name: "앞면" }), "큰 강");
    await userEvent.click(button("완료"));
    // Beside a place not read it is offered in the list itself.
    await userEvent.click(await screen.findByRole("button", { name: "다시 읽기" }));
    await heading("카드를 새로 만들었어요");
    expect(button("카드 1장 추가")).toBeEnabled();
    expect(bodies).toHaveLength(2);
    expect(bodies[1]).toEqual({ image: bodies[0]?.image, unread: true, reread: set });
    expect(cardButton("새 물음")).toBeInTheDocument();
    expect(screen.queryByText("못 읽은 글씨가 1곳 있어요")).not.toBeInTheDocument();
    await settle();
    expect(again(), "once for a photo").not.toBeInTheDocument();
    await userEvent.click(button("되돌리기"));
    await heading("카드 2장을 만들었어요");
    expect(cardButton("큰 강")).toBeInTheDocument();
    expect(screen.getByText("못 읽은 글씨가 1곳 있어요")).toBeInTheDocument();
    expect(again(), "taking it back gives no other time").not.toBeInTheDocument();
    expect(screen.getByText("이 사진은 이미 다시 읽었어요")).toBeInTheDocument();
  });
  it("brings the first of the new cards into sight", async () => {
    const scrolled = watchScrolling();
    allowRereading({});
    rereadWith({ unread }, { body: { cards: [card], set_id: set, unread: [] } });
    await choose(1);
    await userEvent.click(await screen.findByRole("button", { name: "다시 읽기" }));
    await heading("카드를 새로 만들었어요");
    // The list scrolls in an effect, which can run after the heading shows.
    await waitFor(() => {
      expect(scrolled).toHaveBeenCalledOnce();
    });
  });
  it("keeps every card and lets go of the list on an error nobody foresaw", async () => {
    allowRereading({});
    rereadWith({ unread }, read);
    await choose(1);
    await heading("카드 2장을 만들었어요");
    vi.spyOn(candidates, "parseCandidates").mockImplementationOnce(() => {
      throw new Error("unforeseen");
    });
    await userEvent.click(await screen.findByRole("button", { name: "다시 읽기" }));
    await heading("지금은 다시 읽지 못했어요");
    expect(button("카드 2장 추가")).toBeEnabled();
  });
  it("is offered under the whole photo where everything was read, and adds no card meanwhile", async () => {
    allowRereading({});
    const { promise: held, resolve: release } = Promise.withResolvers<void>();
    rereadWith({}, read);
    server.use(
      http.post(extraction, async ({ request }) => {
        if (!("reread" in ((await request.clone().json()) as object))) return undefined;
        await held;
        return HttpResponse.json({ cards: [card], set_id: set });
      }),
    );
    await choose(1);
    await heading("카드 2장을 만들었어요");
    await settle();
    await userEvent.click(button("원본 사진"));
    const viewer = screen.getByRole("dialog", { name: "원본 사진" });
    await userEvent.click(within(viewer).getByRole("button", { name: "다시 읽기" }));
    expect(viewer).not.toBeInTheDocument();
    expect(await screen.findByText("사진을 다시 읽는 중이에요")).toBeInTheDocument();
    expect(button("카드 2장 추가")).toBeDisabled();
    release();
    await waitFor(() => {
      expect(button("카드 1장 추가")).toBeEnabled();
    });
  });
  it.each([
    [502, "model_error", "지금은 다시 읽지 못했어요", "다시 시도", true],
    [410, "reread_expired", "만든 지 하루가 지난 카드라 다시 읽을 수 없어요", "확인", false],
    [409, "reread_done", "이 사진은 이제 다시 읽을 수 없어요", "확인", false],
  ])("keeps every card after a %i %s, saying so", async (status, error, message, action, left) => {
    allowRereading({});
    rereadWith({ unread }, { status, body: { error } });
    await choose(1);
    await heading("카드 2장을 만들었어요");
    await userEvent.click(await screen.findByRole("button", { name: "다시 읽기" }));
    await heading(message);
    expect(button(action)).toBeInTheDocument();
    await settle();
    expect(again() !== null, "whether it is still offered").toBe(left);
    expect(cardButton("수도")).toBeInTheDocument();
    expect(button("카드 2장 추가")).toBeEnabled();
  });
  it("is not tried again while the cards are saved", async () => {
    allowRereading({});
    rereadWith({ unread }, { status: 502, body: { error: "model_error" } });
    await choose(1);
    await userEvent.click(await screen.findByRole("button", { name: "다시 읽기" }));
    await heading("지금은 다시 읽지 못했어요");
    expect(button("다시 시도")).toBeEnabled();
    const { promise, resolve } = Promise.withResolvers<null>();
    server.use(
      http.all(`${supabaseUrl}/rest/v1/*`, async () => {
        await promise;
      }),
    );
    await userEvent.click(button("카드 2장 추가"));
    await screen.findByRole("button", { name: "저장 중" });
    expect(button("다시 시도")).toBeDisabled();
    resolve(null);
    await waitFor(() => {
      expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    });
  });
  it("tells why it could not over what a refinement did before it, which stands again after", async () => {
    allowRereading({});
    allowRefining({});
    rereadWith({ unread }, { status: 409, body: { error: "reread_done" } });
    refineWith((cards) => ({ body: { changed: [rewritten(cards, "대한민국의 서울")] } }));
    await choose(1);
    await userEvent.click(await screen.findByRole("button", { name: "짧게" }));
    await heading("1장을 짧게 바꿨어요");
    await userEvent.click(await screen.findByRole("button", { name: "다시 읽기" }));
    await heading("이 사진은 이제 다시 읽을 수 없어요");
    await userEvent.click(button("확인"));
    await heading("1장을 짧게 바꿨어요");
    expect(button("되돌리기")).toBeInTheDocument();
  });
  it("says when the month's are used up under the whole photo, and offers it not at all in the list", async () => {
    allowRereading({ left_month: 0, available: [] });
    rereadWith({ unread }, read);
    await choose(1);
    await heading("카드 2장을 만들었어요");
    await settle();
    expect(again()).not.toBeInTheDocument();
    const why = () => screen.queryAllByText(/^이번 달 다시 읽기를 다 썼어요/u);
    // The photo's panel over the cards says it too.
    expect(why()).toHaveLength(1);
    await userEvent.click(button("원본 사진"));
    expect(again()).toBeDisabled();
    expect(why()).toHaveLength(2);
  });
});

describe("whose import it is", () => {
  /** The import's page at [path] of the app, the provider staying as the root layout's does. */
  function at(path: string) {
    return (
      <PathnameContext value={path}>
        <PhotoImports>
          <AuthoringButton deck={deck} />
          <NoteSettings deck={deck} cardCount={0} displayName={{ name: null }} />
        </PhotoImports>
      </PathnameContext>
    );
  }
  /** Starts an import of [count] photos on the note's page, whose first photo is read. */
  async function begin(count: number) {
    const photos = answerByPhoto();
    const view = renderTree(at(`/decks/${deck.id}`));
    await addByHand();
    await pickPhotos(Array.from({ length: count }, (_, at) => new File([], `${String(at)}.jpg`)));
    await makeCards();
    await waitFor(() => {
      expect(photos.sent).toHaveLength(Math.min(count, 3));
    });
    photos.release(1, cardOf("하나"));
    await screen.findByRole("button", { name: "카드 1장 먼저 보기" });
    return { photos, view };
  }
  const nothingLeft = () => {
    expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    expect(screen.queryByRole("button", { name: /사진 읽는 중|확인하기/ })).not.toBeInTheDocument();
    expect(document.body).not.toHaveTextContent("하나");
  };
  const settle = () => new Promise((resolve) => setTimeout(resolve, 150));

  it("goes with everything in it on signing out, and a late answer brings nothing back to the next user", async () => {
    const { photos, view } = await begin(5);
    const revoked = vi.spyOn(URL, "revokeObjectURL");
    await waitFor(() => {
      expect(photos.sent).toHaveLength(4);
    });
    setRequestCookies([]);
    view.rerender(at("/login"));
    nothingLeft();
    await waitFor(() => {
      expect(revoked).toHaveBeenCalledTimes(5);
    });
    photos.release(2, cardOf("하나"));
    setRequestCookies(await signedInCookies(otherUser));
    view.rerender(at("/"));
    await settle();
    nothingLeft();
    // Two were being read beside the one read, and the fourth joined them as that one ended.
    expect(requests.givenUp, "those under way are given up, and the fifth is never sent").toEqual([
      false,
      true,
      true,
      true,
    ]);
  });
  it("takes the photos gathered with it, before any was sent", async () => {
    const photos = answerByPhoto();
    const view = renderTree(at(`/decks/${deck.id}`));
    await addByHand();
    await pickPhotos([new File([], "photo.jpg")]);
    await heading("사진 1장");
    await settle();
    setRequestCookies([]);
    view.rerender(at("/login"));
    nothingLeft();
    setRequestCookies(await signedInCookies(otherUser));
    view.rerender(at("/"));
    await settle();
    nothingLeft();
    expect(photos.sent).toEqual([]);
  });
  it.each([
    ["once the tab is seen again", true],
    ["as cards are asked for, sending none", false],
  ])("takes the photos gathered with it for another user signed in since, %s", async (_, seen) => {
    const photos = answerByPhoto();
    renderTree(at(`/decks/${deck.id}`));
    await addByHand();
    await pickPhotos([new File([], "photo.jpg")]);
    await heading("사진 1장");
    await settle();
    setRequestCookies(await signedInCookies(otherUser));
    if (seen) document.dispatchEvent(new Event("visibilitychange"));
    else await makeCards();
    await waitFor(nothingLeft);
    await settle();
    expect(photos.sent).toEqual([]);
  });
  it("goes once the tab is seen again with another user signed in", async () => {
    const { photos } = await begin(2);
    setRequestCookies(await signedInCookies(otherUser));
    document.dispatchEvent(new Event("visibilitychange"));
    await waitFor(nothingLeft);
    photos.release(2, cardOf("하나"));
    await settle();
    nothingLeft();
  });
  it("ends with the first photo that would go as another user signed in since, none of which reaches the function", async () => {
    const { photos } = await begin(5);
    await waitFor(() => {
      expect(photos.sent).toHaveLength(4);
    });
    setRequestCookies(await signedInCookies(otherUser));
    photos.release(2, cardOf("둘"));
    await waitFor(nothingLeft);
    await settle();
    expect(photos.sent).toHaveLength(4);
    nothingLeft();
  });
  it.each([
    ["refining", "짧게"],
    ["reading again", "다시 읽기"],
  ])("ends with a %s that would go as another user signed in since", async (_, name) => {
    const set = "6c1f7e0a-0000-4000-8000-000000000001";
    let asked = 0;
    server.use(
      http.post(`${supabaseUrl}/rest/v1/rpc/refinement_allowance`, () =>
        HttpResponse.json([{ open: true, notes: false, set_limit: 10, used: 0 }]),
      ),
      http.post(`${supabaseUrl}/rest/v1/rpc/reread_allowance`, () =>
        HttpResponse.json([{ open: true, left_month: null, done: [], available: [set] }]),
      ),
      http.post(`${supabaseUrl}/functions/v1/assistant/refine`, () => {
        asked += 1;
        return HttpResponse.json({}, { status: 502 });
      }),
    );
    const unread = [{ line: "2줄", kind: "handwriting", box: { x: 0.5, y: 0.1, w: 0.2, h: 0.1 } }];
    const sent = answer({ body: { cards: [{ ...card, front: "하나" }], set_id: set, unread } });
    renderTree(at(`/decks/${deck.id}`));
    await addByHand();
    await pickPhotos([new File([], "photo.jpg")]);
    await makeCards();
    const press = await screen.findByRole("button", { name });
    setRequestCookies(await signedInCookies(otherUser));
    await userEvent.click(press);
    await waitFor(nothingLeft);
    expect([sent.count, asked]).toEqual([1, 0]);
  });
  it("sends nothing while the server cannot say who starts it, nor for a user found later, until tried again", async () => {
    const sent = answer({ body: { cards: [{ ...card, front: "하나" }] } });
    let answers = false;
    server.use(
      // Once it answers, the request goes on to Supabase Auth's own handler.
      http.get(`${supabaseUrl}/auth/v1/user`, () => (answers ? undefined : HttpResponse.error())),
    );
    renderTree(at(`/decks/${deck.id}`));
    await addByHand();
    await pickPhotos([new File([], "photo.jpg")]);
    await makeCards();
    const again = await screen.findByRole("button", { name: "다시 시도" });
    expect(document.body).toHaveTextContent("인터넷에 연결되지 않았어요");
    answers = true;
    setRequestCookies(await signedInCookies(otherUser));
    document.dispatchEvent(new Event("visibilitychange"));
    await settle();
    expect(sent.count).toBe(0);
    setRequestCookies(await signedInCookies());
    await userEvent.click(again);
    await heading("카드 1장을 만들었어요");
    expect(sent.count).toBe(1);
  });
  it("adds nothing for another user signed in since", async () => {
    const { photos } = await begin(2);
    photos.release(2, cardOf("둘"));
    await heading("카드 2장을 만들었어요");
    setRequestCookies(await signedInCookies(otherUser));
    await userEvent.click(button("카드 2장 추가"));
    await waitFor(nothingLeft);
    expect(db.rows.cards).toHaveLength(0);
  });
  it("stays on every page of the same user, and through a moment the server cannot say", async () => {
    const { view } = await begin(2);
    server.use(http.get(`${supabaseUrl}/auth/v1/user`, () => HttpResponse.error(), { once: true }));
    view.rerender(at("/stats"));
    await settle();
    expect(screen.getByRole("heading", { name: "카드를 만들고 있어요" })).toBeInTheDocument();
    view.rerender(at("/login"));
    nothingLeft();
    view.rerender(at("/"));
    expect(
      await screen.findByRole("heading", { name: "카드를 만들고 있어요" }),
      "back from the sign-in page with the same session",
    ).toBeInTheDocument();
  });
});
