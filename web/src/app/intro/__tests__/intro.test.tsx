import { screen, within } from "@testing-library/react";
import { describe, expect, it } from "vitest";

import { render } from "@/testing/render";

import IntroPage, { metadata } from "../page";

describe("the intro page", () => {
  it("says what the service does under one heading, and each feature under its own", async () => {
    await render(IntroPage, {});

    expect(screen.getAllByRole("heading", { level: 1 }).map((h) => h.textContent)).toEqual([
      "잊을 때쯤다시 보여 드립니다",
    ]);
    expect(screen.getAllByRole("heading", { level: 2 }).map((h) => h.textContent)).toEqual([
      "단어장을 찍으면 카드가 됩니다",
      "복습할 날은 알아몰라가 정합니다",
      "무료로 시작할 수 있습니다",
      "오늘 외울 것부터 시작해 보세요",
    ]);
  });

  it("leads to sign-in by its two start links and 로그인", async () => {
    await render(IntroPage, {});

    const starts = screen.getAllByRole("link", { name: "무료로 시작하기" });
    expect(starts).toHaveLength(2);
    for (const link of [...starts, screen.getByRole("link", { name: "로그인" })]) {
      expect(link).toHaveAttribute("href", "/login");
    }
  });

  it("states what is free", async () => {
    await render(IntroPage, {});

    const price = (what: string) => screen.getByText(what).nextElementSibling?.textContent;
    expect(price("카드 만들기와 복습")).toBe("무료");
    expect(price("사진으로 카드 만들기")).toBe("한 달 1장까지 무료");
  });

  it("names every picture for a screen reader, and ends with the legal links and the seller's details", async () => {
    await render(IntroPage, {});

    expect(
      screen
        .getAllByRole("img")
        .map((image) => image.getAttribute("aria-label"))
        .filter(Boolean),
    ).toEqual([
      "외운 말들을 떠올리는 말랑이",
      "단어장을 사진기로 찍는 말랑이와, 사진에서 나온 단어 카드 세 장",
      "달력 앞에 선 말랑이. 복습하는 날의 간격이 점점 넓어집니다",
    ]);
    const legal = screen.getByRole("navigation", { name: "약관" });
    expect(
      within(legal)
        .getAllByRole("link")
        .map((link) => link.getAttribute("href")),
    ).toEqual(["/terms", "/privacy"]);
    expect(screen.getByRole("contentinfo", { name: "사업자 정보" })).toBeInTheDocument();
  });

  it("gives a shared link its title, description and picture", () => {
    expect(metadata.openGraph).toMatchObject({
      url: "/",
      title: metadata.title,
      description: metadata.description,
      images: [{ url: "/share.png", width: 1200, height: 630 }],
    });
  });
});
