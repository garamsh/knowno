import Form from "next/form";
import { notFound, redirect } from "next/navigation";
import type { ReactNode } from "react";

import { SearchField } from "@/design/search-field";
import { parseDeckId } from "@/features/decks";

import {
  AdminFailureMessage,
  type AdminFailure,
  AdminList,
  adminTimeZone,
  aiHref,
  type AiSpan,
  aiSpans,
  AiView,
  AssistantView,
  AuditLog,
  DeckView,
  GrantAdminForm,
  NoteList,
  ScreeningQueue,
  ScreeningTermsView,
  TriageActionsView,
  TriageSettingsView,
  type NoteView,
  listUsers,
  parsePlanFilter,
  parseCardForm,
  parsePlanId,
  parseProvider,
  parseStatusFilter,
  parseUserId,
  type PlanId,
  PlansView,
  StoreSecretsView,
  parseStoreSecretName,
  readStoreSecrets,
  readAdmins,
  readAssistantConfigurations,
  readAssistantBudgets,
  readAssistantPrompts,
  readCardFormSkills,
  readAuditLog,
  readConfigurationResults,
  readDeck,
  readExtractionBreakdown,
  readExtractionOutcomes,
  readAiConfigurations,
  readNotes,
  readOpenReports,
  readPlanVersions,
  readScreeningQueue,
  readScreeningReview,
  readScreeningTerms,
  readTriageActions,
  readTriageAgreement,
  readTriageAppeals,
  readTriageConfigurations,
  readTriageQueue,
  readTriageSample,
  readTriageSettings,
  readProviderKeys,
  readPromptVersion,
  readPromptVersions,
  readUser,
  readWeekActivity,
  summarizeOutcomes,
  summarizeWeeks,
  UserFilters,
  type UserListAddress,
  userPageSizes,
  UserTable,
  UserView,
  OverviewView,
  PageBody,
  PageHeader,
  Segmented,
  Tabs,
  ProviderKeys,
  SidePanel,
  shortTime,
  failureRate,
  photosByDay,
  usersHref,
  weekUsageDays,
} from "@/features/admin";

/** How many UTC days the daily charts draw. */
const chartDays = 14;

type SearchParams = Promise<Record<string, string | string[] | undefined>>;

/** The text of a search parameter, or "" when it is absent or repeated. */
function searchText(value: string | string[] | undefined): string {
  return typeof value === "string" ? value.trim() : "";
}

/** The page of the users' list an address names, from 1; the first when it names none or no whole number. */
function pageNumber(value: string | string[] | undefined): number {
  return typeof value === "string" && /^[1-9]\d{0,4}$/.test(value) ? Number(value) : 1;
}

/** The users' list's address as [params] name it, each part its default where it names none it knows. */
function userListAddress(params: Record<string, string | string[] | undefined>): UserListAddress {
  const size = userPageSizes.find((known) => String(known) === params.size) ?? userPageSizes[0];
  const user = typeof params.user === "string" ? parseUserId(params.user) : null;
  return {
    query: searchText(params.q),
    plan: parsePlanFilter(params.plan),
    status: parseStatusFilter(params.status),
    page: pageNumber(params.page),
    size,
    user,
  };
}

/** A prompt version's id in an address: digits only, as the server numbers them. */
function versionId(value: string | string[] | undefined): number | null {
  return typeof value === "string" && /^[1-9]\d{0,15}$/.test(value) ? Number(value) : null;
}

/** The time of a read. */
function now(): number {
  return Date.now();
}

/** Today's UTC day, the day the extraction reads count by. */
function utcToday(): string {
  return new Date().toISOString().slice(0, 10);
}

/** 개요: the week's figures, what waits, the newest log entries and the reading's cost. */
export async function OverviewContent() {
  const [
    reports,
    notes,
    appeals,
    failures,
    week,
    breakdown,
    configurations,
    assistant,
    held,
    audit,
    timeZone,
  ] = await Promise.all([
    readOpenReports(),
    readNotes("reported", ""),
    readTriageAppeals(),
    readExtractionOutcomes(7),
    readWeekActivity(),
    readExtractionBreakdown(weekUsageDays),
    readAiConfigurations(),
    readAssistantConfigurations(),
    readScreeningReview(),
    readAuditLog(),
    adminTimeZone(),
  ]);
  const page = (note: string | undefined, children: ReactNode) => (
    <>
      <PageHeader title="개요">
        {note !== undefined && <p className="text-caption text-muted">{note}</p>}
      </PageHeader>
      <PageBody>{children}</PageBody>
    </>
  );
  const failed = (failure: AdminFailure) =>
    page(undefined, <AdminFailureMessage failure={failure} />);
  if ("failure" in reports) return failed(reports.failure);
  if ("failure" in notes) return failed(notes.failure);
  if ("failure" in appeals) return failed(appeals.failure);
  if ("failure" in held) return failed(held.failure);
  if ("failure" in failures) return failed(failures.failure);
  if ("failure" in week) return failed(week.failure);
  if ("failure" in breakdown) return failed(breakdown.failure);
  if ("failure" in configurations) return failed(configurations.failure);
  if ("failure" in assistant) return failed(assistant.failure);
  if ("failure" in audit) return failed(audit.failure);
  // A photo counted before calls were recorded is costed at the model serving Free now.
  const free =
    configurations.data.find((c) => c.plan === "free" && c.label === "active")?.model ?? null;
  const today = utcToday();
  const asOf = now();
  // The notes a `sexual` report names come first, as 신고 lists them.
  const severe = (note: (typeof notes.data)[number]) => (note.reasons.includes("sexual") ? 0 : 1);
  return page(
    `${shortTime(asOf, timeZone)} 기준`,
    <OverviewView
      asOf={asOf}
      reports={reports.data}
      notes={notes.data.toSorted((a, b) => severe(a) - severe(b))}
      appeals={appeals.data}
      held={held.data.length}
      drafts={configurations.data.filter((c) => c.label === "test").map((c) => c.plan)}
      assistantDrafts={assistant.data.filter((c) => c.label === "test").map((c) => c.plan)}
      week={week.data}
      usage={summarizeWeeks(breakdown.data, today, free)}
      photos={photosByDay(breakdown.data, today, chartDays)}
      failures={summarizeOutcomes(failures.data, today, 7).total}
      entries={audit.data}
      timeZone={timeZone}
    />,
  );
}

/**
 * A view of 신고 or 공개 노트: one of the lists, 검토 중 (the held notes), 금칙어 (the banned
 * words), 처리한 것 (what the AI did, with its sample and appeals) or AI 설정 (the triage's
 * switches, ADR 0244).
 */
type Tab = NoteView | "held" | "terms" | "triage" | "triage-settings";

/** The page a view is on. */
type NoteSection = "reports" | "decks";

const noteViews: readonly { view: Tab; section: NoteSection; label: string; empty: string }[] = [
  {
    view: "reported",
    section: "reports",
    label: "신고된 노트",
    empty: "처리할 신고가 없어요. 새 신고가 들어오면 여기에 보여요.",
  },
  {
    view: "held",
    section: "reports",
    label: "검토 중",
    empty: "검토 중인 노트가 없어요. 공개 전 점검에서 걸린 노트가 여기에 보여요.",
  },
  { view: "triage", section: "reports", label: "AI가 처리한 것", empty: "" },
  { view: "triage-settings", section: "reports", label: "신고 AI 설정", empty: "" },
  {
    view: "public",
    section: "decks",
    label: "모든 공개 노트",
    empty: "공개된 노트가 없어요. 사용자가 노트를 공개하면 여기에 보여요.",
  },
  { view: "hidden", section: "decks", label: "숨긴 노트", empty: "숨긴 노트가 없어요." },
  { view: "terms", section: "decks", label: "금칙어", empty: "" },
];

/** The first view of each page, which its bare address shows. */
const firstViews: Record<NoteSection, Tab> = { reports: "reported", decks: "public" };

/** The address of [view], on its page, with [search]. */
function notesHref(view: Tab, search: string): string {
  const section = noteViews.find((known) => known.view === view)?.section ?? "decks";
  const params = new URLSearchParams();
  if (view !== firstViews[section]) params.set("view", view);
  if (search !== "") params.set("q", search);
  const query = params.toString();
  return query === "" ? `/${section}` : `/${section}?${query}`;
}

/** 처리한 것: the AI's actions, its sample and the appeals, or why one could not be read. */
function TriageActions({
  reads,
  timeZone,
}: {
  reads: [
    Awaited<ReturnType<typeof readTriageActions>>,
    Awaited<ReturnType<typeof readTriageSample>>,
    Awaited<ReturnType<typeof readTriageAppeals>>,
  ];
  timeZone: string;
}) {
  const [actions, sample, appeals] = reads;
  const failed = [actions, sample, appeals].find((read) => "failure" in read);
  if (failed !== undefined && "failure" in failed) {
    return <AdminFailureMessage failure={failed.failure} />;
  }
  if ("failure" in actions || "failure" in sample || "failure" in appeals) return null;
  return (
    <TriageActionsView
      actions={actions.data}
      sample={sample.data}
      appeals={appeals.data}
      timeZone={timeZone}
    />
  );
}

/** 신고 AI 설정: the switches, agreement and configurations, or why one could not be read. */
function TriageSettings({
  reads,
  timeZone,
}: {
  reads: [
    Awaited<ReturnType<typeof readTriageSettings>>,
    Awaited<ReturnType<typeof readTriageAgreement>>,
    Awaited<ReturnType<typeof readTriageConfigurations>>,
  ];
  timeZone: string;
}) {
  const [settings, agreement, configurations] = reads;
  if ("failure" in settings) return <AdminFailureMessage failure={settings.failure} />;
  if ("failure" in agreement) return <AdminFailureMessage failure={agreement.failure} />;
  if ("failure" in configurations) return <AdminFailureMessage failure={configurations.failure} />;
  return (
    <TriageSettingsView
      settings={settings.data}
      agreement={agreement.data}
      configurations={configurations.data}
      timeZone={timeZone}
    />
  );
}

export async function NotesContent({
  section,
  searchParams,
}: {
  section: NoteSection;
  searchParams: SearchParams;
}) {
  const params = await searchParams;
  const search = searchText(params.q);
  const named = noteViews.find(({ view }) => view === params.view);
  // An address from before 신고 had a page of its own names a view of the other page.
  if (named !== undefined && named.section !== section) redirect(notesHref(named.view, search));
  const shown = named ?? noteViews.find(({ view }) => view === firstViews[section]);
  if (shown === undefined) return null;
  const listed =
    shown.view === "reported" || shown.view === "public" || shown.view === "hidden"
      ? shown.view
      : null;
  const triaged = shown.view === "triage";
  const triageSettings = shown.view === "triage-settings";
  const [read, reports, review, queue, terms, verdicts, acted, configured, timeZone] =
    await Promise.all([
      listed === null ? null : readNotes(listed, search),
      readOpenReports(),
      shown.view === "held" ? readScreeningReview() : null,
      shown.view === "held" ? null : readScreeningQueue(),
      shown.view === "terms" ? readScreeningTerms() : null,
      shown.view === "reported" ? readTriageQueue() : null,
      triaged ? Promise.all([readTriageActions(), readTriageSample(), readTriageAppeals()]) : null,
      triageSettings
        ? Promise.all([readTriageSettings(), readTriageAgreement(), readTriageConfigurations()])
        : null,
      adminTimeZone(),
    ]);
  /** The count of what waits in a tab, where the tab has one. */
  const waiting = (view: Tab) => {
    if (view === "reported" && !("failure" in reports)) return reports.data.notes;
    const held = review ?? queue;
    if (view === "held" && held !== null && !("failure" in held)) return held.data.length;
    return undefined;
  };
  return (
    <>
      <Tabs
        label={section === "reports" ? "신고 보기" : "노트 보기"}
        choices={noteViews
          .filter((known) => known.section === section)
          .map(({ view, label }) => ({
            href: notesHref(view, search),
            label,
            count: waiting(view),
            current: view === shown.view,
          }))}
      />
      <PageBody>
        {review !== null &&
          ("failure" in review ? (
            <AdminFailureMessage failure={review.failure} />
          ) : (
            <ScreeningQueue notes={review.data} empty={shown.empty} timeZone={timeZone} />
          ))}
        {terms !== null &&
          ("failure" in terms ? (
            <AdminFailureMessage failure={terms.failure} />
          ) : (
            <ScreeningTermsView terms={terms.data} timeZone={timeZone} />
          ))}
        {acted !== null && <TriageActions reads={acted} timeZone={timeZone} />}
        {configured !== null && <TriageSettings reads={configured} timeZone={timeZone} />}
        {read !== null && (
          <>
            <Form role="search" action={`/${section}`} replace className="w-80 max-w-full">
              {shown.view !== firstViews[section] && (
                <input type="hidden" name="view" value={shown.view} />
              )}
              <SearchField
                label="노트 이름이나 만든 사람 이메일로 검색"
                name="q"
                defaultValue={search}
              />
            </Form>
            {!("failure" in read) && verdicts !== null && "failure" in verdicts && (
              <AdminFailureMessage failure={verdicts.failure} />
            )}
            {"failure" in read ? (
              <AdminFailureMessage failure={read.failure} />
            ) : (
              <NoteList
                timeZone={timeZone}
                triage={verdicts === null || "failure" in verdicts ? [] : verdicts.data}
                notes={read.data}
                empty={
                  search === "" ? shown.empty : "찾는 노트가 없어요. 다른 단어로 검색해 보세요."
                }
              />
            )}
          </>
        )}
      </PageBody>
    </>
  );
}

export async function DeckContent({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const deckId = parseDeckId(id);
  if (deckId === null) notFound();
  const [read, timeZone] = await Promise.all([readDeck(deckId), adminTimeZone()]);
  if ("failure" in read) {
    return (
      <PageBody>
        <AdminFailureMessage failure={read.failure} />
      </PageBody>
    );
  }
  if (read.data === null) notFound();
  return <DeckView deck={read.data} timeZone={timeZone} />;
}

/**
 * The page of the users' list [named] asks for, or the last page, with the address naming it,
 * where the one asked for is past the end: a page past the end holds no row to carry the total.
 */
async function readUserPage(named: UserListAddress) {
  const filter = { query: named.query, plan: named.plan, status: named.status };
  const list = await listUsers(filter, named.page - 1, named.size);
  if (named.page === 1 || "failure" in list || list.data.users.length > 0) {
    return { list, address: named };
  }
  const total = await listUsers(filter, 0, 1);
  if ("failure" in total || total.data.total === 0) return { list: total, address: named };
  const page = Math.ceil(total.data.total / named.size);
  return { list: await listUsers(filter, page - 1, named.size), address: { ...named, page } };
}

export async function UsersContent({ searchParams }: { searchParams: SearchParams }) {
  const named = userListAddress(await searchParams);
  const [{ list, address }, selected, timeZone] = await Promise.all([
    readUserPage(named),
    named.user === null ? null : readUser(named.user),
    adminTimeZone(),
  ]);
  const user = selected !== null && !("failure" in selected) ? selected.data : null;
  const close = usersHref({ ...address, user: null });
  return (
    <div className="flex min-w-0 flex-1 flex-col">
      <PageHeader
        title="사용자"
        note={"failure" in list ? undefined : `${list.data.total.toLocaleString("ko-KR")}명`}
      />
      <div className="flex min-w-0 flex-1 items-stretch">
        <div className="flex min-w-0 flex-1 flex-col">
          <PageBody list>
            <UserFilters address={address} />
            {selected !== null && "failure" in selected && (
              <AdminFailureMessage failure={selected.failure} />
            )}
            {"failure" in list ? (
              <AdminFailureMessage failure={list.failure} />
            ) : (
              <UserTable page={list.data} address={address} timeZone={timeZone} />
            )}
          </PageBody>
        </div>
        {user !== null && (
          <SidePanel label={user.email} close={close}>
            <UserView user={user} timeZone={timeZone} panel={{ close }} />
          </SidePanel>
        )}
      </div>
    </div>
  );
}

export async function UserContent({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const userId = parseUserId(id);
  if (userId === null) notFound();
  const [read, timeZone] = await Promise.all([readUser(userId), adminTimeZone()]);
  if ("failure" in read) {
    return (
      <PageBody>
        <AdminFailureMessage failure={read.failure} />
      </PageBody>
    );
  }
  if (read.data === null) notFound();
  return <UserView user={read.data} timeZone={timeZone} />;
}

/**
 * 사진 읽기: each plan's configuration, the panel of the plan the address names, or else of the
 * first plan with a draft, or else Free's, the prompt versions, the results over the span the
 * address names and the last [chartDays] days' photos and failure rate. With `view=prompts` or
 * `write` in the address the 프롬프트 tab, `write` opening the new version's form from the version
 * it names or else the plan's active one.
 */
export async function AiContent({ searchParams }: { searchParams: SearchParams }) {
  const params = await searchParams;
  // The keys have a page of their own, where an older address now leads.
  const key = parseProvider(params.key);
  if (key !== null) redirect(`/keys?key=${key}`);
  const span: AiSpan = aiSpans.find((known) => String(known) === params.span) ?? aiSpans[0];
  const view =
    params.view === "prompts" || typeof params.write === "string" ? "prompts" : "results";
  const address = { view, span } as const;
  const [configurations, versions, results, breakdown, outcomes, timeZone] = await Promise.all([
    readAiConfigurations(),
    readPromptVersions(),
    readConfigurationResults(span),
    readExtractionBreakdown(Math.max(span, chartDays)),
    readExtractionOutcomes(chartDays),
    adminTimeZone(),
  ]);
  const chosen = parsePlanId(params.plan);
  const header = (
    <>
      <PageHeader title="사진 읽기">
        {view === "results" && (
          <Segmented
            label="기간"
            choices={aiSpans.map((days) => ({
              href: aiHref({ view, span: days }, { plan: chosen ?? undefined }),
              label: `${String(days)}일`,
              current: days === span,
            }))}
          />
        )}
      </PageHeader>
      <Tabs
        label="사진 읽기 보기"
        choices={(
          [
            ["results", "구성과 결과"],
            ["prompts", "프롬프트"],
          ] as const
        ).map(([tab, label]) => ({
          href: aiHref({ view: tab, span }),
          label,
          current: tab === view,
        }))}
      />
    </>
  );
  const failed = (failure: AdminFailure) => (
    <>
      {header}
      <PageBody>
        <AdminFailureMessage failure={failure} />
      </PageBody>
    </>
  );
  if ("failure" in configurations) return failed(configurations.failure);
  if ("failure" in versions) return failed(versions.failure);
  if ("failure" in results) return failed(results.failure);
  if ("failure" in breakdown) return failed(breakdown.failure);
  if ("failure" in outcomes) return failed(outcomes.failure);
  // The server lists the configurations in the plans' order, so the first draft is the first plan's.
  const plan = chosen ?? configurations.data.find((c) => c.label === "test")?.plan ?? "free";
  const active = configurations.data.find((c) => c.plan === plan && c.label === "active");
  const draft = configurations.data.find((c) => c.plan === plan && c.label === "test");
  const compared =
    active !== undefined && draft !== undefined && active.promptVersionId !== draft.promptVersionId;
  // The form starts from the version the address names, or else the plan's active one.
  const basis =
    typeof params.write === "string" ? (versionId(params.write) ?? active?.promptVersionId) : null;
  const [before, after, start] = await Promise.all([
    compared ? readPromptVersion(active.promptVersionId) : null,
    compared ? readPromptVersion(draft.promptVersionId) : null,
    basis == null ? null : readPromptVersion(basis),
  ]);
  for (const read of [before, after, start]) {
    if (read !== null && "failure" in read) return failed(read.failure);
  }
  const text = (read: typeof before) => (read === null || "failure" in read ? null : read.data);
  const [from, to, written] = [text(before), text(after), text(start)];
  const today = utcToday();
  const spanDays = new Set(photosByDay([], today, span).map(({ day }) => day));
  const planPhotos: Record<PlanId, number> = { free: 0, pro: 0, max: 0, special: 0 };
  for (const row of breakdown.data) {
    if (row.plan !== null && spanDays.has(row.day)) planPhotos[row.plan] += row.photos;
  }
  return (
    <>
      {header}
      <PageBody>
        <AiView
          configurations={configurations.data}
          versions={versions.data}
          results={results.data}
          photos={photosByDay(breakdown.data, today, chartDays)}
          planPhotos={planPhotos}
          rates={summarizeOutcomes(outcomes.data, today, chartDays).days.map(({ day, counts }) => ({
            day,
            value: Math.round((failureRate(counts) ?? 0) * 1000) / 10,
          }))}
          plan={plan}
          chosen={chosen !== null}
          address={address}
          diff={from !== null && to !== null ? { before: from.text, after: to.text } : null}
          write={
            typeof params.write === "string"
              ? {
                  text: written?.text ?? "",
                  basis: written === null ? "빈 프롬프트" : `버전 ${String(written.id)}`,
                }
              : null
          }
          timeZone={timeZone}
        />
      </PageBody>
    </>
  );
}

/**
 * 말랑이: each plan's assistant configuration and daily token budget, the panel of the plan the
 * address names, or else of the first plan with a draft, or else Free's, and the assistant's prompt
 * versions; with `write` in the address, the new version's form, from the version it names or else
 * the plan's active one.
 */
export async function AssistantContent({ searchParams }: { searchParams: SearchParams }) {
  const params = await searchParams;
  const [configurations, prompts, budgets, skills, timeZone] = await Promise.all([
    readAssistantConfigurations(),
    readAssistantPrompts(),
    readAssistantBudgets(),
    readCardFormSkills(),
    adminTimeZone(),
  ]);
  const failed = (failure: AdminFailure) => <AdminFailureMessage failure={failure} />;
  if ("failure" in configurations) return failed(configurations.failure);
  if ("failure" in prompts) return failed(prompts.failure);
  if ("failure" in budgets) return failed(budgets.failure);
  if ("failure" in skills) return failed(skills.failure);
  const form = parseCardForm(params.skill);
  const skillFrom = versionId(params.from);
  // The server lists the configurations in the plans' order, so the first draft is the first plan's.
  const plan =
    parsePlanId(params.plan) ?? configurations.data.find((c) => c.label === "test")?.plan ?? "free";
  const active = configurations.data.find((c) => c.plan === plan && c.label === "active");
  const from =
    typeof params.write === "string" ? (versionId(params.write) ?? active?.promptVersionId) : null;
  return (
    <AssistantView
      configurations={configurations.data}
      prompts={prompts.data}
      budgets={budgets.data}
      plan={plan}
      write={
        typeof params.write === "string"
          ? { from: prompts.data.find((prompt) => prompt.id === from) ?? null }
          : null
      }
      skills={skills.data}
      skill={
        form === null
          ? null
          : {
              form,
              from: skills.data.find((s) => s.id === skillFrom && s.form === form) ?? null,
            }
      }
      timeZone={timeZone}
    />
  );
}

/** The users on each plan now, each read as the total of the users' list filtered by it. */
async function readPlanMembers(): Promise<Record<PlanId, number | null>> {
  const plans = ["free", "pro", "max", "special"] as const;
  const counts = await Promise.all(
    plans.map((plan) => listUsers({ query: "", plan, status: null }, 0, 1)),
  );
  const members: Record<PlanId, number | null> = {
    free: null,
    pro: null,
    max: null,
    special: null,
  };
  plans.forEach((plan, index) => {
    const read = counts[index];
    members[plan] = read === undefined || "failure" in read ? null : read.data.total;
  });
  return members;
}

export async function PlansContent({ searchParams }: { searchParams: SearchParams }) {
  const params = await searchParams;
  // The store secrets are on 키와 비밀값 now, where an older address leads.
  const secret = parseStoreSecretName(params.secret);
  if (secret !== null) redirect(`/keys?secret=${secret}`);
  const [read, configurations, members, timeZone] = await Promise.all([
    readPlanVersions(),
    readAiConfigurations(),
    readPlanMembers(),
    adminTimeZone(),
  ]);
  if ("failure" in read) return <AdminFailureMessage failure={read.failure} />;
  if ("failure" in configurations) {
    return <AdminFailureMessage failure={configurations.failure} />;
  }
  return (
    <PlansView
      versions={read.data}
      configurations={configurations.data}
      members={members}
      timeZone={timeZone}
    />
  );
}

/** 키와 비밀값: the providers' keys and the store's secrets, the form of the one named open. */
export async function KeysContent({ searchParams }: { searchParams: SearchParams }) {
  const params = await searchParams;
  const [keys, configurations, secrets, timeZone] = await Promise.all([
    readProviderKeys(),
    readAiConfigurations(),
    readStoreSecrets(),
    adminTimeZone(),
  ]);
  if ("failure" in keys) return <AdminFailureMessage failure={keys.failure} />;
  if ("failure" in configurations) {
    return <AdminFailureMessage failure={configurations.failure} />;
  }
  if ("failure" in secrets) return <AdminFailureMessage failure={secrets.failure} />;
  return (
    <div className="grid grid-cols-1 items-start gap-4.5 xl:grid-cols-2">
      <ProviderKeys
        keys={keys.data}
        configurations={configurations.data}
        editing={parseProvider(params.key)}
        timeZone={timeZone}
      />
      <StoreSecretsView
        secrets={secrets.data}
        editing={parseStoreSecretName(params.secret)}
        timeZone={timeZone}
      />
    </div>
  );
}

/** 관리자: the form to grant the role and the admins. */
export async function AdminsContent() {
  const [admins, timeZone] = await Promise.all([readAdmins(), adminTimeZone()]);
  return (
    <div className="flex max-w-160 flex-col gap-4.5">
      <GrantAdminForm />
      {"failure" in admins ? (
        <AdminFailureMessage failure={admins.failure} />
      ) : (
        <AdminList admins={admins.data} timeZone={timeZone} />
      )}
    </div>
  );
}

/** 작업 기록: the latest 100 admin writes. */
export async function LogContent() {
  const [audit, timeZone] = await Promise.all([readAuditLog(), adminTimeZone()]);
  if ("failure" in audit) return <AdminFailureMessage failure={audit.failure} />;
  return <AuditLog entries={audit.data} timeZone={timeZone} />;
}
