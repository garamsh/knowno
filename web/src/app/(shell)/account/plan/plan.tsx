import { cookies } from "next/headers";

import { ReadFailureMessage, unreachableMessage } from "@/design/read-failure";
import { MyPlan, readMyPlan } from "@/features/account";
import { parseTimeZone, timeZoneCookie } from "@/features/study";

/** 내 플랜, read on the server, its dates in the browser's zone. */
export async function Plan() {
  const [plan, jar] = await Promise.all([readMyPlan(), cookies()]);
  if (plan === null) return <ReadFailureMessage message={unreachableMessage} next="retry" />;
  const zone = jar.getAll().find((cookie) => cookie.name === timeZoneCookie)?.value;
  return <MyPlan plan={plan} timeZone={parseTimeZone(zone)} />;
}
