let worker;
let nextId = 0;
const pending = new Map();

function getWorker() {
  if (worker) return worker;

  worker = new Worker(new URL("./worker.mjs", import.meta.url), { type: "module" });
  worker.addEventListener("message", ({ data }) => {
    const receive = pending.get(data.id);
    pending.delete(data.id);
    receive?.(data);
  });
  worker.addEventListener("error", () => {
    for (const receive of pending.values()) {
      receive({ error: "Could not load RedCloth." });
    }
    pending.clear();
    worker.terminate();
    worker = undefined;
  });
  return worker;
}

function previewDocument(html) {
  return `<!doctype html>
    <html lang="en"><head><meta charset="utf-8">
    <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; img-src https: data:">
    <style>
      body { margin: 0; color: #241d1a; font: 1rem/1.6 system-ui, sans-serif; overflow-wrap: anywhere; }
      a { color: #922b31; }
      img { max-width: 100%; }
      pre { white-space: pre-wrap; }
    </style>
    </head><body>${html}</body></html>`;
}

const editors = document.querySelectorAll(".example[data-render-options]");
const nativeSizing = CSS.supports("field-sizing", "content");

function fitInput(input) {
  if (nativeSizing) return;

  input.style.height = "auto";
  const borders = input.offsetHeight - input.clientHeight;
  input.style.height = `${input.scrollHeight + borders}px`;
}

if (!nativeSizing) {
  window.addEventListener("resize", () => {
    for (const editor of editors) fitInput(editor.querySelector(".example-input"));
  });
}

for (const editor of editors) {
  const input = editor.querySelector(".example-input");
  const preview = editor.querySelector(".example-preview");
  const output = editor.querySelector(".example-html code");
  const error = editor.querySelector(".example-error");
  const reset = editor.querySelector(".example-reset");
  const options = editor.dataset.renderOptions ? editor.dataset.renderOptions.split(",") : [];
  const originalHtml = output.textContent;
  let frame;
  let timer;
  let requestId;

  function receive(result) {
    if (result.error !== undefined) {
      error.textContent = result.error;
      error.hidden = false;
      return;
    }

    if (!frame) {
      frame = document.createElement("iframe");
      frame.className = "example-preview example-frame";
      frame.title = "Rendered HTML";
      frame.setAttribute("sandbox", "");
      preview.after(frame);
    }
    preview.hidden = true;
    output.textContent = result.html;
    frame.srcdoc = previewDocument(result.html);
  }

  function update() {
    fitInput(input);
    clearTimeout(timer);
    pending.delete(requestId);
    error.hidden = true;
    const changed = input.value !== input.defaultValue;
    reset.hidden = !changed;

    if (!changed) {
      frame?.remove();
      frame = undefined;
      preview.hidden = false;
      output.textContent = originalHtml;
      return;
    }

    timer = setTimeout(() => {
      requestId = ++nextId;
      pending.set(requestId, receive);
      try {
        getWorker().postMessage({ id: requestId, textile: input.value, options });
      } catch (error) {
        pending.delete(requestId);
        receive({ error: error.message });
      }
    }, 250);
  }

  fitInput(input);
  input.addEventListener("input", update);
  reset.addEventListener("click", () => {
    input.value = input.defaultValue;
    update();
    input.focus();
  });
}
