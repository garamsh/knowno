import "server-only";

// Importing this lets the server read card text through the engine (ADR 0209).
import "@/design/markup-engine-server";
import { cookies } from "next/headers";

import { describeContent, parseCells, parseContent, sidesOf } from "@/features/decks";
import { parseTimeZone, timeZoneCookie } from "@/features/study";
import { classifyFailure, requestTimeoutMs, type ServerFailure } from "@/supabase/failure";
import { field, parseTime } from "@/supabase/row";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

import { type CardForm, parseCardForm } from "./labels";
import type { UserListAddress } from "./user-list";
import { type OutcomeDay } from "./outcomes";
import { readGifts, type UserGift } from "./read-gifts";
import type { BreakdownRow } from "./usage";

/** Why an admin read failed: the server's failure, `rejected` for a caller who is not an admin, or a row this version cannot read. */
export type AdminFailure = ServerFailure | "unreadable";

/** An admin read's result: its value, or why there is none. */
export type AdminRead<T> = { data: T } | { failure: AdminFailure };

/** A deck's place in the public listing: public or private, hidden by moderation, deleted by its owner. */
export type DeckState = { visibility: "public" | "private"; hidden: boolean; deleted: boolean };

/** Who owns a deck: the account's email and, once the owner published, its display name. */
export type Owner = { id: string; email: string; name: string | null };

/** A view of the 노트 section's list (ADR 0155). */
export type NoteView = "reported" | "public" | "hidden";

/** A public note as the 노트 section lists it. */
export type NoteRow = {
  id: string;
  name: string;
  owner: Owner;
  hidden: boolean;
  cards: number;
  copies: number;
  reports: number;
  reasons: string[];
  /** When its oldest standing report was made; null with none. */
  firstReportedAt: number | null;
  publishedAt: number | null;
};

/** The open reports: how many notes others can still see carry one, and the oldest one's age in whole days. */
export type OpenReports = { notes: number; oldestDays: number | null };

/** One figure of the last 7 days and of the 7 before. */
/** One study day's new users and users who studied, test accounts left out. */
export type ActivityDay = { day: string; newUsers: number; studied: number };

export type PublicDeck = {
  id: string;
  name: string;
  owner: Owner;
  hidden: boolean;
  cards: number;
  copies: number;
  reports: number;
  publishedAt: number | null;
};

export type AdminDeck = {
  id: string;
  name: string;
  description: string | null;
  owner: Owner;
  state: DeckState;
  copies: number;
  reports: number;
  reasons: string[];
  /** Its removal from sharing for good, when an admin removed it (ADR 0072). */
  removal: { reason: string; removedAt: number } | null;
  /** The live cards, oldest first, each side as the one line of text it shows. */
  cards: { id: string; front: string; back: string }[];
};

/** A user as the users' list shows it: one row of the table (ADR 0181). */
export type UserRow = {
  id: string;
  email: string;
  createdAt: number;
  lastAnswerAt: number | null;
  decks: number;
  cards: number;
  /** The plan it is entitled to now, null while that plan has no version. */
  plan: PlanId | null;
  admin: boolean;
  suspended: boolean;
  /** The photos counted this calendar month in Seoul. */
  monthPhotos: number;
  /** Whether the photos of its plan's period reached the plan's amount. */
  limitReached: boolean;
  /** Whether an admin marked it as made for testing. */
  test: boolean;
};

/** A page of the users' list, and how many users matched in all. */
export type UserPage = { users: UserRow[]; total: number };

/**
 * What the users' list is narrowed by, the email search, the plan, the status and whether test
 * accounts are listed, and the order it is listed in.
 */
export type UserFilter = {
  query: string;
  plan: PlanId | null;
  status: UserStatus | null;
  sort: UserSort;
  tests: boolean;
};

/** A user's status as the list filters it; `limit` is a user whose photos reached the plan's. */
export type UserStatus = "active" | "suspended" | "limit";

/** The users' list's order: newest sign-up first, or latest study first. */
export type UserSort = "joined" | "studied";

/** One failed model call: when, the plan it ran under and what failed, with nothing of the user. */
export type Failure = {
  at: number;
  /** [at] as the server wrote it, which the next page is read before. */
  cursor: string;
  plan: PlanId;
  kind: string;
};

/** How many failures a page lists. */
export const failurePageSize = 50;

/** A price of one assistant model, in dollars: per million tokens and per thousand web searches. */
export type ModelPrice = {
  inputUsd: number;
  /** Per million input tokens read from the provider's prompt cache. */
  cacheReadUsd: number;
  outputUsd: number;
  searchUsd: number;
  setAt: number;
};

/** What one assistant model used over a span, and its estimated cost. */
export type ModelCost = {
  provider: string;
  model: string;
  calls: number;
  inputTokens: number;
  outputTokens: number;
  webSearches: number;
  /** Null while no price is set for the model. */
  usd: number | null;
  price: ModelPrice | null;
};

/** A user's deck as the user's page lists it. */
export type UserDeck = {
  id: string;
  name: string;
  visibility: "public" | "private";
  hidden: boolean;
  removed: boolean;
  cards: number;
  /** Its reports, read for a public note; 0 for a private one. */
  reports: number;
};

/** Why, when and by whom a user was suspended. */
export type Suspension = { reason: string; suspendedAt: number; suspendedByEmail: string | null };

/** A plan, as the server names it; 스페셜 has no photo limit and no user sees it (ADR 0177). */
export type PlanId = "free" | "pro" | "max" | "special";

/**
 * How a plan version counts photos: [amount] a calendar month or a day in Asia/Seoul, or
 * unlimited with [amount] the fair-use cap a day (ADR 0097).
 */
export type Quota = "monthly" | "daily" | "unlimited";

/** A version's terms: a quota with its amount, or 스페셜's, with no limit (ADR 0177). */
export type Terms = { quota: Quota; amount: number } | { quota: "none"; amount: null };

/** One version of a plan's terms, as an admin created it. */
export type PlanVersion = Terms & {
  id: number;
  plan: PlanId;
  startsAt: number;
  /** Whether existing users take it from its start rather than at their renewal. */
  appliesToAll: boolean;
  /** Whether a user subscribing now takes it. */
  current: boolean;
  createdAt: number;
  createdByEmail: string | null;
};

/**
 * A user's plan now: the version's terms and the photos counted in its period, null while the plan
 * has no version, and the grant behind it, when there is one; an ended Max or 스페셜 grant shows
 * beside Free, and an admin is on 스페셜 beside any grant. [source] is where the plan comes from
 * (`none` on Free with no live grant), and [store] a store grant's end, the next renewal while it renews.
 */
export type UserPlan = {
  source: PlanSource;
  store: { endsAt: number; renews: boolean } | null;
  entitlement:
    | (Terms & {
        plan: PlanId;
        /** The plan's active AI configuration, null while it has none (ADR 0162). */
        serving: { provider: Provider; model: string } | null;
        used: number;
      })
    | null;
  grant: {
    plan: "pro" | "max" | "special";
    endsAt: number | null;
    /** Whether its end has passed when it was read. */
    ended: boolean;
    grantedAt: number;
    grantedByEmail: string | null;
  } | null;
};

export type PlanSource = "admin" | "store" | "unlimited" | "none";

export type AdminUser = {
  id: string;
  email: string;
  createdAt: number;
  lastAnswerAt: number | null;
  decks: number;
  cards: number;
  admin: boolean;
  plan: UserPlan;
  suspension: Suspension | null;
  /** The sign-in providers linked to the account, earliest first. */
  providers: string[];
  test: boolean;
  /** The admin writes about this user, newest first. */
  entries: AuditEntry[];
  /** What admins gave, newest first; null where the server gives no gifts. */
  gifts: UserGift[] | null;
  /** When this was read, by which a gift or a grant has ended. */
  readAt: number;
  /** Every live deck of the user, public or private, newest first. */
  allDecks: UserDeck[];
  /** The next renewal, when the user takes the plan's version then in effect, as "2026-12-01". */
  renewal: string;
};

export type AdminMember = {
  id: string;
  email: string;
  grantedAt: number;
  grantedByEmail: string | null;
  /** Whether this is the signed-in admin, whose own role the area does not offer to revoke. */
  self: boolean;
};

export type AuditEntry = {
  id: number;
  at: number;
  adminEmail: string;
  action: string;
  targetKind: string;
  targetId: string;
  detail: Record<string, unknown>;
};

/** The whole days from [time] to now. */
function wholeDaysSince(time: number): number {
  return Math.floor((Date.now() - time) / 86_400_000);
}

/**
 * The renewal after [now]: the 1st of the next month in Asia/Seoul, when each user takes the
 * version then in effect (ADR 0097; `private.entitlement_of` on the server), as "2026-12-01".
 */
function nextRenewal(now: number): string {
  const [year = 0, month = 0] = new Intl.DateTimeFormat("sv-SE", { timeZone: "Asia/Seoul" })
    .format(now)
    .split("-")
    .map(Number);
  const next = month === 12 ? { year: year + 1, month: 1 } : { year, month: month + 1 };
  return `${String(next.year)}-${String(next.month).padStart(2, "0")}-01`;
}

/** The zone the browser names in its cookie, in which the admin area shows times, or the fallback. */
export async function adminTimeZone(): Promise<string> {
  return parseTimeZone(
    (await cookies()).getAll().find((cookie) => cookie.name === timeZoneCookie)?.value,
  );
}

/**
 * Whether the signed-in user is an admin, as the server's `is_admin` answers; false without a
 * session the server accepts. A server that cannot be reached, or an answer this version cannot
 * read, is a failure.
 */
export async function readIsAdmin(): Promise<boolean | { failure: AdminFailure }> {
  const read = await call("is_admin");
  if ("failure" in read) return read.failure === "rejected" ? false : read;
  return typeof read.data === "boolean" ? read.data : { failure: "unreadable" };
}

/**
 * Each study day's new and studying users, the last [days] study days in the zone the browser
 * names and as many before them, oldest first.
 */
export async function readDailyActivity(days: number): Promise<AdminRead<ActivityDay[]>> {
  const args = { time_zone: await adminTimeZone(), days };
  return parsed(await call("admin_daily_activity", args), (row) => {
    const day = field(row, "day");
    const newUsers = count(field(row, "new_users"));
    const studied = count(field(row, "studied_users"));
    if (typeof day !== "string" || newUsers === null || studied === null) return null;
    return { day, newUsers, studied };
  });
}

/** The public notes of [view] whose name or owner's email holds [search] (ADR 0155). */
export async function readNotes(view: NoteView, search: string): Promise<AdminRead<NoteRow[]>> {
  return parsed(await call("admin_note_list", { view, search }), (row) => {
    const id = text(field(row, "deck_id"));
    const name = text(field(row, "name"));
    const owner = parseOwner(row);
    const hidden = field(row, "hidden");
    const cards = count(field(row, "cards"));
    const copies = count(field(row, "copy_count"));
    const reports = count(field(row, "reports"));
    const reasons = strings(field(row, "reasons"));
    const first = field(row, "first_reported_at");
    const firstReportedAt = first === null ? null : parseTime(first);
    const published = field(row, "published_at");
    const publishedAt = published === null ? null : parseTime(published);
    if (id === null || name === null || !owner || typeof hidden !== "boolean") return null;
    if (cards === null || copies === null || reports === null || !reasons) return null;
    if (first !== null && firstReportedAt === null) return null;
    if (published !== null && publishedAt === null) return null;
    return {
      id,
      name,
      owner,
      hidden,
      cards,
      copies,
      reports,
      reasons,
      firstReportedAt,
      publishedAt,
    };
  });
}

/** The open reports: the reported notes others can still see, and the oldest report among them. */
export async function readOpenReports(): Promise<AdminRead<OpenReports>> {
  const read = await readNotes("reported", "");
  if ("failure" in read) return read;
  const times = read.data.flatMap((note) => note.firstReportedAt ?? []);
  return {
    data: {
      notes: read.data.length,
      oldestDays: times.length === 0 ? null : wholeDaysSince(Math.min(...times)),
    },
  };
}

/** Every public deck of [owner], each with its reports. */
async function readPublicDecks(owner: string): Promise<AdminRead<PublicDeck[]>> {
  return parsed(await call("admin_public_decks", { owner }), parsePublicDeck);
}

/** A card row's two sides as text, or null when either cannot be read. */
function readSides(row: unknown): { front: string; back: string } | null {
  // The calls return no template: a front that is a 칸 list reads as one, and any other front is
  // an earlier card's side of blocks. A 칸 card's stored back is empty.
  const front = field(row, "front");
  const cells = parseCells(front);
  const sides = cells ? sidesOf(cells) : { front: parseContent(front), back: [] };
  const back = parseContent(field(row, "back"));
  if (!sides.front || !back) return null;
  return { front: describeContent(sides.front), back: describeContent([...sides.back, ...back]) };
}

/** One report of a card a model made, sent before the card was saved. */
export type CardReport = {
  id: string;
  reporter: { id: string; email: string };
  reason: string;
  /** The card's two sides, or null when this version cannot read them. */
  sides: { front: string; back: string } | null;
  createdAt: number;
};

/** The latest card reports, newest first. */
export async function readCardReports(): Promise<AdminRead<CardReport[]>> {
  return parsed(await call("admin_card_reports"), (row) => {
    const id = text(field(row, "report_id"));
    const reporterId = text(field(row, "reporter_id"));
    const email = text(field(row, "reporter_email"));
    const reason = text(field(row, "reason"));
    const sides = readSides(row);
    const createdAt = parseTime(field(row, "created_at"));
    if (id === null || reporterId === null || email === null) return null;
    if (reason === null || createdAt === null) return null;
    return { id, reporter: { id: reporterId, email }, reason, sides, createdAt };
  });
}

/** Any deck with its live cards and its removal from sharing, or null for a deck that does not exist. */
export async function readDeck(id: string): Promise<AdminRead<AdminDeck | null>> {
  const [deckRead, cardsRead] = await Promise.all([
    call("admin_user_deck", { deck_id: id }),
    call("admin_user_deck_cards", { deck_id: id }),
  ]);
  if ("failure" in deckRead) return deckRead;
  if ("failure" in cardsRead) return cardsRead;
  if (Array.isArray(deckRead.data) && deckRead.data.length === 0) return { data: null };
  const row = only(deckRead.data);
  const name = text(field(row, "name"));
  const description = field(row, "description");
  const owner = parseOwner(row);
  const state = parseState(row);
  const copies = count(field(row, "copy_count"));
  const reports = count(field(row, "reports"));
  const reasons = strings(field(row, "reasons"));
  const removalReason = field(row, "removal_reason");
  const removedAt = parseTime(field(row, "removed_at"));
  const removal =
    typeof removalReason === "string" && removedAt !== null
      ? { reason: removalReason, removedAt }
      : null;
  if (removalReason !== null && removal === null) return { failure: "unreadable" };
  const cards = rows(cardsRead.data, (cardRow) => {
    const cardId = text(field(cardRow, "card_id"));
    const sides = readSides(cardRow);
    if (cardId === null || !sides) return null;
    return {
      id: cardId,
      ...sides,
    };
  });
  if (name === null || (description !== null && typeof description !== "string")) {
    return { failure: "unreadable" };
  }
  if (!owner || !state || copies === null || reports === null || !reasons || !cards) {
    return { failure: "unreadable" };
  }
  return {
    data: { id, name, description, owner, state, copies, reports, reasons, removal, cards },
  };
}

/**
 * The page of the users' list [named] asks for among the users [query] finds, or the last page,
 * with the address naming it, where the one asked for is past the end: a page past the end holds
 * no row to carry the total.
 */
export async function readUserPage(named: UserListAddress, query: string) {
  const { plan, status, sort, tests } = named;
  const filter = { query, plan, status, sort, tests };
  const list = await listUsers(filter, named.page - 1, named.size);
  if (named.page === 1 || "failure" in list || list.data.users.length > 0) {
    return { list, address: named };
  }
  const total = await listUsers(filter, 0, 1);
  if ("failure" in total || total.data.total === 0) return { list: total, address: named };
  const page = Math.ceil(total.data.total / named.size);
  return { list: await listUsers(filter, page - 1, named.size), address: { ...named, page } };
}

/**
 * The [page]th page, from 0, of [size] users matching [filter], in its order, with the matches in
 * all (ADR 0181).
 */
export async function listUsers(
  filter: UserFilter,
  page: number,
  size: number,
): Promise<AdminRead<UserPage>> {
  const read = await call("admin_users", {
    query: filter.query,
    plan: filter.plan,
    status: filter.status === "limit" ? null : filter.status,
    at_limit: filter.status === "limit",
    sort: filter.sort,
    test_accounts: filter.tests,
    page_size: size,
    page_offset: page * size,
  });
  if ("failure" in read) return read;
  let total = 0;
  const users = rows(read.data, (row) => {
    const id = text(field(row, "user_id"));
    const email = text(field(row, "email"));
    const createdAt = parseTime(field(row, "created_at"));
    const lastAnswer = field(row, "last_answer_at");
    const lastAnswerAt = lastAnswer === null ? null : parseTime(lastAnswer);
    const decks = count(field(row, "decks"));
    const cards = count(field(row, "cards"));
    const planValue = field(row, "user_plan");
    const plan = planValue === null ? null : parsePlanId(planValue);
    const admin = field(row, "admin");
    const suspended = field(row, "suspended");
    const matches = count(field(row, "total"));
    if (id === null || email === null || createdAt === null || matches === null) return null;
    if ((lastAnswer !== null && lastAnswerAt === null) || decks === null || cards === null) {
      return null;
    }
    if ((planValue !== null && plan === null) || typeof admin !== "boolean") return null;
    if (typeof suspended !== "boolean") return null;
    const monthPhotos = count(field(row, "month_photos"));
    const limitReached = field(row, "limit_reached");
    const test = field(row, "test");
    if (monthPhotos === null || typeof limitReached !== "boolean" || typeof test !== "boolean") {
      return null;
    }
    total = matches;
    return {
      id,
      email,
      createdAt,
      lastAnswerAt,
      decks,
      cards,
      plan,
      admin,
      suspended,
      monthPhotos,
      limitReached,
      test,
    };
  });
  return users ? { data: { users, total } } : { failure: "unreadable" };
}

/** One user with their public decks, or null when no user has [id]. */
export async function readUser(id: string): Promise<AdminRead<AdminUser | null>> {
  const [userRead, decksRead, planRead, suspensionRead, allDecksRead, giftsRead, audit] =
    await Promise.all([
      call("admin_user", { user_id: id }),
      readPublicDecks(id),
      call("admin_user_plan", { user_id: id }),
      call("admin_user_suspension", { user_id: id }),
      call("admin_user_decks", { user_id: id }),
      readGifts(id),
      readAuditLog(id),
    ]);
  if ("failure" in userRead) return userRead;
  if ("failure" in decksRead) return decksRead;
  if ("failure" in planRead) return planRead;
  if ("failure" in suspensionRead) return suspensionRead;
  if ("failure" in allDecksRead) return allDecksRead;
  if ("failure" in audit) return audit;
  if ("failure" in giftsRead) return giftsRead;
  const suspensions = rows(suspensionRead.data, parseSuspension);
  const allDecks = rows(allDecksRead.data, parseUserDeck);
  if (!suspensions || !allDecks) return { failure: "unreadable" };
  const reports = new Map(decksRead.data.map((deck) => [deck.id, deck.reports]));
  if (Array.isArray(userRead.data) && userRead.data.length === 0) return { data: null };
  const readAt = Date.now();
  const plan = parseUserPlan(only(planRead.data), readAt);
  if (!plan) return { failure: "unreadable" };
  const row = only(userRead.data);
  const email = text(field(row, "email"));
  const createdAt = parseTime(field(row, "created_at"));
  const lastAnswer = field(row, "last_answer_at");
  const lastAnswerAt = lastAnswer === null ? null : parseTime(lastAnswer);
  const decks = count(field(row, "decks"));
  const cards = count(field(row, "cards"));
  const admin = field(row, "admin");
  const providers = strings(field(row, "providers"));
  const test = field(row, "test");
  if (providers === null || typeof test !== "boolean") return { failure: "unreadable" };
  if (email === null || createdAt === null || (lastAnswer !== null && lastAnswerAt === null)) {
    return { failure: "unreadable" };
  }
  if (decks === null || cards === null || typeof admin !== "boolean") {
    return { failure: "unreadable" };
  }
  return {
    data: {
      id,
      email,
      createdAt,
      lastAnswerAt,
      decks,
      cards,
      admin,
      plan,
      providers,
      test,
      entries: audit.data,
      gifts: giftsRead.data === "missing" ? null : giftsRead.data,
      readAt,
      suspension: suspensions[0] ?? null,
      allDecks: allDecks.map((deck) => ({ ...deck, reports: reports.get(deck.id) ?? 0 })),
      renewal: nextRenewal(Date.now()),
    },
  };
}

/** An AI provider a plan's configuration may name (ADR 0162). */
export type Provider = "openrouter" | "openai" | "anthropic";

export const providers: readonly Provider[] = ["openrouter", "openai", "anthropic"];

/** [value], which crossed the network, as a provider; null for any other. */
export function parseProvider(value: unknown): Provider | null {
  return providers.find((known) => known === value) ?? null;
}

/**
 * One provider's key as the admin area sees it: its last four characters, who set it and when,
 * null while Vault holds none, and whether an active configuration uses it. Never the key.
 */
export type ProviderKey = {
  provider: Provider;
  key: { lastFour: string; setAt: number; setByEmail: string | null } | null;
  inUse: boolean;
};

/**
 * A plan's labelled configuration, its provider, model and prompt version: its active one, or its
 * draft served to admins ('test').
 */
export type AiConfiguration = {
  plan: PlanId;
  label: "active" | "test";
  id: number;
  provider: Provider;
  model: string;
  promptVersionId: number;
  createdAt: number;
  createdByEmail: string | null;
};

/** The RevenueCat secrets the store routes read from Vault (ADR 0241). */
export const storeSecretNames = [
  "knowno_store_webhook_authorization",
  "knowno_store_api_key",
] as const;

/** A RevenueCat secret's Vault name. */
export type StoreSecretName = (typeof storeSecretNames)[number];

/** [value], which crossed the network or an address, as a store secret's name; null otherwise. */
export function parseStoreSecretName(value: unknown): StoreSecretName | null {
  return storeSecretNames.find((known) => known === value) ?? null;
}

/** One RevenueCat secret as the admin area sees it: whether it is set, when and by whom. Never its value. */
export type StoreSecret = {
  name: StoreSecretName;
  set: { at: number; byEmail: string | null } | null;
};

/** Each RevenueCat secret's state, the webhook's first. */
export async function readStoreSecrets(): Promise<AdminRead<StoreSecret[]>> {
  return parsed(await call("admin_store_secrets"), (row) => {
    const name = parseStoreSecretName(field(row, "name"));
    const isSet = field(row, "is_set");
    const setAt = field(row, "set_at");
    const setBy = field(row, "set_by_email");
    if (name === null || typeof isSet !== "boolean") return null;
    if (!isSet) return { name, set: null };
    const at = parseTime(setAt);
    if (at === null || (setBy !== null && typeof setBy !== "string")) return null;
    return { name, set: { at, byEmail: setBy } };
  });
}

/** Each provider's key state, OpenRouter's first. */
export async function readProviderKeys(): Promise<AdminRead<ProviderKey[]>> {
  return parsed(await call("admin_provider_keys"), (row) => {
    const provider = parseProvider(field(row, "provider"));
    const lastFour = field(row, "last_four");
    const setAt = field(row, "set_at");
    const setBy = field(row, "set_by_email");
    const inUse = field(row, "in_use");
    if (provider === null || typeof inUse !== "boolean") return null;
    if (lastFour === null) return { provider, key: null, inUse };
    const at = parseTime(setAt);
    if (typeof lastFour !== "string" || at === null) return null;
    if (setBy !== null && typeof setBy !== "string") return null;
    return { provider, key: { lastFour, setAt: at, setByEmail: setBy }, inUse };
  });
}

/** Each plan's active configuration and draft. */
export async function readAiConfigurations(): Promise<AdminRead<AiConfiguration[]>> {
  return parsed(await call("admin_ai_configurations"), parseConfiguration);
}

/** A labelled configuration's provider, model and prompt version, the photo's or the assistant's. */
function parseConfiguration(row: unknown): AiConfiguration | null {
  const plan = parsePlanId(field(row, "plan"));
  const label = field(row, "label");
  const id = count(field(row, "configuration_id"));
  const provider = parseProvider(field(row, "provider"));
  const model = text(field(row, "model"));
  const promptVersionId = count(field(row, "prompt_version_id"));
  const createdAt = parseTime(field(row, "created_at"));
  const createdBy = field(row, "created_by_email");
  if (plan === null || id === null || provider === null || model === null) return null;
  if ((label !== "active" && label !== "test") || createdAt === null) return null;
  if (promptVersionId === null) return null;
  if (createdBy !== null && typeof createdBy !== "string") return null;
  return {
    plan,
    label,
    id,
    provider,
    model,
    promptVersionId,
    createdAt,
    createdByEmail: createdBy,
  };
}

/** How hard the assistant's model reasons before it answers (ADR 0190). */
export type ReasoningEffort = "none" | "low" | "medium" | "high";

export const reasoningEfforts: readonly ReasoningEffort[] = ["none", "low", "medium", "high"];

/** [value], which crossed the network, as a reasoning effort; null for any other. */
export function parseReasoningEffort(value: unknown): ReasoningEffort | null {
  return reasoningEfforts.find((known) => known === value) ?? null;
}

/**
 * A plan's labelled assistant configuration (ADR 0190): its provider, model and prompt version of
 * the assistant's prompts, whether it searches the web, the searches one message may make, and its
 * reasoning effort.
 */
export type AssistantConfiguration = AiConfiguration & {
  webSearch: boolean;
  maxSearches: number;
  reasoningEffort: ReasoningEffort;
};

/** Each plan's active assistant configuration and draft. */
export async function readAssistantConfigurations(): Promise<AdminRead<AssistantConfiguration[]>> {
  return parsed(await call("admin_assistant_configurations"), (row) => {
    const configuration = parseConfiguration(row);
    const webSearch = field(row, "web_search");
    const maxSearches = count(field(row, "max_searches"));
    const reasoningEffort = parseReasoningEffort(field(row, "reasoning_effort"));
    if (configuration === null || typeof webSearch !== "boolean") return null;
    if (maxSearches === null || reasoningEffort === null) return null;
    return { ...configuration, webSearch, maxSearches, reasoningEffort };
  });
}

/** Every saved assistant prompt with its text, newest first. */
export async function readAssistantPrompts(): Promise<AdminRead<PromptDetail[]>> {
  return parsed(await call("admin_assistant_prompts"), parsePromptDetail);
}

/** A plan's daily assistant token budget in Asia/Seoul, null for none, with who set it and when. */
export type AssistantBudget = {
  plan: PlanId;
  dailyTokens: number | null;
  setByEmail: string | null;
  setAt: number;
};

/** Each plan's daily assistant token budget (ADR 0195). */
export async function readAssistantBudgets(): Promise<AdminRead<AssistantBudget[]>> {
  return parsed(await call("admin_assistant_token_budgets"), (row) => {
    const plan = parsePlanId(field(row, "plan"));
    const budget = field(row, "daily_tokens");
    const dailyTokens = budget === null ? null : count(budget);
    const setBy = field(row, "set_by_email");
    const setAt = parseTime(field(row, "set_at"));
    if (plan === null || (budget !== null && dailyTokens === null) || setAt === null) return null;
    if (setBy !== null && typeof setBy !== "string") return null;
    return { plan, dailyTokens, setByEmail: setBy, setAt };
  });
}

/**
 * The recorded photos one provider, model and prompt version served over some UTC days, whichever
 * plan: the calls with an outcome, each way they ended, the share that failed, null with none, and
 * the calls without an outcome.
 */
export type ConfigurationResult = {
  provider: Provider;
  model: string;
  promptVersionId: number;
  calls: number;
  ok: number;
  noCards: number;
  invalidOutput: number;
  modelError: number;
  failureRate: number | null;
  unrecorded: number;
};

/** Each provider, model and prompt version's results over the last [days] UTC days. */
export async function readConfigurationResults(
  days: number,
): Promise<AdminRead<ConfigurationResult[]>> {
  return parsed(await call("admin_configuration_results", { days }), (row) => {
    const provider = parseProvider(field(row, "provider"));
    const model = text(field(row, "model"));
    const promptVersionId = count(field(row, "prompt_version_id"));
    const [calls, ok, noCards, invalidOutput, modelError, unrecorded] = [
      "calls",
      "ok",
      "no_cards",
      "invalid_output",
      "model_error",
      "unrecorded",
    ].map((key) => count(field(row, key)));
    const value = field(row, "failure_rate");
    const rate = value === null || typeof value === "number" ? value : undefined;
    if (provider === null || model === null || promptVersionId === null) return null;
    if (
      calls == null ||
      ok == null ||
      noCards == null ||
      invalidOutput == null ||
      modelError == null ||
      unrecorded == null
    ) {
      return null;
    }
    // The rate is null exactly when no call has an outcome.
    if (rate === undefined || (rate === null ? calls !== 0 : calls === 0 || rate < 0 || rate > 1)) {
      return null;
    }
    return {
      provider,
      model,
      promptVersionId,
      calls,
      ok,
      noCards,
      invalidOutput,
      modelError,
      failureRate: rate,
      unrecorded,
    };
  });
}

/** Every plan version, Free's first, then Pro's, Max's and 스페셜's, each plan's latest start first. */
export async function readPlanVersions(): Promise<AdminRead<PlanVersion[]>> {
  return parsed(await call("admin_plan_versions"), (row) => {
    const id = count(field(row, "id"));
    const plan = parsePlanId(field(row, "plan"));
    const kind = terms(field(row, "quota"), field(row, "amount"));
    const startsAt = parseTime(field(row, "starts_at"));
    const appliesToAll = field(row, "applies_to_all");
    const current = field(row, "current");
    const createdAt = parseTime(field(row, "created_at"));
    const createdBy = field(row, "created_by_email");
    if (id === null || plan === null || kind === null) return null;
    if (startsAt === null || createdAt === null) return null;
    if (typeof appliesToAll !== "boolean" || typeof current !== "boolean") return null;
    if (createdBy !== null && typeof createdBy !== "string") return null;
    return {
      id,
      plan,
      ...kind,
      startsAt,
      appliesToAll,
      current,
      createdAt,
      createdByEmail: createdBy,
    };
  });
}

function parseUserPlan(row: unknown, now: number): UserPlan | null {
  const plan = field(row, "plan");
  const granted = field(row, "granted_plan");
  const endsAtValue = field(row, "ends_at");
  const grantedAtValue = field(row, "granted_at");
  const grantedBy = field(row, "granted_by_email");
  // The entitlement's columns are null together, while the plan has no version.
  let entitlement: UserPlan["entitlement"] = null;
  if (plan !== null) {
    const id = parsePlanId(plan);
    const kind = terms(field(row, "quota"), field(row, "amount"));
    const used = count(field(row, "used"));
    const providerValue = field(row, "provider");
    const modelValue = field(row, "model");
    if (id === null || kind === null || used === null) return null;
    // Provider and model are null together, while the plan has no active configuration.
    let serving: { provider: Provider; model: string } | null = null;
    if (providerValue !== null || modelValue !== null) {
      const provider = parseProvider(providerValue);
      const model = text(modelValue);
      if (provider === null || model === null) return null;
      serving = { provider, model };
    }
    entitlement = { plan: id, ...kind, serving, used };
  }
  const source = field(row, "source");
  if (source !== "admin" && source !== "store" && source !== "unlimited" && source !== "none") {
    return null;
  }
  // A store grant's end and renewal are both set, and null for any other source.
  const storeEndsAt = field(row, "store_ends_at");
  const storeRenews = field(row, "store_renews");
  let store: UserPlan["store"] = null;
  if (source === "store") {
    const storeEnd = parseTime(storeEndsAt);
    if (storeEnd === null || typeof storeRenews !== "boolean") return null;
    store = { endsAt: storeEnd, renews: storeRenews };
  } else if (storeEndsAt !== null || storeRenews !== null) {
    return null;
  }
  if (granted === null) return { source, store, entitlement, grant: null };
  const endsAt = endsAtValue === null ? null : parseTime(endsAtValue);
  const grantedAt = parseTime(grantedAtValue);
  if (granted !== "pro" && granted !== "max" && granted !== "special") return null;
  if ((endsAtValue !== null && endsAt === null) || grantedAt === null) return null;
  if (grantedBy !== null && typeof grantedBy !== "string") return null;
  const ended = endsAt !== null && endsAt <= now;
  return {
    source,
    store,
    entitlement,
    grant: { plan: granted, endsAt, ended, grantedAt, grantedByEmail: grantedBy },
  };
}

function parseSuspension(row: unknown): Suspension | null {
  const reason = text(field(row, "reason"));
  const suspendedAt = parseTime(field(row, "suspended_at"));
  const by = field(row, "suspended_by_email");
  if (reason === null || suspendedAt === null) return null;
  if (by !== null && typeof by !== "string") return null;
  return { reason, suspendedAt, suspendedByEmail: by };
}

function parseUserDeck(row: unknown): Omit<UserDeck, "reports"> | null {
  const id = text(field(row, "deck_id"));
  const name = field(row, "name");
  const visibility = field(row, "visibility");
  const hidden = field(row, "hidden");
  const removed = field(row, "removed");
  const cards = count(field(row, "cards"));
  if (id === null || typeof name !== "string" || cards === null) return null;
  if (visibility !== "public" && visibility !== "private") return null;
  if (typeof hidden !== "boolean" || typeof removed !== "boolean") return null;
  return { id, name, visibility, hidden, removed, cards };
}

/** [value], which crossed the network, as a plan; null for any other. */
export function parsePlanId(value: unknown): PlanId | null {
  return value === "free" || value === "pro" || value === "max" || value === "special"
    ? value
    : null;
}

/** A quota and its amount as terms: none without an amount, any other with one. */
function terms(quota: unknown, amount: unknown): Terms | null {
  if (quota === "none") return amount === null ? { quota, amount } : null;
  const photos = count(amount);
  if (photos === null) return null;
  return quota === "monthly" || quota === "daily" || quota === "unlimited"
    ? { quota, amount: photos }
    : null;
}

/** The admins, earliest granted first, the signed-in one marked. */
export async function readAdmins(): Promise<AdminRead<AdminMember[]>> {
  const supabase = await createClient();
  const session = await readUserId(supabase);
  if ("failure" in session) return session;
  return parsed(await call("admin_admins"), (row) => {
    const id = text(field(row, "user_id"));
    const email = text(field(row, "email"));
    const grantedAt = parseTime(field(row, "granted_at"));
    const grantedBy = field(row, "granted_by_email");
    if (id === null || email === null || grantedAt === null) return null;
    if (grantedBy !== null && typeof grantedBy !== "string") return null;
    return { id, email, grantedAt, grantedByEmail: grantedBy, self: id === session.userId };
  });
}

/** The latest 100 entries of the audit log, or of those about [targetUser], newest first. */
export async function readAuditLog(targetUser?: string): Promise<AdminRead<AuditEntry[]>> {
  const args = targetUser === undefined ? undefined : { target_user: targetUser };
  return parsed(await call("admin_audit_log", args), (row) => {
    const id = count(field(row, "id"));
    const at = parseTime(field(row, "created_at"));
    const adminEmail = field(row, "admin_email");
    const action = text(field(row, "action"));
    const targetKind = text(field(row, "target_kind"));
    const targetId = text(field(row, "target_id"));
    const detail = field(row, "detail");
    if (id === null || at === null || typeof adminEmail !== "string" || action === null) {
      return null;
    }
    if (targetKind === null || targetId === null || !isRecord(detail)) return null;
    return { id, at, adminEmail, action, targetKind, targetId, detail };
  });
}

/** The last [days] UTC days' photos by the plan, model and prompt version that served them. */
export async function readExtractionBreakdown(days: number): Promise<AdminRead<BreakdownRow[]>> {
  return parsed(await call("admin_extraction_breakdown", { days }), (row) => {
    const date = field(row, "day");
    const plan = field(row, "plan");
    const model = field(row, "model");
    const version = field(row, "prompt_version_id");
    const photos = count(field(row, "photos"));
    if (typeof date !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(date) || photos === null)
      return null;
    // A photo counted before calls were recorded has none of the three.
    if (plan === null && model === null && version === null) {
      return { day: date, plan: null, model: null, promptVersion: null, photos };
    }
    const id = parsePlanId(plan);
    const versionId = count(version);
    if (id === null || typeof model !== "string" || versionId === null) return null;
    return { day: date, plan: id, model, promptVersion: versionId, photos };
  });
}

/**
 * A page of the failed model calls of the last 90 days, newest first, those before [before] when
 * it names a time.
 */
export async function readFailures(before: string | null): Promise<AdminRead<Failure[]>> {
  const args = { before, page_size: failurePageSize };
  return parsed(await call("admin_failures", args), (row) => {
    const cursor = text(field(row, "occurred_at"));
    const at = parseTime(cursor);
    const plan = parsePlanId(field(row, "plan"));
    const kind = text(field(row, "kind"));
    if (cursor === null || at === null || plan === null || kind === null) return null;
    return { at, cursor, plan, kind };
  });
}

/**
 * What each assistant model used over the last [days] UTC days, or this UTC month for null, with
 * the estimated cost of those that have a price.
 */
export async function readAssistantCost(days: number | null): Promise<AdminRead<ModelCost[]>> {
  return parsed(await call("admin_assistant_cost", { days }), (row) => {
    const provider = text(field(row, "provider"));
    const model = text(field(row, "model"));
    const calls = count(field(row, "calls"));
    const inputTokens = count(field(row, "input_tokens"));
    const outputTokens = count(field(row, "output_tokens"));
    const webSearches = count(field(row, "web_searches"));
    if (provider === null || model === null || calls === null) return null;
    if (inputTokens === null || outputTokens === null || webSearches === null) return null;
    const used = { provider, model, calls, inputTokens, outputTokens, webSearches };
    const pricedAt = field(row, "priced_at");
    if (pricedAt === null) return { ...used, usd: null, price: null };
    const setAt = parseTime(pricedAt);
    const usd = dollars(field(row, "cost_usd"));
    const inputUsd = dollars(field(row, "input_usd"));
    const outputUsd = dollars(field(row, "output_usd"));
    const searchUsd = dollars(field(row, "search_usd"));
    const cacheReadUsd = dollars(field(row, "cache_read_usd"));
    if (setAt === null || usd === null) return null;
    if (inputUsd === null || outputUsd === null || searchUsd === null || cacheReadUsd === null)
      return null;
    return { ...used, usd, price: { inputUsd, cacheReadUsd, outputUsd, searchUsd, setAt } };
  });
}

/** What the report triage spent over the last [days] UTC days, or this UTC month for null. */
export async function readTriageCost(days: number | null): Promise<AdminRead<number>> {
  const read = await call("admin_triage_cost", { days });
  if ("failure" in read) return read;
  const usd = dollars(read.data);
  return usd === null ? { failure: "unreadable" } : { data: usd };
}

/** A scheduled job's last run; [lastRunAt] and [succeeded] are null before it has finished one. */
export type Job = {
  name: string;
  lastRunAt: number | null;
  succeeded: boolean | null;
};

/** The database's scheduled jobs and how each last ran. */
export async function readJobStatus(): Promise<AdminRead<Job[]>> {
  return parsed(await call("admin_job_status"), (row) => {
    const name = text(field(row, "job"));
    const run = field(row, "last_run_at");
    const lastRunAt = run === null ? null : parseTime(run);
    const succeeded = field(row, "succeeded");
    if (name === null || (run !== null && lastRunAt === null)) return null;
    if (succeeded !== null && typeof succeeded !== "boolean") return null;
    return { name, lastRunAt, succeeded };
  });
}

/** Each UTC day's recorded extractions over the last [days] days, by prompt version. */
export async function readExtractionOutcomes(days: number): Promise<AdminRead<OutcomeDay[]>> {
  return parsed(await call("admin_extraction_failures", { days }), (row) => {
    const day = field(row, "day");
    const promptVersion = count(field(row, "prompt_version_id"));
    const [calls, ok, noCards, invalidOutput, modelError, retried, recovered, unrecorded] = [
      "calls",
      "ok",
      "no_cards",
      "invalid_output",
      "model_error",
      "retried",
      "recovered",
      "unrecorded",
    ].map((key) => count(field(row, key)));
    if (typeof day !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(day) || promptVersion === null) {
      return null;
    }
    if (
      calls == null ||
      ok == null ||
      noCards == null ||
      invalidOutput == null ||
      modelError == null ||
      retried == null ||
      recovered == null ||
      unrecorded == null
    ) {
      return null;
    }
    return {
      day,
      promptVersion,
      calls,
      ok,
      noCards,
      invalidOutput,
      modelError,
      retried,
      recovered,
      unrecorded,
    };
  });
}

/**
 * A version's label: `active` while some plan's active configuration sends it, `test` while some
 * plan's draft does.
 */
export type PromptLabel = "active" | "test";

/** A saved prompt version, as the prompts page lists it. */
export type PromptVersion = {
  id: number;
  note: string;
  length: number;
  createdByEmail: string | null;
  createdAt: number;
  labels: PromptLabel[];
};

/** One version with its text. */
export type PromptDetail = PromptVersion & { text: string };

/** Every saved prompt version, newest first. */
export async function readPromptVersions(): Promise<AdminRead<PromptVersion[]>> {
  return parsed(await call("admin_prompt_versions"), (row) =>
    parsePromptVersion(row, count(field(row, "length"))),
  );
}

/** Version [id] with its text, or null when there is no such version. */
export async function readPromptVersion(id: number): Promise<AdminRead<PromptDetail | null>> {
  const read = parsed(await call("admin_prompt_version", { version_id: id }), parsePromptDetail);
  if ("failure" in read) return read;
  return { data: read.data[0] ?? null };
}

function parsePromptDetail(row: unknown): PromptDetail | null {
  const text = field(row, "text");
  if (typeof text !== "string") return null;
  const version = parsePromptVersion(row, text.length);
  return version === null ? null : { ...version, text };
}

function parsePromptVersion(row: unknown, length: number | null): PromptVersion | null {
  const id = count(field(row, "id"));
  const note = field(row, "note");
  const createdBy = field(row, "created_by_email");
  const createdAt = parseTime(field(row, "created_at"));
  const labels = promptLabels(field(row, "labels"));
  if (id === null || typeof note !== "string" || length === null || createdAt === null) return null;
  if ((createdBy !== null && typeof createdBy !== "string") || labels === null) return null;
  return { id, note, length, createdByEmail: createdBy, createdAt, labels };
}

function promptLabels(value: unknown): PromptLabel[] | null {
  const list = strings(value);
  if (list === null) return null;
  const labels: PromptLabel[] = [];
  for (const label of list) {
    if (label !== "active" && label !== "test") return null;
    labels.push(label);
  }
  return labels;
}

function skillLabels(value: unknown): SkillLabel[] | null {
  const list = strings(value);
  if (list === null) return null;
  const labels: SkillLabel[] = [];
  for (const label of list) {
    if (label !== "active" && label !== "test") return null;
    labels.push(label);
  }
  return labels;
}

/** Calls the server function [name] with [args] as the signed-in user. */
async function call(
  name: string,
  args?: Record<string, unknown>,
): Promise<{ data: unknown } | { failure: AdminFailure }> {
  const supabase = await createClient();
  const result = await supabase.rpc(name, args).abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (result.error) return { failure: classifyFailure(result.error, result.status) };
  const data: unknown = result.data;
  return { data };
}

function parsed<T>(
  read: { data: unknown } | { failure: AdminFailure },
  parse: (row: unknown) => T | null,
): AdminRead<T[]> {
  if ("failure" in read) return read;
  const list = rows(read.data, parse);
  return list ? { data: list } : { failure: "unreadable" };
}

function parsePublicDeck(row: unknown): PublicDeck | null {
  const id = text(field(row, "deck_id"));
  const name = text(field(row, "name"));
  const owner = parseOwner(row);
  const hidden = field(row, "hidden");
  const cards = count(field(row, "cards"));
  const copies = count(field(row, "copy_count"));
  const reports = count(field(row, "reports"));
  const published = field(row, "published_at");
  const publishedAt = published === null ? null : parseTime(published);
  if (id === null || name === null || !owner || typeof hidden !== "boolean") return null;
  if (cards === null || copies === null || reports === null) return null;
  if (published !== null && publishedAt === null) return null;
  return { id, name, owner, hidden, cards, copies, reports, publishedAt };
}

function parseOwner(row: unknown): Owner | null {
  const id = text(field(row, "owner_id"));
  const email = field(row, "owner_email");
  const name = field(row, "owner_name");
  if (id === null || typeof email !== "string") return null;
  if (name !== null && typeof name !== "string") return null;
  return { id, email, name };
}

function parseState(row: unknown): DeckState | null {
  const visibility = field(row, "visibility");
  const hidden = field(row, "hidden");
  const deleted = field(row, "deleted");
  if (visibility !== "public" && visibility !== "private") return null;
  if (typeof hidden !== "boolean" || typeof deleted !== "boolean") return null;
  return { visibility, hidden, deleted };
}

/** Each of [value]'s rows parsed by [parse], or null when it is not an array or one does not parse. */
function rows<T>(value: unknown, parse: (row: unknown) => T | null): T[] | null {
  if (!Array.isArray(value)) return null;
  const parsedRows: T[] = [];
  for (const row of value) {
    const one = parse(row);
    if (one === null) return null;
    parsedRows.push(one);
  }
  return parsedRows;
}

/** The one row of a function that returns a table of one row, or undefined. */
function only(value: unknown): unknown {
  return Array.isArray(value) && value.length === 1 ? (value[0] as unknown) : undefined;
}

function text(value: unknown): string | null {
  return typeof value === "string" && value !== "" ? value : null;
}

function strings(value: unknown): string[] | null {
  if (!Array.isArray(value)) return null;
  const list: string[] = [];
  for (const item of value as unknown[]) {
    if (typeof item !== "string") return null;
    list.push(item);
  }
  return list;
}

/** [value] when it is an amount of money at least zero, or null. */
function dollars(value: unknown): number | null {
  return typeof value === "number" && Number.isFinite(value) && value >= 0 ? value : null;
}

/** [value] when it is a whole number at least zero, or null. */
function count(value: unknown): number | null {
  return typeof value === "number" && Number.isInteger(value) && value >= 0 ? value : null;
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

/** A saved version of a card form's skill (ADR 0197), as 말랑이 lists it. */
export type SkillVersion = {
  id: number;
  form: CardForm;
  summary: string;
  text: string;
  note: string;
  createdByEmail: string | null;
  createdAt: number;
  labels: SkillLabel[];
};

/** A skill version's label: a prompt's two. */
export type SkillLabel = PromptLabel;

/** Every saved skill version of every form, newest first. */
export async function readCardFormSkills(): Promise<AdminRead<SkillVersion[]>> {
  return parsed(await call("admin_card_form_skills"), (row) => {
    const id = count(field(row, "id"));
    const form = parseCardForm(field(row, "form"));
    const summary = field(row, "summary");
    const text = field(row, "text");
    const note = field(row, "note");
    const createdBy = field(row, "created_by_email");
    const createdAt = parseTime(field(row, "created_at"));
    const labels = skillLabels(field(row, "labels"));
    if (id === null || form === null || createdAt === null || labels === null) return null;
    if (typeof summary !== "string" || typeof text !== "string" || typeof note !== "string") {
      return null;
    }
    if (createdBy !== null && typeof createdBy !== "string") return null;
    return { id, form, summary, text, note, createdByEmail: createdBy, createdAt, labels };
  });
}
