# Contributing

Bug reports, documentation fixes, and small improvements are welcome. For a new feature, open an issue before writing code: zero-release stays small on purpose, so some useful ideas may not fit.

## What fits

- Fixes for wrong versions, lost releases, or unclear errors.
- Changes that work with Bash, Git, and standard Unix tools.
- Documentation that answers a question you had.

Runtime dependencies, configuration files that run code, and `eval` do not fit.

## Set up

You need Bash 4.4 or later, Git, [Bats](https://bats-core.readthedocs.io/), and Python 3, which the tests use to validate JSON. On macOS:

```bash
brew install bash bats-core shellcheck
```

## Test

```bash
bats tests/unit/*.bats tests/integration/*.bats
shellcheck --severity=error bin/* lib/*.sh plugins/*/plugin
```

Tests use temporary repositories and never contact GitHub or npm. Add a test for every bug fix, and check that it fails without the fix.

## Open a pull request

1. Create a branch from `main`.
2. Write [Conventional Commits](https://www.conventionalcommits.org/). They decide the next version: `fix:` creates a patch and `feat:` a minor release. Use `docs:`, `test:`, `ci:`, or `chore:` when no release is needed.
3. Update `README.md` and `docs/` when behavior changes.
4. Explain what changes for the user in the pull request description.

Merging to `main` publishes the release automatically.
