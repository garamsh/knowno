import type { Metadata } from "next";

import { SettingsPage } from "@/design/settings-list";
import { ThemeChoice } from "@/design/theme-choice";

export const metadata: Metadata = { title: "화면 · 알아몰라" };

/** "화면": the theme the web is drawn in, which needs no server. */
export default function DisplayPage() {
  return (
    <SettingsPage title="화면">
      <section className="flex flex-col gap-2">
        <h2 id="theme-header" className="px-4 text-settings-note text-muted">
          테마
        </h2>
        <ThemeChoice labelledBy="theme-header" />
      </section>
    </SettingsPage>
  );
}
