/** Where a photo came from: the page of a PDF it shows, or nothing for a photo of its own. */
type Shown = { page?: number };

/** What the photo at [at] of several is called: "사진 2", or, for a PDF's page, "5쪽". */
export function nameOf({ page }: Shown, at: number): string {
  return page === undefined ? `사진 ${String(at + 1)}` : `${String(page)}쪽`;
}

/**
 * That the photos [numbers] name, by their places or their pages in a PDF, have writing not read,
 * the first [named] by number and the rest counted.
 */
export function unreadOn(numbers: number[], named: number, ofPdf: boolean): string {
  return `${placesNamed(numbers, named, ofPdf)}에 못 읽은 글씨가 있어요`;
}

/** That the photos [numbers] name gave no card, the first three by number. */
export function noCardsFrom(numbers: number[], ofPdf: boolean): string {
  return `${placesNamed(numbers, Math.min(numbers.length, 3), ofPdf)}에서 카드를 만들지 못했어요`;
}

/** "사진 2, 4" or "5쪽": the first [named] of [numbers], and how many more there are. */
function placesNamed(numbers: number[], named: number, ofPdf: boolean): string {
  const said = numbers.slice(0, named).join(", ");
  const more = numbers.length - named;
  const rest = more === 0 ? "" : ` 외 ${String(more)}${ofPdf ? "쪽" : "장"}`;
  return `${ofPdf ? `${said}쪽` : `사진 ${said}`}${rest}`;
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
