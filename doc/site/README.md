# Textile Reference Manual

The original RedCloth.org chapters are in `chapters/`. Each example points to a
file in `examples/`. Edit that Textile file to change the displayed input,
browser preview, and HTML source together. Keep the chapter paths and existing
fragment IDs when editing the prose so links to specific sections keep working.
Each published chapter links to the Wayback Machine capture used as its source.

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
