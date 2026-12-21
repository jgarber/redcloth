import "./ruby-wasm-wasi.js";
import { createRenderer } from "./renderer.mjs";

async function loadRenderer() {
  const response = await fetch(new URL("./redcloth.wasm.gz", import.meta.url));
  if (!response.ok) throw new Error(`Could not load RedCloth (HTTP ${response.status}).`);

  const decompress = new DecompressionStream("gzip");
  const wasm = new Response(response.body.pipeThrough(decompress), {
    headers: { "Content-Type": "application/wasm" },
  });
  const module = await WebAssembly.compileStreaming(wasm);
  return createRenderer(module, globalThis["ruby-wasm-wasi"].DefaultRubyVM);
}

let renderer;
let latest;
self.addEventListener("message", async ({ data: { id, textile } }) => {
  latest = id;
  try {
    renderer ??= loadRenderer().catch((error) => {
      renderer = undefined;
      throw error;
    });
    const render = await renderer;
    if (id === latest) self.postMessage({ id, html: render(textile) });
  } catch (error) {
    if (id === latest) self.postMessage({ id, error: error.message });
  }
});
