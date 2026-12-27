"use client";

import { useState, useTransition } from "react";

import { buttonClass } from "@/design/button";
import { Confirm } from "@/design/confirm";

import { deleteCard } from "../actions";

/**
 * "카드 삭제" at the end of the card editor, as the phone's: it asks first, and [close]s the editor
 * once the card [id] is deleted. A deletion that fails says so over the question.
 */
export function DeleteCard({
  id,
  disabled = false,
  close,
}: {
  id: string;
  disabled?: boolean;
  close: () => void;
}) {
  const [asking, setAsking] = useState(false);
  const [problem, setProblem] = useState("");
  const [pending, start] = useTransition();
  return (
    <>
      <button
        type="button"
        disabled={disabled}
        onClick={() => {
          setProblem("");
          setAsking(true);
        }}
        className={`${buttonClass("destructive")} mt-6`}
      >
        카드 삭제
      </button>
      {asking && (
        <Confirm
          title="이 카드를 삭제할까요?"
          consequence="이 카드의 학습 기록도 함께 삭제돼요."
          confirmLabel="삭제"
          destructive
          pending={pending}
          onConfirm={() => {
            start(async () => {
              try {
                const result = await deleteCard(id);
                if (result.deleted) close();
                else setProblem(result.message);
              } catch {
                setProblem("카드를 삭제하지 못했어요. 다시 시도해 주세요.");
              }
            });
          }}
          close={() => {
            setAsking(false);
          }}
        >
          {problem && (
            <p role="alert" className="mt-3 text-caption text-dont-know-text">
              {problem}
            </p>
          )}
        </Confirm>
      )}
    </>
  );
}
