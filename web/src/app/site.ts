/**
 * The address a search engine knows the service by (ADR 0134), whatever host answers: the
 * canonical URLs and the sitemap name it.
 */
export const siteOrigin = "https://knowno.app";

/**
 * The metadata of a page a search engine may list, at [path]. Every other page keeps the root
 * layout's noindex, and the sitemap lists these paths alone.
 */
export function listed(path: (typeof listedPaths)[number]) {
  return { robots: { index: true, follow: true }, alternates: { canonical: path } };
}

/** The pages anyone may read, which alone are listed. */
export const listedPaths = ["/", "/terms", "/privacy"] as const;
