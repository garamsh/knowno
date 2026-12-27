import { redirect } from "next/navigation";

/** 작업 기록 has its own page (ADR 0281). The admin gate checks the role before this runs. */
export default function Page() {
  redirect("/log");
}
