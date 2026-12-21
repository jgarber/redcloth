#!/bin/sh
set -eu

cd "$(dirname "$0")/../../.."
wasm_root="$PWD/tmp/textile-wasm"
gemfile="$PWD/doc/site/wasm/Gemfile"
mkdir -p "$wasm_root/assets"

npm ci --prefix doc/site/wasm --no-audit --no-fund
BUNDLE_GEMFILE="$gemfile" bundle install
BUNDLE_GEMFILE="$gemfile" RUBY_WASM_ROOT="$wasm_root" \
  ruby -rbundler -S rbwasm build --remake --ruby-version 3.4 -o "$wasm_root/redcloth.wasm"

"$wasm_root/build/toolchain/wasi-sdk-22.0/bin/llvm-strip" --strip-debug "$wasm_root/redcloth.wasm"
gzip -nc "$wasm_root/redcloth.wasm" > "$wasm_root/assets/redcloth.wasm.gz"
cp doc/site/wasm/node_modules/@ruby/wasm-wasi/dist/browser.umd.js "$wasm_root/assets/ruby-wasm-wasi.js"
