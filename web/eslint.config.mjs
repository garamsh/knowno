import { defineConfig, globalIgnores } from "eslint/config";
import nextVitals from "eslint-config-next/core-web-vitals";
import nextTs from "eslint-config-next/typescript";
import tseslint from "typescript-eslint";

import { sharedRules, tokenRules } from "./src/design/class-rules.ts";

// Every page reads its data on each request, so a save has nothing stored to revalidate.
const refreshAfterSave = {
  name: "next/cache",
  importNames: ["revalidatePath", "revalidateTag", "updateTag"],
  message: "Refresh the screen after a save with refresh() (docs/convention/stack-nextjs.md).",
};

// The icons a user sees are our own; the admin area alone draws Lucide's.
const ownIcons = {
  regex: "^lucide",
  message: "Draw AppIcon from @/design/app-icon (docs/architecture/design/brand.md).",
};
const throughIndex = {
  regex: "^@/features/[^/]+/(?!index$|actions$)",
  message: "Import a feature through its index.ts or actions.ts (docs/architecture/structure.md).",
};

const eslintConfig = defineConfig([
  ...nextVitals,
  ...nextTs,
  // Rules that need the type checker, over the TypeScript sources.
  {
    files: ["**/*.ts", "**/*.tsx"],
    extends: [tseslint.configs.strictTypeCheckedOnly],
    languageOptions: { parserOptions: { projectService: true } },
  },
  // A Server Action's unused first parameter is the previous state useActionState passes.
  {
    rules: {
      "@typescript-eslint/no-unused-vars": ["error", { argsIgnorePattern: "^_" }],
    },
  },
  // A feature is reached only through index.ts and actions.ts; the foundations sit below every feature.
  {
    rules: {
      "no-restricted-imports": [
        "error",
        {
          paths: [refreshAfterSave],
          patterns: [throughIndex, ownIcons],
        },
      ],
    },
  },
  {
    files: ["src/features/admin/**"],
    rules: {
      "no-restricted-imports": ["error", { paths: [refreshAfterSave], patterns: [throughIndex] }],
    },
  },
  {
    files: ["src/design/**", "src/supabase/**", "src/env.ts"],
    rules: {
      "no-restricted-imports": [
        "error",
        {
          paths: [refreshAfterSave],
          patterns: [
            {
              regex: "^@/(features|app)/",
              message:
                "src/design/, src/supabase/ and src/env.ts import no feature or route (docs/architecture/structure.md).",
            },
            ownIcons,
          ],
        },
      ],
    },
  },
  // A value where a token exists, and outside src/design/ a job a design component draws
  // (src/design/class-rules.ts, docs/architecture/web.md §Checks).
  {
    files: ["src/**/*.ts", "src/**/*.tsx"],
    ignores: ["src/**/__tests__/**", "src/testing/**"],
    rules: { "no-restricted-syntax": ["error", ...tokenRules] },
  },
  {
    files: ["src/**/*.ts", "src/**/*.tsx"],
    ignores: ["src/**/__tests__/**", "src/testing/**", "src/design/**"],
    rules: { "no-restricted-syntax": ["error", ...tokenRules, ...sharedRules] },
  },
  globalIgnores([".next/**", "next-env.d.ts", "playwright-report/**", "test-results/**"]),
]);

export default eslintConfig;
