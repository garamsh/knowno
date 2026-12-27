// What the programs in scripts/ share: running a tool, and ending with an exit code.

/** Ends a program with an exit code; entry() is its one handler. */
export class Stop extends Error {
  constructor(readonly code: number) {
    super(`exit ${code}`);
  }
}

/** Prints the reason to stderr and ends the program. */
export function fail(message: string, code = 1): never {
  console.error(message);
  throw new Stop(code);
}

/** Runs a program's main and ends the process with its exit code. */
export async function entry(
  main: (args: string[]) => Promise<void>,
): Promise<void> {
  try {
    await main(Deno.args);
  } catch (error) {
    if (error instanceof Stop) Deno.exit(error.code);
    throw error;
  }
}

export type RunOptions = { cwd?: string; env?: Record<string, string> };

const text = new TextDecoder();

/** The tool's stdout, its stderr passing through; a failure ends the program with its code. */
export async function read(
  command: string,
  args: string[],
  options: RunOptions = {},
): Promise<string> {
  const { code, stdout } = await new Deno.Command(command, {
    args,
    ...options,
    stdout: "piped",
    stderr: "inherit",
  }).output();
  if (code !== 0) throw new Stop(code);
  return text.decode(stdout);
}

/** Runs the tool on this terminal and returns its exit code. */
export async function status(
  command: string,
  args: string[],
  options: RunOptions = {},
): Promise<number> {
  const { code } = await new Deno.Command(command, {
    args,
    ...options,
    stdout: "inherit",
    stderr: "inherit",
  }).output();
  return code;
}

/** Runs the tool on this terminal; a failure ends the program with its code. */
export async function attached(
  command: string,
  args: string[],
  options: RunOptions = {},
): Promise<void> {
  const code = await status(command, args, options);
  if (code !== 0) throw new Stop(code);
}

/** The tool's stdout; its stderr is printed only where it fails, which ends the program with its code. */
export async function quietly(
  command: string,
  args: string[],
): Promise<string> {
  const { code, stdout, stderr } = await new Deno.Command(command, {
    args,
    stdout: "piped",
    stderr: "piped",
  }).output();
  if (code !== 0) fail(text.decode(stderr).trimEnd(), code);
  return text.decode(stdout);
}

/** The tool's stdout, trimmed; nothing where it fails or is not installed. */
export async function reported(
  command: string,
  args: string[],
  options: RunOptions = {},
): Promise<string> {
  try {
    const { stdout } = await new Deno.Command(command, {
      args,
      ...options,
      stdout: "piped",
      stderr: "inherit",
    }).output();
    return text.decode(stdout).trim();
  } catch (error) {
    if (error instanceof Deno.errors.NotFound) return "";
    throw error;
  }
}

/** The lines of `input` the tool prints, fed to it on stdin, as a filter in a pipe. */
export async function filtered(
  command: string,
  args: string[],
  input: string,
): Promise<string[]> {
  const child = new Deno.Command(command, {
    args,
    stdin: "piped",
    stdout: "piped",
    stderr: "inherit",
  }).spawn();
  const writer = child.stdin.getWriter();
  try {
    await writer.write(new TextEncoder().encode(input));
    await writer.close();
  } catch (error) {
    // A filter may exit before reading all of its input, as a pipe allows.
    if (!(error instanceof Deno.errors.BrokenPipe)) throw error;
  }
  return lines(text.decode((await child.output()).stdout));
}

/** Whether the tool exits 0, printing nothing; a tool not installed does not. */
export async function succeeds(
  command: string,
  args: string[],
  options: RunOptions = {},
): Promise<boolean> {
  try {
    const { code } = await new Deno.Command(command, {
      args,
      ...options,
      stdout: "null",
      stderr: "null",
    }).output();
    return code === 0;
  } catch (error) {
    if (error instanceof Deno.errors.NotFound) return false;
    throw error;
  }
}

/**
 * Whether the tool is installed, as `command -v` asks. Starting it cannot tell, and neither can PATH
 * alone: where node is missing, Deno adds a directory of its own holding a node that answers for it.
 */
export async function hasCommand(command: string): Promise<boolean> {
  const { code, output } = await merged("which", [command]);
  return code === 0 && !output.includes("/node_compat_bin/");
}

/** The tool's exit code, and its stdout and stderr in the order they arrived, as `2>&1` reads. */
export async function merged(
  command: string,
  args: string[],
  options: RunOptions = {},
): Promise<{ code: number; output: string }> {
  const child = new Deno.Command(command, {
    args,
    ...options,
    stdout: "piped",
    stderr: "piped",
  }).spawn();
  const chunks: Uint8Array[] = [];
  const collect = async (stream: ReadableStream<Uint8Array>) => {
    for await (const chunk of stream) chunks.push(chunk);
  };
  const [{ code }] = await Promise.all([
    child.status,
    collect(child.stdout),
    collect(child.stderr),
  ]);
  const joined = new Uint8Array(chunks.reduce((n, c) => n + c.length, 0));
  let at = 0;
  for (const chunk of chunks) {
    joined.set(chunk, at);
    at += chunk.length;
  }
  return { code, output: text.decode(joined).trimEnd() };
}

/** The non-empty lines of a tool's output. */
export function lines(output: string): string[] {
  return output.split("\n").filter((line) => line !== "");
}

/** The command a selection is made by, as a count prints it. */
export function scopeText(pathspecs: string[]): string {
  const base = "git ls-files --cached --others --exclude-standard";
  if (pathspecs.length === 0) return base;
  return `${base} -- ${pathspecs.map((spec) => `'${spec}'`).join(" ")}`;
}

/** The files the command of scopeText selects. */
export async function scopeFiles(
  pathspecs: string[],
  cwd?: string,
): Promise<string[]> {
  const pattern = pathspecs.length === 0 ? [] : ["--", ...pathspecs];
  return lines(
    await read(
      "git",
      ["ls-files", "--cached", "--others", "--exclude-standard", ...pattern],
      { cwd },
    ),
  );
}

/** The tool's exit code and stdout; its stderr passes through, or is dropped where `quiet` is set. */
export async function captured(
  command: string,
  args: string[],
  { quiet = false, ...options }: RunOptions & { quiet?: boolean } = {},
): Promise<{ code: number; stdout: string }> {
  const { code, stdout } = await new Deno.Command(command, {
    args,
    ...options,
    stdout: "piped",
    stderr: quiet ? "null" : "inherit",
  }).output();
  return { code, stdout: text.decode(stdout) };
}

/**
 * Runs the tool with `input` on stdin, as a heredoc or a redirect feeds it, and returns its stdout,
 * which it prints instead where `print` is set; a failure ends the program with its code.
 */
export async function fed(
  command: string,
  args: string[],
  input: string,
  options: RunOptions & { print?: boolean } = {},
): Promise<string> {
  const { print = false, ...rest } = options;
  const child = new Deno.Command(command, {
    args,
    ...rest,
    stdin: "piped",
    stdout: print ? "inherit" : "piped",
    stderr: "inherit",
  }).spawn();
  const writer = child.stdin.getWriter();
  try {
    await writer.write(new TextEncoder().encode(input));
    await writer.close();
  } catch (error) {
    if (!(error instanceof Deno.errors.BrokenPipe)) throw error;
  }
  if (print) {
    const { code } = await child.status;
    if (code !== 0) throw new Stop(code);
    return "";
  }
  const { code, stdout } = await child.output();
  if (code !== 0) throw new Stop(code);
  return text.decode(stdout);
}

/**
 * A program's grant in scripts/grants.txt, as scripts/run.sh passes it, `<tmp>` being `tmp` and
 * `<reservations>` the directory run.sh named. A place left unfilled ends the program.
 */
export async function grantOf(
  program: string,
  tmp: string,
): Promise<string[]> {
  const grants = await Deno.readTextFile("scripts/grants.txt");
  const line = grants.split("\n").find((l) => l.startsWith(`${program}: `));
  if (line === undefined) fail(`scripts/grants.txt names no ${program}`);
  const reservations = Deno.env.get("KNOWNO_RESERVATIONS") ||
    "<reservations>";
  const grant = line.slice(program.length + 2)
    .replaceAll("<tmp>", tmp).replaceAll("<reservations>", reservations);
  const left = grant.match(/<[^>]*>/);
  if (left) fail(`the grant of ${program} has nothing for ${left[0]}`);
  return grant.split(" ");
}
