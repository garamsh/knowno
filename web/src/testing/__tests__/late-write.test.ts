import { http, HttpResponse } from "msw";
import { describe, expect, it } from "vitest";

import { supabaseUrl } from "@/testing/mocks/handlers";
import { server } from "@/testing/mocks/server";
import { takeLateWrites } from "@/testing/running-test";

const table = `${supabaseUrl}/rest/v1/reviews`;

// The first test ends before its work writes, as one that does not wait for its save does; the
// second, which runs next, answers that write and finds it noted as the first's.
describe("a write sent past its test's end", () => {
  let late: Promise<unknown> = Promise.resolve();
  let go = () => {};

  it("leaves a read and a write to be sent after it ends", () => {
    const released = new Promise<void>((resolve) => {
      go = resolve;
    });
    late = released.then(async () => {
      await fetch(table);
      await fetch(table, { method: "POST" });
    });
  });

  it("is noted by the name of the test that sent it, and a late read and the running test's own write are not", async () => {
    const answered: string[] = [];
    server.use(
      http.all(table, ({ request }) => {
        answered.push(request.method);
        return new HttpResponse(null, { status: 204 });
      }),
    );
    // Control: this test's own write is answered and not noted.
    await fetch(table, { method: "POST" });
    expect(answered).toEqual(["POST"]);
    expect(takeLateWrites()).toEqual([]);

    go();
    await late;

    expect(answered).toEqual(["POST", "GET", "POST"]);
    // Taken here, so `setup.ts` does not fail this test for it.
    expect(takeLateWrites()).toEqual([
      'POST /rest/v1/reviews, sent by the test "leaves a read and a write to be sent after it ends"',
    ]);
  });
});
