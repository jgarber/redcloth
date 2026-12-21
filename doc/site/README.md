# Textile Reference Manual

## Add or edit a chapter

Add a file such as `chapters/60-textile-links.textile.erb`. The numeric prefix sets
its order, and the rest of the filename becomes its URL under `textile/`. Begin
with a plain-text `h2. Chapter title`. Use `h3(#section-id). Section title` for a
section heading in the generated table of contents. Keep existing filenames
apart from their order prefixes, and keep existing IDs so bookmarks keep working.
The introduction uses the reserved filename suffix `-index.textile.erb`.

Write the chapter in Textile. Link to a sibling chapter with a relative URL such
as `"Page Layout":../page-layout/#headings`. Use plain anchored headings for new
sections.

The builder renders chapter prose with RedCloth, then evaluates ERB. Keep
standalone ERB calls in Textile’s standard `notextile.` blocks so RedCloth passes
them through verbatim. Use the anchors helper to preserve legacy fragments.

```textile
notextile. <%= anchors.call("old-section-id") %>
```

Put example input in `examples/<chapter-slug>/<example-name>.textile` and insert
it with an ERB call. Pass renderer options as symbols when an example needs them.

```textile
notextile. <%= example.call("automatic-heading-ids", options: [:auto_heading_ids]) %>
```

Editing an example input updates the displayed Textile, browser preview, and
HTML source together.

## Build locally

Use CRuby with a C toolchain and Ragel. Run these commands at the repository root.

```sh
bundle install
bundle exec rake compile
bundle exec ruby -Ilib doc/site/build.rb
```

Open `tmp/textile-site/index.html` through a local static server to preview it.

```sh
python3 -m http.server --directory tmp/textile-site
```

## Publish

Set **Settings → Pages → Build and deployment → Source** to **GitHub Actions**.
The **Textile manual** workflow builds pull requests and publishes builds from
`master`. It uploads only the generated static files. The project site serves
the manual at `/redcloth/textile/` on the default GitHub Pages host.
