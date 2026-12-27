import { describe, expect, it } from "vitest";
import { describeProgress, describeUnread, nameOf } from "../photo-name";

describe("what photos are called", () => {
  const photos = [{}, {}];
  const pages = [{ page: 2 }, { page: 5 }];
  it("is by their place, and a PDF's page by its number", () => {
    expect(photos.map(nameOf)).toEqual(["사진 1", "사진 2"]);
    expect(pages.map(nameOf)).toEqual(["2쪽", "5쪽"]);
  });
  it("counts those read and those that could not be", () => {
    expect(describeProgress(photos, 1)).toBe("사진 2장 중 1장 읽음");
    expect(describeProgress(pages, 1)).toBe("2쪽 중 1쪽 읽음");
    expect(describeUnread(photos)).toBe("사진 2장을 읽지 못했어요");
    expect(describeUnread(pages)).toBe("쪽 2개를 읽지 못했어요");
    expect(describeUnread(pages.slice(1))).toBe("5쪽을 읽지 못했어요");
  });
});
