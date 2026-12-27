import { beforeEach, describe, expect, it, vi } from "vitest";

import { cardRow, deckRow, uuidOf } from "@/testing/library";
import { otherUser, testUser } from "@/testing/mocks/handlers";
import { FakePostgrest } from "@/testing/mocks/postgrest";
import { server } from "@/testing/mocks/server";
import { FakeStorage } from "@/testing/mocks/storage";
import { setRequestCookies } from "@/testing/next-headers";
import { signedInCookies } from "@/testing/session";

import { deleteCard } from "../delete-card";

vi.mock("next/headers", () => import("@/testing/next-headers"));
vi.mock("next/cache", () => ({ refresh: vi.fn() }));
const logged = vi.spyOn(console, "error").mockImplementation(() => undefined);

let db: FakePostgrest;
let storage: FakeStorage;
beforeEach(async () => {
  logged.mockClear();
  db = new FakePostgrest();
  storage = new FakeStorage(db);
  server.use(...db.handlers, ...storage.handlers);
  setRequestCookies(await signedInCookies());
  db.seed("decks", deckRow("deck", "Deck"));
});

/** A media row and its object in the test user's folder, as an upload left them. */
function storedMedia(id: string) {
  db.rows.media.push({
    user_id: testUser.id,
    id,
    kind: "image",
    mime_type: "image/jpeg",
    byte_size: 3,
    sha256: "0".repeat(64),
  });
  storage.seed(`${testUser.id}/${id}`);
}

/** A card side holding a photo of media [id]. */
const photoSide = (id: string) => [
  { type: "image", v: 1, id: "b1", payload: { media: id, width: 10, height: 10, boxes: [] } },
];

describe("deleting a card", () => {
  it("tombstones that card alone, deleted and updated at one time", async () => {
    db.seed("cards", cardRow("card", "deck", "a"), cardRow("other", "deck", "b"));

    expect(await deleteCard(uuidOf("card"))).toEqual({ deleted: true });

    const [card, other] = db.rows.cards;
    expect(typeof card?.deleted_at).toBe("string");
    expect(card?.updated_at).toBe(card?.deleted_at);
    expect(other).toMatchObject({ deleted_at: null });
    expect(db.rows.decks[0]).toMatchObject({ deleted_at: null });
  });

  it("releases the photo nothing else holds, and keeps one another live card holds", async () => {
    const own = uuidOf("own");
    const shared = uuidOf("shared");
    db.seed(
      "cards",
      { ...cardRow("card", "deck", "a"), front: photoSide(own), back: photoSide(shared) },
      { ...cardRow("keeper", "deck", "b"), front: photoSide(shared) },
    );
    storedMedia(own);
    storedMedia(shared);

    expect(await deleteCard(uuidOf("card"))).toEqual({ deleted: true });

    expect([...storage.objects.keys()]).toEqual([`${testUser.id}/${shared}`]);
  });

  it("leaves the deletion standing when the release fails", async () => {
    db.seed("cards", { ...cardRow("card", "deck", "a"), front: photoSide(uuidOf("own")) });
    storedMedia(uuidOf("own"));
    storage.fail("remove");

    expect(await deleteCard(uuidOf("card"))).toEqual({ deleted: true });

    expect(db.rows.cards[0]?.deleted_at).not.toBeNull();
    expect(logged).toHaveBeenCalledOnce();
  });

  it("refuses a foreign or deleted card and a signed-out request, against the user's live card", async () => {
    db.seed(
      "cards",
      { ...cardRow("foreign", "deck", "a"), user_id: otherUser.id },
      { ...cardRow("gone", "deck", "b"), deleted_at: "2026-01-01T00:00:00.000Z" },
      cardRow("own", "deck", "c"),
    );
    const gone = { deleted: false, message: "카드를 찾을 수 없어요. 노트를 다시 열어 주세요." };
    expect(await deleteCard(uuidOf("foreign"))).toEqual(gone);
    expect(await deleteCard(uuidOf("gone"))).toEqual(gone);
    expect(await deleteCard("not-a-uuid")).toEqual(gone);
    expect(db.rows.cards[0]).toMatchObject({ deleted_at: null });
    expect(db.rows.cards[1]).toMatchObject({ deleted_at: "2026-01-01T00:00:00.000Z" });

    setRequestCookies([]);
    expect(await deleteCard(uuidOf("own"))).toEqual({
      deleted: false,
      message: "다시 로그인해 주세요",
    });
    expect(db.rows.cards[2]).toMatchObject({ deleted_at: null });
    setRequestCookies(await signedInCookies());
    expect(await deleteCard(uuidOf("own"))).toEqual({ deleted: true });
  });
});
