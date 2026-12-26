// The registry calls the image programs share, made with regctl.
import { fail, Stop } from "./process.ts";

const text = new TextDecoder();

type Ran = { code: number; stdout: string; stderr: string };

async function regctl(...args: string[]): Promise<Ran> {
  const { code, stdout, stderr } = await new Deno.Command("regctl", {
    args,
    stdout: "piped",
    stderr: "piped",
  }).output();
  return { code, stdout: text.decode(stdout), stderr: text.decode(stderr) };
}

/** Runs regctl, its output on stderr; a failure ends the program with its code. */
export async function done(...args: string[]): Promise<void> {
  const { code, stdout, stderr } = await regctl(...args);
  const output = `${stdout}${stderr}`.trimEnd();
  if (output) console.error(output);
  if (code !== 0) throw new Stop(code);
}

/** The digest a tag names, or nothing where the registry answers that it holds no such tag. */
export async function digestOf(reference: string): Promise<string | undefined> {
  const { code, stdout, stderr } = await regctl("manifest", "head", reference);
  if (code === 0) {
    const digest = stdout.trim();
    if (/^sha256:[0-9a-f]{64}$/.test(digest)) return digest;
    fail(`${reference} has no digest in the registry's answer: ${digest}`);
  }
  // Only a 404 says the tag is free. A refused credential or an unreachable registry says nothing.
  if (stderr.includes("[http 404]")) return undefined;
  fail(`could not tell whether ${reference} exists:\n${stderr.trimEnd()}`);
}
