import { ReadFailureMessage, unreachableMessage } from "@/design/read-failure";
import { SettingsGroup, SettingsLink } from "@/design/settings-list";
import { KeptConversation, readOwner } from "@/features/assistant";

/** 학습: the way to the conversation this browser keeps, the one study row the web has. */
export async function Study() {
  const owner = await readOwner();
  if (owner === null) return <ReadFailureMessage message={unreachableMessage} next="retry" />;
  return (
    <KeptConversation owner={owner}>
      <SettingsGroup>
        <SettingsLink href="/account/conversation" title="말랑이와 지난 대화" />
      </SettingsGroup>
    </KeptConversation>
  );
}
