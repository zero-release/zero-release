<div align="center">

# 0️⃣🚀 zero-release

**Semantic releases for GitHub Actions. No packages to install, and small enough to read.**

[![tests](https://github.com/zero-release/zero-release/actions/workflows/tests.yml/badge.svg?branch=main)](https://github.com/zero-release/zero-release/actions/workflows/tests.yml)
[![release](https://img.shields.io/github/v/release/zero-release/zero-release?color=3ddc97)](https://github.com/zero-release/zero-release/releases)
[![license](https://img.shields.io/github/license/zero-release/zero-release)](LICENSE)

[Documentation](https://zero-release.github.io/) · [Getting started](https://zero-release.github.io/guide/getting-started/) · [Comparison](https://zero-release.github.io/guide/comparison/) · [Marketplace](https://github.com/marketplace/actions/zero-release)

</div>

![Commits go into zero-release, which calculates the next version and creates a Git tag, a GitHub Release, and an optional npm package](docs/assets/images/flow.svg)

## Quick start

Create `.github/workflows/release.yml`:

```yaml
name: release

on:
  push:
    branches: [main]

permissions:
  contents: write

jobs:
  release:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0

      - uses: zero-release/zero-release@v1
        with:
          plugins: "release-notes,github-release"
          branches: "main"
```

Push a commit such as `feat: add gift cards` to `main`. zero-release creates the tag and a GitHub Release with the notes.

## Why zero-release

A release job can push tags and publish packages, so every dependency it installs gets that access too. zero-release is about 2,500 lines of Bash with no packages to install. You can read all of it, then pin it to a commit.

![Installed size: semantic-release 70 MB in 427 npm packages, release-please action 4 MB in one JavaScript file, zero-release 0.07 MB of Bash](docs/assets/images/footprint.svg)

Measured in December 2026. See [how it was measured and when to choose another tool](https://zero-release.github.io/guide/comparison/).

## How versions are chosen

![Starting from 1.4.2, a fix creates 1.4.3, a feat creates 1.5.0, and a breaking change creates 2.0.0](docs/assets/images/versions.svg)

Commits such as `docs:` and `chore:` do not create a release. See the [release rules](#release-rules).

## If publishing fails

Rerun the failed job. zero-release reuses the tag it already pushed and publishes only what is missing.

![The first attempt pushes the tag but fails on npm. Rerunning the job reuses the tag, publishes to npm, and creates the GitHub Release](docs/assets/images/recovery.svg)

Notifications are the exception: they are sent again.

## Try it locally

A dry run shows the next release without changing anything. It needs Git and Bash 4.4 or later; macOS includes an older Bash, so install a current one first.

```bash
git clone https://github.com/zero-release/zero-release.git
cd your-project
../zero-release/bin/zero-release --dry-run
```

![Dry run output showing next version 1.5.0 and its release notes](docs/assets/images/dry-run.svg)

Use `--json` for machine-readable output, or `doctor` to check whether a repository is ready to release.

## Who uses it

The author releases nine public repositories with it, including [Gitkut](https://github.com/teles/gitkut), [Pairmodoro](https://github.com/teles/pairmodoro), and [visual-csp](https://github.com/teles/visual-csp). If you use it too, open a pull request to add your project.

## GitHub Actions

`fetch-depth: 0` gives `zero-release` the tags and commit history it needs. `contents: write` allows it to push the new tag, and lets the `github-release` plugin create a GitHub Release when enabled.

For stricter reproducibility, pin a full version tag:

```yaml
- uses: zero-release/zero-release@v1.3.1
```

**Inputs:** `dry-run`, `plugins`, `branches`, `prerelease-branches`, `tag-format`, `changelog-file`, `package-json`, `resume`, `debug`. See [`action.yml`](https://github.com/zero-release/zero-release/blob/main/action.yml) for full descriptions.

**Outputs:** `released`, `version`, `tag`, `bump`, `previous-version`, `previous-tag`, `channel`.

## PR Previews

On `pull_request` events, `zero-release` defaults to dry-run. The workflow can show which release would be produced without changing files, creating tags, pushing branches, or calling network plugins. The preview uses the target branch of the pull request, so `branches` must include it.

```yaml
name: release-preview

on:
  pull_request:

jobs:
  preview:
    runs-on: ubuntu-latest

    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0

      - uses: zero-release/zero-release@v1
        id: release
        with:
          plugins: "release-notes,github-release"
          branches: "main"
```

Use a follow-up step when you want to comment, annotate, or gate on the action outputs.

```yaml
- run: |
    echo "release=${{ steps.release.outputs.released }}"
    echo "version=${{ steps.release.outputs.version }}"
    echo "tag=${{ steps.release.outputs.tag }}"
```

## Release Modes

Pick the mode that matches the repository.

**Release notes only** creates a tag and generated notes without mutating project files:

```yaml
- uses: zero-release/zero-release@v1
  with:
    plugins: "release-notes,github-release"
```

**Commit release assets** updates `CHANGELOG.md` and `package.json`, then commits them before tagging. Keep `git-commit` in the list: without it, the updated files are not part of the release. Remove `package-json` if the project has no `package.json`:

```yaml
- run: |
    git config user.name "github-actions[bot]"
    git config user.email "41898282+github-actions[bot]@users.noreply.github.com"

- uses: zero-release/zero-release@v1
  with:
    plugins: "release-notes,changelog,package-json,git-commit,github-release"
```

**npm trusted publishing** uses npm OIDC. It does not require or manage `NPM_TOKEN`; configure the trusted publisher on npmjs.com and grant `id-token: write` in the workflow.

```yaml
permissions:
  contents: write
  id-token: write

jobs:
  release:
    runs-on: ubuntu-latest

    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0

      - uses: actions/setup-node@v4
        with:
          node-version: "24"
          registry-url: "https://registry.npmjs.org"

      - run: npm ci
      - run: npm test
      - run: npm run build --if-present

      - run: |
          git config user.name "github-actions[bot]"
          git config user.email "41898282+github-actions[bot]@users.noreply.github.com"

      - uses: zero-release/zero-release@v1
        id: release
        with:
          plugins: "release-notes,changelog,package-json,git-commit,npm,github-release"
          branches: "main"
```

Trusted publishing currently requires npm CLI `11.5.1` or later and Node.js `22.14.0` or later.

## Prereleases

Prereleases are opt-in. Stable releases only run from branches configured with `--branches`.

```yaml
- uses: zero-release/zero-release@v1
  with:
    branches: "main"
    prerelease-branches: "alpha,beta,rc,next:beta"
    plugins: "release-notes,github-release"
```

The prerelease identifier defaults to the branch name unless mapped:

```text
1.3.0-alpha.1
1.3.0-alpha.2
1.3.0-beta.1
```

Branch/channel prerelease support is intentionally simple. More advanced semantic-release branch ranges and channel promotion are roadmap items.

## Configuration

zero-release is inspired by semantic-release, but it is not compatible with it. There is no project config file loader. No `.releaserc`, `.releaserc.json`, `.releaserc.yml`, or `package.json#release` is read or executed.

Configure the CLI with flags:

```bash
zero-release --dry-run
zero-release --json
zero-release --debug
zero-release --no-push
zero-release --no-tag
zero-release --branches main,master
zero-release --plugins release-notes,changelog,package-json,git-commit,npm,github-release
zero-release --tag-format "v%s"
zero-release --changelog-file CHANGELOG.md
zero-release --package-json package.json
zero-release --branches main --prerelease-branches alpha,beta,rc
```

Or configure the composite action with `with:` inputs:

```yaml
- uses: zero-release/zero-release@v1
  with:
    dry-run: "false"
    branches: "main"
    plugins: "release-notes,github-release"
    tag-format: "v%s"
    changelog-file: "CHANGELOG.md"
    package-json: "package.json"
```

## Release Rules

Default release rules follow Conventional Commits:

| Commit pattern | Release type |
|---|---|
| `feat:` / `feat(scope):` | `minor` |
| `fix:` / `fix(scope):` | `patch` |
| `perf:` / `perf(scope):` | `patch` |
| `type!:` / `type(scope)!:` | `major` |
| `BREAKING CHANGE:` / `BREAKING-CHANGE:` at the start of a line | `major` |
| `chore:` / `docs:` / `test:` | no release |
| `major:` | no release by default |

Breaking changes are detected from footer markers and bang syntax:

```text
BREAKING CHANGE: description
BREAKING-CHANGE: description
feat!: message
feat(scope)!: message
fix!: message
fix(scope)!: message
perf!: message
perf(scope)!: message
refactor(core)!: message
```

`major:` does not create a major release by default.

## Plugins

Built-in plugins are explicit. Network behavior only happens when a network plugin is enabled, and network plugins are skipped in dry-run.

| Plugin | Lifecycle | Changes files? | Network? | Purpose |
|---|---|---:|---:|---|
| `release-notes` | `generate-notes` | No | No | Generates release notes |
| `changelog` | `prepare` | Yes | No | Updates `CHANGELOG.md` or `--changelog-file` |
| `package-json` | `prepare` | Yes | No | Updates the top-level `version` field in `package.json` |
| `git-commit` | `prepare` | Yes | No | Commits changed release assets when explicitly enabled |
| `npm` | `publish` | No | Yes | Publishes with `npm publish` using npm Trusted Publishing/OIDC |
| `github-release` | `publish` | No | Yes | Creates a GitHub Release with generated Markdown notes |
| `slack` | `notify` | No | Yes | Sends a Slack webhook notification |
| `webhook` | `notify` | No | Yes | Sends a generic webhook notification |
| `gchat` | `notify` | No | Yes | Sends a Google Chat webhook notification |

Plugin execution order is deterministic and based on lifecycle responsibility, not on the order passed to `--plugins`.

```text
prepare: changelog -> package-json -> git-commit
publish: npm -> github-release
notify:  webhook -> slack -> gchat
```

The core always produces a release notes file before `prepare` and `publish`. Enabling `release-notes` makes that generation explicit and leaves room for alternate notes plugins, but `changelog`, annotated Git tags, and `github-release` can still consume generated notes when `release-notes` is not listed.

## Publishing

Publishing is deliberately explicit:

| Action | Behavior |
|---|---|
| Create tag | Done locally unless `--no-tag` or `--dry-run` |
| Push tag | Pushed atomically with the release commit, when there is one, unless `--no-push`, `--no-tag`, or `--dry-run` |
| Push branch | Done only when the `git-commit` plugin created a release commit |
| Resume | If publishing fails after the tag is pushed, rerun the failed GitHub Actions job. Already published targets are skipped; notifications are sent again. Outside a rerun, use `--resume` with the tagged commit checked out |
| npm package | Done with `npm publish` when the `npm` plugin is enabled; stable releases use `latest`, prereleases use the channel as the dist-tag |
| GitHub Release | Done with the GitHub Releases API when the `github-release` plugin is enabled |
| Dry-run | Never creates commits, tags, pushes, or network calls |

The `github-release` plugin supports:

| Variable | Default | Description |
|---|---|---|
| `ZERO_RELEASE_GITHUB_TOKEN` | `GITHUB_TOKEN` or `GH_TOKEN` | Token used to create the GitHub Release |
| `ZERO_RELEASE_GITHUB_RELEASE_NAME` | Next tag | Release title |
| `GITHUB_REPOSITORY` | parsed from `origin` when possible | Repository in `owner/name` form |
| `GITHUB_API_URL` | `https://api.github.com` | GitHub API base URL, useful for GitHub Enterprise |

The `npm` plugin supports:

| Variable | Default | Description |
|---|---|---|
| `ZERO_RELEASE_NPM_TAG` | `latest` for stable, channel for prerelease | Override the npm dist-tag |
| `ZERO_RELEASE_NPM_ACCESS` | empty | Optional `npm publish --access` value, either `public` or `restricted` |
| `ZERO_RELEASE_NPM_REGISTRY` | empty | Optional `npm publish --registry` value |
| `ZERO_RELEASE_NPM_PACKAGE` | empty | Optional package spec, folder, or tarball to pass to `npm publish` |

## CLI Reference

```text
Usage:
  zero-release [options]
  zero-release analyze [options]
  zero-release doctor [options]

Options:
  --dry-run
  --json
  --debug
  --no-push
  --no-tag
  --resume
  --branches main,master
  --plugins release-notes,changelog,package-json,github-release,npm
  --tag-format "v%s"
  --changelog-file CHANGELOG.md
  --package-json package.json
  --prerelease-branches alpha,beta,rc
  --prerelease-branch next:beta
```

The default command performs the full release flow. `analyze` calculates the release result and exits before mutations. `doctor` checks the environment and configuration.

### JSON output

`--json` output is generated by Bash helpers and escaped without `jq`.

```json
{
  "released": true,
  "previousVersion": "1.2.3",
  "nextVersion": "1.3.0",
  "previousTag": "v1.2.3",
  "nextTag": "v1.3.0",
  "bump": "minor",
  "channel": "stable",
  "dryRun": true,
  "currentBranch": "main",
  "commits": {
    "total": 3,
    "features": 1,
    "fixes": 1,
    "performance": 0,
    "breaking": 0,
    "other": 1
  },
  "plugins": {
    "verify": [],
    "generateNotes": ["release-notes"],
    "prepare": [],
    "publish": [],
    "notify": []
  }
}
```

### Doctor

```bash
zero-release doctor
zero-release doctor --json
```

Doctor checks Bash, Git, repository state, tag availability, full Git history, branch detection, branch allowlists, remote/provider detection, plugin names, optional network plugin requirements and secrets, GitHub pull request safety, and whether dry-run would be defaulted.

Doctor does not perform release actions.

## Lifecycle

The CLI is structured around semantic-release-like lifecycle names:

```text
verify
analyze
verify-release
generate-notes
prepare
publish
notify
success
fail
```

Core analysis and publishing are handled by the CLI. Plugins are executable hook adapters and receive release context through `ZERO_RELEASE_*` environment variables.

## Security Model

`zero-release` keeps the core small and avoids executing project-owned configuration.

| Rule | Why it matters |
|---|---|
| No `eval` | Avoids command injection from untrusted input |
| No project config is sourced | Avoids executing repository-provided configuration |
| No `.releaserc` support | Keeps configuration explicit through flags/env |
| No `jq` | Keeps the core free of non-standard runtime dependencies |
| No improvised JSON/YAML config parser | Avoids fragile config parsing behavior |
| The core only contacts the Git remote | Keeps other network behavior isolated to explicit plugins |
| Network plugins are skipped in dry-run | Keeps PR and preview workflows safe |
| Pull request events default to dry-run | Prevents publishing from PR workflows |
| Releases only run on allowed branches | Avoids accidental releases from arbitrary branches |
| Tags, versions, branch names, and plugin names are validated | Reduces unsafe input handling |
| Commits and commit messages are treated as untrusted input | Prevents release metadata from becoming executable behavior |

## Git Providers

Remote URL helpers support common HTTPS URLs and SSH conversion such as:

```text
git@github.com:user/repo.git
https://github.com/user/repo.git
```

Compare and commit URLs are generated for GitHub, GitLab, Bitbucket, and Azure DevOps when possible.

## Current Limitations

| Limitation | Notes |
|---|---|
| No config files | No `.releaserc`, `.releaserc.json`, `.releaserc.yml`, or `package.json#release` |
| No compatibility layer | semantic-release compatibility may be explored later |
| No custom release rules | Default Conventional Commit rules only |
| No GitLab release plugin yet | GitLab release creation is not implemented yet |
| Minimal `package-json` update | Updates the top-level `"version"` field using a minimal text-based strategy; complex JSON rewriting is out of scope |
| Simple prerelease support | Branch/channel prereleases are intentionally limited |

## Roadmap

The roadmap is tracked in GitHub issues so planned work stays discussable and current.

- [Design an external plugin API](https://github.com/zero-release/zero-release/issues/3)
- [Add a safe configuration file](https://github.com/zero-release/zero-release/issues/4)
- [Support custom release rules](https://github.com/zero-release/zero-release/issues/5)
- [Expand branch and channel support](https://github.com/zero-release/zero-release/issues/6)
- [Support assets in GitHub Releases](https://github.com/zero-release/zero-release/issues/7)
- [Make release commits configurable](https://github.com/zero-release/zero-release/issues/8)
- [Add release notes templates](https://github.com/zero-release/zero-release/issues/9)
- [Add a GitLab Release plugin](https://github.com/zero-release/zero-release/issues/10)
- [Define a plugin distribution strategy](https://github.com/zero-release/zero-release/issues/11)

See the [open issues](https://github.com/zero-release/zero-release/issues) for the current list.

## Resources & Contributing

Documentation source lives in [`docs/`](docs/) and is published to [zero-release.github.io](https://zero-release.github.io/).

Run syntax checks:

```bash
for file in bin/zero-release bin/semantic-release lib/*.sh plugins/*/plugin; do
  bash -n "$file"
done
shellcheck --severity=error bin/* lib/*.sh plugins/*/plugin
```

Run tests:

```bash
bats tests/unit/*.bats tests/integration/*.bats
```

Found a bug or want to propose a feature? Read the [contributing guide](CONTRIBUTING.md) first.
