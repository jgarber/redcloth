# RedCloth contributor instructions

## Changelog

Every pull request that changes behavior users can observe must include an entry in the `== Unreleased` section of `CHANGELOG`. This includes bug fixes, performance and security fixes, changes to rendering or public APIs, and changes to installation or supported platforms.

Describe what changes for users in one bullet and credit the reporter or PR author in square brackets. Use their public name when available and their GitHub handle otherwise. Pure refactors, test-only changes, and CI maintenance can skip the entry when they leave user-facing behavior unchanged. Check this before opening or updating a pull request.

## Writing specs

Place new cases with the behavior they verify. Reserve `spec/parser_spec.rb` for parser API and parser-specific behavior. If a regression checks rendered output, use a rendering fixture or formatter spec even when the fix is in the parser.

- For a Textile input with an exact expected output, add a named YAML document to the relevant file in `spec/fixtures/`, such as `links.yml`, `lists.yml`, or `table.yml`. Use a unique `name` within that file, put the Textile in `in`, and supply the expected output under the formatter group's key, such as `html`, `latex`, or `filtered_html`. A formatter with no expected output for the case only checks that rendering completes without raising.
- For rendering cases that need custom setup, options outside the fixture harness, or assertions beyond exact output, use the relevant spec in `spec/formatters/`. Add a focused spec file there if the feature has no suitable home.
- Put security regressions in `spec/security/` and performance regressions in `spec/benchmark_spec.rb`. For other public features, use the spec for that feature, such as `spec/erb_spec.rb` for the ERB helper.
