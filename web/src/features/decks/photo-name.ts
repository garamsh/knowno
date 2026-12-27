/** Where a photo came from: the page of a PDF it shows, or nothing for a photo of its own. */
type Shown = { page?: number };

/** What the photo at [at] of several is called: "사진 2", or, for a PDF's page, "5쪽". */
export function nameOf({ page }: Shown, at: number): string {
  return page === undefined ? `사진 ${String(at + 1)}` : `${String(page)}쪽`;
}

/** How many of [photos] are [read], in words. */
export function describeProgress(photos: Shown[], read: number): string {
  const count = String(photos.length);
  return areOfPdf(photos)
    ? `${count}쪽 중 ${String(read)}쪽 읽음`
    : `사진 ${count}장 중 ${String(read)}장 읽음`;
}

/** That [photos] could not be read. */
export function describeUnread(photos: Shown[]): string {
  const [only, ...others] = photos;
  if (!areOfPdf(photos) || !only) return `사진 ${String(photos.length)}장을 읽지 못했어요`;
  return `${others.length ? `쪽 ${String(photos.length)}개를` : `${nameOf(only, 0)}을`} 읽지 못했어요`;
}

/** Whether [photos] are pages of a PDF. */
export function areOfPdf(photos: Shown[]): boolean {
  return photos.some(({ page }) => page !== undefined);
}
