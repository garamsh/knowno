/** The edge runtime's main service: `router.ts` over the runtime's user workers. */

import { createRouter } from "./router.ts";

declare const EdgeRuntime: {
  readonly userWorkers: {
    create(options: {
      servicePath: string;
      memoryLimitMb: number;
      workerTimeoutMs: number;
      cpuTimeSoftLimitMs: number;
      cpuTimeHardLimitMs: number;
      envVars: [string, string][];
    }): Promise<{ fetch(request: Request): Promise<Response> }>;
  };
};

/** Where the image puts the functions, beside this service in `main/`. */
const FUNCTIONS = "/home/deno/functions";

// A worker serves many requests until its time is up: the wall clock of a request and of the task it
// leaves to `EdgeRuntime.waitUntil`.
const MEMORY_LIMIT_MB = 256;
const WORKER_TIMEOUT_MS = 300_000;
const CPU_SOFT_LIMIT_MS = 60_000;
const CPU_HARD_LIMIT_MS = 120_000;

function required(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`${name} is not set`);
  return value;
}

// The signing secret is the router's alone.
const envVars = Object.entries(Deno.env.toObject())
  .filter(([name]) => name !== "JWT_SECRET");

Deno.serve(createRouter({
  jwtSecret: required("JWT_SECRET"),
  jwksUrl: `${required("SUPABASE_URL")}/auth/v1/.well-known/jwks.json`,
  fetch,
  now: () => Date.now(),
  serve: async (name, request) => {
    const worker = await EdgeRuntime.userWorkers.create({
      servicePath: `${FUNCTIONS}/${name}`,
      memoryLimitMb: MEMORY_LIMIT_MB,
      workerTimeoutMs: WORKER_TIMEOUT_MS,
      cpuTimeSoftLimitMs: CPU_SOFT_LIMIT_MS,
      cpuTimeHardLimitMs: CPU_HARD_LIMIT_MS,
      envVars,
    });
    return await worker.fetch(request);
  },
}));
