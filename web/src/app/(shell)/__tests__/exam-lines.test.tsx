import { render, screen } from "@testing-library/react";
import { describe, expect, it } from "vitest";

import { ExamLines } from "../_components/exam-lines";

describe("홈's exam line", () => {
  it("stands under the day's line while an exam is on, and adds nothing while none is", () => {
    const { container, rerender } = render(<ExamLines days={null}>약 9분</ExamLines>);
    expect(container).toHaveTextContent(/^약 9분$/);
    rerender(<ExamLines days={30}>약 9분</ExamLines>);
    expect(screen.getByText("시험까지 30일")).toBeInTheDocument();
    rerender(<ExamLines days={0}>약 9분</ExamLines>);
    expect(screen.getByText("오늘이 시험 날이에요")).toBeInTheDocument();
  });
});
