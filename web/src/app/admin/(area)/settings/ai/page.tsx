import { redirect } from "next/navigation";

/** AI 제공자, the providers' keys, is on 키와 비밀값 now (ADR 0281). The admin gate checks the role before this runs. */
export default function Page() {
  redirect("/keys");
}
