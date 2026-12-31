import { notFound, redirect } from "next/navigation";
import { type ReactNode, Suspense } from "react";

import { parseDeckId } from "@/features/decks";
import { readRequestTime } from "@/features/study";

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
  CardReportList,
  DeckView,
  GrantAdminForm,
  NoteList,
  NoteSearch,
  userListAddress,
  UserSearch,
  ScreeningQueue,
  ScreeningTermsView,
  TriageActionsView,
  TriageSettingsView,
  listUsers,
  readUserPage,
  parseCardForm,
  parsePlanId,
  parseProvider,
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
  readCardReports,
  readConfigurationResults,
  readDeck,
  readExtractionBreakdown,
  readExtractionOutcomes,
  readAiConfigurations,
  readNotes,
  readOpenReports,
  readPlanVersions,
  readRereadSettings,
  RereadSettings,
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
  summarizeOutcomes,
  summarizeSpan,
  summarizeActivity,
  totalAssistant,
  ServiceStatus,
  ServiceStatusSkeleton,
  FailureList,
  failuresHref,
  AssistantCost,
  readAssistantCost,
  readDailyActivity,
  readFailures,
  readJobStatus,
  readProviderStatus,
  readTriageCost,
  breakdownDays,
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
} from "@/features/admin";

import { firstViews, type NoteSection, noteViews, type Tab } from "./note-views";
import { searchNotes, searchUsers } from "./search-actions";

/** The fewest days the daily charts draw. */
const chartDays = 14;

/** The spans 개요 compares, in days, the first the default. */
const overviewSpans = [7, 30, 90] as const;

type SearchParams = Promise<Record<string, string | string[] | undefined>>;

/** A prompt version's id in an address: digits only, as the server numbers them. */
function versionId(value: string | string[] | undefined): number | null {
  return typeof value === "string" && /^[1-9]\d{0,15}$/.test(value) ? Number(value) : null;
}

/** A time in an address, as the server writes one, or null. */
function instant(value: string | string[] | undefined): string | null {
  return typeof value === "string" &&
    /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,6})?(Z|[+-]\d{2}:\d{2})$/.test(value)
    ? value
    : null;
}

/** [time]'s UTC day, the day the extraction reads count by. */
function utcDay(time: number): string {
  return new Date(time).toISOString().slice(0, 10);
}

/**
 * 개요: the figures of the span the address names, what waits, how the service stands, the newest
 * log entries and the models' cost.
 */
export async function OverviewContent({ searchParams }: { searchParams: SearchParams }) {
  const [params, timeZone, asOf] = await Promise.all([
    searchParams,
    adminTimeZone(),
    readRequestTime(),
  ]);
  const span = overviewSpans.find((known) => String(known) === params.days) ?? overviewSpans[0];
  const today = utcDay(asOf);
  // This UTC month's days so far, which the month's estimate covers.
  const monthDays = Number(today.slice(8, 10));
  const charted = Math.max(span, chartDays);
  // Not awaited: the provider may answer late, and its card alone waits for it.
  const status = Promise.all([readJobStatus(), readProviderStatus()]).then(([jobs, provider]) => ({
    jobs: "failure" in jobs ? null : jobs.data,
    provider,
  }));
  const [
    reports,
    notes,
    appeals,
    failures,
    activity,
    breakdown,
    spanCost,
    monthCost,
    spanTriage,
    monthTriage,
    configurations,
    assistant,
    held,
    audit,
  ] = await Promise.all([
    readOpenReports(),
    readNotes("reported", ""),
    readTriageAppeals(),
    readExtractionOutcomes(span),
    readDailyActivity(span),
    readExtractionBreakdown(Math.max(Math.min(2 * span, breakdownDays), monthDays, chartDays)),
    readAssistantCost(span),
    readAssistantCost(null),
    readTriageCost(span),
    readTriageCost(null),
    readAiConfigurations(),
    readAssistantConfigurations(),
    readScreeningReview(),
    readAuditLog(),
  ]);
  const page = (note: string | undefined, children: ReactNode) => (
    <>
      <PageHeader title="개요">
        {note !== undefined && <p className="text-caption text-muted">{note}</p>}
        <Segmented
          label="기간"
          choices={overviewSpans.map((days) => ({
            href: days === overviewSpans[0] ? "/" : `/?days=${String(days)}`,
            label: `${String(days)}일`,
            current: days === span,
          }))}
        />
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
  if ("failure" in activity) return failed(activity.failure);
  if ("failure" in breakdown) return failed(breakdown.failure);
  if ("failure" in spanCost) return failed(spanCost.failure);
  if ("failure" in monthCost) return failed(monthCost.failure);
  if ("failure" in spanTriage) return failed(spanTriage.failure);
  if ("failure" in monthTriage) return failed(monthTriage.failure);
  if ("failure" in configurations) return failed(configurations.failure);
  if ("failure" in assistant) return failed(assistant.failure);
  if ("failure" in audit) return failed(audit.failure);
  // A photo counted before calls were recorded is costed at the model serving Free now.
  const free =
    configurations.data.find((c) => c.plan === "free" && c.label === "active")?.model ?? null;
  const usage = summarizeSpan(breakdown.data, today, span, free);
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
      span={span}
      activity={summarizeActivity(activity.data, span)}
      studied={activity.data.slice(-charted).map(({ day, studied }) => ({ day, value: studied }))}
      usage={usage}
      photos={photosByDay(breakdown.data, today, charted)}
      cost={{
        photos: usage.current,
        assistant: totalAssistant(spanCost.data),
        triageUsd: spanTriage.data,
      }}
      month={{
        photos: summarizeSpan(breakdown.data, today, monthDays, free).current,
        assistant: totalAssistant(monthCost.data),
        triageUsd: monthTriage.data,
      }}
      status={
        <Suspense fallback={<ServiceStatusSkeleton />}>
          <ServiceStatus reading={status} timeZone={timeZone} />
        </Suspense>
      }
      failures={summarizeOutcomes(failures.data, today, span).total}
      entries={audit.data}
      timeZone={timeZone}
    />,
  );
}

/** The address of [view], on its page. */
function notesHref(view: Tab): string {
  const section = noteViews.find((known) => known.view === view)?.section ?? "decks";
  const params = new URLSearchParams();
  if (view !== firstViews[section]) params.set("view", view);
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
  const named = noteViews.find(({ view }) => view === params.view);
  // An address from before 신고 had a page of its own names a view of the other page.
  if (named !== undefined && named.section !== section) redirect(notesHref(named.view));
  const shown = named ?? noteViews.find(({ view }) => view === firstViews[section]);
  if (shown === undefined) return null;
  const listed =
    shown.view === "reported" || shown.view === "public" || shown.view === "hidden"
      ? shown.view
      : null;
  const triaged = shown.view === "triage";
  const triageSettings = shown.view === "triage-settings";
  const [read, reports, cards, review, queue, terms, verdicts, acted, configured, timeZone] =
    await Promise.all([
      listed === null ? null : readNotes(listed, ""),
      readOpenReports(),
      shown.view === "cards" ? readCardReports() : null,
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
  const readAt = await readRequestTime();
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
            href: notesHref(view),
            label,
            count: waiting(view),
            current: view === shown.view,
          }))}
      />
      <PageBody>
        {cards !== null &&
          ("failure" in cards ? (
            <AdminFailureMessage failure={cards.failure} />
          ) : (
            <CardReportList reports={cards.data} empty={shown.empty} timeZone={timeZone} />
          ))}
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
            <NoteSearch params={{ view: shown.view }} version={readAt} search={searchNotes}>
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
                  empty={shown.empty}
                />
              )}
            </NoteSearch>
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

export async function UsersContent({ searchParams }: { searchParams: SearchParams }) {
  const named = userListAddress(await searchParams);
  const [{ list, address }, selected, timeZone] = await Promise.all([
    readUserPage(named, ""),
    named.user === null ? null : readUser(named.user),
    adminTimeZone(),
  ]);
  const user = selected !== null && !("failure" in selected) ? selected.data : null;
  const close = usersHref({ ...address, user: null });
  const readAt = await readRequestTime();
  return (
    <UserSearch
      address={address}
      total={"failure" in list ? null : list.data.total}
      version={readAt}
      search={searchUsers}
      notice={
        selected !== null &&
        "failure" in selected && <AdminFailureMessage failure={selected.failure} />
      }
      panel={
        user !== null && (
          <SidePanel label={user.email} close={close}>
            <UserView user={user} timeZone={timeZone} panel={{ close }} />
          </SidePanel>
        )
      }
    >
      {"failure" in list ? (
        <AdminFailureMessage failure={list.failure} />
      ) : (
        <UserTable page={list.data} address={address} timeZone={timeZone} />
      )}
    </UserSearch>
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
    params.view === "failures"
      ? "failures"
      : params.view === "prompts" || typeof params.write === "string"
        ? "prompts"
        : "results";
  const tabs = (
    <Tabs
      label="사진 읽기 보기"
      choices={(
        [
          ["results", "구성과 결과"],
          ["prompts", "프롬프트"],
          ["failures", "실패 기록"],
        ] as const
      ).map(([tab, label]) => ({
        href: tab === "failures" ? failuresHref() : aiHref({ view: tab, span }),
        label,
        current: tab === view,
      }))}
    />
  );
  if (view === "failures") {
    const [failures, timeZone] = await Promise.all([
      readFailures(instant(params.before)),
      adminTimeZone(),
    ]);
    return (
      <>
        <PageHeader title="사진 읽기" />
        {tabs}
        <PageBody>
          {"failure" in failures ? (
            <AdminFailureMessage failure={failures.failure} />
          ) : (
            <FailureList failures={failures.data} timeZone={timeZone} />
          )}
        </PageBody>
      </>
    );
  }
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
      {tabs}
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
  const today = utcDay(await readRequestTime());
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
  const [configurations, prompts, budgets, skills, costs, timeZone] = await Promise.all([
    readAssistantConfigurations(),
    readAssistantPrompts(),
    readAssistantBudgets(),
    readCardFormSkills(),
    readAssistantCost(null),
    adminTimeZone(),
  ]);
  const failed = (failure: AdminFailure) => <AdminFailureMessage failure={failure} />;
  if ("failure" in configurations) return failed(configurations.failure);
  if ("failure" in prompts) return failed(prompts.failure);
  if ("failure" in budgets) return failed(budgets.failure);
  if ("failure" in skills) return failed(skills.failure);
  if ("failure" in costs) return failed(costs.failure);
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
      cost={<AssistantCost costs={costs.data} timeZone={timeZone} />}
      timeZone={timeZone}
    />
  );
}

/** The users on each plan now, each read as the total of the users' list filtered by it. */
async function readPlanMembers(): Promise<Record<PlanId, number | null>> {
  const plans = ["free", "pro", "max", "special"] as const;
  const counts = await Promise.all(
    plans.map((plan) =>
      listUsers({ query: "", plan, status: null, sort: "joined", tests: false }, 0, 1),
    ),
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
  const [read, configurations, members, timeZone, rereads] = await Promise.all([
    readPlanVersions(),
    readAiConfigurations(),
    readPlanMembers(),
    adminTimeZone(),
    readRereadSettings(),
  ]);
  if ("failure" in read) return <AdminFailureMessage failure={read.failure} />;
  if ("failure" in configurations) {
    return <AdminFailureMessage failure={configurations.failure} />;
  }
  return (
    <div className="flex flex-col gap-section-gap">
      <PlansView
        versions={read.data}
        configurations={configurations.data}
        members={members}
        timeZone={timeZone}
      />
      {"failure" in rereads ? (
        <AdminFailureMessage failure={rereads.failure} />
      ) : (
        rereads.data !== null && <RereadSettings settings={rereads.data} timeZone={timeZone} />
      )}
    </div>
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
