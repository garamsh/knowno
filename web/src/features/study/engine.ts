import init from "@/design/engine-wasm/knowno_engine_wasm.js";

let loaded: Promise<void> | undefined;
let ready = false;

/** Whether the engine's module has loaded, so a synchronous call such as `todayOf` can run. */
export function engineLoaded(): boolean {
  return ready;
}

/**
 * Loads the engine's WebAssembly module once per page. `design/engine-wasm` is a link to the
 * repository's engine-wasm/pkg/, the module `scripts/run.sh wasm-bindgen generate` writes; its glue names
 * the `.wasm` beside it, which the build serves as a static file and the glue fetches.
 */
export function loadEngine(): Promise<void> {
  loaded ??= init().then(
    () => {
      ready = true;
    },
    (error: unknown) => {
      // The next call tries again rather than failing for the life of the page.
      loaded = undefined;
      throw error;
    },
  );
  return loaded;
}
