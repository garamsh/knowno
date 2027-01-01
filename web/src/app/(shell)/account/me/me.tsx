import { redirect } from "next/navigation";

import { ReadFailureMessage, unreachableMessage } from "@/design/read-failure";
import { SettingsGroup, SettingsValue } from "@/design/settings-list";
import { DeleteAccountForm, getSession, readMyPlan, SignOutForm } from "@/features/account";

/** 계정: the email, sign-out and account deletion. */
export async function Me() {
  const session = await getSession();
  switch (session.kind) {
    case "signed-in": {
      const plan = await readMyPlan();
      return (
        <>
          <SettingsGroup>
            <SettingsValue title="이메일" value={session.email} />
          </SettingsGroup>
          <SettingsGroup>
            <SignOutForm />
            <DeleteAccountForm storePlan={plan?.source === "store"} />
          </SettingsGroup>
        </>
      );
    }
    case "unreachable":
      return <ReadFailureMessage message={unreachableMessage} next="retry" />;
    case "signed-out":
      redirect("/login");
  }
}
