# Textile Reference Manual

## Add or edit a chapter

Add a file such as `chapters/60-textile-links.textile.erb`. The numeric prefix sets
its order, and the rest of the filename becomes its URL under the project site
root. Begin with a plain-text `h2. Chapter title`. Use `h3(#section-id). Section title` for a
section heading in the generated table of contents. Keep existing filenames
apart from their order prefixes, and keep existing IDs so bookmarks keep working.
The introduction uses the reserved filename suffix `-index.textile.erb`.

Write the chapter in Textile. Link to a sibling chapter with a relative URL such
as `"Page Layout":../page-layout/#headings`. From the introduction at the site
root, use `"Page Layout":page-layout/#headings`. Use plain anchored headings for
new sections.

The builder evaluates ERB before rendering the chapter prose with RedCloth.
The example and anchor helpers protect their generated HTML during that pass.
Put helper calls on their own lines, with a blank line before and after each
call. Use the anchors helper to preserve legacy fragments.

```erb
<%= anchors.call("old-section-id") %>
```

Put example input in `examples/<chapter-slug>/<example-name>.textile` and insert
it with an ERB call. Pass renderer options as symbols when an example needs them.

```erb
<%= example.call("automatic-heading-ids", options: [:auto_heading_ids]) %>
```

Editing an example input updates the displayed Textile, browser preview, and
HTML source together.

## Build locally

Use CRuby with a C toolchain, Ragel, and Node.js. Run these commands at the repository root.

```sh
bundle install
bundle exec rake compile
gem install ruby_wasm -v 2.10.1
sh doc/site/wasm/build.sh
bundle exec ruby -Ilib doc/site/build.rb
```

Install WEBrick once with `gem install webrick`. Then start Ruby’s static server
from the repository root.

```sh
ruby -run -e httpd -- --bind-address=127.0.0.1 --port=8765 tmp/textile-site
```

Open [the local manual](http://127.0.0.1:8765/).

## Publish

Set **Settings → Pages → Build and deployment → Source** to **GitHub Actions**.
The **Textile manual** workflow builds pull requests and publishes builds from
`master`. It uploads only the generated static files. The project site serves
the manual at `/redcloth/` on the default GitHub Pages host. Existing
`/redcloth/textile/` URLs redirect to the corresponding pages, including section
fragments.
