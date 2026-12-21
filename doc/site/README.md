# Textile Reference Manual

## Add or edit a chapter

Add a file such as `chapters/60-textile-links.textile`. The numeric prefix sets
its order, and the rest of the filename becomes its URL under `textile/`. Begin
with a plain-text `h2. Chapter title`. Use `h3(#section-id). Section title` for a
section heading in the generated table of contents. Keep existing filenames
apart from their order prefixes, and keep existing IDs so bookmarks keep working.
The introduction uses the reserved filename suffix `-index.textile`.

Write the chapter in Textile. Link to a sibling chapter with a relative URL such
as `"Page Layout":../page-layout/#headings`. Use plain anchored headings for new
sections. The archived chapter content uses Textile’s `notextile.` blocks for
legacy anchor IDs that share a location with another section.

Put example input in `examples/<chapter-slug>/<example-name>.textile` and add a
standalone `example. example-name` block where it belongs. To pass options to
`RedCloth.new`, list their names after the example name, as in
`example. automatic-heading-ids auto_heading_ids`. Editing the input updates the
displayed Textile, browser preview, and HTML source together.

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
