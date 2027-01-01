import { ReadFailureMessage, unreachableMessage } from "@/design/read-failure";
import { SettingsGroup, SettingsLink } from "@/design/settings-list";
import { KeptConversation, readOwner } from "@/features/assistant";
import { StudyTimeRow } from "@/features/study";

import { readStudyTime } from "../../_components/read-study-time";

/**
 * 학습: the study time, for an account whose day is counted from one, and the way to the
 * conversation this browser keeps.
 */
export async function Study() {
  const [owner, time] = await Promise.all([readOwner(), readStudyTime()]);
  if (owner === null) return <ReadFailureMessage message={unreachableMessage} next="retry" />;
  const conversation = <SettingsLink href="/account/conversation" title="말랑이와 지난 대화" />;
  if (time) {
    return (
      <SettingsGroup>
        <StudyTimeRow time={time} />
        <KeptConversation owner={owner}>{conversation}</KeptConversation>
      </SettingsGroup>
    );
  }
  return (
    <KeptConversation owner={owner}>
      <SettingsGroup>{conversation}</SettingsGroup>
    </KeptConversation>
  );
}
