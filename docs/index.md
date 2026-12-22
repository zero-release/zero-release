---
title: 0️⃣🚀 zero-release
nav_order: 1
---

# 0️⃣🚀 zero-release

**Semantic releases for GitHub Actions. No packages to install, and small enough to read.**

![Commits go into zero-release, which calculates the next version and creates a Git tag, a GitHub Release, and an optional npm package]({{ site.baseurl }}/assets/images/flow.svg)

zero-release reads your Conventional Commits, calculates the next version, writes the release notes, and creates the tag. Plugins add GitHub Releases, npm publishing, changelogs, and notifications.

## Start here

- [Getting Started]({{ site.baseurl }}/guide/getting-started/)
- [Concepts]({{ site.baseurl }}/guide/concepts/)
- [GitHub Actions]({{ site.baseurl }}/guide/github-actions/)
- [Comparison with other tools]({{ site.baseurl }}/guide/comparison/)
- [Plugins]({{ site.baseurl }}/plugins/)
- [CLI Reference]({{ site.baseurl }}/reference/cli/)

## Minimal workflow

```yaml
name: release

on:
  push:
    branches:
      - main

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

| Goal | How zero-release handles it |
|---|---|
| Reduce runtime dependencies | Bash core with no Node, jq, Python, gh, or curl |
| Avoid package-manager setup | No required package installation for the core CLI |
| Automate SemVer | Conventional Commit analysis and Git tag calculation |
| Work well in GitHub Actions | Composite action and stable workflow outputs |
| Keep PRs safe | Pull request events default to dry-run |
| Isolate network access | Network calls only happen in explicit plugins |
