import type { MetadataRoute } from "next";

import { siteOrigin } from "./site";

/** Nothing is disallowed: a crawler has to read a page to see its noindex. */
export default function robots(): MetadataRoute.Robots {
  return { rules: { userAgent: "*", allow: "/" }, sitemap: `${siteOrigin}/sitemap.xml` };
}
