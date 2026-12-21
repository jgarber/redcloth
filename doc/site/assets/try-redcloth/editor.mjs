const editor = document.querySelector("#try-redcloth-editor");
const input = editor.querySelector("#try-redcloth-input");
const preview = editor.querySelector("#try-redcloth-preview");
const output = editor.querySelector("#try-redcloth-html");
const error = editor.querySelector("#try-redcloth-error");

function showPreview(html) {
  output.textContent = html;
  preview.srcdoc = `<!doctype html>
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

function showError(message) {
  error.textContent = message;
  error.hidden = false;
}

showPreview(output.textContent);

let worker;
let timer;
let latest = 0;
input.addEventListener("input", () => {
  const id = ++latest;
  error.hidden = true;
  clearTimeout(timer);
  timer = setTimeout(() => {
    if (!worker) {
      worker = new Worker(new URL("./worker.mjs", import.meta.url), { type: "module" });
      worker.addEventListener("message", ({ data }) => {
        if (data.id !== latest) return;
        if (data.error) showError(data.error);
        else showPreview(data.html);
      });
      worker.addEventListener("error", () => showError("Could not load RedCloth."));
    }
    worker.postMessage({ id, textile: input.value });
  }, 250);
});
