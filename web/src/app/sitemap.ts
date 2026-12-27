import type { MetadataRoute } from "next";

import { listedPaths, siteOrigin } from "./site";

export default function sitemap(): MetadataRoute.Sitemap {
  return listedPaths.map((path) => ({ url: `${siteOrigin}${path}` }));
}
