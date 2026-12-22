# RedCloth contributor instructions

## Fixing bugs

Reproduce the reported bug and trace its cause. Look for other ways users might encounter the same problem, including syntax handled by separate rules. For example, if an apostrophe after emphasis breaks the markup, try it after italics, bold, strong, and other inline markup. Check nearby punctuation, bracketed forms, and adjacent markup where relevant. Fix each confirmed instance and add regression tests.

Use RedCloth’s documentation, specs, and existing behavior to determine the expected output. When the intent of the Textile syntax is unclear, try the same input in other Textile implementations. Use their output as evidence. A difference alone doesn’t justify changing RedCloth.

RedCloth’s primary job is to keep legacy Textile content working in existing applications. As you fix bugs, preserve established syntax and output for unaffected inputs, including RedCloth-specific behavior. Add tests for nearby valid inputs when the fix could change how they render.

## Changelog

The [changelog](CHANGELOG.rdoc) uses [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) categories in RDoc markup, with RedCloth's existing slash-dated release headings. Use an RDoc subheading such as `=== Added` and omit empty categories.

- `Added` for new features.
- `Changed` for changes to existing functionality.
- `Deprecated` for features scheduled for removal.
- `Removed` for features that have been removed.
- `Fixed` for bug fixes.
- `Security` for vulnerabilities and their fixes.

Every pull request that changes behavior users can observe must include an entry in the `== Unreleased` section of `CHANGELOG.rdoc`. This includes bug fixes, performance and security fixes, changes to rendering or public APIs, and changes to installation or supported platforms.

Add one bullet under the appropriate category and credit the reporter or PR author in square brackets. Use their public name when available and their GitHub handle otherwise. Pure refactors, test-only changes, and CI maintenance can skip the entry when they leave user-facing behavior unchanged. Check this before opening or updating a pull request.

## Releasing

Follow [the release guide](doc/releasing.textile) when preparing or publishing a release.

## Writing specs

Place new cases with the behavior they verify. Reserve `spec/parser_spec.rb` for parser API and parser-specific behavior. If a regression checks rendered output, use a rendering fixture or formatter spec even when the fix is in the parser.

- For a Textile input with an exact expected output, add a named YAML document to the relevant file in `spec/fixtures/`, such as `links.yml`, `lists.yml`, or `table.yml`. Use a unique `name` within that file, put the Textile in `in`, and supply the expected output under the formatter group's key, such as `html`, `latex`, or `filtered_html`. A formatter with no expected output for the case only checks that rendering completes without raising.
- Write multiline inputs and expected outputs as YAML literal blocks with actual line breaks. Use `|-` to omit the final newline or `|` to keep a single final newline. Preserve whitespace that matters to the case.
- For rendering cases that need custom setup, options outside the fixture harness, or assertions beyond exact output, use the relevant spec in `spec/formatters/`. Add a focused spec file there if the feature has no suitable home.
- Put security regressions in `spec/security/` and performance regressions in `spec/benchmark_spec.rb`. For other public features, use the spec for that feature, such as `spec/erb_spec.rb` for the ERB helper.
