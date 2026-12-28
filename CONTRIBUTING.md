# Contributing

Thanks for helping out. This guide applies to every repository that does not have its own.

## Issues

- Search existing issues before opening a new one.
- Report one problem or idea per issue, using the matching form.
- For bugs, include steps that reproduce the problem.
- Report vulnerabilities through the [security policy](SECURITY.md), never in a public issue.

For anything larger than a small fix, open an issue first so we can agree on the approach before you write code.

## Pull requests

1. Fork the repository and branch from the default branch. Use a short, descriptive name such as `fix/net-salary-rounding` or `feat/export-csv`.
2. Follow the setup steps in the project's README.
3. Make one focused change. Leave unrelated refactoring and formatting for a separate pull request.
4. Run the project's build, linter, and tests, where it has them.
5. Open the pull request, fill in the template, and link the issue it resolves.

## Coding standards

- Match the style and structure of the surrounding code, and use the project's formatter and linter configuration.
- Prefer clear names and small functions. Use comments to explain why, not what.
- Add or update tests when behavior changes and the project has a test suite.
- Avoid new dependencies unless they clearly earn their place.
- For tax, salary, or pension rules, link the official source for any rate or formula you change.
- Never commit secrets, credentials, or personal data.

## Commits

Write the subject in the imperative and keep it short, for example `Fix rounding in net salary`. Use the body to explain the reason when it is not obvious.

## Conduct and licensing

Everyone taking part is expected to follow the [Code of Conduct](CODE_OF_CONDUCT.md). Contributions are accepted under the license of the repository you contribute to.
