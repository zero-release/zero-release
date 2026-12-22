---
title: Comparison
parent: Guide
nav_order: 10
---

# Comparison

zero-release, semantic-release, and release-please all turn Conventional Commits into releases. They differ in how much code they bring and how much they can do.

## Size

![Installed size: semantic-release 70 MB in 427 npm packages, release-please action 4 MB in one JavaScript file, zero-release 0.07 MB of Bash]({{ site.baseurl }}/assets/images/footprint.svg)

A release job can push tags and publish packages. Less code in that job means less to review and fewer places for a compromised dependency to hide.

## Features

| | zero-release | semantic-release | release-please |
|---|---|---|---|
| When it releases | On push | On push | When you merge a release pull request |
| Runs on | Bash and Git | Node.js | Node.js, provided by the GitHub runner |
| Publishes to npm | Yes, with Trusted Publishing | Yes | No, add your own step |
| Configuration file | No | Yes | Yes |
| Custom release rules | No | Yes | Partly |
| Third-party plugins | No | Yes | No |
| Several packages in one repository | No | Through community tools | Yes |

## Which one to choose

**Choose zero-release** when you have one package or application per repository, use GitHub Actions, and want a release job you can audit.

**Choose semantic-release** when you need custom rules, third-party plugins, or a widely adopted tool with a large community.

**Choose release-please** when you want to review each release in a pull request, or you release several packages from one repository.

## How the size was measured

Measured on December 22, 2026.

| Tool | Version | What was counted |
|---|---|---|
| semantic-release | 26.0.3 | Entries in `package-lock.json` and the size of `node_modules` after `npm install --ignore-scripts semantic-release`. Of the 427 packages, 147 are bundled inside the npm CLI that it depends on |
| release-please-action | 5.0.4 | Size of `dist/index.js`, the bundled file that the action runs |
| zero-release | 1.3.1 | Size of `bin/`, `lib/`, `plugins/`, and `action.yml` |

Sizes vary by platform and npm version. They compare the release tools only: publishing to npm with zero-release also uses the npm CLI from your workflow.

To repeat the semantic-release measurement in an empty folder:

```bash
npm init -y
npm install --ignore-scripts semantic-release@26.0.3
du -sh node_modules
node -p 'Object.keys(require("./package-lock.json").packages).length - 1'
```
