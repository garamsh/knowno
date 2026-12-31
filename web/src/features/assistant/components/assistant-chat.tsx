"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import {
  Fragment,
  type MouseEvent,
  type ReactNode,
  lazy,
  Suspense,
  useLayoutEffect,
  useRef,
  useState,
} from "react";

import { AppIcon } from "@/design/app-icon";
import type { MascotExpression } from "@/design/brand";
import { buttonClass } from "@/design/button";
import { Confirm } from "@/design/confirm";
import { RowMenu } from "@/design/row-menu";
import { leaveThen } from "@/design/use-back-entry";
import { type AssistantClient, httpAssistantClient } from "../assistant-client";
import {
  type AssistantTurn,
  checkedCount,
  lastMessage,
  maxMessageLength,
  scrollKey,
  type ShownProposal,
  showsLast,
  type Turn,
} from "../conversation";
import { type Allowance, leftShare, type JobProgress, type SendRefusal } from "../protocol";
import { maxPhotos, type OpenProposal, type Status, useAssistantChat } from "../use-assistant-chat";
import { Beside, EmptyChat, Typing } from "./malangi-profile";
import { formatNames, ProposalView } from "./proposal-view";

/** The Markdown renderer is a chunk of its own: a reply shows as plain text until it has loaded (ADR 0227). */
const ReplyMarkdown = lazy(() => import("./reply-markdown"));
/** The status line is read by the same chunk's parser, its words without marks (#830). */
const ReplyLine = lazy(() =>
  import("./reply-markdown").then((chunk) => ({ default: chunk.ReplyLine })),
);

/** What each refusal says, and whether "다시 시도" sends the message again. */
const refusalNotices: Record<SendRefusal["kind"], { text: string; retry: boolean }> = {
  rate_limited: {
    text: "오늘 말랑이와 이야기할 수 있는 만큼 다 썼어요. 내일 다시 이야기해요.",
    retry: false,
  },
  busy: { text: "앞의 메시지를 아직 마무리하고 있어요. 잠시 후 다시 시도해 주세요.", retry: true },
  signIn: { text: "로그인이 끝났어요. 다시 로그인해 주세요.", retry: false },
  suspended: { text: "이 계정은 지금 말랑이와 이야기할 수 없어요.", retry: false },
  tooLong: { text: "대화가 너무 길어요. 대화를 지우고 다시 시작해 주세요.", retry: false },
  unavailable: { text: "말랑이가 지금 답할 수 없어요. 잠시 후 다시 시도해 주세요.", retry: true },
  unreachable: { text: "연결하지 못했어요. 연결을 확인하고 다시 시도해 주세요.", retry: true },
};

/** What a reply's ending adds under it. */
const endingNotices = {
  model_error: "말랑이가 답하지 못했어요. 다시 시도해 주세요.",
  cut: "답이 길어 중간에 멈췄어요. 이어서 해 달라고 해 보세요.",
  stopped: "멈췄어요.",
  limit: "할 일이 많아 여기서 멈췄어요. 다시 시도해 주세요.",
} as const;

/** The photo job [turn] draws: none still reading in the [past] chat, which asks after none. */
function jobDrawn(turn: AssistantTurn, past: boolean): JobProgress | null {
  return past && turn.job?.state === "running" ? null : turn.job;
}

/**
 * Whether a reply has anything to draw: a turn without it takes no part in a run (ADR 0250). The
 * [past] chat tells no ending.
 */
function drawsAnything(turn: AssistantTurn, past: boolean): boolean {
  return (
    turn.text !== "" ||
    jobDrawn(turn, past) !== null ||
    turn.citations.length > 0 ||
    turn.proposals.length > 0 ||
    turn.choice !== null ||
    (!past && turn.ending !== null && turn.ending !== "ok")
  );
}

/** The profiles the chat can draw apart from a reply's own, named so the last one takes the face. */
const emptyProfile = "empty";
const typingProfile = "typing";
const refusalProfile = "refusal";

/** The mascot's face for what the chat shows (#711): sleepy once the day is used, sad on a failure. */
function faceOf(status: Status, last: Turn | undefined): MascotExpression {
  if (status.kind === "refused") return status.refusal.kind === "rate_limited" ? "sleepy" : "sad";
  if (last?.role === "assistant" && last.ending === "model_error") return "sad";
  if (last?.role === "assistant" && last.proposals.some((one) => one.added)) return "happy";
  return "thinking";
}

/**
 * 말랑이's chat (#711, #722): one conversation kept in this browser, its turns, 말랑이's reply
 * streaming in, its sources, a question's choices, its proposals with their checks, and at the
 * foot the open proposal's "n장 추가" over the message field. Below 1024 px it covers the screen
 * as the phone's chat does; from 1024 px it sits beside the side menu (ADR 0200). [owner] is the
 * account signed in; [allowance] is the day's tokens as the page read them; [client] stands in for
 * the assistant in tests.
 *
 * [past], it is "지난 대화" (ADR 0313): the turns as they were, each proposal not added with its
 * "n장 추가" under it, and "대화 지우기", which leads back to 설정; nothing in it sends a message.
 */
export function AssistantChat({
  owner,
  allowance: readAllowance,
  client = httpAssistantClient,
  past = false,
}: {
  owner: string;
  allowance: Allowance | null;
  client?: AssistantClient;
  past?: boolean;
}) {
  const router = useRouter();
  const chat = useAssistantChat(client, owner, readAllowance, past);
  const {
    hydrated,
    turns,
    draft,
    status,
    allowance,
    busy,
    typing,
    open,
    committing,
    commitFailure,
    cancelFailure,
    staged,
    pickFailed,
  } = chat;
  const [clearing, setClearing] = useState(false);
  // The proposal last asked to be added in the past chat, whose failure is told by it.
  const [adding, setAdding] = useState<string | null>(null);
  const list = useRef<HTMLDivElement>(null);
  const following = useRef(true);

  // A reply starting takes the list to its end, where it follows the reply as it grows.
  // A resend after a busy wait is the same reply.
  const kind = status.kind;
  const before = useRef(kind);
  useLayoutEffect(() => {
    if (kind === "streaming" && before.current !== "waiting") following.current = true;
    before.current = kind;
  }, [kind]);

  // Back from a note lands where the list was (#711): on a fresh page, and when the router shows
  // the page it kept hidden again, which runs its effects anew.
  const restored = useRef(false);
  useLayoutEffect(() => {
    const element = list.current;
    if (!hydrated || !element) return;
    restored.current = true;
    let kept: string | null = null;
    try {
      kept = window.sessionStorage.getItem(scrollKey);
    } catch {
      // Storage refused: the list starts at its end.
    }
    // A kept place is the reader's: the list follows new replies only from its end.
    following.current = kept === null;
    element.scrollTop = kept === null ? element.scrollHeight : Number(kept);
  }, [hydrated]);

  // A reply arriving keeps the list at its end while the reader is there.
  useLayoutEffect(() => {
    const element = list.current;
    if (element && following.current && restored.current) element.scrollTop = element.scrollHeight;
  }, [turns]);

  if (!hydrated) return <ChatFrame past={past} allowance={allowance} />;

  const last = lastMessage(turns);
  const canSend = (draft.trim() !== "" || staged.length > 0) && !busy;
  const attachOff = busy || staged.length >= maxPhotos;

  // A run of 말랑이's turns shows its profile and name once, on its first item; a message the chat
  // sent itself does not end a run (ADR 0250).
  const starts = new Set<string>();
  let inRun = false;
  for (const turn of turns) {
    if (turn.role === "user" && !turn.auto) inRun = false;
    else if (turn.role === "context") inRun = false;
    else if (turn.role === "assistant" && drawsAnything(turn, past)) {
      if (!inRun) starts.add(turn.id);
      inRun = true;
    }
  }
  const refused = status.kind === "refused";
  // Only the last run's profile takes the face of the state; an earlier one shows thinking.
  const lastProfile =
    last === undefined
      ? emptyProfile
      : refused && !inRun
        ? refusalProfile
        : typing && !inRun
          ? typingProfile
          : (turns.findLast((turn) => starts.has(turn.id))?.id ?? null);
  const face = faceOf(status, last);
  const faceFor = (profile: string): MascotExpression =>
    profile === lastProfile ? face : "thinking";

  // What a proposal of the past chat not yet added offers under it; null once a later turn shows it again.
  const toAdd = (turn: AssistantTurn, shown: ShownProposal): OpenProposal | null =>
    past && !shown.added && showsLast(turns, turn, shown.proposal.id)
      ? { turnId: turn.id, shown, count: checkedCount(shown) }
      : null;

  return (
    <ChatFrame
      past={past}
      allowance={allowance}
      onBack={(event) => {
        // Back where the page before is this site's; the link to 홈 otherwise, or in a new tab.
        if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
        if (!("navigation" in window) || !window.navigation.canGoBack) return;
        event.preventDefault();
        router.back();
      }}
      onClear={
        last && !busy
          ? () => {
              setClearing(true);
            }
          : undefined
      }
    >
      <div
        ref={list}
        onScroll={(event) => {
          const element = event.currentTarget;
          // A list hidden while its page is kept reports no place of the reader's.
          if (element.clientHeight === 0) return;
          following.current = element.scrollHeight - element.scrollTop - element.clientHeight < 48;
          try {
            window.sessionStorage.setItem(scrollKey, String(element.scrollTop));
          } catch {
            // Storage refused: back from a note starts at the list's end.
          }
        }}
        className="min-h-0 flex-1 overflow-y-auto overscroll-contain"
      >
        <ol
          aria-label="대화"
          className="mx-auto flex w-full max-w-study flex-col gap-4 px-gutter py-4"
        >
          {last === undefined &&
            (past ? (
              <li className="py-10 text-center text-body break-keep text-muted">
                지난 대화가 없어요.
              </li>
            ) : (
              <EmptyChat face={faceFor(emptyProfile)} />
            ))}
          {turns.map((turn) =>
            turn.role === "context" ? (
              <li key={turn.id} className="text-secondary text-center break-keep text-muted">
                {turn.name} 노트에서
              </li>
            ) : turn.role === "user" ? (
              // The turn the chat sends itself when a photo job is done is not drawn.
              turn.auto ? null : (
                <li key={turn.id} className="flex justify-end">
                  <p className="flex max-w-[85%] flex-col gap-1 rounded-row bg-brand-tint px-4 py-3 text-body break-keep whitespace-pre-wrap">
                    <span className="sr-only">나: </span>
                    {turn.photos.length > 0 && (
                      <span className="text-secondary text-muted">사진 {turn.photos.length}장</span>
                    )}
                    {turn.text}
                  </p>
                </li>
              )
            ) : !drawsAnything(turn, past) ? null : (
              <Beside key={turn.id} face={starts.has(turn.id) ? faceFor(turn.id) : null}>
                <div className="flex flex-col gap-3">
                  <span className="sr-only">말랑이: </span>
                  {turn.text && (
                    <div className="max-w-[92%] min-w-0 self-start rounded-row border border-hairline bg-surface px-4 py-3">
                      <Suspense
                        fallback={
                          <p className="text-body break-keep whitespace-pre-wrap">{turn.text}</p>
                        }
                      >
                        <ReplyMarkdown text={turn.text} />
                      </Suspense>
                    </div>
                  )}
                  {turn.citations.length > 0 && (
                    <ul aria-label="출처" className="flex flex-col gap-1">
                      {turn.citations.map((citation) => (
                        <li key={citation.url}>
                          <a
                            href={citation.url}
                            target="_blank"
                            rel="noreferrer"
                            className="text-secondary break-all text-muted underline"
                          >
                            {citation.title || citation.url}
                          </a>
                        </li>
                      ))}
                    </ul>
                  )}
                  {jobDrawn(turn, past) && turn.job && (
                    <JobLine
                      job={turn.job}
                      failure={cancelFailure}
                      onCancel={() => void chat.cancelJob()}
                    />
                  )}
                  {turn.proposals.map((one) => {
                    const left = toAdd(turn, one);
                    const asked = adding === one.proposal.id;
                    return (
                      <Fragment key={one.proposal.id}>
                        <ProposalView
                          shown={one}
                          disabled={busy || turn.ending === null}
                          onCheck={
                            past && !left
                              ? undefined
                              : (groupId, ids) => {
                                  chat.check(turn.id, one.proposal.id, groupId, ids);
                                }
                          }
                          onRemake={
                            past
                              ? undefined
                              : (group, format) => {
                                  chat.send(
                                    `${group.title} 부분은 ${formatNames[format]} 형식으로 다시 만들어 줘`,
                                  );
                                }
                          }
                        />
                        {left && (
                          <AddCards
                            open={left}
                            committing={committing}
                            failure={asked ? commitFailure : null}
                            onAdd={() => {
                              setAdding(one.proposal.id);
                              void chat.commit(left);
                            }}
                          />
                        )}
                      </Fragment>
                    );
                  })}
                  {turn.choice && (
                    <div className="flex flex-col gap-2">
                      <p className="text-body-strong break-keep">{turn.choice.prompt}</p>
                      {turn === last && !busy && !past && (
                        <div
                          role="group"
                          aria-label={turn.choice.prompt}
                          className="flex flex-wrap gap-2"
                        >
                          {turn.choice.options.map((option) => (
                            <button
                              key={option}
                              type="button"
                              onClick={() => {
                                chat.send(option);
                              }}
                              className={buttonClass("secondary", "header")}
                            >
                              {option}
                            </button>
                          ))}
                        </div>
                      )}
                    </div>
                  )}
                  {!past && turn.ending && turn.ending !== "ok" && (
                    <div className="flex flex-col items-start gap-2">
                      <p className="text-secondary break-keep text-muted">
                        {endingNotices[turn.ending]}
                      </p>
                      {(turn.ending === "model_error" || turn.ending === "limit") &&
                        turn === last &&
                        !busy && (
                          <button
                            type="button"
                            onClick={chat.retry}
                            className={buttonClass("text", "header")}
                          >
                            다시 시도
                          </button>
                        )}
                    </div>
                  )}
                </div>
              </Beside>
            ),
          )}
          {typing && (
            <Typing
              face={inRun ? null : faceFor(typingProfile)}
              line={
                last?.role === "assistant" && last.interim !== null ? (
                  <p
                    role="status"
                    aria-live="polite"
                    className="text-secondary min-w-0 truncate text-muted"
                  >
                    <Suspense fallback={null}>
                      <ReplyLine text={last.interim} />
                    </Suspense>
                  </p>
                ) : null
              }
            />
          )}
          {status.kind === "uploading" && (
            <li role="status" className="text-secondary text-muted">
              사진을 올리는 중이에요
            </li>
          )}
          {status.kind === "uploadFailed" && (
            <li>
              <p role="alert" className="text-body break-keep">
                사진을 올리지 못했어요. 다시 시도해 주세요.
              </p>
            </li>
          )}
          {status.kind === "waiting" && (
            <li role="status" className="text-secondary text-muted">
              앞의 메시지를 마무리하고 있어요. 잠시 후 다시 보낼게요.
            </li>
          )}
          {status.kind === "refused" && (
            <Beside face={inRun ? null : faceFor(refusalProfile)}>
              <div className="flex flex-col items-start gap-2">
                <p role="alert" className="text-body break-keep">
                  {refusalNotices[status.refusal.kind].text}
                </p>
                {refusalNotices[status.refusal.kind].retry && (
                  <button
                    type="button"
                    onClick={chat.retryRefused}
                    className={buttonClass("text", "header")}
                  >
                    다시 시도
                  </button>
                )}
                {status.refusal.kind === "signIn" && (
                  <Link href="/login" className={buttonClass("text", "header")}>
                    로그인
                  </Link>
                )}
              </div>
            </Beside>
          )}
        </ol>
      </div>
      {!past && (
        <div className="mx-auto flex w-full max-w-study shrink-0 flex-col gap-2 px-gutter pt-2 pb-[max(1rem,env(safe-area-inset-bottom))]">
          {open && !busy && (
            <AddCards
              open={open}
              committing={committing}
              failure={commitFailure}
              onAdd={() => {
                void chat.commit();
              }}
            />
          )}
          {status.kind === "refused" && status.refusal.kind === "rate_limited" ? null : (
            <form
              onSubmit={(event) => {
                event.preventDefault();
                void chat.submit();
              }}
              className="flex flex-col gap-1 rounded-field bg-surface p-1 pl-4"
            >
              {(staged.length > 0 || pickFailed) && (
                <div className="flex flex-col gap-1 pt-2 pr-3">
                  {pickFailed && (
                    <p role="alert" className="text-secondary break-keep text-dont-know-text">
                      사진을 가져오지 못했어요. 다시 시도해 주세요.
                    </p>
                  )}
                  {staged.length > 0 && (
                    <ul
                      aria-label={`사진 ${String(staged.length)}장`}
                      className="flex flex-wrap gap-2"
                    >
                      {staged.map((photo) => (
                        <li key={photo.id} className="relative">
                          <span
                            aria-hidden
                            style={{ backgroundImage: `url("${photo.url}")` }}
                            className="block size-14 rounded-row bg-cover bg-center"
                          />
                          <button
                            type="button"
                            aria-label="사진 삭제"
                            onClick={() => {
                              chat.unstage(photo);
                            }}
                            className="pressable absolute -top-3 -right-3 flex size-tap-target items-center justify-center"
                          >
                            <span className="flex size-6 items-center justify-center rounded-full bg-ink text-on-ink">
                              <AppIcon name="close" className="size-4" />
                            </span>
                          </button>
                        </li>
                      ))}
                    </ul>
                  )}
                </div>
              )}
              <div className="flex items-end gap-2">
                <label className="pressable flex size-tap-target shrink-0 cursor-pointer items-center justify-center rounded-button text-ink focus-within:outline-2 focus-within:outline-ink">
                  <AppIcon name="photo-add" className="size-5" oneColour={attachOff} />
                  <input
                    type="file"
                    aria-label="사진 첨부"
                    accept="image/jpeg,image/png,image/webp"
                    multiple
                    disabled={attachOff}
                    onChange={(event) => {
                      const chosen = Array.from(event.currentTarget.files ?? []);
                      event.currentTarget.value = "";
                      if (chosen.length > 0) void chat.attach(chosen);
                    }}
                    className="sr-only"
                  />
                </label>
                <label htmlFor="assistant-message" className="sr-only">
                  말랑이에게 보낼 메시지
                </label>
                <textarea
                  id="assistant-message"
                  rows={1}
                  value={draft}
                  maxLength={maxMessageLength}
                  placeholder="말랑이에게 부탁해 보세요"
                  onChange={(event) => {
                    chat.setDraft(event.target.value);
                  }}
                  onKeyDown={(event) => {
                    // Enter sends, Shift+Enter breaks the line; a Korean syllable being composed keeps its Enter.
                    if (
                      event.key === "Enter" &&
                      !event.shiftKey &&
                      !event.nativeEvent.isComposing
                    ) {
                      event.preventDefault();
                      void chat.submit();
                    }
                  }}
                  className="max-h-40 min-h-tap-target flex-1 resize-none bg-transparent py-2.5 text-body outline-none placeholder:text-muted"
                />
                {status.kind === "streaming" ? (
                  <button
                    type="button"
                    aria-label="멈추기"
                    onClick={chat.stop}
                    className="pressable flex size-tap-target shrink-0 items-center justify-center rounded-button bg-ink text-on-ink"
                  >
                    <AppIcon name="stop" className="size-4" />
                  </button>
                ) : (
                  <button
                    type="submit"
                    aria-label="보내기"
                    disabled={!canSend}
                    className="pressable flex size-tap-target shrink-0 items-center justify-center rounded-button bg-primary text-on-primary disabled:opacity-50"
                  >
                    <AppIcon name="send" className="size-5" />
                  </button>
                )}
              </div>
            </form>
          )}
        </div>
      )}
      {clearing && (
        <Confirm
          title="대화를 지울까요?"
          consequence="지운 대화는 되돌릴 수 없어요."
          confirmLabel="지우기"
          destructive
          close={() => {
            setClearing(false);
          }}
          onConfirm={() => {
            const clear = () => {
              setClearing(false);
              chat.clear();
              try {
                window.sessionStorage.removeItem(scrollKey);
              } catch {
                // Nothing kept to remove.
              }
            };
            if (!past) {
              clear();
              return;
            }
            // The dialog's history entry goes first: dropped after, it would undo the way to 설정.
            leaveThen(() => {
              clear();
              router.replace("/account");
            });
          }}
        />
      )}
    </ChatFrame>
  );
}

/** "n장 추가", or "n장 바꾸기", for the cards checked in [open], under why the last try failed. */
function AddCards({
  open,
  committing,
  failure,
  onAdd,
}: {
  open: OpenProposal;
  committing: boolean;
  failure: string | null;
  onAdd: () => void;
}) {
  return (
    <div className="flex flex-col gap-1">
      {failure && (
        <p role="alert" className="text-secondary break-keep text-dont-know-text">
          {failure}
        </p>
      )}
      <button
        type="button"
        disabled={open.count === 0 || committing}
        onClick={onAdd}
        className={buttonClass("primary", "cta")}
      >
        {open.shown.proposal.kind === "changes"
          ? `${String(open.count)}장 바꾸기`
          : `${String(open.count)}장 추가`}
      </button>
    </div>
  );
}

/**
 * The chat's frame: below 1024 px the whole screen, from 1024 px the space beside the side menu,
 * under a bar of the way back, "말랑이" with the day's share left under it, centred, and ⋯ with
 * "대화 지우기" while [onClear] is given; the bar holds no mascot (ADR 0250).
 * [past], the title is "지난 대화" and the way back leads to 설정.
 */
function ChatFrame({
  past,
  allowance,
  onBack,
  onClear,
  children,
}: {
  past: boolean;
  allowance: Allowance | null;
  onBack?: (event: MouseEvent<HTMLAnchorElement>) => void;
  onClear?: () => void;
  children?: ReactNode;
}) {
  const share = allowance ? leftShare(allowance) : null;
  return (
    <div className="fixed inset-x-0 top-(--photo-import-bar,0px) bottom-0 z-20 flex flex-col bg-ground pt-[env(safe-area-inset-top)] lg:left-60">
      <header className="mx-auto flex w-full max-w-study shrink-0 items-center gap-2 px-2 py-2 lg:px-gutter">
        <Link
          href={past ? "/account/study" : "/"}
          aria-label="뒤로"
          onClick={onBack}
          className="pressable flex size-tap-target shrink-0 items-center justify-center rounded-button"
        >
          <AppIcon name="back" className="size-6" />
        </Link>
        <div className="flex min-w-0 flex-1 flex-col items-center text-center">
          <h1 className="text-body-strong">{past ? "지난 대화" : "말랑이"}</h1>
          {share !== null && <p className="text-secondary text-muted">오늘 {share}% 남았어요</p>}
        </div>
        <RowMenu
          label="대화 메뉴"
          disabled={!onClear}
          items={[{ label: "대화 지우기", danger: true, pick: () => onClear?.() }]}
        />
      </header>
      {children}
    </div>
  );
}

/**
 * A photo job's line under 말랑이's reply: "n/m장 읽는 중" over a bar with "읽기 취소" while it
 * reads, then that it was read whole or cancelled.
 */
function JobLine({
  job,
  failure,
  onCancel,
}: {
  job: JobProgress;
  failure: string | null;
  onCancel: () => void;
}) {
  if (job.state === "done")
    return (
      <p className="text-secondary break-keep text-muted">사진 {job.photos}장을 다 읽었어요</p>
    );
  if (job.state === "cancelled")
    return <p className="text-secondary break-keep text-muted">사진 읽기를 취소했어요</p>;
  return (
    <div className="flex flex-col items-start gap-2">
      <p role="status" className="text-secondary break-keep text-muted">
        {job.finished}/{job.photos}장 읽는 중
      </p>
      <progress
        max={Math.max(job.photos, 1)}
        value={job.finished}
        aria-label="사진 읽기"
        className="h-1.5 w-full max-w-60 accent-primary"
      />
      <button type="button" onClick={onCancel} className={buttonClass("text", "header")}>
        읽기 취소
      </button>
      {failure && (
        <p role="alert" className="text-secondary break-keep text-dont-know-text">
          {failure}
        </p>
      )}
    </div>
  );
}
